import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tagkin_desktop/api/limits_repository.dart';
import 'package:tagkin_desktop/app_shell.dart' show apiClientProvider;
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prepass/frame_sampler.dart';

/// Server bounds the desktop follows. [fallback] matches today's built-in
/// values when `GET /limits` has not finished or failed.
class ServerLimits {
  const ServerLimits({
    required this.maxFramesPerItem,
    required this.facesTrayPageLimitMax,
    required this.autoConfirmMinConfidencePercentMin,
    required this.autoConfirmMinConfidencePercentMax,
  });

  static const fallback = ServerLimits(
    maxFramesPerItem: kDefaultMaxVlmFramesPerItem,
    facesTrayPageLimitMax: DesktopPrefs.facesTrayPageLimitMax,
    autoConfirmMinConfidencePercentMin:
        DesktopPrefs.autoConfirmMinConfidencePercentMin,
    autoConfirmMinConfidencePercentMax:
        DesktopPrefs.autoConfirmMinConfidencePercentMax,
  );

  factory ServerLimits.fromApi(ApiLimits api) {
    return ServerLimits(
      maxFramesPerItem: api.maxFramesPerItem,
      facesTrayPageLimitMax: api.facesTrayPageLimitMax,
      autoConfirmMinConfidencePercentMin:
          api.autoConfirmMinConfidencePercentMin,
      autoConfirmMinConfidencePercentMax:
          api.autoConfirmMinConfidencePercentMax,
    );
  }

  final int maxFramesPerItem;
  final int facesTrayPageLimitMax;
  final int autoConfirmMinConfidencePercentMin;
  final int autoConfirmMinConfidencePercentMax;
}

/// Saved preference clamped into the overlap of the built-in Settings range
/// and the server range. The saved value itself is not rewritten.
class BoundedPref {
  const BoundedPref({
    required this.min,
    required this.max,
    required this.value,
  });

  final int min;
  final int max;
  final int value;
}

BoundedPref boundedPref({
  required int saved,
  required int builtInMin,
  required int builtInMax,
  int serverMin = 0,
  required int serverMax,
}) {
  var max = builtInMax < serverMax ? builtInMax : serverMax;
  var min = builtInMin > serverMin ? builtInMin : serverMin;
  if (min > max) min = max;
  var value = saved;
  if (value > max) value = max;
  if (value < min) value = min;
  return BoundedPref(min: min, max: max, value: value);
}

/// Smaller of [pref] and [cap]. Used for the sample budget and the upload cap.
int effectiveAtMost(int pref, int cap) => pref < cap ? pref : cap;

/// Loads `GET /limits` after sign-in. A failed fetch keeps [ServerLimits.fallback].
class ApiLimitsController extends ChangeNotifier {
  ApiLimitsController({required this.getLimits});

  final Future<ApiLimits> Function() getLimits;

  ServerLimits current = ServerLimits.fallback;
  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    try {
      final next = ServerLimits.fromApi(await getLimits());
      if (_disposed) return;
      current = next;
    } catch (_) {
      if (_disposed) return;
      current = ServerLimits.fallback;
    }
    notifyListeners();
  }
}

final limitsRepositoryProvider = Provider<LimitsRepository>(
  (ref) => LimitsRepository(ref.watch(apiClientProvider)),
  dependencies: [apiClientProvider],
);

final apiLimitsControllerProvider = ChangeNotifierProvider<ApiLimitsController>(
  (ref) {
    // Read the repository only when load() runs. Watching it here would pull
    // apiClientProvider into every screen that only needs the fallback bounds.
    return ApiLimitsController(
      getLimits: () => ref.read(limitsRepositoryProvider).getLimits(),
    );
  },
);

final serverLimitsProvider = Provider<ServerLimits>(
  (ref) => ref.watch(apiLimitsControllerProvider).current,
  dependencies: [apiLimitsControllerProvider],
);
