import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/ingest/ingest_outcome.dart';
import 'package:tagkin_desktop/ingest/model_host_uploader.dart';
import 'package:tagkin_desktop/ingest/post_ingest_pipeline_controller.dart';
import 'package:tagkin_desktop/ingest/upload_controller.dart';
import 'package:tagkin_desktop/persons/who_face_linker.dart';
import 'package:tagkin_desktop/prepass/frame_sampler.dart';
import 'package:tagkin_desktop/prepass/prepass_controller.dart';
import 'package:tagkin_desktop/prepass/prepass_payload_builder.dart';

import 'fake_items_repository.dart';
import 'fake_jobs_repository.dart';

IngestOutcome _ingest({
  required Item item,
  required String path,
}) {
  return IngestOutcome(path: path, item: item);
}

PrePassController _stubPrePass(FakeItemsRepository items) {
  return PrePassController(
    itemsRepository: items,
    buildPayload: ({
      required path,
      required type,
      faceEmbedder,
      skipFaces = false,
      maxFrames = 20,
      minIntervalMs = 1000,
      maxIntervalMs = 15000,
      sceneCutThreshold = 0.3,
    }) async {
      return PrePassBuildResult(
        payload: PrePassResult(
          contentHash: 'hash',
          appearances: [
            PrePassAppearanceInput(
              embedding: List<double>.filled(512, 0.0),
              embeddingModelId: 'stub-face-embed-v1',
            ),
          ],
        ),
      );
    },
  );
}

UploadController _stubUpload(FakeItemsRepository items) {
  return UploadController(
    itemsRepository: items,
    readBytes: (path) async => [0xFF, 0xD8, 0xFF],
    putBytes: ({
      required uploadUrl,
      required bytes,
      required mimeType,
      httpClient,
    }) async {
      return const ModelHostUploadResult(
        analysisRef: 'files/test-ref',
        rawBody: '{}',
      );
    },
  );
}

void main() {
  group('PostIngestPipelineController', () {
    test('chains pre-pass → upload → photo analyze; skips video with no samples',
        () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final video = fixtureItem(id: 'item_2', type: ItemType.video);
      final items = FakeItemsRepository(items: [photo, video]);
      final jobs = FakeJobsRepository(itemId: 'item_1', item: photo);
      final prePass = _stubPrePass(items);
      final upload = _stubUpload(items);
      final pipeline = PostIngestPipelineController(
        prePass: prePass,
        upload: upload,
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [
          _ingest(item: photo, path: '/a.jpg'),
          _ingest(item: video, path: '/b.mp4'),
        ],
        usageBlocked: false,
      );

      expect(pipeline.phase, PostIngestPipelinePhase.done);
      expect(prePass.outcomes, hasLength(2));
      expect(prePass.outcomes.every((o) => o.succeeded), isTrue);
      // Video with no frame samples is skipped by upload (null outcome).
      expect(upload.outcomes.where((o) => o.succeeded), hasLength(1));
      expect(upload.outcomes.single.itemId, 'item_1');
      expect(jobs.analyzedItemIds, ['item_1']);
      expect(pipeline.analyzeOutcomes, hasLength(1));
      expect(pipeline.analyzeOutcomes.single.succeeded, isTrue);
      expect(pipeline.canRetry, isFalse);
    });

    test('analyzes a video after sample-frame upload', () async {
      final video = fixtureItem(id: 'item_v', type: ItemType.video);
      final items = FakeItemsRepository(items: [video]);
      final jobs = FakeJobsRepository(itemId: 'item_v', item: video);
      final prePass = PrePassController(
        itemsRepository: items,
        buildPayload: ({
          required path,
          required type,
          faceEmbedder,
          skipFaces = false,
          maxFrames = 20,
          minIntervalMs = 1000,
          maxIntervalMs = 15000,
          sceneCutThreshold = 0.3,
        }) async {
          return const PrePassBuildResult(
            payload: PrePassResult(
              contentHash: 'hash',
              durationMs: 4000,
              keyPeriods: [
                PrePassKeyPeriodInput(startMs: 0, endMs: 2000),
                PrePassKeyPeriodInput(startMs: 2000, endMs: 4000),
              ],
            ),
            frameSamples: [
              FrameSample(
                path: '/tmp/frames/f0.jpg',
                timestampMs: 500,
                keyPeriodIndex: 0,
              ),
              FrameSample(
                path: '/tmp/frames/f1.jpg',
                timestampMs: 3000,
                keyPeriodIndex: 1,
              ),
            ],
          );
        },
      );
      final upload = _stubUpload(items);
      final pipeline = PostIngestPipelineController(
        prePass: prePass,
        upload: upload,
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: video, path: '/b.mp4')],
        usageBlocked: false,
      );

      expect(pipeline.phase, PostIngestPipelinePhase.done);
      expect(upload.outcomes.single.succeeded, isTrue);
      expect(jobs.analyzedItemIds, ['item_v']);
      expect(pipeline.analyzeOutcomes.single.succeeded, isTrue);
    });

    test('finishes one item before the next pre-pass', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final photo2 = fixtureItem(id: 'item_3', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo, photo2]);
      final events = <String>[];
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          events.add('analyze:$id');
          return AnalyzeResultResponse(
            item: fixtureItem(id: id, type: ItemType.photo),
            tagIds: const [],
            provider: 'stub',
            modelId: 'stub',
            escalated: false,
          );
        },
      );
      final prePass = PrePassController(
        itemsRepository: items,
        buildPayload: ({
          required path,
          required type,
          faceEmbedder,
          skipFaces = false,
          maxFrames = 20,
          minIntervalMs = 1000,
          maxIntervalMs = 15000,
          sceneCutThreshold = 0.3,
        }) async {
          events.add('prepass:$path');
          return PrePassBuildResult(
            payload: PrePassResult(
              contentHash: 'hash',
              appearances: [
                PrePassAppearanceInput(
                  embedding: List<double>.filled(512, 0.0),
                  embeddingModelId: 'stub-face-embed-v1',
                ),
              ],
            ),
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: prePass,
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [
          _ingest(item: photo, path: '/a.jpg'),
          _ingest(item: photo2, path: '/c.jpg'),
        ],
      );

      expect(events, [
        'prepass:/a.jpg',
        'analyze:item_1',
        'prepass:/c.jpg',
        'analyze:item_3',
      ]);
      expect(prePass.frameSamplesByItemId, isEmpty);
      expect(pipeline.itemIndex, 2);
      expect(pipeline.itemTotal, 2);
    });

    test('skips upload and analyze when usage is blocked', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      final jobs = FakeJobsRepository(itemId: 'item_1', item: photo);
      final prePass = _stubPrePass(items);
      final upload = _stubUpload(items);
      final pipeline = PostIngestPipelineController(
        prePass: prePass,
        upload: upload,
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: true,
      );

      expect(pipeline.phase, PostIngestPipelinePhase.skippedUpload);
      expect(prePass.outcomes, hasLength(1));
      expect(upload.outcomes, isEmpty);
      expect(jobs.analyzeCallCount, 0);
      expect(pipeline.canRetry, isTrue);
    });

    test('continues past per-item analyze failure', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final photo2 = fixtureItem(id: 'item_3', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo, photo2]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          if (id == 'item_1') throw Exception('boom');
          return AnalyzeResultResponse(
            item: fixtureItem(id: id, type: ItemType.photo),
            tagIds: const [],
            provider: 'stub',
            modelId: 'stub',
            escalated: false,
          );
        },
      );
      final prePass = _stubPrePass(items);
      final upload = _stubUpload(items);
      final pipeline = PostIngestPipelineController(
        prePass: prePass,
        upload: upload,
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [
          _ingest(item: photo, path: '/a.jpg'),
          _ingest(item: photo2, path: '/c.jpg'),
        ],
        usageBlocked: false,
      );

      expect(pipeline.phase, PostIngestPipelinePhase.done);
      expect(analyzeCount, 2);
      expect(pipeline.analyzeOutcomes, hasLength(2));
      expect(pipeline.analyzeOutcomes[0].succeeded, isFalse);
      expect(pipeline.analyzeOutcomes[1].succeeded, isTrue);
      expect(pipeline.canRetry, isTrue);
    });

    test('onPaidReject fires and stops the loop on outOfCredits', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final photo2 = fixtureItem(id: 'item_3', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo, photo2]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          throw ApiException(
            statusCode: 409,
            code: 'outOfCredits',
            message: 'Out of credits',
          );
        },
      );
      final rejects = <(String?, String)>[];
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [
          _ingest(item: photo, path: '/a.jpg'),
          _ingest(item: photo2, path: '/c.jpg'),
        ],
        usageBlocked: false,
        onPaidReject: (code, message) => rejects.add((code, message)),
      );

      expect(analyzeCount, 1);
      expect(rejects, [('outOfCredits', 'Out of credits')]);
      expect(pipeline.analyzeOutcomes, hasLength(1));
      expect(pipeline.analyzeOutcomes.single.succeeded, isFalse);
    });

    test('retryFailedAnalyzeOnce succeeds after a transient analyze failure',
        () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          if (analyzeCount == 1) throw Exception('transient');
          return AnalyzeResultResponse(
            item: fixtureItem(id: id, type: ItemType.photo),
            tagIds: const [],
            provider: 'stub',
            modelId: 'stub',
            escalated: false,
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: false,
      );
      expect(pipeline.analyzeOutcomes.single.succeeded, isFalse);

      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 2);
      expect(pipeline.analyzeOutcomes, hasLength(1));
      expect(pipeline.analyzeOutcomes.single.succeeded, isTrue);

      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 2);
    });

    test('retryFailedAnalyzeOnce does not retry a refused item', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          return AnalyzeResultResponse(
            item: fixtureItem(
              id: id,
              type: ItemType.photo,
              processingStatus: ProcessingStatus.refused,
            ),
            tagIds: const [],
            provider: 'stub',
            modelId: 'stub',
            escalated: false,
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: false,
      );
      expect(pipeline.analyzeOutcomes.single.succeeded, isTrue);
      expect(
        pipeline.analyzeOutcomes.single.item!.processingStatus,
        ProcessingStatus.refused,
      );

      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 1);
    });

    test('retryFailedAnalyzeOnce does not retry a 400 invalid photo', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          throw ApiException(
            statusCode: 400,
            code: 'bad_request',
            message: kInvalidPhotoAnalyzeMessage,
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: false,
      );
      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 1);
      expect(pipeline.analyzeOutcomes.single.succeeded, isFalse);
    });

    test('retryFailedAnalyzeOnce retries a 400 high-demand provider error',
        () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          if (analyzeCount == 1) {
            throw ApiException(
              statusCode: 400,
              code: 'bad_request',
              message:
                  'This model is currently experiencing high demand. Spikes in demand are usually temporary. Please try again later.',
            );
          }
          return AnalyzeResultResponse(
            item: fixtureItem(id: id, type: ItemType.photo),
            tagIds: const [],
            provider: 'stub',
            modelId: 'stub',
            escalated: false,
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: false,
      );
      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 2);
      expect(pipeline.analyzeOutcomes.single.succeeded, isTrue);
    });

    test('retryFailedAnalyzeOnce does not retry outOfCredits', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      var analyzeCount = 0;
      final jobs = _SelectiveAnalyzeJobs(
        onAnalyze: (id) async {
          analyzeCount++;
          throw ApiException(
            statusCode: 409,
            code: 'outOfCredits',
            message: 'Out of credits',
          );
        },
      );
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );

      await pipeline.start(
        ingestOutcomes: [_ingest(item: photo, path: '/a.jpg')],
        usageBlocked: false,
      );
      await pipeline.retryFailedAnalyzeOnce();
      expect(analyzeCount, 1);
    });

    test('start is idempotent within a session', () async {
      final photo = fixtureItem(id: 'item_1', type: ItemType.photo);
      final items = FakeItemsRepository(items: [photo]);
      final jobs = FakeJobsRepository(itemId: 'item_1', item: photo);
      final pipeline = PostIngestPipelineController(
        prePass: _stubPrePass(items),
        upload: _stubUpload(items),
        jobsRepository: jobs,
        whoFaceLinker: WhoFaceLinker(items: items),
      );
      final outcomes = [_ingest(item: photo, path: '/a.jpg')];

      await pipeline.start(ingestOutcomes: outcomes, usageBlocked: false);
      final firstAnalyze = jobs.analyzeCallCount;

      await pipeline.start(ingestOutcomes: outcomes, usageBlocked: false);
      expect(jobs.analyzeCallCount, firstAnalyze);
    });
  });
}

/// Minimal jobs fake that routes analyze through a callback.
class _SelectiveAnalyzeJobs extends FakeJobsRepository {
  _SelectiveAnalyzeJobs({required this.onAnalyze}) : super();

  final Future<AnalyzeResultResponse> Function(String id) onAnalyze;

  @override
  Future<AnalyzeResultResponse> analyzeItem(String id) => onAnalyze(id);
}
