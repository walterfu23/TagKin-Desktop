import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tagkin_desktop/api/items_repository.dart';
import 'package:tagkin_desktop/app_shell.dart' show itemsRepositoryProvider;
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/ingest/ingest_outcome.dart';
import 'package:tagkin_desktop/limits/server_limits.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/prepass/face_embedder.dart';
import 'package:tagkin_desktop/prepass/frame_sampler.dart';
import 'package:tagkin_desktop/prepass/prepass_payload_builder.dart';

/// Lifecycle phase of a client pre-pass run (D4).
enum PrePassPhase { idle, running, done, error }

/// One item's outcome after [PrePassController.run].
class PrePassOutcome {
  const PrePassOutcome({
    required this.itemId,
    required this.path,
    this.response,
    this.frameSamples = const [],
    this.error,
  });

  final String itemId;
  /// Original local source path.
  final String path;
  final PrePassResultResponse? response;
  final List<FrameSample> frameSamples;
  final Object? error;

  bool get succeeded => response != null && error == null;
}

typedef PrePassPayloadBuilder = Future<PrePassBuildResult> Function({
  required String path,
  required ItemType type,
  FaceEmbedder? faceEmbedder,
  bool skipFaces,
  int maxFrames,
  int minIntervalMs,
  int maxIntervalMs,
  double sceneCutThreshold,
});

/// Orchestrates D4: for each D3 [IngestOutcome], build a contract-shaped
/// pre-pass payload from local media and `POST /items/{id}/pre-pass-result`.
///
/// Sends only vectors/metadata/text — never media bytes (R1/R5); never invents
/// owner/scope (R10). Frame samples stay local for D5.
class PrePassController extends ChangeNotifier {
  PrePassController({
    required this.itemsRepository,
    this.faceEmbedder,
    this.buildPayload = buildPrePassPayload,
    DesktopPrefs? samplingPrefs,
    int? maxFramesPerItem,
  }) : _samplingPrefs = samplingPrefs ?? DesktopPrefs.defaults,
       _maxFramesPerItem = maxFramesPerItem ?? kDefaultMaxVlmFramesPerItem;

  final ItemsRepository itemsRepository;
  final FaceEmbedder? faceEmbedder;
  final PrePassPayloadBuilder buildPayload;
  DesktopPrefs _samplingPrefs;
  final int _maxFramesPerItem;

  /// Refresh video/face sampling knobs from Settings without recreating.
  void applySamplingPrefs(DesktopPrefs prefs) {
    _samplingPrefs = prefs;
  }

  PrePassPhase phase = PrePassPhase.idle;
  Object? error;
  List<PrePassOutcome> outcomes = const [];

  /// Frame samples keyed by item id — the hook D5 will consume (not uploaded
  /// by D4).
  final Map<String, List<FrameSample>> frameSamplesByItemId =
      <String, List<FrameSample>>{};

  /// Runs pre-pass for every succeeded ingest outcome. Continues past
  /// individual failures so one bad file doesn't abort the batch.
  ///
  /// When [append] is true, keeps prior [outcomes] and frame samples so a
  /// per-item pipeline can accumulate results across calls.
  Future<void> run(
    List<IngestOutcome> ingestOutcomes, {
    bool append = false,
  }) async {
    final succeeded = ingestOutcomes
        .where((o) => o.succeeded && o.item != null)
        .toList();
    if (succeeded.isEmpty) {
      phase = PrePassPhase.done;
      if (!append) {
        outcomes = const [];
      }
      notifyListeners();
      return;
    }

    phase = PrePassPhase.running;
    error = null;
    final newOutcomes =
        append ? List<PrePassOutcome>.from(outcomes) : <PrePassOutcome>[];
    if (!append) {
      frameSamplesByItemId.clear();
    }
    notifyListeners();

    final prefs = _samplingPrefs;
    for (final ingest in succeeded) {
      final item = ingest.item!;
      try {
        final built = await buildPayload(
          path: ingest.path,
          type: item.type,
          faceEmbedder: faceEmbedder,
          // Who-face crops (WhoFaceLinker) own identity linking — not
          // full-image pre-pass embeddings (avoids duplicate suggested persons).
          skipFaces: true,
          maxFrames: effectiveAtMost(
            prefs.softMaxFramesPerItem,
            _maxFramesPerItem,
          ),
          minIntervalMs: prefs.sampleMinIntervalMs,
          maxIntervalMs: prefs.sampleMaxIntervalMs,
          sceneCutThreshold: prefs.sceneCutThreshold,
        );
        final payload = built.payload;
        final response = await itemsRepository.recordPrePassResult(
          item.id,
          payload,
        );
        frameSamplesByItemId[item.id] = built.frameSamples;
        newOutcomes.add(
          PrePassOutcome(
            itemId: item.id,
            path: ingest.path,
            response: response,
            frameSamples: built.frameSamples,
          ),
        );
      } catch (e) {
        newOutcomes.add(
          PrePassOutcome(
            itemId: item.id,
            path: ingest.path,
            error: e,
          ),
        );
      }
      outcomes = List.unmodifiable(newOutcomes);
      notifyListeners();
    }

    phase = PrePassPhase.done;
    notifyListeners();
  }

  void reset() {
    phase = PrePassPhase.idle;
    error = null;
    outcomes = const [];
    frameSamplesByItemId.clear();
    notifyListeners();
  }
}

final prePassControllerProvider = Provider.autoDispose<PrePassController>(
  (ref) {
    final controller = PrePassController(
      itemsRepository: ref.watch(itemsRepositoryProvider),
      samplingPrefs: ref.watch(desktopPrefsProvider),
      maxFramesPerItem: ref.watch(serverLimitsProvider).maxFramesPerItem,
    );
    ref.onDispose(controller.dispose);
    return controller;
  },
  dependencies: [
    itemsRepositoryProvider,
    desktopPrefsProvider,
    serverLimitsProvider,
  ],
);
