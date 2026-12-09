import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/library/library_table_controller.dart';
import 'package:tagkin_desktop/library/local_thumb_cache.dart';
import 'package:tagkin_desktop/library/views_menu.dart';
import 'package:tagkin_desktop/persons/collection.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/collections_store.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_store.dart';
import 'package:tagkin_desktop/where/reverse_geocoder.dart';
import 'package:tagkin_desktop/where/where_label_resolver.dart';
import 'package:tagkin_desktop/where/where_place_label.dart';

import 'fake_comments_repository.dart';
import 'fake_items_repository.dart';
import 'fake_persons_repository.dart';

Future<void> _awaitKnowledge(LibraryTableController c) async {
  for (var i = 0; i < 20; i++) {
    if (c.allRows.every((r) => r.knowledgeLoaded && r.commentsLoaded)) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

class _ThrowingWhereLabelResolver extends WhereLabelResolver {
  @override
  Future<List<WhereDisplay>> resolveAllDisplays(Iterable<String> values) {
    throw StateError('where failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('load fills who/what/where and item-level comments', () async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    final items = FakeItemsRepository(
      items: [a, b],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: a,
          tags: [
            fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'Sam'),
            fixtureTag(id: 't1', itemId: 'a', dimension: 'what', value: 'swim'),
            fixtureTag(
              id: 'r1',
              itemId: 'a',
              dimension: 'where',
              value: 'pool',
            ),
          ],
        ),
        'b': fixtureKnowledge(
          item: b,
          tags: [
            fixtureTag(id: 'w2', itemId: 'b', dimension: 'who', value: 'Ada'),
            fixtureTag(id: 't2', itemId: 'b', dimension: 'what', value: 'hike'),
            fixtureTag(
              id: 'r2',
              itemId: 'b',
              dimension: 'where',
              value: 'trail',
            ),
          ],
        ),
      },
    );
    final comments = FakeCommentsRepository(
      comments: [
        fixtureComment(id: 'c1', itemId: 'a', body: 'nice day'),
        fixtureComment(
          id: 'c2',
          itemId: 'a',
          keyPeriodId: 'kp1',
          body: 'ignored key-period',
        ),
      ],
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: comments,
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 2,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    expect(controller.allRows, hasLength(2));
    final rowA = controller.allRows.firstWhere((r) => r.item.id == 'a');
    expect(rowA.who, ['Sam']);
    expect(rowA.what, ['swim']);
    expect(rowA.where, ['pool']);
    expect(rowA.comments, ['nice day']);
    expect(rowA.keyPeriods, isEmpty);
    expect(rowA.knowledgeLoaded, isTrue);
    expect(rowA.commentsLoaded, isTrue);
  });

  test('text query keeps the row whose item comment matches', () async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    final items = FakeItemsRepository(
      items: [a, b],
      knowledgeByItemId: {
        'a': fixtureKnowledge(item: a, tags: const []),
        'b': fixtureKnowledge(item: b, tags: const []),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(
        comments: [
          fixtureComment(id: 'c1', itemId: 'a', body: 'nice day'),
        ],
      ),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    controller.setFilterQuery('nice day');
    expect(
      controller.visibleEntries
          .whereType<LibraryItemEntry>()
          .map((e) => e.row.item.id)
          .toSet(),
      {'a'},
    );
    controller.dispose();
  });

  test('text query keeps a video whose key-period comment matches', () async {
    KeyPeriodKnowledge period(String itemId, String id, int start) {
      return KeyPeriodKnowledge(
        id: id,
        itemId: itemId,
        startMs: start,
        endMs: start + 2000,
        tags: const [],
      );
    }

    final a = fixtureItem(
      id: 'a',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final c = fixtureItem(
      id: 'c',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final d = fixtureItem(
      id: 'd',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(
        items: [a, b, c, d],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: const [],
            keyPeriods: [period('a', 'kpA1', 0), period('a', 'kpA2', 2000)],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: const [],
            keyPeriods: [period('b', 'kpB1', 0)],
          ),
          'c': fixtureKnowledge(
            item: c,
            tags: const [],
            keyPeriods: [period('c', 'kpC1', 0), period('c', 'kpC2', 2000)],
          ),
          'd': fixtureKnowledge(
            item: d,
            tags: const [],
            keyPeriods: [period('d', 'kpD1', 0), period('d', 'kpD2', 2000)],
          ),
        },
      ),
      commentsRepository: FakeCommentsRepository(
        comments: [
          fixtureComment(
            id: 'cA',
            itemId: 'a',
            keyPeriodId: 'kpA1',
            body: 'Sam waves here',
          ),
          fixtureComment(
            id: 'cB',
            itemId: 'b',
            keyPeriodId: 'kpB1',
            body: 'solo span note',
          ),
          Comment(
            id: 'cD',
            itemId: 'd',
            keyPeriodId: 'kpD1',
            authorUserId: 'acc_test',
            body: 'gone forever',
            deletedAt: '2026-07-21T00:00:00.000Z',
            createdAt: '2026-07-20T12:00:00.000Z',
          ),
        ],
      ),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    Set<String> visibleIds() => controller.visibleEntries
        .whereType<LibraryItemEntry>()
        .map((e) => e.row.item.id)
        .toSet();

    controller.setFilterQuery('SAM WAVES');
    expect(visibleIds(), {'a'});
    final aEntries = controller.visibleEntries
        .whereType<LibraryItemEntry>()
        .where((e) => e.row.item.id == 'a')
        .toList();
    expect(aEntries.map((e) => e.period?.id), containsAll(['kpA1', 'kpA2']));
    final matched = aEntries.singleWhere((e) => e.period?.id == 'kpA1');
    expect(matched.row.summaryFor(matched.period)!.comments, ['Sam waves here']);

    controller.setFilterQuery('solo span');
    expect(visibleIds(), {'b'});

    controller.setFilterQuery('gone forever');
    expect(visibleIds(), isEmpty);
    final rowD = controller.allRows.singleWhere((r) => r.item.id == 'd');
    expect(rowD.periodComments['kpD1'], isNull);

    controller.setFilterQuery('');
    expect(visibleIds(), {'a', 'b', 'c', 'd'});
    controller.dispose();
  });

  test('a key-period comment is on that period row only', () async {
    KeyPeriodKnowledge period(String id, int start) {
      return KeyPeriodKnowledge(
        id: id,
        itemId: 'v',
        startMs: start,
        endMs: start + 2000,
        tags: const [],
      );
    }

    final item = fixtureItem(
      id: 'v',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'v': fixtureKnowledge(
            item: item,
            tags: const [],
            keyPeriods: [period('kp1', 0), period('kp2', 2000)],
          ),
        },
      ),
      commentsRepository: FakeCommentsRepository(
        comments: [
          fixtureComment(
            id: 'c1',
            itemId: 'v',
            keyPeriodId: 'kp1',
            body: 'first span',
          ),
        ],
      ),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    final row = controller.allRows.single;
    expect(row.comments, isEmpty);
    expect(row.summaryFor(row.keyPeriods.singleWhere((p) => p.id == 'kp1'))!
        .comments, ['first span']);
    expect(row.summaryFor(row.keyPeriods.singleWhere((p) => p.id == 'kp2'))!
        .comments, isEmpty);
    controller.dispose();
  });

  group('faceStillPath', () {
    late Directory tmp;
    final seenArgs = <List<String>>[];

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('face_still_ctrl_');
      seenArgs.clear();
    });
    tearDown(() {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    Future<LibraryTableController> load(
      List<KeyPeriodKnowledge> periods,
    ) async {
      final video = File('${tmp.path}/clip.mp4')..writeAsBytesSync([1, 2, 3]);
      final item = fixtureItem(
        id: 'v1',
        type: ItemType.video,
        contentHash: 'abc',
        sourceRef: Uri.file(video.path).toString(),
        processingStatus: ProcessingStatus.tagged,
      );
      final controller = LibraryTableController(
        itemsRepository: FakeItemsRepository(
          items: [item],
          knowledgeByItemId: {
            'v1': fixtureKnowledge(
              item: item,
              tags: const [],
              keyPeriods: periods,
            ),
          },
        ),
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(
          cacheRoot: Directory('${tmp.path}/cache'),
          runFfmpeg: (ffmpeg, args) async {
            seenArgs.add(args);
            File(args.last).writeAsBytesSync([0xFF, 0xD8, 0xFF]);
            return const [];
          },
        ),
        knowledgeConcurrency: 1,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await _awaitKnowledge(controller);
      return controller;
    }

    test('a period still comes from its sample time', () async {
      const period = KeyPeriodKnowledge(
        id: 'kp1',
        itemId: 'v1',
        startMs: 2000,
        endMs: 9000,
        sampleTimestampMs: 5000,
        tags: [],
      );
      final controller = await load([period]);
      final path = await controller.faceStillPath('v1', period);
      expect(path, contains('_kp_kp1_5000.jpg'));
      // Pick this still's ffmpeg call; a row thumbnail may also be extracted.
      final call = seenArgs.firstWhere((args) => args.last == path);
      expect(call, containsAllInOrder(['-ss', '5.000']));
    });

    test(
      'a video with one period uses that period when none is given',
      () async {
        const period = KeyPeriodKnowledge(
          id: 'kp1',
          itemId: 'v1',
          startMs: 2000,
          endMs: 9000,
          sampleTimestampMs: 5000,
          tags: [],
        );
        final controller = await load([period]);
        expect(
          await controller.faceStillPath('v1', null),
          contains('_kp_kp1_5000.jpg'),
        );
      },
    );

    test('no sample time means no still', () async {
      const period = KeyPeriodKnowledge(
        id: 'kp1',
        itemId: 'v1',
        startMs: 2000,
        endMs: 9000,
        tags: [],
      );
      final controller = await load([period]);
      expect(await controller.faceStillPath('v1', period), isNull);
    });
  });

  test('refreshRowCellsQuiet swaps values without blanking the row', () async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final items = FakeItemsRepository(
      items: [a],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: a,
          tags: [
            fixtureTag(id: 't1', itemId: 'a', dimension: 'what', value: 'swim'),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 2,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.rowById('a')!.what, ['swim']);
    expect(controller.rowById('a')!.knowledgeLoaded, isTrue);

    items.setKnowledge(
      'a',
      fixtureKnowledge(
        item: a,
        tags: [
          fixtureTag(id: 't2', itemId: 'a', dimension: 'what', value: 'hike'),
        ],
      ),
    );
    var sawBlank = false;
    controller.addListener(() {
      final row = controller.rowById('a');
      if (row != null && !row.knowledgeLoaded) sawBlank = true;
    });
    await controller.refreshRowCellsQuiet(['a', 'missing']);
    expect(sawBlank, isFalse);
    expect(controller.rowById('a')!.knowledgeLoaded, isTrue);
    expect(controller.rowById('a')!.what, ['hike']);
    controller.dispose();
  });

  test('GPS where tags become city/state labels', () async {
    final item = fixtureItem(
      id: 'g',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'g': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'gps',
              itemId: 'g',
              dimension: 'where',
              value: '37.77,-122.42',
            ),
            fixtureTag(
              id: 'scene',
              itemId: 'g',
              dimension: 'where',
              value: 'restaurant',
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      whereLabelResolver: WhereLabelResolver(
        geocoder: FakeReverseGeocoder({
          FakeReverseGeocoder.key(37.77, -122.42): const PlaceParts(
            locality: 'San Francisco',
            administrativeArea: 'CA',
            country: 'United States',
            isoCountryCode: 'US',
          ),
        }),
        deviceCountryCodeProvider: () => 'US',
      ),
    );
    await controller.load();
    await _awaitKnowledge(controller);

    final row = controller.allRows.single;
    expect(row.where, ['San Francisco, CA', 'restaurant']);
  });

  test('GPS city stays and scene loses the repeated city prefix', () async {
    final item = fixtureItem(
      id: 'g',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'g': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'gps',
              itemId: 'g',
              dimension: 'where',
              value: '37.37,-122.12',
            ),
            fixtureTag(
              id: 'scene',
              itemId: 'g',
              dimension: 'where',
              value: 'Los Altos parking lot',
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      whereLabelResolver: WhereLabelResolver(
        geocoder: FakeReverseGeocoder({
          FakeReverseGeocoder.key(37.37, -122.12): const PlaceParts(
            locality: 'Los Altos',
            administrativeArea: 'CA',
            country: 'United States',
            isoCountryCode: 'US',
          ),
        }),
        deviceCountryCodeProvider: () => 'US',
      ),
    );
    await controller.load();
    await _awaitKnowledge(controller);

    final row = controller.allRows.single;
    expect(row.where, ['Los Altos, CA', 'parking lot']);
  });

  test('typed city stays and scene loses the repeated city prefix', () async {
    final item = fixtureItem(
      id: 'g',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'g': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'city',
              itemId: 'g',
              dimension: 'where',
              value: 'Taipei',
              source: KnowledgeSource.human,
              placeKind: PlaceKind.city,
            ),
            fixtureTag(
              id: 'scene',
              itemId: 'g',
              dimension: 'where',
              value: 'Taipei restaurant',
              placeKind: PlaceKind.scene,
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
    );
    await controller.load();
    await _awaitKnowledge(controller);

    final row = controller.allRows.single;
    expect(row.where, ['Taipei', 'restaurant']);
  });

  test('near city stays and the scene loses that city prefix', () async {
    final item = fixtureItem(
      id: 'g',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'g': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'city',
              itemId: 'g',
              dimension: 'where',
              value: 'near Taipei',
              source: KnowledgeSource.metadata,
              placeKind: PlaceKind.city,
            ),
            fixtureTag(
              id: 'scene',
              itemId: 'g',
              dimension: 'where',
              value: 'Taipei restaurant',
              placeKind: PlaceKind.scene,
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
    );
    await controller.load();
    await _awaitKnowledge(controller);

    final row = controller.allRows.single;
    expect(row.where, ['near Taipei', 'restaurant']);
  });

  test('metadata where without placeKind is still a city', () async {
    final item = fixtureItem(
      id: 'g',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'g': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'gps',
              itemId: 'g',
              dimension: 'where',
              value: 'Taipei',
              source: KnowledgeSource.metadata,
            ),
            fixtureTag(
              id: 'scene',
              itemId: 'g',
              dimension: 'where',
              value: 'Taipei night market',
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
    );
    await controller.load();
    await _awaitKnowledge(controller);

    expect(controller.allRows.single.where, ['Taipei', 'night market']);
  });

  test(
    'sort cycles asc → desc → none; multiColumn appends tie-break keys',
    () async {
      final items = <Item>[];
      final knowledge = <String, ItemKnowledge>{};
      for (var i = 0; i < 4; i++) {
        final id = 'item_$i';
        final item = fixtureItem(
          id: id,
          processingStatus: ProcessingStatus.tagged,
        );
        items.add(item);
        knowledge[id] = fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'who_$i',
              itemId: id,
              dimension: 'who',
              value: i < 2 ? 'Sam' : 'Ada',
            ),
            fixtureTag(
              id: 'what_$i',
              itemId: id,
              dimension: 'what',
              value: i.isEven ? 'zoo' : 'apple',
            ),
          ],
        );
      }
      final repo = FakeItemsRepository(
        items: items,
        knowledgeByItemId: knowledge,
      );
      final controller = LibraryTableController(
        itemsRepository: repo,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        pageSize: 50,
        knowledgeConcurrency: 4,
      );
      await controller.load();
      await _awaitKnowledge(controller);

      controller.toggleSort(LibrarySortColumn.who);
      expect(controller.sortKeys, hasLength(1));
      expect(controller.sortKeys.first.ascending, isTrue);
      expect(controller.filteredSorted.first.who.first, 'Ada');

      controller.toggleSort(LibrarySortColumn.who);
      expect(controller.sortKeys.first.ascending, isFalse);
      expect(controller.filteredSorted.first.who.first, 'Sam');

      controller.toggleSort(LibrarySortColumn.who);
      expect(controller.sortKeys, isEmpty);

      controller.toggleSort(LibrarySortColumn.who);
      controller.toggleSort(LibrarySortColumn.what, multiColumn: true);
      expect(controller.sortKeys, hasLength(2));
      // Within Ada (asc), apple before zoo.
      final adaRows = controller.filteredSorted
          .where((r) => r.who.first == 'Ada')
          .toList();
      expect(adaRows.first.what.first, 'apple');
      expect(adaRows.last.what.first, 'zoo');

      // Multi-cycle secondary: desc then remove.
      controller.toggleSort(LibrarySortColumn.what, multiColumn: true);
      expect(controller.sortKeys.last.ascending, isFalse);
      controller.toggleSort(LibrarySortColumn.what, multiColumn: true);
      expect(controller.sortKeys, hasLength(1));

      // Stack two keys then collapse when multi-column is turned off.
      controller.toggleSort(LibrarySortColumn.what, multiColumn: true);
      expect(controller.sortKeys, hasLength(2));
      controller.enforceSingleColumn();
      expect(controller.sortKeys, hasLength(1));
      expect(controller.sortKeys.first.column, LibrarySortColumn.who);
    },
  );

  test('who sort is case-insensitive', () async {
    final names = ['sam', 'Bob', 'ada'];
    final items = <Item>[];
    final knowledge = <String, ItemKnowledge>{};
    for (var i = 0; i < names.length; i++) {
      final id = 'item_$i';
      final item = fixtureItem(
        id: id,
        processingStatus: ProcessingStatus.tagged,
      );
      items.add(item);
      knowledge[id] = fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: 'who_$i',
            itemId: id,
            dimension: 'who',
            value: names[i],
          ),
        ],
      );
    }
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(
        items: items,
        knowledgeByItemId: knowledge,
      ),
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 3,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    controller.toggleSort(LibrarySortColumn.who);
    expect(controller.filteredSorted.map((r) => r.who.first).toList(), [
      'ada',
      'Bob',
      'sam',
    ]);
  });

  test('filter and pagination', () async {
    final items = <Item>[];
    final knowledge = <String, ItemKnowledge>{};
    for (var i = 0; i < 5; i++) {
      final id = 'item_$i';
      final item = fixtureItem(
        id: id,
        processingStatus: ProcessingStatus.tagged,
      );
      items.add(item);
      knowledge[id] = fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(
            id: 'who_$i',
            itemId: id,
            dimension: 'who',
            value: i.isEven ? 'Sam' : 'Ada',
          ),
        ],
      );
    }
    final repo = FakeItemsRepository(
      items: items,
      knowledgeByItemId: knowledge,
    );
    final controller = LibraryTableController(
      itemsRepository: repo,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      pageSize: 2,
      knowledgeConcurrency: 4,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    controller.setFilterQuery('Sam');
    expect(controller.totalFiltered, 3);
    expect(controller.pageCount, 2);
    expect(controller.pageRows, hasLength(2));
    controller.setPage(1);
    expect(controller.pageRows, hasLength(1));
  });

  group('hiddenItemsFilter (Hide column Visible / Hidden / Both)', () {
    test(
      'both (default) keeps hidden items; Visible and Hidden narrow',
      () async {
        final shown = fixtureItem(id: 'shown');
        final hidden = fixtureItem(id: 'hidden');
        final controller = LibraryTableController(
          itemsRepository: FakeItemsRepository(items: [shown, hidden]),
          commentsRepository: FakeCommentsRepository(),
          thumbCache: LocalThumbCache(),
        );
        await controller.load();
        controller.setItemHiddenInView('hidden', hidden: true);
        expect(controller.hiddenItemsFilter, HiddenItemsFilter.both);
        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'shown',
          'hidden',
        });

        controller.setHiddenItemsFilter(HiddenItemsFilter.visible);
        expect(controller.filteredSorted.map((r) => r.item.id), ['shown']);

        controller.setHiddenItemsFilter(HiddenItemsFilter.hidden);
        expect(controller.filteredSorted.map((r) => r.item.id), ['hidden']);
      },
    );
  });

  test('shared source dir collapses; toggle expands basename rows', () async {
    final shared = '/users/w/test';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      sourceRef: 'file://$shared/b.mp4',
      processingStatus: ProcessingStatus.tagged,
    );
    final c = fixtureItem(
      id: 'c',
      sourceRef: 'file:///users/w/other/c.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(items: [a, b, c]),
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 3,
    );
    await controller.load();

    // Common ancestor /users/w has two child folders → auto-expanded.
    // File group /users/w/test stays collapsed by default.
    final initial = controller.visibleEntries;
    expect(initial, hasLength(3)); // /users/w + other singleton + test group
    expect(
      initial[0],
      isA<LibraryPathGroupHeader>()
          .having((h) => h.dir, 'dir', '/users/w')
          .having((h) => h.count, 'count', 3)
          .having((h) => h.collapsed, 'collapsed', isFalse),
    );
    expect(
      initial[1],
      isA<LibraryItemEntry>()
          .having((e) => e.row.item.id, 'id', 'c')
          .having((e) => e.sourceDisplay, 'display', 'other/c.jpg'),
    );
    expect(
      initial[2],
      isA<LibraryPathGroupHeader>()
          .having((h) => h.dir, 'dir', shared)
          .having((h) => h.label, 'label', 'test')
          .having((h) => h.count, 'count', 2)
          .having((h) => h.collapsed, 'collapsed', isTrue),
    );

    controller.toggleCollapseSourceDir(shared);
    final expanded = controller.visibleEntries;
    expect(expanded, hasLength(5)); // /users/w + other + test header + a + b
    expect(
      expanded[3],
      isA<LibraryItemEntry>()
          .having((e) => e.row.item.id, 'id', 'a')
          .having((e) => e.sourceDisplay, 'display', 'a.jpg'),
    );
    expect(
      expanded[4],
      isA<LibraryItemEntry>()
          .having((e) => e.row.item.id, 'id', 'b')
          .having((e) => e.sourceDisplay, 'display', 'b.mp4'),
    );
  });

  test(
    'date folders under shared parent are expanded; file groups stay collapsed',
    () async {
      const root = '/users/w/test';
      final a = fixtureItem(
        id: 'a',
        sourceRef: 'file://$root/20260508/a.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final b = fixtureItem(
        id: 'b',
        sourceRef: 'file://$root/20260508/b.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final c = fixtureItem(
        id: 'c',
        sourceRef: 'file://$root/20260506/c.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final controller = LibraryTableController(
        itemsRepository: FakeItemsRepository(items: [a, b, c]),
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 3,
      );
      await controller.load();

      final mid = controller.visibleEntries;
      expect(
        mid,
        hasLength(3),
      ); // root header + 20260506 singleton + 20260508 group
      expect(
        mid[0],
        isA<LibraryPathGroupHeader>()
            .having((h) => h.dir, 'dir', root)
            .having((h) => h.count, 'count', 3)
            .having((h) => h.collapsed, 'collapsed', isFalse),
      );
      expect(
        mid[1],
        isA<LibraryItemEntry>()
            .having((e) => e.row.item.id, 'id', 'c')
            .having((e) => e.sourceDisplay, 'display', '20260506/c.jpg'),
      );
      expect(
        mid[2],
        isA<LibraryPathGroupHeader>()
            .having((h) => h.dir, 'dir', '$root/20260508')
            .having((h) => h.label, 'label', '20260508')
            .having((h) => h.count, 'count', 2)
            .having((h) => h.collapsed, 'collapsed', isTrue),
      );

      controller.toggleCollapseSourceDir('$root/20260508');
      final open = controller.visibleEntries;
      expect(open, hasLength(5));
      expect(
        open[3],
        isA<LibraryItemEntry>().having(
          (e) => e.sourceDisplay,
          'display',
          'a.jpg',
        ),
      );
      expect(
        open[4],
        isA<LibraryItemEntry>().having(
          (e) => e.sourceDisplay,
          'display',
          'b.jpg',
        ),
      );
    },
  );

  test('adding a sibling album auto-expands the shared parent', () async {
    const root = '/users/w/albums';
    final day1 = fixtureItem(
      id: 'd1',
      sourceRef: 'file://$root/Day1/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final day2 = fixtureItem(
      id: 'd2',
      sourceRef: 'file://$root/Day2/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final repo = FakeItemsRepository(items: [day1]);
    final controller = LibraryTableController(
      itemsRepository: repo,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 3,
    );
    await controller.load();

    // Single album — no multi-child parent header.
    expect(
      controller.visibleEntries.whereType<LibraryPathGroupHeader>(),
      isEmpty,
    );
    expect(controller.visibleEntries, hasLength(1));

    repo.addItem(day2);
    await controller.load();

    final entries = controller.visibleEntries;
    expect(
      entries[0],
      isA<LibraryPathGroupHeader>()
          .having((h) => h.dir, 'dir', root)
          .having((h) => h.collapsed, 'collapsed', isFalse),
    );
    // Both child albums visible as item rows (singletons under expanded parent).
    expect(
      entries.whereType<LibraryItemEntry>().map((e) => e.row.item.id),
      containsAll(['d1', 'd2']),
    );
  });

  test(
    'sibling folders sort A–Z case-insensitive after a later ingest',
    () async {
      const root = '/users/w/albums';
      Item file(String id, String folder, String name) => fixtureItem(
        id: id,
        sourceRef: 'file://$root/$folder/$name',
        processingStatus: ProcessingStatus.tagged,
      );
      final repo = FakeItemsRepository(
        items: [file('z1', 'zeta', 'a.jpg'), file('z2', 'zeta', 'b.jpg')],
      );
      final controller = LibraryTableController(
        itemsRepository: repo,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 4,
      );
      await controller.load();

      repo
        ..addItem(file('a1', 'Alpha', 'c.jpg'))
        ..addItem(file('a2', 'Alpha', 'd.jpg'));
      await controller.load();

      final headers = controller.visibleEntries
          .whereType<LibraryPathGroupHeader>()
          .where((h) => h.dir != root)
          .map((h) => h.label)
          .toList();
      expect(headers, ['Alpha', 'zeta']);
    },
  );

  test(
    'sibling singleton albums sort A–Z when the later ingest is first A–Z',
    () async {
      const root = '/users/w/albums';
      final day2 = fixtureItem(
        id: 'd2',
        sourceRef: 'file://$root/Day2/b.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final day1 = fixtureItem(
        id: 'd1',
        sourceRef: 'file://$root/Day1/a.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final repo = FakeItemsRepository(items: [day2]);
      final controller = LibraryTableController(
        itemsRepository: repo,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 3,
      );
      await controller.load();
      repo.addItem(day1);
      await controller.load();

      expect(
        controller.visibleEntries
            .whereType<LibraryItemEntry>()
            .map((e) => e.sourceDisplay)
            .toList(),
        ['Day1/a.jpg', 'Day2/b.jpg'],
      );
    },
  );

  test('file-only shared dir stays collapsed by default', () async {
    const shared = '/users/w/test';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      sourceRef: 'file://$shared/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(items: [a, b]),
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 3,
    );
    await controller.load();

    expect(controller.visibleEntries, hasLength(1));
    expect(
      controller.visibleEntries.single,
      isA<LibraryPathGroupHeader>()
          .having((h) => h.dir, 'dir', shared)
          .having((h) => h.collapsed, 'collapsed', isTrue),
    );
  });

  test('filter that leaves one file in a group becomes a singleton', () async {
    const shared = '/users/w/test';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/alpha.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      sourceRef: 'file://$shared/beta.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(id: 'wa', itemId: 'a', dimension: 'who', value: 'Sam'),
            ],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(id: 'wb', itemId: 'b', dimension: 'who', value: 'Ada'),
            ],
          ),
        },
      ),
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 2,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    expect(controller.visibleEntries.single, isA<LibraryPathGroupHeader>());

    controller.setFilterQuery('Ada');
    final visible = controller.visibleEntries;
    expect(visible, hasLength(1));
    expect(
      visible.single,
      isA<LibraryItemEntry>()
          .having((e) => e.row.item.id, 'id', 'b')
          .having((e) => e.sourceDisplay, 'display', '/users/w/test/beta.jpg'),
    );
  });

  group('Remove folder keeps other folders open or closed', () {
    Item taggedIn(String dir, int n) => fixtureItem(
      id: '${dir.replaceAll('/', '_')}_$n',
      sourceRef: 'file://$dir/$n.jpg',
      processingStatus: ProcessingStatus.tagged,
    );

    Map<String, bool> headerStates(LibraryTableController c) => {
      for (final h in c.visibleEntries.whereType<LibraryPathGroupHeader>())
        h.dir: h.collapsed,
    };

    // Loads [dirs] (two photos each), applies [setup], then removes
    // [removed] the way Remove folder does: soft-delete its items, shrink the
    // collection membership, reload. Returns header states before and after.
    Future<({Map<String, bool> before, Map<String, bool> after})> run({
      required List<String> dirs,
      required String removed,
      required void Function(LibraryTableController c) setup,
    }) async {
      final items = FakeItemsRepository(
        items: [
          for (final d in dirs) ...[taggedIn(d, 1), taggedIn(d, 2)],
        ],
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 2,
      );
      await controller.load();
      controller.setCollectionLeafFolders(dirs.toSet());
      setup(controller);
      final before = headerStates(controller);

      items.removeItem(taggedIn(removed, 1).id);
      items.removeItem(taggedIn(removed, 2).id);
      controller.setCollectionLeafFolders(
        dirs.where((d) => d != removed).toSet(),
      );
      await controller.load();
      return (before: before, after: headerStates(controller));
    }

    void expectUnchanged(
      Map<String, bool> before,
      Map<String, bool> after,
      String removed,
    ) {
      for (final entry in after.entries) {
        if (before.containsKey(entry.key)) {
          expect(
            entry.value,
            before[entry.key],
            reason: '${entry.key} changed after removing $removed',
          );
        }
      }
    }

    test('three siblings: one open, one closed, remove another', () async {
      const p = '/users/w/photos';
      final r = await run(
        dirs: ['$p/2019', '$p/2020', '$p/2021'],
        removed: '$p/2021',
        setup: (c) => c.toggleCollapseSourceDir('$p/2020'),
      );
      expect(r.before['$p/2020'], isFalse);
      expect(r.before['$p/2019'], isTrue);
      expectUnchanged(r.before, r.after, '$p/2021');
    });

    test('two siblings: remove one, the other keeps its state', () async {
      const p = '/users/w/photos';
      final open = await run(
        dirs: ['$p/2020', '$p/2021'],
        removed: '$p/2021',
        setup: (c) => c.toggleCollapseSourceDir('$p/2020'),
      );
      expect(open.after['$p/2020'], isFalse, reason: '2020 stays open');

      final closed = await run(
        dirs: ['$p/2020', '$p/2021'],
        removed: '$p/2021',
        setup: (_) {},
      );
      expect(closed.after['$p/2020'], isTrue, reason: '2020 stays closed');
    });

    test('nested folders: remove a folder under another branch', () async {
      const r = '/users/w/root';
      final res = await run(
        dirs: ['$r/a/x', '$r/a/y', '$r/b'],
        removed: '$r/b',
        setup: (c) {
          c.toggleCollapseSourceDir('$r/a/x');
        },
      );
      expect(res.before['$r/a/x'], isFalse);
      expectUnchanged(res.before, res.after, '$r/b');
    });

    test('nested folders: remove a leaf inside an open branch', () async {
      const r = '/users/w/root';
      final res = await run(
        dirs: ['$r/a/x', '$r/a/y', '$r/b'],
        removed: '$r/a/y',
        setup: (c) {
          c.toggleCollapseSourceDir('$r/a/x');
          c.toggleCollapseSourceDir('$r/b');
        },
      );
      expectUnchanged(res.before, res.after, '$r/a/y');
      expect(res.after['$r/b'], isFalse);
      expect(res.after['$r/a/x'], isFalse);
    });

    test('user-collapsed parent stays collapsed', () async {
      const p = '/users/w/photos';
      final res = await run(
        dirs: ['$p/2019', '$p/2020', '$p/2021'],
        removed: '$p/2021',
        setup: (c) => c.toggleCollapseSourceDir(p),
      );
      expect(res.before[p], isTrue);
      expectUnchanged(res.before, res.after, '$p/2021');
    });
  });

  test(
    'expanded source folder stays open after reload removes an item',
    () async {
      const shared = '/users/w/photos';
      final a = fixtureItem(
        id: 'a',
        sourceRef: 'file://$shared/a.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final b = fixtureItem(
        id: 'b',
        sourceRef: 'file://$shared/b.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final items = FakeItemsRepository(items: [a, b]);
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 2,
      );
      await controller.load();

      final header = controller.visibleEntries
          .whereType<LibraryPathGroupHeader>()
          .single;
      expect(header.collapsed, isTrue);
      controller.toggleCollapseSourceDir(header.dir);
      expect(controller.expandedSourceDirs.contains(header.dir), isTrue);
      expect(
        controller.visibleEntries.whereType<LibraryItemEntry>(),
        hasLength(2),
      );

      // Simulate delete of one item then list reload (same as UI _retry).
      items.removeItem('a');
      await controller.load();

      expect(controller.expandedSourceDirs.contains(header.dir), isTrue);
      expect(controller.allRows, hasLength(1));
      expect(
        controller.visibleEntries.whereType<LibraryItemEntry>(),
        hasLength(1),
      );
    },
  );

  test('adoptItem updates processingStatus and keeps who/what', () async {
    final failed = fixtureItem(
      id: 'a',
      sourceRef: 'file:///albums/x/a.jpg',
      processingStatus: ProcessingStatus.failed,
    );
    final items = FakeItemsRepository(
      items: [failed],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: failed,
          tags: [
            fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'Sam'),
            fixtureTag(id: 't1', itemId: 'a', dimension: 'what', value: 'swim'),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);

    expect(
      controller.allRows.single.item.processingStatus,
      ProcessingStatus.failed,
    );
    expect(controller.allRows.single.who, ['Sam']);
    expect(controller.allRows.single.what, ['swim']);

    controller.adoptItem(
      fixtureItem(
        id: 'a',
        sourceRef: 'file:///albums/x/a.jpg',
        processingStatus: ProcessingStatus.tagged,
      ),
    );

    expect(
      controller.allRows.single.item.processingStatus,
      ProcessingStatus.tagged,
    );
    expect(controller.allRows.single.who, ['Sam']);
    expect(controller.allRows.single.what, ['swim']);
  });

  test(
    'adoptItem tagged holds Folders badge until knowledge applies',
    () async {
      final gate = Completer<void>();
      final tagged = fixtureItem(
        id: 'new_item',
        sourceRef: 'file:///albums/x/n.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final items = FakeItemsRepository(
        knowledgeByItemId: {
          'new_item': fixtureKnowledge(
            item: tagged,
            tags: [
              fixtureTag(
                id: 'w1',
                itemId: 'new_item',
                dimension: 'who',
                value: 'Sam',
              ),
              fixtureTag(
                id: 't1',
                itemId: 'new_item',
                dimension: 'what',
                value: 'swim',
              ),
            ],
          ),
        },
        onGetKnowledge: (_) => gate.future,
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 1,
      );
      await controller.load();
      expect(controller.allRows, isEmpty);

      controller.adoptItem(tagged);
      expect(
        controller.allRows.single.item.processingStatus,
        ProcessingStatus.tagged,
      );
      expect(controller.allRows.single.knowledgeLoaded, isFalse);
      expect(
        controller.allRows.single.foldersBadgeStatus,
        ProcessingStatus.processing,
      );
      expect(controller.allRows.single.who, isEmpty);

      gate.complete();
      await _awaitKnowledge(controller);
      expect(controller.allRows.single.knowledgeLoaded, isTrue);
      expect(controller.allRows.single.who, ['Sam']);
      expect(controller.allRows.single.what, ['swim']);
      expect(
        controller.allRows.single.foldersBadgeStatus,
        ProcessingStatus.tagged,
      );
    },
  );

  test('refreshRowSummaries replaces Folders who from new knowledge', () async {
    final item = fixtureItem(
      id: 'a',
      sourceRef: 'file:///albums/x/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'Sam'),
          ],
        ),
      },
    );
    final comments = FakeCommentsRepository();
    await comments.createItemComment(
      'a',
      const CreateComment(body: 'old note'),
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: comments,
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.who, ['Sam']);
    expect(controller.allRows.single.comments, ['old note']);

    items.setKnowledge(
      'a',
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'Alex'),
          fixtureTag(id: 't1', itemId: 'a', dimension: 'what', value: 'hike'),
        ],
      ),
    );
    await comments.createItemComment(
      'a',
      const CreateComment(body: 'new note'),
    );

    await controller.refreshRowSummaries('a');
    expect(controller.allRows.single.who, ['Alex']);
    expect(controller.allRows.single.what, ['hike']);
    expect(controller.allRows.single.comments, ['old note', 'new note']);
    expect(
      controller.allRows.single.foldersBadgeStatus,
      ProcessingStatus.tagged,
    );
  });

  test('refreshRowSummaries Who uses assigned person names', () async {
    final item = fixtureItem(
      id: 'a',
      sourceRef: 'file:///albums/x/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final appearance = fixtureAppearance(
      id: 'ap_1',
      personId: 'person_1',
      itemId: 'a',
      tagId: 'w1',
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'w1',
              itemId: 'a',
              dimension: 'who',
              value: 'toddler',
            ),
          ],
        ),
      },
    );
    final persons = FakePersonsRepository(
      persons: [
        fixturePersonDetail(
          id: 'person_1',
          name: 'Alex',
          appearances: [appearance],
        ),
      ],
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      personsRepository: persons,
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.who, ['toddler']);

    items.setKnowledge(
      'a',
      fixtureKnowledge(
        item: item,
        tags: [
          fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'toddler'),
        ],
        appearances: [appearance],
      ),
    );
    await controller.refreshRowSummaries('a');
    expect(controller.allRows.single.who, ['Alex']);
  });

  test('refreshRowSummaries no-ops when the id is not in the table', () async {
    final controller = LibraryTableController(
      itemsRepository: FakeItemsRepository(),
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await controller.refreshRowSummaries('missing');
    expect(controller.allRows, isEmpty);
  });

  test(
    'refreshRowSummariesFor updates Who on loaded siblings; skips missing',
    () async {
      final a = fixtureItem(
        id: 'a',
        sourceRef: 'file:///albums/x/a.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final b = fixtureItem(
        id: 'b',
        sourceRef: 'file:///albums/x/b.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final appearanceA = fixtureAppearance(
        id: 'ap_a',
        personId: 'person_1',
        itemId: 'a',
        tagId: 'w_a',
      );
      final appearanceB = fixtureAppearance(
        id: 'ap_b',
        personId: 'person_1',
        itemId: 'b',
        tagId: 'w_b',
      );
      final items = FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(
                id: 'w_a',
                itemId: 'a',
                dimension: 'who',
                value: 'toddler',
              ),
            ],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(
                id: 'w_b',
                itemId: 'b',
                dimension: 'who',
                value: 'toddler',
              ),
            ],
          ),
        },
      );
      final persons = FakePersonsRepository(
        persons: [
          fixturePersonDetail(
            id: 'person_1',
            name: 'Pat',
            appearances: [appearanceA, appearanceB],
          ),
        ],
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        personsRepository: persons,
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 1,
      );
      await controller.load();
      await _awaitKnowledge(controller);
      expect(controller.allRows.firstWhere((r) => r.item.id == 'a').who, [
        'toddler',
      ]);
      expect(controller.allRows.firstWhere((r) => r.item.id == 'b').who, [
        'toddler',
      ]);

      items.setKnowledge(
        'a',
        fixtureKnowledge(
          item: a,
          tags: [
            fixtureTag(
              id: 'w_a',
              itemId: 'a',
              dimension: 'who',
              value: 'toddler',
            ),
          ],
          appearances: [appearanceA],
        ),
      );
      items.setKnowledge(
        'b',
        fixtureKnowledge(
          item: b,
          tags: [
            fixtureTag(
              id: 'w_b',
              itemId: 'b',
              dimension: 'who',
              value: 'toddler',
            ),
          ],
          appearances: [appearanceB],
        ),
      );

      await controller.refreshRowSummariesFor(['a', 'b', 'missing']);
      expect(controller.allRows.firstWhere((r) => r.item.id == 'a').who, [
        'Pat',
      ]);
      expect(controller.allRows.firstWhere((r) => r.item.id == 'b').who, [
        'Pat',
      ]);
      expect(controller.allRows, hasLength(2));
    },
  );

  test(
    'adoptItem insert then load keeps tagged over stale pending fetch',
    () async {
      final pending = fixtureItem(
        id: 'a',
        sourceRef: 'file:///albums/x/a.jpg',
        processingStatus: ProcessingStatus.pending,
      );
      final items = FakeItemsRepository(items: [pending]);
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 1,
      );
      await controller.load();
      expect(
        controller.allRows.single.item.processingStatus,
        ProcessingStatus.pending,
      );

      controller.adoptItem(
        fixtureItem(
          id: 'a',
          sourceRef: 'file:///albums/x/a.jpg',
          processingStatus: ProcessingStatus.tagged,
        ),
      );
      await controller.load();

      expect(
        controller.allRows.single.item.processingStatus,
        ProcessingStatus.tagged,
      );
    },
  );

  test('adoptItem inserts a row when the id is not loaded yet', () async {
    final items = FakeItemsRepository();
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    expect(controller.allRows, isEmpty);

    controller.adoptItem(
      fixtureItem(id: 'new_item', processingStatus: ProcessingStatus.tagged),
    );
    expect(controller.allRows, hasLength(1));
    expect(controller.allRows.single.item.id, 'new_item');
    expect(
      controller.allRows.single.item.processingStatus,
      ProcessingStatus.tagged,
    );
  });

  test('refresh after first load does not set loading', () async {
    final pending = fixtureItem(id: 'a');
    var gate = Completer<void>();
    var lists = 0;
    final items = FakeItemsRepository(
      items: [pending],
      onListItems: () async {
        lists++;
        if (lists > 1) await gate.future;
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    expect(controller.loading, isFalse);
    expect(controller.hasLoadedOnce, isTrue);

    final second = controller.load();
    await Future<void>.delayed(Duration.zero);
    expect(controller.loading, isFalse);
    gate.complete();
    await second;
    expect(controller.loading, isFalse);
  });

  test('Who column stays who-tag values when no assigned persons', () async {
    final item = fixtureItem(
      id: 'a',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'w1',
              itemId: 'a',
              dimension: 'who',
              value: 'toddler',
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      personsRepository: FakePersonsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.who, ['toddler']);
  });

  test(
    'Who column is person names only when appearances are assigned',
    () async {
      final item = fixtureItem(
        id: 'a',
        processingStatus: ProcessingStatus.tagged,
      );
      final items = FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'w1',
                itemId: 'a',
                dimension: 'who',
                value: 'toddler',
              ),
            ],
            appearances: [
              fixtureAppearance(
                id: 'ap_1',
                personId: 'person_alex',
                itemId: 'a',
                tagId: 'w1',
              ),
            ],
          ),
        },
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        personsRepository: FakePersonsRepository(
          persons: [fixturePersonDetail(id: 'person_alex', name: 'Alex')],
        ),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 1,
      );
      await controller.load();
      await _awaitKnowledge(controller);
      expect(controller.allRows.single.who, ['Alex']);
    },
  );

  test('Who column dedupes two faces of the same person to one name', () async {
    final item = fixtureItem(
      id: 'a',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'a': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(id: 'w1', itemId: 'a', dimension: 'who', value: 'boy'),
            fixtureTag(id: 'w2', itemId: 'a', dimension: 'who', value: 'child'),
          ],
          appearances: [
            fixtureAppearance(
              id: 'ap_1',
              personId: 'person_alex',
              itemId: 'a',
              tagId: 'w1',
            ),
            fixtureAppearance(
              id: 'ap_2',
              personId: 'person_alex',
              itemId: 'a',
              tagId: 'w2',
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      personsRepository: FakePersonsRepository(
        persons: [fixturePersonDetail(id: 'person_alex', name: 'Alex')],
      ),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.who, ['Alex']);
  });

  test(
    'load after dispose does not notify (teardown / autoDispose race)',
    () async {
      final gate = Completer<void>();
      final items = FakeItemsRepository(
        items: [fixtureItem(id: 'a')],
        onListItems: () => gate.future,
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
      );
      final pending = controller.load();
      controller.dispose();
      gate.complete();
      await pending;
      await pumpEventQueue();
    },
  );

  test('load stores video key periods from knowledge', () async {
    final item = fixtureItem(
      id: 'v',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'v': fixtureKnowledge(
          item: item,
          tags: const [],
          keyPeriods: [
            KeyPeriodKnowledge(
              id: 'kp1',
              itemId: 'v',
              startMs: 0,
              endMs: 1800,
              tags: const [],
            ),
            KeyPeriodKnowledge(
              id: 'kp2',
              itemId: 'v',
              startMs: 1800,
              endMs: 9000,
              tags: const [],
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.keyPeriods, hasLength(2));
    expect(controller.allRows.single.keyPeriods.first.endMs, 1800);
    final periodRows = controller.visibleEntries.whereType<LibraryItemEntry>();
    expect(periodRows, hasLength(2));
    expect(periodRows.first.period?.id, 'kp1');
    expect(periodRows.last.period?.id, 'kp2');
    controller.dispose();
  });

  test('load keeps two period rows when where labels throw', () async {
    final item = fixtureItem(
      id: 'v',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'v': fixtureKnowledge(
          item: item,
          tags: const [],
          keyPeriods: [
            KeyPeriodKnowledge(
              id: 'kp1',
              itemId: 'v',
              startMs: 0,
              endMs: 1800,
              tags: const [],
            ),
            KeyPeriodKnowledge(
              id: 'kp2',
              itemId: 'v',
              startMs: 1800,
              endMs: 9000,
              tags: const [],
            ),
          ],
        ),
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      whereLabelResolver: _ThrowingWhereLabelResolver(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    expect(controller.allRows.single.keyPeriods, hasLength(2));
    final periodRows = controller.visibleEntries.whereType<LibraryItemEntry>();
    expect(periodRows, hasLength(2));
    expect(periodRows.first.period?.id, 'kp1');
    expect(periodRows.last.period?.id, 'kp2');
    controller.dispose();
  });

  test('ensureKeyPeriods returns cache and does not refetch', () async {
    final item = fixtureItem(
      id: 'v',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    var knowledgeCalls = 0;
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'v': fixtureKnowledge(
          item: item,
          tags: const [],
          keyPeriods: [
            KeyPeriodKnowledge(
              id: 'kp1',
              itemId: 'v',
              startMs: 0,
              endMs: 2500,
              tags: const [],
            ),
          ],
        ),
      },
      onGetKnowledge: (_) async {
        knowledgeCalls++;
      },
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    await _awaitKnowledge(controller);
    final baseline = knowledgeCalls;
    final periods = await controller.ensureKeyPeriods('v');
    expect(periods.single.endMs, 2500);
    expect(knowledgeCalls, baseline);
    controller.dispose();
  });

  group('whoFilter (Match Any / Match All)', () {
    Future<LibraryTableController> buildController() async {
      final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
      final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
      final c = fixtureItem(id: 'c', processingStatus: ProcessingStatus.tagged);
      final items = FakeItemsRepository(
        items: [a, b, c],
        knowledgeByItemId: {
          // a: Sam only
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(id: 'wa', itemId: 'a', dimension: 'who', value: 'Sam'),
            ],
          ),
          // b: Sam + Ada
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(
                id: 'wb1',
                itemId: 'b',
                dimension: 'who',
                value: 'Sam',
              ),
              fixtureTag(
                id: 'wb2',
                itemId: 'b',
                dimension: 'who',
                value: 'Ada',
              ),
            ],
          ),
          // c: Ada only
          'c': fixtureKnowledge(
            item: c,
            tags: [
              fixtureTag(id: 'wc', itemId: 'c', dimension: 'who', value: 'Ada'),
            ],
          ),
        },
      );
      final controller = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 3,
      );
      await controller.load();
      await _awaitKnowledge(controller);
      return controller;
    }

    test('empty selection is a no-op', () async {
      final controller = await buildController();
      expect(controller.filteredSorted, hasLength(3));
    });

    test('defaults to Match Any (OR)', () async {
      final controller = await buildController();
      expect(controller.whoFilterMatchAll, isFalse);
    });

    test('Match Any (OR) matches rows with any selected name', () async {
      final controller = await buildController();
      controller.setWhoFilter(names: {'Sam', 'Ada'});
      expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
        'a',
        'b',
        'c',
      });

      controller.setWhoFilter(names: {'Sam'});
      expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
        'a',
        'b',
      });
    });

    test('Match All (AND) requires every selected name on the row', () async {
      final controller = await buildController();
      controller.setWhoFilter(names: {'Sam', 'Ada'}, matchAll: true);
      expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {'b'});
    });

    test('clearing the selection restores the full population', () async {
      final controller = await buildController();
      controller.setWhoFilter(names: {'Sam'});
      expect(controller.filteredSorted, hasLength(2));

      controller.setWhoFilter(names: {});
      expect(controller.filteredSorted, hasLength(3));
    });

    test('availableWhoNames dedups and sorts A-Z case-insensitively', () async {
      final controller = await buildController();
      expect(controller.availableWhoNames.toList(), ['Ada', 'Sam']);
    });

    test('availableWhoNames and the filter scope to Hidden when the '
        'Hide-column dropdown shows Hidden', () async {
      final shown = fixtureItem(id: 'shown');
      final hiddenSam = fixtureItem(id: 'hidden_sam');
      final hiddenAda = fixtureItem(id: 'hidden_ada');
      final controller = LibraryTableController(
        itemsRepository: FakeItemsRepository(
          items: [shown, hiddenSam, hiddenAda],
          knowledgeByItemId: {
            'shown': fixtureKnowledge(
              item: shown,
              tags: [
                fixtureTag(
                  id: 'w0',
                  itemId: 'shown',
                  dimension: 'who',
                  value: 'Visible Vic',
                ),
              ],
            ),
            'hidden_sam': fixtureKnowledge(
              item: hiddenSam,
              tags: [
                fixtureTag(
                  id: 'w1',
                  itemId: 'hidden_sam',
                  dimension: 'who',
                  value: 'Sam',
                ),
              ],
            ),
            'hidden_ada': fixtureKnowledge(
              item: hiddenAda,
              tags: [
                fixtureTag(
                  id: 'w2',
                  itemId: 'hidden_ada',
                  dimension: 'who',
                  value: 'Ada',
                ),
              ],
            ),
          },
        ),
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 3,
      );
      await controller.load();
      await _awaitKnowledge(controller);
      controller.setItemHiddenInView('hidden_sam', hidden: true);
      controller.setItemHiddenInView('hidden_ada', hidden: true);

      // Default Both: checklist sees every name currently shown.
      expect(controller.availableWhoNames, {'Ada', 'Sam', 'Visible Vic'});

      controller.setHiddenItemsFilter(HiddenItemsFilter.visible);
      expect(controller.availableWhoNames, {'Visible Vic'});

      controller.setHiddenItemsFilter(HiddenItemsFilter.hidden);
      expect(controller.availableWhoNames, {'Ada', 'Sam'});

      controller.setWhoFilter(names: {'Sam'});
      expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
        'hidden_sam',
      });

      // Flipping back to Visible re-scopes both without touching the
      // selected name set.
      controller.setHiddenItemsFilter(HiddenItemsFilter.visible);
      expect(controller.availableWhoNames, {'Visible Vic'});
      expect(controller.filteredSorted, isEmpty);
    });

    test('selecting a page resets pageIndex to 0', () async {
      final controller = await buildController();
      controller.pageSize = 2; // minimum pageSize is 2
      controller.setPage(1);
      expect(controller.pageIndex, 1);

      controller.setWhoFilter(names: {'Sam'});
      expect(controller.pageIndex, 0);
    });
  });

  test('ensureKeyPeriods fetches when knowledge is not yet loaded', () async {
    final item = fixtureItem(
      id: 'v',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    final gate = Completer<void>();
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'v': fixtureKnowledge(
          item: item,
          tags: const [],
          keyPeriods: [
            KeyPeriodKnowledge(
              id: 'kp1',
              itemId: 'v',
              startMs: 0,
              endMs: 1800,
              tags: const [],
            ),
          ],
        ),
      },
      onGetKnowledge: (_) => gate.future,
    );
    final controller = LibraryTableController(
      itemsRepository: items,
      commentsRepository: FakeCommentsRepository(),
      thumbCache: LocalThumbCache(),
      knowledgeConcurrency: 1,
    );
    await controller.load();
    expect(controller.allRows.single.knowledgeLoaded, isFalse);
    final pending = controller.ensureKeyPeriods('v');
    gate.complete();
    final periods = await pending;
    expect(periods.single.endMs, 1800);
    expect(controller.allRows.single.knowledgeLoaded, isTrue);
    controller.dispose();
  });

  group('library views capture / apply', () {
    test('round-trips filters and sort; tracks modified', () async {
      final item = fixtureItem(
        id: 'a',
        processingStatus: ProcessingStatus.tagged,
      );
      final controller = LibraryTableController(
        itemsRepository: FakeItemsRepository(
          items: [item],
          knowledgeByItemId: {
            'a': fixtureKnowledge(
              item: item,
              tags: [
                fixtureTag(
                  id: 'w1',
                  itemId: 'a',
                  dimension: 'who',
                  value: 'Sam',
                ),
              ],
            ),
          },
        ),
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
        knowledgeConcurrency: 1,
      );
      await controller.load();
      await _awaitKnowledge(controller);

      expect(controller.isActiveViewModified, isFalse);
      controller.setFilterQuery('Sam');
      controller.setWhoFilter(names: {'Sam'}, matchAll: true);
      controller.setHiddenItemsFilter(HiddenItemsFilter.both);
      controller.toggleSort(LibrarySortColumn.who);
      // All is never starred.
      expect(controller.isActiveViewModified, isFalse);
      expect(controller.activeViewId, isNull);

      final snap = controller.captureViewFilters();
      expect(snap.filterQuery, 'Sam');
      expect(snap.whoNames, ['Sam']);
      expect(snap.whoMatchAll, isTrue);
      expect(snap.hiddenItemsFilter, 'both');
      expect(snap.sortKeys, isNotEmpty);
      expect(snap.hiddenFolders, isEmpty);
      expect(snap.hiddenItemIds, isEmpty);

      controller.setActiveView('v1', snap);
      expect(controller.isActiveViewModified, isFalse);

      controller.setHiddenItemsFilter(HiddenItemsFilter.hidden);
      expect(controller.isActiveViewModified, isFalse);

      controller.setFolderHidden('/albums/Trip', hidden: true);
      expect(controller.captureViewFilters().hiddenFolders, ['/albums/Trip']);
      expect(controller.isActiveViewModified, isTrue);

      controller.setItemHiddenInView('a', hidden: true);
      expect(controller.captureViewFilters().hiddenItemIds, ['a']);
      expect(controller.isActiveViewModified, isTrue);

      controller.setFilterQuery('Ada');
      expect(controller.isActiveViewModified, isTrue);

      await controller.applyLibraryViewFilters(LibraryViewFilters.all);
      expect(controller.filterQuery, '');
      expect(controller.whoFilterNames, isEmpty);
      expect(controller.whoFilterMatchAll, isFalse);
      expect(controller.hiddenItemsFilter, HiddenItemsFilter.both);
      expect(controller.sortKeys, isEmpty);
      expect(controller.hiddenFolders, isEmpty);
      expect(controller.hiddenItemIds, isEmpty);

      await controller.applyLibraryViewFilters(snap);
      expect(controller.filterQuery, 'Sam');
      expect(controller.whoFilterNames, {'Sam'});
      expect(controller.whoFilterMatchAll, isTrue);
      expect(controller.hiddenItemsFilter, HiddenItemsFilter.both);
      controller.dispose();
    });
  });

  group('hiddenFolders (Hide folder)', () {
    test(
      'Visible drops the subtree; Hidden brings it back; isHidden unchanged',
      () async {
        const trip = '/albums/Trip';
        final nested = fixtureItem(
          id: 'nested',
          sourceRef: 'file://$trip/Day1/a.jpg',
        );
        final leaf = fixtureItem(id: 'leaf', sourceRef: 'file://$trip/b.jpg');
        final other = fixtureItem(
          id: 'other',
          sourceRef: 'file:///albums/Other/c.jpg',
        );
        final controller = LibraryTableController(
          itemsRepository: FakeItemsRepository(items: [nested, leaf, other]),
          commentsRepository: FakeCommentsRepository(),
          thumbCache: LocalThumbCache(),
        );
        await controller.load();

        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'nested',
          'leaf',
          'other',
        });
        expect(controller.hiddenItemsFilter, HiddenItemsFilter.both);
        expect(nested.isHidden, isFalse);
        expect(leaf.isHidden, isFalse);

        controller.setHiddenItemsFilter(HiddenItemsFilter.visible);
        controller.setFolderHidden(trip, hidden: true);
        expect(controller.isFolderHidden(trip), isTrue);
        expect(controller.filteredSorted.map((r) => r.item.id), ['other']);
        expect(
          controller.allRows
              .firstWhere((r) => r.item.id == 'nested')
              .item
              .isHidden,
          isFalse,
        );
        expect(
          controller.allRows
              .firstWhere((r) => r.item.id == 'leaf')
              .item
              .isHidden,
          isFalse,
        );
        expect(controller.captureViewFilters().hiddenFolders, [trip]);
        expect(LibraryViewFilters.all.hiddenFolders, isEmpty);

        controller.setHiddenItemsFilter(HiddenItemsFilter.hidden);
        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'nested',
          'leaf',
        });

        controller.setHiddenItemsFilter(HiddenItemsFilter.both);
        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'nested',
          'leaf',
          'other',
        });

        controller.setFolderHidden(trip, hidden: false);
        controller.setHiddenItemsFilter(HiddenItemsFilter.visible);
        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'nested',
          'leaf',
          'other',
        });

        await controller.applyLibraryViewFilters(
          const LibraryViewFilters(hiddenFolders: [trip]),
        );
        expect(controller.hiddenItemsFilter, HiddenItemsFilter.both);
        expect(controller.filteredSorted.map((r) => r.item.id).toSet(), {
          'nested',
          'leaf',
          'other',
        });
        controller.dispose();
      },
    );
  });

  group('commitActiveView', () {
    test(
      'All + hide folder mints View01; Hide-column alone does not',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('tagkin_views_');
        addTearDown(() async {
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        });
        final cols = CollectionsController(
          store: CollectionsStore(supportDir: tempDir),
        );
        await cols.load();
        await cols.create(name: 'Trip', seedFolders: ['/albums/Trip']);

        final table = LibraryTableController(
          itemsRepository: FakeItemsRepository(
            items: [
              fixtureItem(id: 'a', sourceRef: 'file:///albums/Trip/a.jpg'),
            ],
          ),
          commentsRepository: FakeCommentsRepository(),
          thumbCache: LocalThumbCache(),
        );
        await table.load();

        table.setHiddenItemsFilter(HiddenItemsFilter.hidden);
        await commitActiveView(table: table, cols: cols);
        expect(cols.views, isEmpty);
        expect(table.activeViewId, isNull);

        table.setFolderHidden('/albums/Trip', hidden: true);
        await commitActiveView(table: table, cols: cols);
        expect(cols.views.single.name, 'View01');
        expect(cols.views.single.filters.hiddenFolders, ['/albums/Trip']);
        expect(cols.views.single.filters.hiddenItemsFilter, 'both');
        expect(table.activeViewId, cols.views.single.id);
        expect(cols.current.currentViewId, cols.views.single.id);

        table.setFolderHidden('/albums/Other', hidden: true);
        await commitActiveView(table: table, cols: cols);
        expect(cols.views, hasLength(1));
        expect(cols.views.single.filters.hiddenFolders, ['/albums/Trip']);
        expect(table.isActiveViewModified, isTrue);

        await saveNamedActiveView(table: table, cols: cols);
        expect(cols.views.single.filters.hiddenFolders.toSet(), {
          '/albums/Other',
          '/albums/Trip',
        });
        expect(table.isActiveViewModified, isFalse);

        await table.load();
        await commitActiveView(table: table, cols: cols);
        expect(cols.views, hasLength(1));
        table.dispose();
      },
    );

    test(
      'Hide item on All mints View01; named view hide dirties until save',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('tagkin_views_');
        addTearDown(() async {
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        });
        final cols = CollectionsController(
          store: CollectionsStore(supportDir: tempDir),
        );
        await cols.load();
        await cols.create(name: 'Trip', seedFolders: ['/albums/Trip']);

        final table = LibraryTableController(
          itemsRepository: FakeItemsRepository(
            items: [
              fixtureItem(id: 'a', sourceRef: 'file:///albums/Trip/a.jpg'),
              fixtureItem(id: 'b', sourceRef: 'file:///albums/Trip/b.jpg'),
            ],
          ),
          commentsRepository: FakeCommentsRepository(),
          thumbCache: LocalThumbCache(),
        );
        await table.load();

        table.setItemHiddenInView('a', hidden: true);
        await commitActiveView(table: table, cols: cols);
        expect(cols.views.single.name, 'View01');
        expect(cols.views.single.filters.hiddenItemIds, ['a']);
        expect(table.isActiveViewModified, isFalse);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        table.setItemHiddenInView('b', hidden: true);
        await commitActiveView(table: table, cols: cols);
        expect(cols.views.single.filters.hiddenItemIds, ['a']);
        expect(table.isActiveViewModified, isTrue);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        await saveNamedActiveView(table: table, cols: cols);
        expect(cols.views.single.filters.hiddenItemIds.toSet(), {'a', 'b'});
        expect(table.isActiveViewModified, isFalse);

        await table.applyLibraryViewFilters(LibraryViewFilters.all);
        table.setActiveView(null, LibraryViewFilters.all);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        await table.applyLibraryViewFilters(cols.views.single.filters);
        table.setActiveView(cols.views.single.id, cols.views.single.filters);
        expect(table.hiddenItemsFilter, HiddenItemsFilter.both);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});
        table.dispose();
      },
    );

    test('reload on All does not mint a view', () async {
      final tempDir = await Directory.systemTemp.createTemp('tagkin_views_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      final cols = CollectionsController(
        store: CollectionsStore(supportDir: tempDir),
      );
      await cols.load();
      await cols.create(name: 'Trip', seedFolders: ['/albums/Trip']);

      final table = LibraryTableController(
        itemsRepository: FakeItemsRepository(
          items: [fixtureItem(id: 'a', sourceRef: 'file:///albums/Trip/a.jpg')],
        ),
        commentsRepository: FakeCommentsRepository(),
        thumbCache: LocalThumbCache(),
      );
      await table.load();
      table.setActiveView(null, LibraryViewFilters.all);
      await table.load();
      await commitActiveView(table: table, cols: cols);
      expect(cols.views, isEmpty);
      expect(table.activeViewId, isNull);
      expect(table.isActiveViewModified, isFalse);
      table.dispose();
    });

    test(
      'applyCurrentCollectionView restores named view; missing/stale is All',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('tagkin_views_');
        addTearDown(() async {
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        });
        final cols = CollectionsController(
          store: CollectionsStore(supportDir: tempDir),
        );
        await cols.load();
        await cols.create(name: 'Trip', seedFolders: ['/albums/Trip']);
        final prefs = DesktopPrefsController(
          store: DesktopPrefsStore(supportDir: tempDir),
        );
        await prefs.load();
        final hidden = fixtureItem(
          id: 'a',
          sourceRef: 'file:///albums/Trip/a.jpg',
        );
        final shown = fixtureItem(
          id: 'b',
          sourceRef: 'file:///albums/Trip/b.jpg',
        );
        final table = LibraryTableController(
          itemsRepository: FakeItemsRepository(items: [hidden, shown]),
          commentsRepository: FakeCommentsRepository(),
          thumbCache: LocalThumbCache(),
        );
        await table.load();

        table.setItemHiddenInView('a', hidden: true);
        await commitActiveView(table: table, cols: cols);
        expect(table.activeViewId, cols.views.single.id);
        expect(cols.current.currentViewId, cols.views.single.id);

        await applyAllView(table: table, prefs: prefs, cols: cols);
        expect(table.activeViewId, isNull);
        expect(cols.current.currentViewId, isNull);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        await applyCurrentCollectionView(
          table: table,
          prefs: prefs,
          cols: cols,
        );
        expect(table.activeViewId, isNull);

        await applySavedView(
          table: table,
          prefs: prefs,
          view: cols.views.single,
          cols: cols,
        );
        expect(table.activeViewId, cols.views.single.id);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        table.setActiveView(null, LibraryViewFilters.all);
        await table.applyLibraryViewFilters(LibraryViewFilters.all);
        await applyCurrentCollectionView(
          table: table,
          prefs: prefs,
          cols: cols,
        );
        expect(table.activeViewId, cols.views.single.id);
        expect(table.filteredSorted.map((r) => r.item.id).toSet(), {'a', 'b'});

        await cols.setCurrentViewId(null);
        await applyCurrentCollectionView(
          table: table,
          prefs: prefs,
          cols: cols,
        );
        expect(table.activeViewId, isNull);

        await cols.setCurrentViewId(cols.views.single.id);
        await cols.deleteView(cols.views.single.id);
        await applyCurrentCollectionView(
          table: table,
          prefs: prefs,
          cols: cols,
        );
        expect(table.activeViewId, isNull);
        expect(cols.current.currentViewId, isNull);

        final id = cols.current.id;
        await CollectionsStore(supportDir: tempDir).save(
          CollectionsFile(
            collections: [cols.current.copyWith(currentViewId: 'missing_view')],
            currentCollectionId: id,
          ),
        );
        await cols.load();
        expect(await cols.open(id), isTrue);
        await applyCurrentCollectionView(
          table: table,
          prefs: prefs,
          cols: cols,
        );
        expect(table.activeViewId, isNull);
        expect(cols.current.currentViewId, isNull);
        table.dispose();
      },
    );
  });

  test('desktop prefs notify does not recreate the Folders table', () async {
    final tempDir = await Directory.systemTemp.createTemp('tagkin_prefs_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });
    final prefsController = DesktopPrefsController(
      store: DesktopPrefsStore(supportDir: tempDir),
    );
    final container = ProviderContainer(
      overrides: [
        desktopPrefsControllerProvider.overrideWith((ref) => prefsController),
        itemsRepositoryProvider.overrideWithValue(
          FakeItemsRepository(
            items: [
              fixtureItem(id: 'a', sourceRef: 'file:///albums/Trip/a.jpg'),
            ],
          ),
        ),
        commentsRepositoryProvider.overrideWithValue(FakeCommentsRepository()),
        personsRepositoryProvider.overrideWithValue(FakePersonsRepository()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(libraryTableControllerProvider, (previous, next) {});

    final table = container.read(libraryTableControllerProvider);
    table.setFolderHidden('/albums/Trip', hidden: true);
    await prefsController.update(
      prefsController.prefs.copyWith(libraryPageSize: 40),
    );
    expect(
      identical(table, container.read(libraryTableControllerProvider)),
      isTrue,
    );
    expect(table.hiddenFolders, contains('/albums/Trip'));
  });
}
