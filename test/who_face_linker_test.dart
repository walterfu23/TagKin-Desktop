import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/persons/who_face_linker.dart';
import 'package:tagkin_desktop/prepass/face_embedder.dart';
import 'package:tagkin_desktop/review/local_media_resolver.dart';

import 'delete_temp_dir.dart';
import 'fake_items_repository.dart';

Uint8List _solidJpeg() {
  final image = img.Image(width: 80, height: 80);
  img.fill(image, color: img.ColorRgb8(180, 90, 40));
  return Uint8List.fromList(img.encodeJpg(image));
}

class _FixedModelEmbedder implements FaceEmbedder {
  _FixedModelEmbedder(this.modelId);

  final String modelId;
  final List<Uint8List> seen = [];

  @override
  Future<List<FaceAppearance>> embed(Uint8List bytes) async {
    seen.add(bytes);
    return [
      FaceAppearance(
        embedding: List<double>.filled(kFaceEmbeddingDim, 0.01),
        embeddingModelId: modelId,
      ),
    ];
  }
}

/// Bytes that are not JPEG/PNG — `package:image` cannot decode them.
Uint8List _undecodableHeicLike() =>
    Uint8List.fromList([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70]);

Future<(Item, FakeItemsRepository, File)> _whoItemWithFile({
  required String fileName,
  required List<int> bytes,
}) async {
  final dir = await Directory.systemTemp.createTemp('who_heic_');
  addTearDown(() => deleteTempDir(dir));
  final file = File(p.join(dir.path, fileName));
  await file.writeAsBytes(bytes);
  final item = fixtureItem(
    id: 'item_1',
    type: ItemType.photo,
    sourceRef: Uri.file(file.path).toString(),
    processingStatus: ProcessingStatus.tagged,
    contentHash: null,
  );
  final items = FakeItemsRepository(items: [item]);
  items.setKnowledge(
    item.id,
    fixtureKnowledge(
      item: item,
      tags: [
        fixtureTag(
          id: '00000000-0000-4000-8000-000000000002',
          itemId: item.id,
          dimension: 'who',
          value: 'Someone',
          region: const TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6),
        ),
      ],
    ),
  );
  return (item, items, file);
}

void main() {
  test('refineWhoRegionForEmbed insets large boxes', () {
    const large = TagRegion(yMin: 0.0, xMin: 0.0, yMax: 0.8, xMax: 0.6);
    final refined = refineWhoRegionForEmbed(large);
    expect(refined.yMin, greaterThan(large.yMin));
    expect(refined.yMax, lessThan(large.yMax));
    expect(refined.xMin, greaterThan(large.xMin));
    expect(refined.xMax, lessThan(large.xMax));
  });

  test('refineWhoRegionForEmbed barely changes small face boxes', () {
    const small = TagRegion(yMin: 0.2, xMin: 0.3, yMax: 0.35, xMax: 0.42);
    final refined = refineWhoRegionForEmbed(small);
    expect(refined.yMin, closeTo(small.yMin, 0.05));
    expect(refined.yMax, closeTo(small.yMax, 0.05));
  });

  test('cropWhoFaceJpeg returns a non-empty jpeg for a valid region', () {
    final image = img.Image(width: 100, height: 100);
    img.fill(image, color: img.ColorRgb8(200, 100, 50));
    final bytes = Uint8List.fromList(img.encodeJpg(image));
    const region = TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6);
    final crop = cropWhoFaceJpeg(bytes, region);
    expect(crop, isNotNull);
    expect(crop!.length, greaterThan(50));
    expect(img.decodeImage(crop), isNotNull);
  });

  test(
    'cropWhoFaceJpegAsync returns a non-empty jpeg for a valid region',
    () async {
      final image = img.Image(width: 100, height: 100);
      img.fill(image, color: img.ColorRgb8(200, 100, 50));
      final bytes = Uint8List.fromList(img.encodeJpg(image));
      const region = TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6);
      final crop = await cropWhoFaceJpegAsync(bytes, region);
      expect(crop, isNotNull);
      expect(crop!.length, greaterThan(50));
      expect(img.decodeImage(crop), isNotNull);
    },
  );

  test('cropManyWhoFacesJpeg decodes once and crops every region', () {
    final image = img.Image(width: 120, height: 120);
    img.fill(image, color: img.ColorRgb8(10, 20, 30));
    // Two distinguishable quadrants so the two crops aren't byte-identical.
    img.fillRect(
      image,
      x1: 60,
      y1: 0,
      x2: 119,
      y2: 119,
      color: img.ColorRgb8(240, 200, 10),
    );
    final bytes = Uint8List.fromList(img.encodeJpg(image));
    const regionA = TagRegion(yMin: 0.1, xMin: 0.05, yMax: 0.5, xMax: 0.4);
    const regionB = TagRegion(yMin: 0.1, xMin: 0.6, yMax: 0.5, xMax: 0.95);

    final crops = cropManyWhoFacesJpeg(
      FaceCropBatchRequest(imageBytes: bytes, regions: [regionA, regionB]),
    );

    expect(crops, hasLength(2));
    expect(crops[0], isNotNull);
    expect(crops[1], isNotNull);
    expect(img.decodeImage(crops[0]!), isNotNull);
    expect(img.decodeImage(crops[1]!), isNotNull);
    // Different source quadrants must not crop to identical bytes.
    expect(crops[0], isNot(equals(crops[1])));
  });

  test('cropManyWhoFacesJpeg returns all-null list for undecodable bytes', () {
    final crops = cropManyWhoFacesJpeg(
      FaceCropBatchRequest(
        imageBytes: Uint8List.fromList([1, 2, 3, 4]),
        regions: const [
          TagRegion(yMin: 0, xMin: 0, yMax: 0.5, xMax: 0.5),
          TagRegion(yMin: 0.5, xMin: 0.5, yMax: 1, xMax: 1),
        ],
      ),
    );
    expect(crops, [null, null]);
  });

  test(
    'cropManyWhoFacesJpegAsync decodes once and crops every region',
    () async {
      final image = img.Image(width: 100, height: 100);
      img.fill(image, color: img.ColorRgb8(50, 60, 70));
      final bytes = Uint8List.fromList(img.encodeJpg(image));
      const regions = [
        TagRegion(yMin: 0.1, xMin: 0.1, yMax: 0.4, xMax: 0.4),
        TagRegion(yMin: 0.5, xMin: 0.5, yMax: 0.9, xMax: 0.9),
      ];

      final crops = await cropManyWhoFacesJpegAsync(bytes, regions);

      expect(crops, hasLength(2));
      expect(crops[0], isNotNull);
      expect(crops[1], isNotNull);
    },
  );

  test('canCropLocalMediaForDisplay allows available and hashMismatch', () {
    final file = File('/tmp/unused');
    expect(
      canCropLocalMediaForDisplay(
        LocalMediaResolution(status: LocalMediaStatus.available, file: file),
      ),
      isTrue,
    );
    expect(
      canCropLocalMediaForDisplay(
        LocalMediaResolution(status: LocalMediaStatus.hashMismatch, file: file),
      ),
      isTrue,
    );
    expect(
      canCropLocalMediaForDisplay(
        const LocalMediaResolution(status: LocalMediaStatus.accessDenied),
      ),
      isFalse,
    );
  });

  test('WhoFaceLinker skips posting when embedder is stub', () async {
    debugResetFaceEmbedderStubNotice();
    final dir = await Directory.systemTemp.createTemp('who_stub_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'face.jpg'));
    await file.writeAsBytes(_solidJpeg());

    final item = fixtureItem(
      id: 'item_1',
      type: ItemType.photo,
      sourceRef: Uri.file(file.path).toString(),
      processingStatus: ProcessingStatus.tagged,
      contentHash: null,
    );
    final items = FakeItemsRepository(items: [item]);
    items.setKnowledge(
      item.id,
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: '00000000-0000-4000-8000-000000000001',
            itemId: item.id,
            dimension: 'who',
            value: 'Someone',
            region: const TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6),
          ),
        ],
      ),
    );

    final linker = WhoFaceLinker(items: items, embedder: StubFaceEmbedder());
    final result = await linker.linkWhoFacesForItem(item);
    expect(result, isNull);
    expect(items.whoAppearancesRecorded, isEmpty);
    expect(consumeFaceEmbedderStubNotice(), isTrue);
  });

  test('WhoFaceLinker posts when embedder is a real model id', () async {
    final dir = await Directory.systemTemp.createTemp('who_onnx_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'face.jpg'));
    await file.writeAsBytes(_solidJpeg());

    final item = fixtureItem(
      id: 'item_1',
      type: ItemType.photo,
      sourceRef: Uri.file(file.path).toString(),
      processingStatus: ProcessingStatus.tagged,
      contentHash: null,
    );
    final items = FakeItemsRepository(items: [item]);
    items.setKnowledge(
      item.id,
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: '00000000-0000-4000-8000-000000000002',
            itemId: item.id,
            dimension: 'who',
            value: 'Someone',
            region: const TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6),
          ),
        ],
      ),
    );

    final linker = WhoFaceLinker(
      items: items,
      embedder: _FixedModelEmbedder('onnx-arcface-w600k-r50-v5'),
      autoConfirmMinConfidencePercent: 90,
    );
    final result = await linker.linkWhoFacesForItem(item);
    expect(result, isNotNull);
    expect(items.whoAppearancesRecorded, hasLength(1));
      expect(
        items.whoAppearancesRecorded.single.appearances.single.embeddingModelId,
        'onnx-arcface-w600k-r50-v5',
      );
    expect(
      items.whoAppearancesRecorded.single.autoConfirmMinConfidencePercent,
      90,
    );
  });

  test('WhoFaceLinker clamps auto-confirm to the server range', () async {
    final dir = await Directory.systemTemp.createTemp('who_clamp_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'face.jpg'));
    await file.writeAsBytes(_solidJpeg());

    final item = fixtureItem(
      id: 'item_clamp',
      type: ItemType.photo,
      sourceRef: Uri.file(file.path).toString(),
      processingStatus: ProcessingStatus.tagged,
      contentHash: null,
    );
    final items = FakeItemsRepository(items: [item]);
    items.setKnowledge(
      item.id,
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: '00000000-0000-4000-8000-000000000003',
            itemId: item.id,
            dimension: 'who',
            value: 'Someone',
            region: const TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6),
          ),
        ],
      ),
    );

    final linker = WhoFaceLinker(
      items: items,
      embedder: _FixedModelEmbedder('onnx-arcface-w600k-r50-v5'),
      autoConfirmMinConfidencePercent: 150,
      autoConfirmPercentMin: 0,
      autoConfirmPercentMax: 80,
    );
    await linker.linkWhoFacesForItem(item);
    expect(
      items.whoAppearancesRecorded.single.autoConfirmMinConfidencePercent,
      80,
    );
  });

  test('WhoFaceLinker omits autoConfirm when percent is null', () async {
    final dir = await Directory.systemTemp.createTemp('who_omit_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'face.jpg'));
    await file.writeAsBytes(_solidJpeg());

    final item = fixtureItem(
      id: 'item_1',
      type: ItemType.photo,
      sourceRef: Uri.file(file.path).toString(),
      processingStatus: ProcessingStatus.tagged,
      contentHash: null,
    );
    final items = FakeItemsRepository(items: [item]);
    items.setKnowledge(
      item.id,
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: '00000000-0000-4000-8000-000000000002',
            itemId: item.id,
            dimension: 'who',
            value: 'Someone',
            region: const TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6),
          ),
        ],
      ),
    );

    final linker = WhoFaceLinker(
      items: items,
      embedder: _FixedModelEmbedder('onnx-arcface-w600k-r50-v5'),
    );
    await linker.linkWhoFacesForItem(item);
    expect(
      items.whoAppearancesRecorded.single.autoConfirmMinConfidencePercent,
      isNull,
    );
  });

  test(
    'WhoFaceLinker converts HEIC bytes before embedding (not raw HEIC)',
    () async {
      final jpeg = _solidJpeg();
      final (item, items, _) = await _whoItemWithFile(
        fileName: 'shot.heic',
        bytes: _undecodableHeicLike(),
      );
      final embedder = _FixedModelEmbedder('onnx-arcface-w600k-r50-v5');
      var convertCalls = 0;

      final linker = WhoFaceLinker(
        items: items,
        embedder: embedder,
        heicToJpeg: (raw) async {
          convertCalls++;
          expect(raw, equals(_undecodableHeicLike()));
          return jpeg;
        },
      );
      final result = await linker.linkWhoFacesForItem(item);

      expect(convertCalls, 1);
      expect(result, isNotNull);
      expect(items.whoAppearancesRecorded, hasLength(1));
      expect(embedder.seen, hasLength(1));
      expect(img.decodeImage(embedder.seen.single), isNotNull);
    },
  );

  test('WhoFaceLinker skips posting when HEIC convert fails', () async {
    final (item, items, _) = await _whoItemWithFile(
      fileName: 'shot.heic',
      bytes: _undecodableHeicLike(),
    );
    final embedder = _FixedModelEmbedder('onnx-arcface-w600k-r50-v5');

    final linker = WhoFaceLinker(
      items: items,
      embedder: embedder,
      heicToJpeg: (_) async => null,
    );
    final result = await linker.linkWhoFacesForItem(item);

    expect(result, isNull);
    expect(items.whoAppearancesRecorded, isEmpty);
    expect(embedder.seen, isEmpty);
  });

  test('WhoFaceLinker does not convert JPEG before embedding', () async {
    final jpeg = _solidJpeg();
    final (item, items, _) = await _whoItemWithFile(
      fileName: 'shot.jpg',
      bytes: jpeg,
    );
    final embedder = _FixedModelEmbedder('onnx-arcface-w600k-r50-v5');

    final linker = WhoFaceLinker(
      items: items,
      embedder: embedder,
      heicToJpeg: (_) async =>
          throw StateError('JPEG path must not convert HEIC'),
    );
    final result = await linker.linkWhoFacesForItem(item);
    expect(result, isNotNull);
    expect(embedder.seen, hasLength(1));
  });

  test('WhoFaceLinker posts video key-period who tags from extracted frames',
      () async {
    final jpeg = _solidJpeg();
    final dir = await Directory.systemTemp.createTemp('who_vid_');
    addTearDown(() => deleteTempDir(dir));
    final file = File(p.join(dir.path, 'clip.mp4'));
    await file.writeAsBytes([0, 1, 2, 3]);

    final item = fixtureItem(
      id: 'item_v',
      type: ItemType.video,
      sourceRef: Uri.file(file.path).toString(),
      processingStatus: ProcessingStatus.tagged,
      contentHash: null,
    );
    const region = TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.6, xMax: 0.6);
    final items = FakeItemsRepository(items: [item]);
    items.setKnowledge(
      item.id,
      fixtureKnowledge(
        item: item,
        tags: const [],
        keyPeriods: [
          KeyPeriodKnowledge(
            id: 'kp_a',
            itemId: item.id,
            startMs: 0,
            endMs: 2000,
            sampleTimestampMs: 500,
            tags: [
              fixtureTag(
                id: 'tag_a',
                itemId: item.id,
                keyPeriodId: 'kp_a',
                dimension: 'who',
                value: 'Sam',
                region: region,
              ),
            ],
          ),
          KeyPeriodKnowledge(
            id: 'kp_b',
            itemId: item.id,
            startMs: 2000,
            endMs: 4000,
            sampleTimestampMs: 3000,
            tags: [
              fixtureTag(
                id: 'tag_b',
                itemId: item.id,
                keyPeriodId: 'kp_b',
                dimension: 'who',
                value: 'Sam',
                region: region,
              ),
            ],
          ),
        ],
      ),
    );

    final timestamps = <int>[];
    final embedder = _FixedModelEmbedder('onnx-arcface-w600k-r50-v5');
    final linker = WhoFaceLinker(
      items: items,
      embedder: embedder,
      extractVideoFrame: ({required videoPath, required timestampMs}) async {
        timestamps.add(timestampMs);
        expect(videoPath, file.path);
        return jpeg;
      },
    );
    final result = await linker.linkWhoFacesForItem(item);

    expect(result, isNotNull);
    expect(timestamps, [500, 3000]);
    expect(
      items.whoAppearancesRecorded.single.appearances.map((a) => a.tagId),
      ['tag_a', 'tag_b'],
    );
    expect(embedder.seen, hasLength(2));
  });
}
