import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/ingest/model_host_uploader.dart';
import 'package:tagkin_desktop/ingest/upload_controller.dart';
import 'package:tagkin_desktop/prepass/frame_sampler.dart';
import 'package:tagkin_desktop/prepass/prepass_controller.dart';

import 'fake_items_repository.dart';

PrePassOutcome _prePassOutcome({
  required Item item,
  required String path,
  List<String> keyPeriodIds = const [],
}) {
  return PrePassOutcome(
    itemId: item.id,
    path: path,
    response: PrePassResultResponse(
      item: item,
      keyPeriodIds: keyPeriodIds,
      appearanceIds: const [],
      tagIds: const [],
    ),
  );
}

void main() {
  group('UploadController', () {
    test('photo uploads whole original file bytes to model-host URL', () async {
      final item = fixtureItem(id: 'photo_1', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);
      final putUrls = <String>[];
      final putPaths = <String>[];

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async {
          putPaths.add(path);
          return [0xFF, 0xD8, 0xFF];
        },
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          putUrls.add(uploadUrl);
          expect(mimeType, 'image/jpeg');
          expect(bytes, [0xFF, 0xD8, 0xFF]);
          expect(uploadUrl.contains('stub.tagkin.test'), isTrue);
          return const ModelHostUploadResult(
            analysisRef: null,
            rawBody: 'ok',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/library/shot.jpg')],
        const {},
      );

      expect(controller.phase, UploadPhase.done);
      expect(controller.outcomes.single.succeeded, isTrue);
      expect(putPaths, ['/library/shot.jpg']);
      expect(putUrls, hasLength(1));
      expect(repo.grantsMinted, hasLength(1));
      expect(repo.grantsMinted.single.input.mimeType, 'image/jpeg');
      expect(repo.analysisRefRecorded, hasLength(1));
      expect(
        repo.analysisRefRecorded.single.input.analysisRef,
        'stub://files/photo_1',
      );
      // API grant/analysis-ref bodies never carry bytes or owner (R1/R10).
      expect(
        repo.grantsMinted.single.input.toJson().containsKey('ownerUserId'),
        isFalse,
      );
      expect(
        repo.analysisRefRecorded.single.input.toJson().containsKey('bytes'),
        isFalse,
      );
    });

    test('uploading a rotated JPEG leaves the original file unchanged', () async {
      final dir = Directory.systemTemp.createTempSync('tagkin-orient-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final image = img.Image(width: 16, height: 16);
      img.fill(image, color: img.ColorRgb8(12, 34, 56));
      image.exif.imageIfd.orientation = 3;
      final file = File('${dir.path}/rot.jpg');
      file.writeAsBytesSync(img.encodeJpg(image, quality: 90));
      final before = file.readAsBytesSync();
      final modified = file.lastModifiedSync();

      final item = fixtureItem(id: 'photo_rot', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);
      final controller = UploadController(
        itemsRepository: repo,
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          expect(bytes, isNot(before));
          return const ModelHostUploadResult(
            analysisRef: 'files/rot',
            rawBody: '{}',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: file.path)],
        const {},
      );

      expect(controller.outcomes.single.succeeded, isTrue);
      expect(file.readAsBytesSync(), before);
      expect(file.lastModifiedSync(), modified);
    });

    test('video uploads one D4 JPEG per key period, not the source clip',
        () async {
      final item = fixtureItem(id: 'vid_1', type: ItemType.video);
      final repo = FakeItemsRepository(items: [item]);
      final putPaths = <String>[];

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async {
          putPaths.add(path);
          return [1, 2, 3];
        },
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          expect(mimeType, 'image/jpeg');
          return ModelHostUploadResult(
            analysisRef: 'files/${putPaths.length}',
            rawBody: '{}',
          );
        },
      );

      await controller.run(
        [
          _prePassOutcome(
            item: item,
            path: '/library/clip.mp4',
            keyPeriodIds: const ['kp_a', 'kp_b'],
          ),
        ],
        {
          'vid_1': [
            const FrameSample(
              path: '/tmp/frames/frame_0000.jpg',
              timestampMs: 500,
              keyPeriodIndex: 0,
            ),
            const FrameSample(
              path: '/tmp/frames/frame_0001.jpg',
              timestampMs: 4500,
              keyPeriodIndex: 1,
            ),
          ],
        },
      );

      expect(controller.outcomes.single.succeeded, isTrue);
      expect(putPaths, [
        '/tmp/frames/frame_0000.jpg',
        '/tmp/frames/frame_0001.jpg',
      ]);
      expect(putPaths, isNot(contains('/library/clip.mp4')));
      expect(repo.grantsMinted, hasLength(2));
      final recorded = repo.analysisRefRecorded.single.input;
      expect(recorded.analysisRef, 'files/1');
      expect(recorded.keyPeriodRefs, isNotNull);
      expect(recorded.keyPeriodRefs, hasLength(2));
      expect(recorded.keyPeriodRefs!.map((r) => r.keyPeriodId).toList(), [
        'kp_a',
        'kp_b',
      ]);
      expect(recorded.toJson().containsKey('bytes'), isFalse);
    });

    test('video upload keeps at most the API frame cap', () async {
      final item = fixtureItem(id: 'vid_cap', type: ItemType.video);
      final repo = FakeItemsRepository(items: [item]);
      final putPaths = <String>[];
      final controller = UploadController(
        itemsRepository: repo,
        maxVlmFrames: 3,
        readBytes: (path) async {
          putPaths.add(path);
          return [1, 2, 3];
        },
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          return ModelHostUploadResult(
            analysisRef: 'files/${putPaths.length}',
            rawBody: '{}',
          );
        },
      );
      await controller.run(
        [
          _prePassOutcome(
            item: item,
            path: '/library/clip.mp4',
            keyPeriodIds: const ['kp0', 'kp1', 'kp2', 'kp3', 'kp4'],
          ),
        ],
        {
          'vid_cap': [
            for (var i = 0; i < 5; i++)
              FrameSample(
                path: '/tmp/frames/frame_$i.jpg',
                timestampMs: i * 1000,
                keyPeriodIndex: i,
              ),
          ],
        },
      );
      expect(putPaths, hasLength(3));
      expect(repo.grantsMinted, hasLength(3));
    });

    test('video with no frame samples is skipped (no grant call)', () async {
      final item = fixtureItem(id: 'vid_empty', type: ItemType.video);
      final repo = FakeItemsRepository(items: [item]);
      var putCalls = 0;

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async => [1],
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          putCalls++;
          return const ModelHostUploadResult(analysisRef: 'x', rawBody: '');
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/library/clip.mp4')],
        const {},
      );

      expect(controller.outcomes, isEmpty);
      expect(repo.grantsMinted, isEmpty);
      expect(repo.analysisRefRecorded, isEmpty);
      expect(putCalls, 0);
    });

    test('expired grant triggers one fresh request then succeeds', () async {
      final item = fixtureItem(id: 'photo_exp', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);
      repo.grantSequence.addAll([
        UploadGrant(
          uploadUrl: 'https://stub.tagkin.test/expired',
          expiresAt:
              DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String(),
        ),
        UploadGrant(
          uploadUrl: 'https://stub.tagkin.test/fresh',
          expiresAt:
              DateTime.now().add(const Duration(minutes: 15)).toIso8601String(),
        ),
      ]);

      final putUrls = <String>[];
      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async => [1],
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          putUrls.add(uploadUrl);
          return const ModelHostUploadResult(
            analysisRef: 'files/after-retry',
            rawBody: '{}',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/a.jpg')],
        const {},
      );

      expect(controller.outcomes.single.succeeded, isTrue);
      // First grant was expired → skipped PUT; second grant used once.
      expect(repo.grantsMinted, hasLength(2));
      expect(putUrls, ['https://stub.tagkin.test/fresh']);
      expect(
        repo.analysisRefRecorded.single.input.analysisRef,
        'files/after-retry',
      );
    });

    test('model-host failure retries once with a fresh grant', () async {
      final item = fixtureItem(id: 'photo_retry', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);
      var putAttempts = 0;

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async => [1],
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          putAttempts++;
          if (putAttempts == 1) {
            throw ModelHostUploadException(
              statusCode: 403,
              message: 'expired',
            );
          }
          return const ModelHostUploadResult(
            analysisRef: 'files/ok',
            rawBody: '{}',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/a.jpg')],
        const {},
      );

      expect(putAttempts, 2);
      expect(repo.grantsMinted, hasLength(2));
      expect(controller.outcomes.single.succeeded, isTrue);
    });

    test('HEIC path uploads JPEG bytes and mime after prepare', () async {
      final item = fixtureItem(id: 'photo_heic', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);
      List<int>? putBytesCaptured;
      String? putMime;

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async => [0x00, 0x00, 0x00],
        prepareUpload: ({
          required path,
          required type,
          required rawBytes,
        }) async {
          expect(path, endsWith('.heic'));
          expect(rawBytes, [0x00, 0x00, 0x00]);
          return (bytes: [0xFF, 0xD8, 0xFF], mimeType: 'image/jpeg');
        },
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          putBytesCaptured = List<int>.from(bytes);
          putMime = mimeType;
          return const ModelHostUploadResult(
            analysisRef: null,
            rawBody: 'ok',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/library/shot.heic')],
        const {},
      );

      expect(controller.phase, UploadPhase.done);
      expect(controller.outcomes.single.succeeded, isTrue);
      expect(putMime, 'image/jpeg');
      expect(putBytesCaptured, [0xFF, 0xD8, 0xFF]);
      expect(repo.grantsMinted.single.input.mimeType, 'image/jpeg');
    });

    test('records analysisRef advancing item toward tagging', () async {
      final item = fixtureItem(id: 'photo_ready', type: ItemType.photo);
      final repo = FakeItemsRepository(items: [item]);

      final controller = UploadController(
        itemsRepository: repo,
        readBytes: (path) async => [1],
        putBytes: ({
          required uploadUrl,
          required bytes,
          required mimeType,
          httpClient,
        }) async {
          return const ModelHostUploadResult(
            analysisRef: 'files/ready-ref',
            rawBody: '{}',
          );
        },
      );

      await controller.run(
        [_prePassOutcome(item: item, path: '/a.jpg')],
        const {},
      );

      final updated = await repo.getItem('photo_ready');
      expect(updated.analysisRef, 'files/ready-ref');
      expect(updated.analysisRefState, AnalysisRefState.ready);
      expect(
        updated.processingStatus,
        ProcessingStatus.awaitingModelAccess,
      );
    });

    test('never implements local cost estimation as authority (R9)', () {
      // Source-level: UploadController has no estimate/reserve helpers.
      final source = File('lib/ingest/upload_controller.dart').readAsStringSync();
      expect(source.contains('estimateCost'), isFalse);
      expect(source.contains('reserve('), isFalse);
      expect(source.contains('hardLimitCents'), isFalse);
    });
  });
}
