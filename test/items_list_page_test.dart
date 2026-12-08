import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/ingest/folder_ingest_queue.dart';
import 'package:tagkin_desktop/ingest/folder_picker.dart';
import 'package:tagkin_desktop/ingest/model_host_uploader.dart';
import 'package:tagkin_desktop/ingest/upload_controller.dart';
import 'package:tagkin_desktop/library/folder_remove_queue.dart';
import 'package:tagkin_desktop/library/folders_undo_recorder.dart';
import 'package:tagkin_desktop/item_lists/item_list_export_page.dart';
import 'package:tagkin_desktop/library/item_detail_page.dart';
import 'package:tagkin_desktop/library/item_hover_preview.dart';
import 'package:tagkin_desktop/undo/undo_shortcuts.dart';
import 'package:tagkin_desktop/library/items_list_page.dart';
import 'package:tagkin_desktop/library/library_membership_sync.dart';
import 'package:tagkin_desktop/library/library_table_controller.dart';
import 'package:tagkin_desktop/main.dart';
import 'package:tagkin_desktop/persons/collection.dart';
import 'package:tagkin_desktop/persons/collection_navigation.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/collections_store.dart';
import 'package:tagkin_desktop/persons/who_face_linker.dart';
import 'package:tagkin_desktop/prefs/settings_navigation.dart';
import 'package:tagkin_desktop/prefs/settings_page.dart';
import 'package:tagkin_desktop/prepass/prepass_controller.dart';
import 'package:tagkin_desktop/prepass/prepass_payload_builder.dart';

import 'fake_comments_repository.dart';
import 'fake_corrections_repository.dart';
import 'fake_items_repository.dart';
import 'fake_jobs_repository.dart';
import 'fake_persons_repository.dart';
import 'fake_usage_repository.dart';

Account _account(String id) => Account(
  id: id,
  email: '$id@example.com',
  createdAt: '2026-07-18T00:00:00.000Z',
);

List<Override> _sessionOverrides({
  required FakeItemsRepository items,
  String accountId = 'acc_1',
  String token = 'tok',
  FakeUsageRepository? usage,
  FakeJobsRepository? jobs,
  FakeCorrectionsRepository? corrections,
  FakePersonsRepository? persons,
  FakeCommentsRepository? comments,
}) {
  return [
    testSessionProvider.overrideWithValue(
      TestSession(token: token, account: _account(accountId)),
    ),
    itemsRepositoryProvider.overrideWithValue(items),
    correctionsRepositoryProvider.overrideWithValue(
      corrections ?? FakeCorrectionsRepository(items: items),
    ),
    commentsRepositoryProvider.overrideWithValue(
      comments ?? FakeCommentsRepository(),
    ),
    usageRepositoryProvider.overrideWithValue(usage ?? FakeUsageRepository()),
    jobsRepositoryProvider.overrideWithValue(jobs ?? FakeJobsRepository()),
    folderRemoveQueueProvider.overrideWith((ref) {
      return FolderRemoveQueue(
        jobsRepository: ref.watch(jobsRepositoryProvider),
        // Widget tests must not hit dart:io Application Support — that
        // Future can stall FakeAsync while a remove spinner keeps
        // pumpAndSettle alive (CI hang).
        removeBookmark: (_) async {},
        currentCollectionId: () {
          final cols = ref.read(collectionsControllerProvider);
          return cols.sessionReady ? cols.current.id : null;
        },
      );
    }),
    personsRepositoryProvider.overrideWithValue(
      persons ?? FakePersonsRepository(),
    ),
    collectionsStoreProvider.overrideWithValue(MemoryCollectionsStore()),
  ];
}

Future<void> _pumpLibrary(
  WidgetTester tester, {
  required FakeItemsRepository items,
  FakeJobsRepository? jobs,
  FakeUsageRepository? usage,
  FakeCorrectionsRepository? corrections,
  FakePersonsRepository? persons,
  FakeCommentsRepository? comments,
  List<Override> extraOverrides = const [],
}) async {
  // Match the wide library window so fixed table columns fit.
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ..._sessionOverrides(
          items: items,
          jobs: jobs,
          usage: usage,
          corrections: corrections,
          persons: persons,
          comments: comments,
        ),
        ...extraOverrides,
      ],
      child: const TagKinDesktopApp(),
    ),
  );
  await tester.pumpAndSettle();
}

FolderIngestQueue _continueQueue({
  required FakeItemsRepository items,
  required FakeJobsRepository jobs,
  required void Function(Item item) onItemUpdated,
}) {
  return FolderIngestQueue(
    itemsRepository: items,
    jobsRepository: jobs,
    isUsageBlocked: () => false,
    enumerateFolder: (path) async => const [],
    contentHasher: (path) async => 'hash-$path',
    perceptualHasher: (path) async => null,
    onItemUpdated: onItemUpdated,
    prePassFactory: () => PrePassController(
      itemsRepository: items,
      buildPayload:
          ({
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
              payload: PrePassResult(contentHash: 'hash'),
            );
          },
    ),
    uploadFactory: () => UploadController(
      itemsRepository: items,
      readBytes: (path) async => [0xFF, 0xD8, 0xFF],
      putBytes:
          ({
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
    ),
    whoFaceLinkerFactory: () => WhoFaceLinker(items: items),
  );
}

ItemKnowledge _faceKnowledge(Item item, {String tagId = 'face_1'}) {
  return fixtureKnowledge(
    item: item,
    tags: [
      fixtureTag(
        id: tagId,
        itemId: item.id,
        dimension: 'who',
        value: 'person',
        region: const TagRegion(yMin: 0.1, xMin: 0.2, yMax: 0.4, xMax: 0.5),
      ),
    ],
  );
}

Directory _tempDir(WidgetTester tester) {
  final dir = Directory.systemTemp.createTempSync('tagkin_hover_who_');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

File _localPhoto(WidgetTester tester, {required String name}) {
  final dir = _tempDir(tester);
  final file = File('${dir.path}/$name');
  final image = img.Image(width: 64, height: 48);
  img.fill(image, color: img.ColorRgb8(40, 80, 160));
  file.writeAsBytesSync(img.encodeJpg(image));
  return file;
}

Future<TestGesture> _hoverThumb(WidgetTester tester, String itemId) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(gesture.removePointer);
  await gesture.addPointer(location: Offset.zero);
  await tester.pump();
  final thumb = find.byKey(Key('item-hover-preview-$itemId'));
  if (thumb.evaluate().isEmpty) {
    final toggles = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> &&
          key.value.startsWith('source-group-toggle-');
    });
    for (var i = 0; i < toggles.evaluate().length; i++) {
      await tester.tap(toggles.at(i));
      await tester.pump();
      if (thumb.evaluate().isNotEmpty) break;
    }
  }
  await gesture.moveTo(tester.getCenter(thumb));
  await tester.pump();
  await tester.pump(kHoverPreviewDelay);
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(const Key('hover-face-label-1')).evaluate().isNotEmpty) {
      return gesture;
    }
  }
  fail('Hover preview did not show a face box');
}

Future<void> _pickNewPerson(
  WidgetTester tester, {
  required String scopeId,
  required String name,
}) async {
  await tester.tap(find.byKey(Key('item-inline-who-field-$scopeId-0')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(Key('item-inline-who-option-$scopeId-0-new')).last,
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('person-name-field')), name);
  await tester.tap(find.byKey(const Key('person-name-save')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Folders edit mode edits What in place and undoes', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_edit',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'item_edit': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'what_1',
              itemId: 'item_edit',
              dimension: 'what',
              value: 'swim',
            ),
          ],
        ),
      },
    );
    final corrections = FakeCorrectionsRepository(items: items);
    await _pumpLibrary(tester, items: items, corrections: corrections);

    expect(find.byKey(const Key('item-edit-what-item_edit')), findsNothing);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    expect(find.byKey(const Key('folders-edit-undo')), findsNothing);

    await tester.tap(find.byKey(const Key('item-row-item_edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-detail')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('item-inline-what-add-field-item_edit')),
      'hike',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('hike'), findsWidgets);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();
    expect(find.text('hike'), findsNothing);
    expect(
      find.byKey(const Key('item-inline-what-field-what_1')),
      findsOneWidget,
    );
  });

  testWidgets('What shows the linked person and the editor can change it', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_swim',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'item_swim': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'what_swim',
              itemId: 'item_swim',
              dimension: 'what',
              value: 'swimming',
              personId: 'p_sam',
            ),
            fixtureTag(
              id: 'what_hike',
              itemId: 'item_swim',
              dimension: 'what',
              value: 'hiking',
            ),
          ],
        ),
      },
    );
    final corrections = FakeCorrectionsRepository(items: items);
    await _pumpLibrary(
      tester,
      items: items,
      corrections: corrections,
      persons: FakePersonsRepository(
        persons: [fixturePersonDetail(id: 'p_sam', name: 'Sam')],
      ),
    );

    expect(find.text('hiking, Sam — swimming'), findsOneWidget);

    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('item-inline-what-person-what_swim'));
    expect(menu, findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('—').last);
    await tester.pumpAndSettle();
    expect(corrections.editTagCalls, isNotEmpty);
    expect(corrections.editTagCalls.last.input.value, 'swimming');
    expect(corrections.editTagCalls.last.input.personId, isNull);
  });

  testWidgets('Folders edit mode saves a comment and a where tag', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_edit',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'item_edit': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'where_1',
              itemId: 'item_edit',
              dimension: 'where',
              value: 'park',
            ),
          ],
        ),
      },
    );
    await _pumpLibrary(
      tester,
      items: items,
      corrections: FakeCorrectionsRepository(items: items),
    );
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('item-inline-comment-field-item_edit')),
      'nice day',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('nice day'), findsWidgets);

    final comment = find.byKey(
      const Key('item-inline-comment-field-item_edit'),
    );
    await tester.tap(comment);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(comment, 'nice day extra');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(tester.widget<TextField>(comment).controller?.text, 'nice day');

    await tester.enterText(
      find.byKey(const Key('item-inline-where-field-where_1')),
      'lake',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('lake'), findsWidgets);
  });

  testWidgets('Folders City field stores a city and leaves the scene', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_city',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'item_city': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'scene_1',
              itemId: 'item_city',
              dimension: 'where',
              value: 'restaurant',
              placeKind: PlaceKind.scene,
            ),
          ],
        ),
      },
    );
    final corrections = FakeCorrectionsRepository(items: items);
    await _pumpLibrary(tester, items: items, corrections: corrections);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('item-inline-where-city-field-item_city')),
      'Taipei',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(corrections.addTagCalls, hasLength(1));
    expect(corrections.addTagCalls.single.input.placeKind, PlaceKind.city);
    expect(corrections.addTagCalls.single.input.value, 'Taipei');
    expect(
      find.byKey(const Key('item-inline-where-field-scene_1')),
      findsOneWidget,
    );
  });

  testWidgets('clicking a City suggestion fills the field', (tester) async {
    final named = fixtureItem(
      id: 'has_city',
      processingStatus: ProcessingStatus.tagged,
    );
    final empty = fixtureItem(
      id: 'no_city',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [named, empty],
      knowledgeByItemId: {
        'has_city': fixtureKnowledge(
          item: named,
          tags: [
            fixtureTag(
              id: 'city_kyoto',
              itemId: 'has_city',
              dimension: 'where',
              value: 'Kyoto',
              source: KnowledgeSource.human,
              placeKind: PlaceKind.city,
            ),
          ],
        ),
        'no_city': fixtureKnowledge(
          item: empty,
          tags: [
            fixtureTag(
              id: 'scene_1',
              itemId: 'no_city',
              dimension: 'where',
              value: 'restaurant',
              placeKind: PlaceKind.scene,
            ),
          ],
        ),
      },
    );
    final corrections = FakeCorrectionsRepository(items: items);
    await _pumpLibrary(tester, items: items, corrections: corrections);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('item-inline-where-city-field-no_city')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('item-inline-where-city-option-no_city-Kyoto')),
    );
    await tester.pumpAndSettle();

    expect(corrections.addTagCalls, hasLength(1));
    expect(corrections.addTagCalls.single.itemId, 'no_city');
    expect(corrections.addTagCalls.single.input.value, 'Kyoto');
    expect(corrections.addTagCalls.single.input.placeKind, PlaceKind.city);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('item-inline-where-city-field-no_city')),
          )
          .controller!
          .text,
      'Kyoto',
    );
  });

  testWidgets('two Where values are both shown', (tester) async {
    final item = fixtureItem(
      id: 'item_where_two',
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'item_where_two': fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'city',
                itemId: 'item_where_two',
                dimension: 'where',
                value: 'Taipei',
                placeKind: PlaceKind.city,
              ),
              fixtureTag(
                id: 'scene',
                itemId: 'item_where_two',
                dimension: 'where',
                value: 'restaurant',
                placeKind: PlaceKind.scene,
              ),
            ],
          ),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Taipei'), findsWidgets);
    expect(find.text('restaurant'), findsWidgets);
    expect(
      find.byKey(const Key('item-where-more-item_where_two')),
      findsNothing,
    );
  });

  testWidgets('three Where values keep +2 more', (tester) async {
    final item = fixtureItem(
      id: 'item_where_three',
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'item_where_three': fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'city',
                itemId: 'item_where_three',
                dimension: 'where',
                value: 'Taipei',
                placeKind: PlaceKind.city,
              ),
              fixtureTag(
                id: 'scene',
                itemId: 'item_where_three',
                dimension: 'where',
                value: 'restaurant',
                placeKind: PlaceKind.scene,
              ),
              fixtureTag(
                id: 'scene2',
                itemId: 'item_where_three',
                dimension: 'where',
                value: 'night market',
                placeKind: PlaceKind.scene,
              ),
            ],
          ),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Taipei'), findsWidgets);
    expect(find.text('+2 more'), findsOneWidget);
    expect(find.text('restaurant'), findsNothing);
  });

  testWidgets('folder City fills only items that have no city', (tester) async {
    const folder = 'file:///albums/20260506';
    final withCity = fixtureItem(
      id: 'has_city',
      processingStatus: ProcessingStatus.tagged,
      sourceRef: '$folder/a.jpg',
    );
    final without = fixtureItem(
      id: 'no_city',
      processingStatus: ProcessingStatus.tagged,
      sourceRef: '$folder/b.jpg',
    );
    final items = FakeItemsRepository(
      items: [withCity, without],
      knowledgeByItemId: {
        'has_city': fixtureKnowledge(
          item: withCity,
          tags: [
            fixtureTag(
              id: 'city_a',
              itemId: 'has_city',
              dimension: 'where',
              value: 'Taipei',
              source: KnowledgeSource.human,
              placeKind: PlaceKind.city,
            ),
          ],
        ),
        'no_city': fixtureKnowledge(
          item: without,
          tags: [
            fixtureTag(
              id: 'scene_b',
              itemId: 'no_city',
              dimension: 'where',
              value: 'restaurant',
              placeKind: PlaceKind.scene,
            ),
          ],
        ),
      },
    );
    final corrections = FakeCorrectionsRepository(items: items);
    await _pumpLibrary(tester, items: items, corrections: corrections);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('source-group-city-field-/albums/20260506')),
      'Kyoto',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(corrections.addTagCalls, hasLength(1));
    expect(corrections.addTagCalls.single.itemId, 'no_city');
    expect(corrections.addTagCalls.single.input.value, 'Kyoto');
    expect(corrections.addTagCalls.single.input.placeKind, PlaceKind.city);
  });

  testWidgets('Folders edit mode assigns a face to an existing person', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_face',
      processingStatus: ProcessingStatus.tagged,
    );
    final persons = FakePersonsRepository(
      persons: [fixturePersonDetail(id: 'p_maya', name: 'Maya')],
    );
    final items = FakeItemsRepository(
      items: [item],
      linkedPersons: persons,
      knowledgeByItemId: {
        'item_face': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'face_1',
              itemId: 'item_face',
              dimension: 'who',
              value: 'person',
              region: const TagRegion(
                yMin: 0.1,
                xMin: 0.2,
                yMax: 0.4,
                xMax: 0.5,
              ),
            ),
          ],
        ),
      },
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('item-inline-who-badge-item_face-1')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('item-inline-who-field-item_face-0')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('item-inline-who-option-item_face-0-new')),
      findsWidgets,
    );
    expect(
      find.byKey(const Key('item-inline-who-option-item_face-0-unassigned')),
      findsNothing,
    );
    await tester.tap(find.text('Maya').last);
    await tester.pumpAndSettle();
    expect(items.assignPersonCalls, hasLength(1));
    expect(items.assignPersonCalls.single.personId, 'p_maya');
    expect(items.assignPersonCalls.single.tagId, 'face_1');
    expect(items.assignPersonCalls.single.name, isNull);
  });

  testWidgets('Folders edit mode creates a person and can unassign', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'item_face',
      processingStatus: ProcessingStatus.tagged,
    );
    final persons = FakePersonsRepository(
      persons: [fixturePersonDetail(id: 'p_maya', name: 'Maya')],
    );
    final items = FakeItemsRepository(
      items: [item],
      linkedPersons: persons,
      knowledgeByItemId: {
        'item_face': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'face_1',
              itemId: 'item_face',
              dimension: 'who',
              value: 'person',
              region: const TagRegion(
                yMin: 0.1,
                xMin: 0.2,
                yMax: 0.4,
                xMax: 0.5,
              ),
            ),
          ],
          appearances: [
            fixtureAppearance(
              id: 'ap_face',
              personId: 'p_maya',
              itemId: 'item_face',
              tagId: 'face_1',
            ),
          ],
        ),
      },
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('item-inline-who-field-item_face-0'));
    expect(
      find.descendant(of: field, matching: find.text('Maya')),
      findsWidgets,
    );

    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .byKey(const Key('item-inline-who-option-item_face-0-unassigned'))
          .last,
    );
    await tester.pumpAndSettle();
    expect(persons.unlinkCalls, ['ap_face']);

    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('item-inline-who-option-item_face-0-new')).last,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('person-name-field')), 'Rio');
    await tester.tap(find.byKey(const Key('person-name-save')));
    await tester.pumpAndSettle();
    expect(items.assignPersonCalls.single.name, 'Rio');
    expect(items.assignPersonCalls.single.personId, isNull);
  });

  testWidgets('Folders edit mode lists a new person on other rows', (
    tester,
  ) async {
    final first = fixtureItem(
      id: 'item_a',
      processingStatus: ProcessingStatus.tagged,
    );
    final second = fixtureItem(
      id: 'item_b',
      processingStatus: ProcessingStatus.tagged,
    );
    final persons = FakePersonsRepository();
    final items = FakeItemsRepository(
      items: [first, second],
      linkedPersons: persons,
      knowledgeByItemId: {
        'item_a': _faceKnowledge(first),
        'item_b': _faceKnowledge(second, tagId: 'face_b'),
      },
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await _pickNewPerson(tester, scopeId: 'item_a', name: 'Rio');
    expect(items.assignPersonCalls.single.name, 'Rio');

    await tester.tap(find.byKey(const Key('item-inline-who-field-item_b-0')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('item-inline-who-option-item_b-0-person_rio')),
      findsWidgets,
    );

    await tester.tap(
      find.byKey(const Key('item-inline-who-option-item_b-0-new')).last,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('person-name-field')), 'Rio');
    await tester.tap(find.byKey(const Key('person-name-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('face-crop-rename-collision')), findsOneWidget);
    expect(find.text('Rio already exists'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('face-crop-rename-collision-cancel')),
    );
    await tester.pumpAndSettle();
    expect(items.assignPersonCalls, hasLength(1));
  });

  testWidgets('Redo of New person assigns the same person', (tester) async {
    final item = fixtureItem(
      id: 'item_face',
      processingStatus: ProcessingStatus.tagged,
    );
    final persons = FakePersonsRepository();
    final items = FakeItemsRepository(
      items: [item],
      linkedPersons: persons,
      knowledgeByItemId: {'item_face': _faceKnowledge(item)},
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await _pickNewPerson(tester, scopeId: 'item_face', name: 'Rio');
    expect(items.assignPersonCalls.single.personId, isNull);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(items.assignPersonCalls, hasLength(2));
    expect(items.assignPersonCalls[1].personId, 'person_rio');
    expect(items.assignPersonCalls[1].name, isNull);
    expect(persons.deleteCalls, isEmpty);
    expect(
      find.descendant(
        of: find.byKey(const Key('item-inline-who-field-item_face-0')),
        matching: find.text('Rio'),
      ),
      findsWidgets,
    );
  });

  testWidgets('Folders edit hover box assigns that face and undoes', (
    tester,
  ) async {
    final photo = _localPhoto(tester, name: 'item_face.jpg');
    final item = fixtureItem(
      id: 'item_face',
      processingStatus: ProcessingStatus.tagged,
      sourceRef: Uri.file(photo.path).toString(),
      contentHash: '',
    );
    final persons = FakePersonsRepository(
      persons: [fixturePersonDetail(id: 'p_maya', name: 'Maya')],
    );
    final items = FakeItemsRepository(
      items: [item],
      linkedPersons: persons,
      knowledgeByItemId: {'item_face': _faceKnowledge(item)},
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await _hoverThumb(tester, 'item_face');
    await tester.tap(find.byKey(const Key('hover-face-label-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hover-who-face_1-p_maya')));
    await tester.pumpAndSettle();

    expect(items.assignPersonCalls.single.personId, 'p_maya');
    expect(items.assignPersonCalls.single.tagId, 'face_1');
    expect(
      find.descendant(
        of: find.byKey(const Key('item-inline-who-field-item_face-0')),
        matching: find.text('Maya'),
      ),
      findsWidgets,
    );
    // The number on the still now carries the assigned name.
    expect(find.text('1 Maya'), findsOneWidget);

    Actions.invoke(
      tester.element(find.byKey(const Key('folders-edit-toggle'))),
      const ScreenUndoIntent(),
    );
    await tester.pumpAndSettle();
    expect(persons.unlinkCalls, isNotEmpty);
  });

  group('Folders edit name already on another number', () {
    ({FakeItemsRepository items, FakePersonsRepository persons}) twoFaces(
      Item item,
    ) {
      const regionOne = TagRegion(yMin: 0.1, xMin: 0.1, yMax: 0.4, xMax: 0.4);
      const regionTwo = TagRegion(yMin: 0.1, xMin: 0.5, yMax: 0.4, xMax: 0.8);
      final mayaOn1 = fixtureAppearance(
        id: 'ap_1',
        personId: 'p_maya',
        itemId: item.id,
        tagId: 'face_1',
        region: regionOne,
      );
      final persons = FakePersonsRepository(
        persons: [
          fixturePersonDetail(
            id: 'p_maya',
            name: 'Maya',
            appearances: [mayaOn1],
          ),
        ],
      );
      final items = FakeItemsRepository(
        items: [item],
        linkedPersons: persons,
        knowledgeByItemId: {
          item.id: fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'face_1',
                itemId: item.id,
                dimension: 'who',
                value: 'person',
                region: regionOne,
              ),
              fixtureTag(
                id: 'face_2',
                itemId: item.id,
                dimension: 'who',
                value: 'person',
                region: regionTwo,
              ),
            ],
            appearances: [
              mayaOn1,
              fixtureAppearance(
                id: 'ap_2',
                personId: null,
                itemId: item.id,
                tagId: 'face_2',
                region: regionTwo,
              ),
            ],
          ),
        },
      );
      persons.onUnlinked = items.clearAppearancePerson;
      return (items: items, persons: persons);
    }

    Future<void> ctrlZ(WidgetTester tester, {bool shift = false}) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
    }

    Future<void> pickMaya(WidgetTester tester, String scope, int index) async {
      await tester.tap(find.byKey(Key('item-inline-who-field-$scope-$index')));
      await tester.pumpAndSettle();
      // Tap the label: the keyed DropdownMenuItem itself is not on the hit path.
      await tester.tap(
        find.descendant(
          of: find.byKey(Key('item-inline-who-option-$scope-$index-p_maya')),
          matching: find.byType(Text),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder whoField(int index) =>
        find.byKey(Key('item-inline-who-field-item_face-$index'));

    Finder hasName(int index, String name) =>
        find.descendant(of: whoField(index), matching: find.text(name));

    testWidgets('row dropdown asks which number keeps the name', (
      tester,
    ) async {
      final item = fixtureItem(
        id: 'item_face',
        processingStatus: ProcessingStatus.tagged,
      );
      final fakes = twoFaces(item);
      await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();
      expect(hasName(0, 'Maya'), findsWidgets);

      await pickMaya(tester, 'item_face', 1);

      expect(
        find.byKey(const Key('face-name-conflict-dialog')),
        findsOneWidget,
      );
      expect(find.text('Maya is already on another face'), findsOneWidget);
      expect(find.text('2 Unassigned'), findsOneWidget);
      expect(find.text('1 Maya'), findsOneWidget);
      expect(fakes.items.assignPersonCalls, isEmpty);

      // Cancel changes nothing.
      await tester.tap(find.byKey(const Key('face-name-conflict-cancel')));
      await tester.pumpAndSettle();
      expect(fakes.persons.unlinkCalls, isEmpty);
      expect(fakes.items.assignPersonCalls, isEmpty);

      // Choosing the other number keeps Maya where she is.
      await pickMaya(tester, 'item_face', 1);
      await tester.tap(find.byKey(const Key('face-name-conflict-pick-face_1')));
      await tester.pumpAndSettle();
      expect(fakes.persons.unlinkCalls, isEmpty);
      expect(fakes.items.assignPersonCalls, isEmpty);
      expect(hasName(0, 'Maya'), findsWidgets);
    });

    testWidgets('choosing this number moves the name; one undo restores', (
      tester,
    ) async {
      final item = fixtureItem(
        id: 'item_face',
        processingStatus: ProcessingStatus.tagged,
      );
      final fakes = twoFaces(item);
      await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();

      await pickMaya(tester, 'item_face', 1);
      await tester.tap(find.byKey(const Key('face-name-conflict-pick-face_2')));
      await tester.pumpAndSettle();

      expect(fakes.persons.unlinkCalls, ['ap_1']);
      expect(fakes.items.assignPersonCalls, hasLength(1));
      expect(fakes.items.assignPersonCalls.single.personId, 'p_maya');
      expect(fakes.items.assignPersonCalls.single.tagId, 'face_2');
      expect(hasName(1, 'Maya'), findsWidgets);
      expect(hasName(0, 'Maya'), findsNothing);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();

      // One undo: the second face is released and the first gets Maya back.
      expect(fakes.items.assignPersonCalls, hasLength(2));
      expect(fakes.items.assignPersonCalls.last.tagId, 'face_1');
      expect(fakes.items.assignPersonCalls.last.personId, 'p_maya');
      expect(hasName(0, 'Maya'), findsWidgets);
      expect(hasName(1, 'Maya'), findsNothing);
    });

    testWidgets('hover box menu opens the same chooser', (tester) async {
      final photo = _localPhoto(tester, name: 'item_face.jpg');
      final item = fixtureItem(
        id: 'item_face',
        processingStatus: ProcessingStatus.tagged,
        sourceRef: Uri.file(photo.path).toString(),
        contentHash: '',
      );
      final fakes = twoFaces(item);
      await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();

      await _hoverThumb(tester, 'item_face');
      await tester.tap(find.byKey(const Key('hover-face-label-2')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.byKey(const Key('hover-who-face_2-p_maya')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.byKey(const Key('face-name-conflict-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('face-name-conflict-pick-face_2')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(fakes.persons.unlinkCalls, ['ap_1']);
      expect(fakes.items.assignPersonCalls.single.tagId, 'face_2');
      expect(hasName(1, 'Maya'), findsWidgets);
    });

    testWidgets('undo then redo of a moved name unlinks the holder again', (
      tester,
    ) async {
      final item = fixtureItem(
        id: 'item_face',
        processingStatus: ProcessingStatus.tagged,
      );
      final fakes = twoFaces(item);
      await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();

      await pickMaya(tester, 'item_face', 1);
      await tester.tap(find.byKey(const Key('face-name-conflict-pick-face_2')));
      await tester.pumpAndSettle();
      expect(fakes.persons.unlinkCalls, ['ap_1']);

      await ctrlZ(tester);
      expect(hasName(0, 'Maya'), findsWidgets);
      expect(hasName(1, 'Maya'), findsNothing);
      final unlinksAfterUndo = fakes.persons.unlinkCalls.length;

      await ctrlZ(tester, shift: true);
      // Redo releases the holder first, then gives the name to face 2.
      expect(fakes.persons.unlinkCalls.length, greaterThan(unlinksAfterUndo));
      expect(fakes.items.assignPersonCalls.last.tagId, 'face_2');
      expect(fakes.items.assignPersonCalls.last.personId, 'p_maya');
      expect(hasName(1, 'Maya'), findsWidgets);
      expect(hasName(0, 'Maya'), findsNothing);
    });

    testWidgets('a failed move gives the name back and records no undo', (
      tester,
    ) async {
      final item = fixtureItem(
        id: 'item_face',
        processingStatus: ProcessingStatus.tagged,
      );
      final fakes = twoFaces(item);
      await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();

      fakes.items.assignPersonErrorOnce = ApiException(
        statusCode: 500,
        message: 'boom',
      );
      await pickMaya(tester, 'item_face', 1);
      await tester.tap(find.byKey(const Key('face-name-conflict-pick-face_2')));
      await tester.pumpAndSettle();

      // Holder was released, the assign failed, the holder got Maya back.
      expect(fakes.persons.unlinkCalls, ['ap_1']);
      expect(fakes.items.assignPersonCalls, hasLength(2));
      expect(fakes.items.assignPersonCalls.last.tagId, 'face_1');
      expect(fakes.items.assignPersonCalls.last.personId, 'p_maya');
      expect(find.text('Could not save'), findsOneWidget);
      expect(hasName(0, 'Maya'), findsWidgets);
      expect(hasName(1, 'Maya'), findsNothing);

      // No undo step was recorded for the failed move.
      await ctrlZ(tester);
      expect(fakes.items.assignPersonCalls, hasLength(2));
      expect(fakes.persons.unlinkCalls, ['ap_1']);
    });

    group('video key periods', () {
      const faceA1 = TagRegion(yMin: 0.1, xMin: 0.1, yMax: 0.4, xMax: 0.4);
      const faceA2 = TagRegion(yMin: 0.1, xMin: 0.5, yMax: 0.4, xMax: 0.8);
      const faceB1 = TagRegion(yMin: 0.2, xMin: 0.2, yMax: 0.5, xMax: 0.5);

      ({FakeItemsRepository items, FakePersonsRepository persons}) video() {
        final item = fixtureItem(
          id: 'vid_face',
          type: ItemType.video,
          processingStatus: ProcessingStatus.tagged,
        );
        final mayaA1 = fixtureAppearance(
          id: 'ap_a1',
          personId: 'p_maya',
          itemId: item.id,
          keyPeriodId: 'kp-a',
          tagId: 'face_a1',
          region: faceA1,
        );
        Tag face(String id, String period, TagRegion region) => fixtureTag(
          id: id,
          itemId: item.id,
          keyPeriodId: period,
          dimension: 'who',
          value: 'person',
          region: region,
        );
        final persons = FakePersonsRepository(
          persons: [
            fixturePersonDetail(
              id: 'p_maya',
              name: 'Maya',
              appearances: [mayaA1],
            ),
          ],
        );
        final items = FakeItemsRepository(
          items: [item],
          linkedPersons: persons,
          knowledgeByItemId: {
            item.id: fixtureKnowledge(
              item: item,
              tags: const [],
              keyPeriods: [
                KeyPeriodKnowledge(
                  id: 'kp-a',
                  itemId: item.id,
                  startMs: 0,
                  endMs: 1000,
                  tags: [
                    face('face_a1', 'kp-a', faceA1),
                    face('face_a2', 'kp-a', faceA2),
                  ],
                ),
                KeyPeriodKnowledge(
                  id: 'kp-b',
                  itemId: item.id,
                  startMs: 2000,
                  endMs: 3000,
                  tags: [face('face_b1', 'kp-b', faceB1)],
                ),
              ],
              appearances: [
                mayaA1,
                fixtureAppearance(
                  id: 'ap_a2',
                  personId: null,
                  itemId: item.id,
                  keyPeriodId: 'kp-a',
                  tagId: 'face_a2',
                  region: faceA2,
                ),
                fixtureAppearance(
                  id: 'ap_b1',
                  personId: null,
                  itemId: item.id,
                  keyPeriodId: 'kp-b',
                  tagId: 'face_b1',
                  region: faceB1,
                ),
              ],
            ),
          },
        );
        persons.onUnlinked = items.clearAppearancePerson;
        return (items: items, persons: persons);
      }

      testWidgets('same period: chooser numbers the period faces', (
        tester,
      ) async {
        final fakes = video();
        await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
        await tester.tap(find.byKey(const Key('folders-edit-toggle')));
        await tester.pumpAndSettle();

        await pickMaya(tester, 'vid_face-kp-kp-a', 1);

        expect(
          find.byKey(const Key('face-name-conflict-dialog')),
          findsOneWidget,
        );
        expect(find.text('1 Maya'), findsOneWidget);
        expect(find.text('2 Unassigned'), findsOneWidget);
        expect(fakes.items.assignPersonCalls, isEmpty);

        await tester.tap(
          find.byKey(const Key('face-name-conflict-pick-face_a2')),
        );
        await tester.pumpAndSettle();
        expect(fakes.persons.unlinkCalls, ['ap_a1']);
        expect(fakes.items.assignPersonCalls.single.tagId, 'face_a2');
        expect(fakes.items.assignPersonCalls.single.personId, 'p_maya');
      });

      testWidgets('same period: Cancel leaves both faces alone', (
        tester,
      ) async {
        final fakes = video();
        await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
        await tester.tap(find.byKey(const Key('folders-edit-toggle')));
        await tester.pumpAndSettle();

        await pickMaya(tester, 'vid_face-kp-kp-a', 1);
        await tester.tap(find.byKey(const Key('face-name-conflict-cancel')));
        await tester.pumpAndSettle();
        expect(fakes.persons.unlinkCalls, isEmpty);
        expect(fakes.items.assignPersonCalls, isEmpty);
      });

      testWidgets('other period: no chooser, name is assigned directly', (
        tester,
      ) async {
        final fakes = video();
        await _pumpLibrary(tester, items: fakes.items, persons: fakes.persons);
        await tester.tap(find.byKey(const Key('folders-edit-toggle')));
        await tester.pumpAndSettle();

        await pickMaya(tester, 'vid_face-kp-kp-b', 0);

        expect(find.byKey(const Key('face-name-conflict-dialog')), findsNothing);
        expect(fakes.persons.unlinkCalls, isEmpty);
        expect(fakes.items.assignPersonCalls.single.tagId, 'face_b1');
        expect(fakes.items.assignPersonCalls.single.personId, 'p_maya');
      });
    });
  });

  testWidgets('Folders edit hover box New person shows on other rows', (
    tester,
  ) async {
    final dir = _tempDir(tester);
    final photo = File('${dir.path}/a.jpg');
    final image = img.Image(width: 64, height: 48);
    img.fill(image, color: img.ColorRgb8(40, 80, 160));
    photo.writeAsBytesSync(img.encodeJpg(image));
    File('${dir.path}/b.jpg').writeAsBytesSync(const [1, 2, 3]);
    final first = fixtureItem(
      id: 'item_a',
      processingStatus: ProcessingStatus.tagged,
      sourceRef: Uri.file(photo.path).toString(),
      contentHash: '',
    );
    final second = fixtureItem(
      id: 'item_b',
      processingStatus: ProcessingStatus.tagged,
      sourceRef: Uri.file('${dir.path}/b.jpg').toString(),
      contentHash: '',
    );
    final persons = FakePersonsRepository();
    final items = FakeItemsRepository(
      items: [first, second],
      linkedPersons: persons,
      knowledgeByItemId: {
        'item_a': _faceKnowledge(first),
        'item_b': _faceKnowledge(second, tagId: 'face_b'),
      },
    );
    await _pumpLibrary(tester, items: items, persons: persons);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    final hover = await _hoverThumb(tester, 'item_a');
    await tester.tap(find.byKey(const Key('hover-face-label-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hover-who-face_1-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('person-name-field')), 'Rio');
    await tester.tap(find.byKey(const Key('person-name-save')));
    await tester.pumpAndSettle();

    expect(items.assignPersonCalls.single.name, 'Rio');
    await hover.moveTo(const Offset(4, 4));
    await tester.pump(kHoverPreviewFaceHideDelay);
    await tester.pump();
    await tester.tap(find.byKey(const Key('item-inline-who-field-item_b-0')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('item-inline-who-option-item_b-0-person_rio')),
      findsWidgets,
    );
  });

  testWidgets('Folders edit mode excludes an unassigned face', (tester) async {
    final item = fixtureItem(
      id: 'item_face',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(
      items: [item],
      knowledgeByItemId: {
        'item_face': fixtureKnowledge(
          item: item,
          tags: [
            fixtureTag(
              id: 'face_1',
              itemId: 'item_face',
              dimension: 'who',
              value: 'person',
              region: const TagRegion(
                yMin: 0.1,
                xMin: 0.2,
                yMax: 0.4,
                xMax: 0.5,
              ),
            ),
          ],
        ),
      },
    );
    await _pumpLibrary(tester, items: items);
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('item-inline-who-field-item_face-0')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('item-inline-who-option-item_face-0-new')),
      findsWidgets,
    );
    expect(
      find.byKey(const Key('item-inline-who-option-item_face-0-exclude')),
      findsWidgets,
    );
    expect(
      find.byKey(const Key('item-inline-who-option-item_face-0-unassigned')),
      findsNothing,
    );
    await tester.tap(find.text('Exclude').last);
    await tester.pumpAndSettle();
    expect(items.createWhoExclusionCalls, [
      (itemId: 'item_face', tagId: 'face_1'),
    ]);
    expect(
      find.byKey(const Key('item-inline-who-excluded-item_face')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-inline-who-add-field-item_face')),
      findsNothing,
    );
  });

  testWidgets(
    'period row edit carries keyPeriodId; empty period Who is read-only',
    (tester) async {
      final item = fixtureItem(
        id: 'vid_edit',
        type: ItemType.video,
        processingStatus: ProcessingStatus.tagged,
      );
      final items = FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'vid_edit': fixtureKnowledge(
            item: item,
            tags: const [],
            keyPeriods: [
              KeyPeriodKnowledge(
                id: 'kp-face',
                itemId: 'vid_edit',
                startMs: 0,
                endMs: 1000,
                tags: [
                  fixtureTag(
                    id: 'face_p',
                    itemId: 'vid_edit',
                    keyPeriodId: 'kp-face',
                    dimension: 'who',
                    value: 'person',
                    region: const TagRegion(
                      yMin: 0.1,
                      xMin: 0.1,
                      yMax: 0.3,
                      xMax: 0.3,
                    ),
                  ),
                ],
              ),
              KeyPeriodKnowledge(
                id: 'kp-plain',
                itemId: 'vid_edit',
                startMs: 2000,
                endMs: 3000,
                tags: [
                  fixtureTag(
                    id: 'what_p',
                    itemId: 'vid_edit',
                    keyPeriodId: 'kp-plain',
                    dimension: 'what',
                    value: 'swim',
                  ),
                ],
              ),
            ],
          ),
        },
      );
      final corrections = FakeCorrectionsRepository(items: items);
      await _pumpLibrary(tester, items: items, corrections: corrections);
      await tester.tap(find.byKey(const Key('folders-edit-toggle')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('item-inline-who-readonly-vid_edit-kp-kp-plain')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(
          const Key('item-inline-what-add-field-vid_edit-kp-kp-plain'),
        ),
        'hike',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(corrections.addTagCalls, isNotEmpty);
      expect(corrections.addTagCalls.last.input.keyPeriodId, 'kp-plain');
      expect(corrections.addTagCalls.last.input.dimension, 'what');
      expect(corrections.addTagCalls.last.input.value, 'hike');
    },
  );

  testWidgets('library table renders fixture items with processingStatus', (
    tester,
  ) async {
    final item1 = fixtureItem(
      id: 'item_1',
      processingStatus: ProcessingStatus.pending,
    );
    final item2 = fixtureItem(
      id: 'item_2',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item1, item2],
        knowledgeByItemId: {'item_2': fixtureKnowledge(item: item2)},
      ),
    );

    expect(find.byKey(const Key('items-list')), findsOneWidget);
    expect(find.byKey(const Key('item-row-item_1')), findsOneWidget);
    expect(find.byKey(const Key('item-row-item_2')), findsOneWidget);
    expect(find.byKey(const Key('processing-status-pending')), findsOneWidget);
    expect(find.byKey(const Key('processing-status-tagged')), findsOneWidget);
    expect(find.byKey(const Key('sort-header-who')), findsOneWidget);
    expect(find.byKey(const Key('library-filter')), findsOneWidget);
  });

  testWidgets('empty library shows empty state', (tester) async {
    await _pumpLibrary(tester, items: FakeItemsRepository());
    expect(find.byKey(const Key('items-empty')), findsOneWidget);
  });

  testWidgets('returning to Folders reloads remaining credits', (tester) async {
    final usage = FakeUsageRepository(
      summary: fixtureUsageSummary(remainingCredits: 0),
    );
    await _pumpLibrary(tester, items: FakeItemsRepository(), usage: usage);
    expect(find.text('0 credits'), findsOneWidget);

    usage.summary = fixtureUsageSummary(remainingCredits: 2500);
    await tester.tap(find.byKey(const Key('nav-persons')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-folders')));
    await tester.pumpAndSettle();

    expect(find.text('2,500 credits'), findsOneWidget);
    expect(usage.getUsageCallCount, greaterThan(1));
  });

  testWidgets('closing Settings reloads remaining credits on Folders', (
    tester,
  ) async {
    final usage = FakeUsageRepository(
      summary: fixtureUsageSummary(remainingCredits: 0),
    );
    await _pumpLibrary(tester, items: FakeItemsRepository(), usage: usage);
    expect(find.text('0 credits'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ItemsListPage)),
    );
    container.read(openSettingsTickProvider.notifier).state++;
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    usage.summary = fixtureUsageSummary(remainingCredits: 2500);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsNothing);
    expect(find.text('2,500 credits'), findsOneWidget);
  });

  testWidgets('tap row opens item detail', (tester) async {
    final item = fixtureItem(id: 'item_nav');
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [item]));
    // Prefer the what-cell control — toolbar may sit above a single row.
    await tester.ensureVisible(find.byKey(const Key('item-what-item_nav')));
    await tester.tap(find.byKey(const Key('item-what-item_nav')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-detail')), findsOneWidget);
    expect(find.byKey(const Key('item-type')), findsOneWidget);
    expect(find.text('item_nav'), findsNothing);
  });

  testWidgets('tap thumb opens item detail', (tester) async {
    final item = fixtureItem(id: 'item_thumb_nav');
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [item]));
    await tester.ensureVisible(
      find.byKey(const Key('item-thumb-placeholder-item_thumb_nav')),
    );
    await tester.tap(
      find.byKey(const Key('item-thumb-placeholder-item_thumb_nav')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-detail')), findsOneWidget);
  });

  testWidgets('video with two key periods shows a row per period', (
    tester,
  ) async {
    final item = fixtureItem(
      id: 'vid_multi',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'vid_multi': fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'where_item',
                itemId: 'vid_multi',
                dimension: 'where',
                value: 'park',
              ),
            ],
            keyPeriods: [
              KeyPeriodKnowledge(
                id: 'kp-late',
                itemId: 'vid_multi',
                startMs: 4000,
                endMs: 8000,
                tags: [
                  fixtureTag(
                    id: 'who_late',
                    itemId: 'vid_multi',
                    keyPeriodId: 'kp-late',
                    dimension: 'who',
                    value: 'Ada',
                  ),
                  fixtureTag(
                    id: 'what_late',
                    itemId: 'vid_multi',
                    keyPeriodId: 'kp-late',
                    dimension: 'what',
                    value: 'picnic',
                  ),
                ],
              ),
              KeyPeriodKnowledge(
                id: 'kp-early',
                itemId: 'vid_multi',
                startMs: 1000,
                endMs: 3000,
                tags: [
                  fixtureTag(
                    id: 'who_early',
                    itemId: 'vid_multi',
                    keyPeriodId: 'kp-early',
                    dimension: 'who',
                    value: 'Sam',
                  ),
                  fixtureTag(
                    id: 'what_early',
                    itemId: 'vid_multi',
                    keyPeriodId: 'kp-early',
                    dimension: 'what',
                    value: 'swimming',
                  ),
                ],
              ),
            ],
          ),
        },
      ),
      extraOverrides: [
        commentsRepositoryProvider.overrideWithValue(
          FakeCommentsRepository(
            comments: [
              fixtureComment(
                id: 'c_early',
                itemId: 'vid_multi',
                keyPeriodId: 'kp-early',
                body: 'early note',
              ),
              fixtureComment(
                id: 'c_late',
                itemId: 'vid_multi',
                keyPeriodId: 'kp-late',
                body: 'late note',
              ),
            ],
          ),
        ),
      ],
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('item-row-vid_multi-kp-kp-early')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-row-vid_multi-kp-kp-late')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('item-row-vid_multi')), findsNothing);
    expect(
      find.byKey(const Key('item-thumb-placeholder-vid_multi-kp-kp-early')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-thumb-placeholder-vid_multi-kp-kp-late')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-thumb-placeholder-vid_multi')),
      findsNothing,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('item-who-vid_multi-kp-kp-early')))
          .data,
      'Sam',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('item-who-vid_multi-kp-kp-late')))
          .data,
      'Ada',
    );
    expect(find.text('swimming'), findsOneWidget);
    expect(find.text('picnic'), findsOneWidget);
    expect(find.text('early note'), findsOneWidget);
    expect(find.text('late note'), findsOneWidget);
    expect(find.text('park'), findsNWidgets(2));

    // Rows of one video say so: position under the icon, span under the thumb.
    String textOf(String key) => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Text),
          ),
        )
        .data!;
    expect(textOf('item-period-position-vid_multi-kp-kp-early'), '1/2');
    expect(textOf('item-period-position-vid_multi-kp-kp-late'), '2/2');
    expect(textOf('item-period-time-vid_multi-kp-kp-early'), '0:01–0:03');
    expect(textOf('item-period-time-vid_multi-kp-kp-late'), '0:04–0:08');
  });

  testWidgets('video with one key period keeps a single thumb', (tester) async {
    final item = fixtureItem(
      id: 'vid_one',
      type: ItemType.video,
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'vid_one': fixtureKnowledge(
            item: item,
            tags: const [],
            keyPeriods: [
              const KeyPeriodKnowledge(
                id: 'kp1',
                itemId: 'vid_one',
                startMs: 0,
                endMs: 1800,
                tags: [],
              ),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('item-thumb-placeholder-vid_one')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('item-thumb-placeholder-vid_one-kp-kp1')),
      findsNothing,
    );
    // One row for the whole video: no period cues.
    expect(find.byKey(const Key('item-period-position-vid_one')), findsNothing);
    expect(find.byKey(const Key('item-period-time-vid_one')), findsNothing);
  });

  testWidgets('source control does not open detail', (tester) async {
    final item = fixtureItem(id: 'item_src');
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [item]));
    await tester.tap(find.byKey(const Key('item-source-item_src')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-detail')), findsNothing);
    expect(find.byKey(const Key('item-row-item_src')), findsOneWidget);
  });

  testWidgets('who column shows multiple names without more', (tester) async {
    final item = fixtureItem(
      id: 'item_who',
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'item_who': fixtureKnowledge(
            item: item,
            tags: [
              fixtureTag(
                id: 'w1',
                itemId: 'item_who',
                dimension: 'who',
                value: 'Sam',
              ),
              fixtureTag(
                id: 'w2',
                itemId: 'item_who',
                dimension: 'who',
                value: 'Ada',
              ),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sam'), findsWidgets);
    expect(find.textContaining('Ada'), findsWidgets);
    expect(find.byKey(const Key('item-who-more-item_who')), findsNothing);
    expect(
      tester
          .widget<Tooltip>(find.byKey(const Key('item-who-tooltip-item_who')))
          .message,
      'Ada, Sam',
    );
  });

  testWidgets('who more expands remaining names', (tester) async {
    final item = fixtureItem(
      id: 'item_who',
      processingStatus: ProcessingStatus.tagged,
    );
    const names = [
      'Bartholomew Montgomery',
      'Alexandria Wellington',
      'Maximilian Harrington',
      'Marguerite Fitzgerald',
      'Christopher Bartholomew',
      'Anastasia Montgomery',
    ];
    final sortedNames = [...names]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [item],
        knowledgeByItemId: {
          'item_who': fixtureKnowledge(
            item: item,
            tags: [
              for (var i = 0; i < names.length; i++)
                fixtureTag(
                  id: 'w$i',
                  itemId: 'item_who',
                  dimension: 'who',
                  value: names[i],
                ),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-who-more-item_who')), findsOneWidget);
    expect(
      tester
          .widget<Tooltip>(find.byKey(const Key('item-who-tooltip-item_who')))
          .message,
      sortedNames.join(', '),
    );
    await tester.tap(find.byKey(const Key('item-who-more-item_who')));
    await tester.pumpAndSettle();
    expect(find.textContaining(names.last), findsWidgets);
    expect(find.byKey(const Key('item-who-less-item_who')), findsOneWidget);
  });

  testWidgets('filter narrows visible rows', (tester) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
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
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('library-filter')), 'Ada');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-a')), findsNothing);
  });

  testWidgets('Who filter: Match Any / Match All checklist narrows rows', (
    tester,
  ) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    final c = fixtureItem(id: 'c', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [a, b, c],
        knowledgeByItemId: {
          // a: Sam only; b: Sam + Ada; c: Ada only.
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(id: 'wa', itemId: 'a', dimension: 'who', value: 'Sam'),
            ],
          ),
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
          'c': fixtureKnowledge(
            item: c,
            tags: [
              fixtureTag(id: 'wc', itemId: 'c', dimension: 'who', value: 'Ada'),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-c')), findsOneWidget);

    // Open the Who filter dialog, select Sam + Ada, default Match Any (OR).
    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('who-filter-option-Sam')));
    await tester.tap(find.byKey(const Key('who-filter-option-Ada')));
    await tester.tap(find.byKey(const Key('who-filter-apply')));
    await tester.pumpAndSettle();

    // Match Any: all three rows have Sam or Ada.
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-c')), findsOneWidget);

    // Switch to Match All: only b (has both Sam and Ada) remains.
    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Match All'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('who-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsNothing);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-c')), findsNothing);

    // Clear resets to showing everything again.
    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('who-filter-clear')));
    await tester.tap(find.byKey(const Key('who-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-c')), findsOneWidget);
  });

  testWidgets('Export this view is a View actions item, not a toolbar or '
      'AppBar button', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );

    expect(find.byKey(const Key('nav-item-list-export')), findsNothing);
    expect(find.byKey(const Key('folders-export-views')), findsNothing);

    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    expect(find.text('Export this view…'), findsOneWidget);

    await tester.tap(find.byKey(const Key('views-menu-export')));
    // The export page keeps a progress indicator running, so no settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ItemListExportPage), findsOneWidget);
  });

  testWidgets('Who / What / Where filter funnels sit right after their own '
      'header label', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );

    Rect label(String column, String text) => tester.getRect(
      find.descendant(
        of: find.byKey(Key('sort-header-$column')),
        matching: find.text(text),
      ),
    );
    Rect funnel(String column) =>
        tester.getRect(find.byKey(Key('library-$column-filter-button')));

    final whoLabel = label('who', 'Who');
    final whatLabel = label('what', 'What');
    final whereLabel = label('where', 'Where');
    final commentLabel = label('comment', 'Comment');

    expect(funnel('who').left - whoLabel.right, lessThan(30));
    expect(funnel('who').right, lessThanOrEqualTo(whatLabel.left));
    expect(funnel('what').left - whatLabel.right, lessThan(30));
    expect(funnel('what').right, lessThanOrEqualTo(whereLabel.left));
    expect(funnel('where').left - whereLabel.right, lessThan(30));
    expect(funnel('where').right, lessThanOrEqualTo(commentLabel.left));
  });

  testWidgets('Where header filter, filters-active label and Clear filters', (
    tester,
  ) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(
                id: 'wa',
                itemId: 'a',
                dimension: 'where',
                value: 'Seattle',
              ),
            ],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(
                id: 'wb',
                itemId: 'b',
                dimension: 'where',
                value: 'Portland',
              ),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library-active-filters')), findsNothing);
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('library-clear-filters')))
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('library-where-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('where-filter-option-Seattle')));
    await tester.tap(find.byKey(const Key('where-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsNothing);
    expect(find.text('1 filter active'), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-clear-filters')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('library-active-filters')), findsNothing);
  });

  testWidgets('Who filter checklist and matching scope to Hidden when the '
      'Hide-column dropdown shows Hidden', (tester) async {
    final shown = fixtureItem(id: 'shown');
    final hidden = fixtureItem(id: 'hidden_sam');
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [shown, hidden],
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
            item: hidden,
            tags: [
              fixtureTag(
                id: 'w1',
                itemId: 'hidden_sam',
                dimension: 'who',
                value: 'Sam',
              ),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(ItemsListPage));
    ProviderScope.containerOf(ctx)
        .read(libraryTableControllerProvider)
        .setItemHiddenInView('hidden_sam', hidden: true);
    await tester.pumpAndSettle();

    // Default Both: checklist offers every name currently shown.
    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('who-filter-option-Visible Vic')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('who-filter-option-Sam')), findsOneWidget);
    await tester.tap(find.byKey(const Key('who-filter-cancel')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visible').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('who-filter-option-Visible Vic')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('who-filter-option-Sam')), findsNothing);
    await tester.tap(find.byKey(const Key('who-filter-cancel')));
    await tester.pumpAndSettle();

    // Switch Hide-column to Hidden — checklist now offers Sam only.
    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hidden').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-who-filter-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('who-filter-option-Sam')), findsOneWidget);
    expect(
      find.byKey(const Key('who-filter-option-Visible Vic')),
      findsNothing,
    );
  });

  testWidgets('shared source path group collapses and expands', (tester) async {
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
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a, b]));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byKey(const Key('item-row-a')), findsNothing);
    expect(find.byKey(const Key('item-row-b')), findsNothing);

    await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-source-a')), findsOneWidget);
    expect(find.byKey(const Key('item-source-b')), findsOneWidget);
    expect(find.text('a.jpg'), findsNothing);
    expect(find.text('b.jpg'), findsNothing);
  });

  testWidgets('Folders edit mode collapses and expands a folder', (
    tester,
  ) async {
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
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(item: a, tags: const []),
          'b': fixtureKnowledge(item: b, tags: const []),
        },
      ),
    );
    await tester.tap(find.byKey(const Key('folders-edit-toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsNothing);
    await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);

    final what = find.byKey(const Key('item-inline-what-add-field-a'));
    await tester.enterText(what, 'hike');
    await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsNothing);

    await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
    await tester.pumpAndSettle();
    expect(find.text('hike'), findsWidgets);
  });

  testWidgets(
    'nested date folders show sibling folders under expanded parent',
    (tester) async {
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
      await _pumpLibrary(tester, items: FakeItemsRepository(items: [a, b, c]));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('source-group-$root')), findsOneWidget);
      // Sibling folder headers/rows visible under auto-expanded parent.
      expect(
        find.byKey(const Key('source-group-$root/20260508')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('item-source-c')), findsOneWidget);
      expect(find.byKey(const Key('item-row-a')), findsNothing);

      await tester.tap(
        find.byKey(const Key('source-group-toggle-$root/20260508')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-row-a')), findsOneWidget);
      expect(find.byKey(const Key('item-row-b')), findsOneWidget);
      expect(find.byKey(const Key('item-source-a')), findsOneWidget);
    },
  );

  testWidgets('File column header is shown', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'f')]),
    );
    await tester.pumpAndSettle();
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Source'), findsNothing);
  });

  testWidgets('File column icon is photo or video by item type', (
    tester,
  ) async {
    final photo = fixtureItem(id: 'file_photo', type: ItemType.photo);
    final video = fixtureItem(id: 'file_video', type: ItemType.video);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [photo, video]),
    );
    await tester.pumpAndSettle();

    IconData iconOf(String id) {
      final button = tester.widget<IconButton>(
        find.byKey(Key('item-source-$id')),
      );
      return (button.icon as Icon).icon!;
    }

    expect(iconOf('file_photo'), Icons.image_outlined);
    expect(iconOf('file_video'), Icons.videocam_outlined);
  });

  testWidgets('sort header reorders by who', (tester) async {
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
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(id: 'wa', itemId: 'a', dimension: 'who', value: 'Zoe'),
            ],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(id: 'wb', itemId: 'b', dimension: 'who', value: 'Ann'),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sort-header-who')));
    await tester.pumpAndSettle();

    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('item-row-'),
    );
    expect(rows, findsNWidgets(2));
    // First visible row after asc sort should be Ann (b).
    final firstRow = tester.widgetList(rows).first;
    expect((firstRow.key! as ValueKey<String>).value, 'item-row-b');
  });

  testWidgets('sort header cycles to none on third click', (tester) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
        items: [a, b],
        knowledgeByItemId: {
          'a': fixtureKnowledge(
            item: a,
            tags: [
              fixtureTag(id: 'wa', itemId: 'a', dimension: 'who', value: 'Zoe'),
            ],
          ),
          'b': fixtureKnowledge(
            item: b,
            tags: [
              fixtureTag(id: 'wb', itemId: 'b', dimension: 'who', value: 'Ann'),
            ],
          ),
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    final header = find.byKey(const Key('sort-header-who'));
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_upward), findsWidgets);
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_downward), findsWidgets);
    await tester.tap(header);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_upward), findsNothing);
    expect(find.byIcon(Icons.arrow_downward), findsNothing);
  });

  testWidgets('comment column renders item-level comments', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final item = fixtureItem(
      id: 'item_c',
      processingStatus: ProcessingStatus.tagged,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ..._sessionOverrides(
            items: FakeItemsRepository(
              items: [item],
              knowledgeByItemId: {item.id: fixtureKnowledge(item: item)},
            ),
          ),
          commentsRepositoryProvider.overrideWithValue(
            FakeCommentsRepository(
              comments: [
                fixtureComment(id: 'c1', itemId: 'item_c', body: 'beach trip'),
              ],
            ),
          ),
        ],
        child: const TagKinDesktopApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sort-header-comment')), findsOneWidget);
    expect(find.byKey(const Key('item-comment-item_c')), findsOneWidget);
    expect(find.text('beach trip'), findsOneWidget);
  });

  testWidgets('foreign item id surfaces not-found without leaking data (R10)', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          itemsRepositoryProvider.overrideWithValue(
            FakeItemsRepository(
              getItemError: ApiException(statusCode: 404, message: 'Not found'),
            ),
          ),
          jobsRepositoryProvider.overrideWithValue(
            FakeJobsRepository(itemId: 'foreign-id'),
          ),
          usageRepositoryProvider.overrideWithValue(FakeUsageRepository()),
        ],
        child: const MaterialApp(home: ItemDetailPage(itemId: 'foreign-id')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-detail-not-found')), findsOneWidget);
    expect(find.textContaining('foreign-id'), findsNothing);
    expect(find.byKey(const Key('item-detail')), findsNothing);
  });

  testWidgets('account A fixture is not shown under account B session (R10)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Second fake account only sees its own empty library — never A's items.
    await tester.pumpWidget(
      ProviderScope(
        overrides: _sessionOverrides(
          items: FakeItemsRepository(),
          accountId: 'acc_b',
          token: 'tok-b',
        ),
        child: const TagKinDesktopApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('items-empty')), findsOneWidget);
    expect(find.byKey(const Key('item-row-item_a')), findsNothing);
    expect(find.text('acc_b@example.com'), findsOneWidget);
  });

  testWidgets('list error shows retry', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _sessionOverrides(
          items: FakeItemsRepository(
            listError: ApiException(statusCode: 500, message: 'boom'),
          ),
        ),
        child: const MaterialApp(
          home: AuthShell(signedInHome: ItemsListPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('items-error')), findsOneWidget);
    expect(find.byKey(const Key('items-retry')), findsOneWidget);
  });

  testWidgets('list hide toggle hides an item immediately, no confirm dialog', (
    tester,
  ) async {
    final item = fixtureItem(id: 'item_list_hide');
    final items = FakeItemsRepository(items: [item]);
    final jobs = FakeJobsRepository(itemId: 'item_list_hide', item: item);
    await _pumpLibrary(tester, items: items, jobs: jobs);
    expect(find.byKey(const Key('item-row-item_list_hide')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('item-list-hide-item_list_hide')),
    );
    await tester.tap(find.byKey(const Key('item-list-hide-item_list_hide')));
    await tester.pumpAndSettle();

    // Non-destructive: no two-step Sure? confirm.
    expect(find.text('Sure?'), findsNothing);
    expect(items.setItemHiddenCalls, isEmpty);
    // Both is the default: the row stays, marked hidden.
    expect(find.byKey(const Key('item-row-item_list_hide')), findsOneWidget);
    expect(find.byTooltip('Unhide item'), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visible').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-item_list_hide')), findsNothing);

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Both').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-item_list_hide')), findsOneWidget);
    expect(
      find.byKey(const Key('item-list-hide-item_list_hide')),
      findsOneWidget,
    );
  });

  testWidgets('remove folder confirms and soft-deletes subtree items', (
    tester,
  ) async {
    const shared = '/albums/remove_me';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      sourceRef: 'file://$shared/nested/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final keep = fixtureItem(
      id: 'keep',
      sourceRef: 'file:///other_root/c.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(items: [a, b, keep]);
    final jobs = FakeJobsRepository(onDelete: items.removeItem);
    await _pumpLibrary(tester, items: items, jobs: jobs);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('source-group-remove-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-remove-$shared')));
    await tester.pump();
    expect(find.text('Sure?'), findsOneWidget);
    expect(find.text('Remove folder?'), findsNothing);
    await tester.tap(
      find.byKey(const Key('source-group-remove-confirm-$shared')),
    );
    await tester.pump(); // enqueue + snackbar
    expect(find.byKey(const Key('folder-remove-started')), findsOneWidget);
    await tester.pumpAndSettle();

    expect(jobs.deletedItemIds.toSet(), {'a', 'b'});
    expect(find.byKey(const Key('source-group-$shared')), findsNothing);
    expect(find.byKey(const Key('item-row-keep')), findsOneWidget);
  });

  testWidgets('the Folders Remove folder button records no undo step', (
    tester,
  ) async {
    const shared = '/albums/remove_undo';
    final a = fixtureItem(
      id: 'undo_a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'undo_b',
      sourceRef: 'file://$shared/nested/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(items: [a, b]);
    final jobs = FakeJobsRepository(onDelete: items.removeItem);
    await _pumpLibrary(tester, items: items, jobs: jobs);
    final undo = ProviderScope.containerOf(
      tester.element(find.byType(ItemsListPage)),
    ).read(foldersUndoProvider);

    await tester.ensureVisible(
      find.byKey(const Key('source-group-remove-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-remove-$shared')));
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('source-group-remove-confirm-$shared')),
    );
    await tester.pumpAndSettle();

    expect(jobs.deletedItemIds.toSet(), {'undo_a', 'undo_b'});
    expect(undo.stack.undoDepth, 0);
    expect(find.byKey(const Key('undo-depth')), findsNothing);
  });

  testWidgets('Add from folder records no undo step', (tester) async {
    final items = FakeItemsRepository(
      items: [
        fixtureItem(
          id: 'owned_1',
          sourceRef: 'file:///albums/Owned/1.jpg',
          processingStatus: ProcessingStatus.tagged,
        ),
      ],
    );
    final jobs = FakeJobsRepository();
    await _pumpLibrary(
      tester,
      items: items,
      jobs: jobs,
      extraOverrides: [
        folderPickerProvider.overrideWithValue(() async => '/albums/fresh'),
        folderIngestQueueProvider.overrideWith((ref) {
          return FolderIngestQueue(
            itemsRepository: items,
            jobsRepository: jobs,
            isUsageBlocked: () => false,
            enumerateFolder: (_) async => const [],
            contentHasher: (path) async => 'hash-$path',
            perceptualHasher: (path) async => null,
            physicalMemoryBytes: () async => 16 * 1024 * 1024 * 1024,
          );
        }),
      ],
    );
    final undo = ProviderScope.containerOf(
      tester.element(find.byType(ItemsListPage)),
    ).read(foldersUndoProvider);

    await tester.tap(find.byKey(const Key('add-from-folder')));
    await tester.pumpAndSettle();

    expect(undo.stack.undoDepth, 0);
    expect(find.byKey(const Key('undo-depth')), findsNothing);
  });

  testWidgets('hide folder drops the subtree without flipping item flags', (
    tester,
  ) async {
    const shared = '/albums/hide_me';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'b',
      sourceRef: 'file://$shared/nested/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final keep = fixtureItem(
      id: 'keep',
      sourceRef: 'file:///other_root/c.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(items: [a, b, keep]);
    await _pumpLibrary(tester, items: items);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('source-group-hide-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-hide-$shared')));
    await tester.pumpAndSettle();

    expect(find.text('Sure?'), findsNothing);
    expect(items.setItemHiddenCalls, isEmpty);
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byTooltip('Unhide folder'), findsOneWidget);
    expect(find.byKey(const Key('item-row-keep')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visible').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsNothing);
    expect(find.byKey(const Key('item-row-keep')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hidden').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('source-group-hide-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-hide-$shared')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-hidden-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visible').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byKey(const Key('item-row-keep')), findsOneWidget);
  });

  testWidgets('hide folder from All mints View01; All restores the folder', (
    tester,
  ) async {
    const shared = '/albums/view_hide';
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
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a, b]));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('source-group-hide-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-hide-$shared')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byTooltip('Unhide folder'), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    expect(find.text('View01'), findsWidgets);

    await tester.tap(find.byKey(const Key('views-menu-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View01').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byTooltip('Unhide folder'), findsOneWidget);

    final ctx = tester.element(find.byType(ItemsListPage));
    final cols = ProviderScope.containerOf(
      ctx,
    ).read(collectionsControllerProvider);
    expect(cols.dirty, isFalse);
    expect(cols.views.single.name, 'View01');
    expect(cols.views.single.filters.hiddenFolders, [shared]);
    expect(find.text('All*'), findsNothing);
  });

  testWidgets(
    'Views menu All writes currentViewId null; collection stays clean',
    (tester) async {
      final store = MemoryCollectionsStore();
      final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
      await _pumpLibrary(
        tester,
        items: FakeItemsRepository(items: [a]),
        extraOverrides: [collectionsStoreProvider.overrideWithValue(store)],
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('library-view-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('views-menu-save-as')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('view-name-field')),
        'View01',
      );
      await tester.tap(find.byKey(const Key('view-name-confirm')));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(ItemsListPage));
      final cols = ProviderScope.containerOf(
        ctx,
      ).read(collectionsControllerProvider);
      expect(cols.dirty, isFalse);
      expect(cols.current.currentViewId, isNotNull);
      expect((await store.load()).collections.single.currentViewId, isNotNull);

      await tester.tap(find.byKey(const Key('library-views-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('views-menu-all')));
      await tester.pumpAndSettle();

      expect(cols.dirty, isFalse);
      expect(cols.current.currentViewId, isNull);
      expect(find.text('All*'), findsNothing);
      final disk = await store.load();
      expect(disk.collections.single.currentViewId, isNull);
      expect(disk.collections.single.views.single.name, 'View01');
    },
  );

  testWidgets('Hide item on View01 stars it; All still shows the item', (
    tester,
  ) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    final items = FakeItemsRepository(items: [a, b]);
    await _pumpLibrary(tester, items: items);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-save-as')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('view-name-field')), 'View01');
    await tester.tap(find.byKey(const Key('view-name-confirm')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-list-hide-a')));
    await tester.tap(find.byKey(const Key('item-list-hide-a')));
    await tester.pumpAndSettle();
    expect(items.setItemHiddenCalls, isEmpty);
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byTooltip('Unhide item'), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.text('View01*'), findsWidgets);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('view-dirty-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('view-dirty-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.text('All*'), findsNothing);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View01').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byTooltip('Unhide item'), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.text('View01*'), findsNothing);
  });

  testWidgets(
    'Save as and Rename refuse a name already used on this collection',
    (tester) async {
      final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
      await _pumpLibrary(tester, items: FakeItemsRepository(items: [a]));
      await tester.pumpAndSettle();

      Future<void> saveAs(String name) async {
        await tester.tap(find.byKey(const Key('library-view-actions')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('views-menu-save-as')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('view-name-field')), name);
        await tester.tap(find.byKey(const Key('view-name-confirm')));
        await tester.pumpAndSettle();
      }

      await saveAs('Ada');
      expect(find.byKey(const Key('view-name-dialog')), findsNothing);

      await saveAs('ada');
      expect(find.byKey(const Key('view-name-dialog')), findsOneWidget);
      expect(
        find.text('A view with this name already exists.'),
        findsOneWidget,
      );

      await tester.enterText(find.byKey(const Key('view-name-field')), 'All');
      await tester.tap(find.byKey(const Key('view-name-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('view-name-dialog')), findsOneWidget);
      expect(
        find.text('A view with this name already exists.'),
        findsOneWidget,
      );

      await tester.enterText(find.byKey(const Key('view-name-field')), 'Sam');
      await tester.tap(find.byKey(const Key('view-name-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('view-name-dialog')), findsNothing);

      final cols = ProviderScope.containerOf(
        tester.element(find.byType(TagKinDesktopApp)),
      ).read(collectionsControllerProvider);
      expect(cols.views.map((v) => v.name), ['Ada', 'Sam']);

      // Rename acts on the current view (Sam), from the actions menu.
      await tester.tap(find.byKey(const Key('library-view-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('views-menu-rename')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('view-name-field')), 'Ada');
      await tester.tap(find.byKey(const Key('view-name-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('view-name-dialog')), findsOneWidget);
      expect(cols.views.map((v) => v.name), ['Ada', 'Sam']);

      await tester.enterText(find.byKey(const Key('view-name-field')), 'Sam');
      await tester.tap(find.byKey(const Key('view-name-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('view-name-dialog')), findsNothing);
      expect(cols.views.map((v) => v.name), ['Ada', 'Sam']);
    },
  );

  testWidgets('Hide item on All undoes back to All', (tester) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a]));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-list-hide-a')));
    await tester.tap(find.byKey(const Key('item-list-hide-a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byTooltip('Unhide item'), findsOneWidget);

    final cols = ProviderScope.containerOf(
      tester.element(find.byType(TagKinDesktopApp)),
    ).read(collectionsControllerProvider);
    expect(cols.views, hasLength(1));

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(cols.views, isEmpty);
    expect(cols.current.currentViewId, isNull);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byTooltip('Unhide item'), findsOneWidget);
    expect(cols.views, hasLength(1));
  });

  testWidgets('File Save persists a dirty named view without collection *', (
    tester,
  ) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a, b]));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-save-as')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('view-name-field')), 'View01');
    await tester.tap(find.byKey(const Key('view-name-confirm')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('item-list-hide-a')));
    await tester.tap(find.byKey(const Key('item-list-hide-a')));
    await tester.pumpAndSettle();
    expect(find.text('View01*'), findsWidgets);

    final ctx = tester.element(find.byType(ItemsListPage));
    final container = ProviderScope.containerOf(ctx);
    expect(container.read(activeViewDirtyProvider), isTrue);
    expect(container.read(collectionsControllerProvider).dirty, isFalse);

    container
        .read(collectionMenuRequestProvider.notifier)
        .state = const CollectionMenuRequest(
      command: CollectionMenuCommand.save,
      nonce: 1,
    );
    await tester.pumpAndSettle();

    final table = container.read(libraryTableControllerProvider);
    final cols = container.read(collectionsControllerProvider);
    expect(table.isActiveViewModified, isFalse);
    expect(container.read(activeViewDirtyProvider), isFalse);
    expect(cols.dirty, isFalse);
    expect(cols.views.single.filters.hiddenItemIds, ['a']);
    expect(find.text('View01*'), findsNothing);
  });

  testWidgets('File Save on All does not mint a view', (tester) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a]));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(ItemsListPage));
    final container = ProviderScope.containerOf(ctx);
    expect(container.read(libraryTableControllerProvider).activeViewId, isNull);
    expect(container.read(collectionsControllerProvider).views, isEmpty);

    container
        .read(collectionMenuRequestProvider.notifier)
        .state = const CollectionMenuRequest(
      command: CollectionMenuCommand.save,
      nonce: 1,
    );
    await tester.pumpAndSettle();

    expect(container.read(libraryTableControllerProvider).activeViewId, isNull);
    expect(container.read(collectionsControllerProvider).views, isEmpty);
  });

  testWidgets('library reload on All does not mint a view', (tester) async {
    const shared = '/albums/view_reload';
    final a = fixtureItem(
      id: 'a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a]));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(ItemsListPage));
    final container = ProviderScope.containerOf(ctx);
    final table = container.read(libraryTableControllerProvider);
    final cols = container.read(collectionsControllerProvider);
    expect(table.activeViewId, isNull);
    expect(cols.views, isEmpty);

    await table.load();
    await tester.pump();
    await tester.pump();
    expect(table.activeViewId, isNull);
    expect(cols.views, isEmpty);
    expect(table.isActiveViewModified, isFalse);
    expect(find.text('All*'), findsNothing);
  });

  testWidgets('remove folder shows in-progress banner until deletes finish', (
    tester,
  ) async {
    const shared = '/albums/slow_remove';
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
    final jobs = FakeJobsRepository(onDelete: items.removeItem)
      ..deleteDelay = const Duration(milliseconds: 40);
    await _pumpLibrary(tester, items: items, jobs: jobs);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('source-group-remove-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-remove-$shared')));
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('source-group-remove-confirm-$shared')),
    );
    await tester.pump();

    expect(find.text('Removing 1 folder…'), findsOneWidget);
    expect(
      find.byKey(const Key('folder-ingest-status-banner')),
      findsOneWidget,
    );

    // Idle remove control replaced by spinner while active.
    expect(find.byKey(const Key('source-group-remove-$shared')), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    await tester.pumpAndSettle();
    expect(jobs.deletedItemIds.toSet(), {'a', 'b'});
    expect(find.text('Folder remove finished'), findsOneWidget);

    final ctx = tester.element(find.byType(ItemsListPage));
    final cols = ProviderScope.containerOf(
      ctx,
    ).read(collectionsControllerProvider);
    expect(cols.views, isEmpty);
    expect(find.text('All*'), findsNothing);
  });

  testWidgets('folder Retry is hidden when no items are failed', (
    tester,
  ) async {
    const shared = '/albums/all_ok';
    final a = fixtureItem(
      id: 'ok_a',
      sourceRef: 'file://$shared/a.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'ok_b',
      sourceRef: 'file://$shared/b.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    await _pumpLibrary(tester, items: FakeItemsRepository(items: [a, b]));
    expect(find.byKey(const Key('source-group-$shared')), findsOneWidget);
    expect(find.byKey(const Key('source-group-retry-$shared')), findsNothing);
  });

  testWidgets('folder Retry re-analyzes failed photos in that folder', (
    tester,
  ) async {
    const shared = '/albums/retry_leaf';
    final tagged = fixtureItem(
      id: 'leaf_ok',
      sourceRef: 'file://$shared/ok.jpg',
      analysisRef: 'ref_ok',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.tagged,
    );
    final failed = fixtureItem(
      id: 'leaf_fail',
      sourceRef: 'file://$shared/fail.jpg',
      analysisRef: 'ref_fail',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.failed,
      processingError: 'provider boom',
    );
    final items = FakeItemsRepository(items: [tagged, failed]);
    final jobs = FakeJobsRepository(
      libraryItems: items,
      onAnalyzed: items.replaceItem,
    );
    await _pumpLibrary(tester, items: items, jobs: jobs);

    expect(find.byKey(const Key('source-group-retry-$shared')), findsOneWidget);
    final retryTooltip = tester.widget<Tooltip>(
      find.ancestor(
        of: find.byKey(const Key('source-group-retry-$shared')),
        matching: find.byType(Tooltip),
      ),
    );
    expect(retryTooltip.message, 'provider boom');
    await tester.ensureVisible(
      find.byKey(const Key('source-group-retry-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-retry-$shared')));
    await tester.pumpAndSettle();

    expect(jobs.analyzedItemIds, ['leaf_fail']);
    expect(find.byKey(const Key('folder-retry-done')), findsOneWidget);
    expect(find.byKey(const Key('processing-status-failed')), findsNothing);
    expect(find.byKey(const Key('source-group-retry-$shared')), findsNothing);
  });

  testWidgets(
    'folder Retry re-analyzes a failed photo and skips a refused photo with a ready ref',
    (tester) async {
      const shared = '/albums/retry_refused';
      final failed = fixtureItem(
        id: 'retry_fail',
        sourceRef: 'file://$shared/fail.jpg',
        analysisRef: 'ref_fail',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.failed,
      );
      final refused = fixtureItem(
        id: 'retry_refused',
        sourceRef: 'file://$shared/refused.jpg',
        analysisRef: 'ref_refused',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.refused,
      );
      final items = FakeItemsRepository(items: [failed, refused]);
      final jobs = FakeJobsRepository(
        libraryItems: items,
        onAnalyzed: items.replaceItem,
      );
      await _pumpLibrary(tester, items: items, jobs: jobs);

      await tester.ensureVisible(
        find.byKey(const Key('source-group-retry-$shared')),
      );
      await tester.tap(find.byKey(const Key('source-group-retry-$shared')));
      await tester.pumpAndSettle();

      expect(jobs.analyzedItemIds, ['retry_fail']);
    },
  );

  testWidgets('folder Retry re-analyzes a failed video in that folder', (
    tester,
  ) async {
    const shared = '/albums/retry_video';
    final tagged = fixtureItem(
      id: 'leaf_vid_ok',
      type: ItemType.video,
      sourceRef: 'file://$shared/ok.mp4',
      analysisRef: 'ref_ok',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.tagged,
    );
    final failed = fixtureItem(
      id: 'leaf_vid_fail',
      type: ItemType.video,
      sourceRef: 'file://$shared/clip.mp4',
      analysisRef: 'ref_vid',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.failed,
    );
    final items = FakeItemsRepository(items: [tagged, failed]);
    final jobs = FakeJobsRepository(
      libraryItems: items,
      onAnalyzed: items.replaceItem,
    );
    await _pumpLibrary(tester, items: items, jobs: jobs);

    expect(find.byKey(const Key('source-group-retry-$shared')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('source-group-retry-$shared')),
    );
    await tester.tap(find.byKey(const Key('source-group-retry-$shared')));
    await tester.pumpAndSettle();

    expect(jobs.analyzedItemIds, ['leaf_vid_fail']);
    expect(find.byKey(const Key('processing-status-failed')), findsNothing);
  });

  testWidgets('parent folder Retry re-analyzes all nested failed photos', (
    tester,
  ) async {
    const parent = '/albums/Trip';
    final a = fixtureItem(
      id: 'trip_a',
      sourceRef: 'file://$parent/day1/a.jpg',
      analysisRef: 'ref_a',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.tagged,
    );
    final b = fixtureItem(
      id: 'trip_b',
      sourceRef: 'file://$parent/day2/b.jpg',
      analysisRef: 'ref_b',
      analysisRefState: AnalysisRefState.ready,
      processingStatus: ProcessingStatus.failed,
    );
    final items = FakeItemsRepository(items: [a, b]);
    final jobs = FakeJobsRepository(
      libraryItems: items,
      onAnalyzed: items.replaceItem,
    );
    await _pumpLibrary(tester, items: items, jobs: jobs);

    expect(find.byKey(const Key('source-group-retry-$parent')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('source-group-retry-$parent')),
    );
    await tester.tap(find.byKey(const Key('source-group-retry-$parent')));
    await tester.pumpAndSettle();

    expect(jobs.analyzedItemIds, ['trip_b']);
    expect(find.byKey(const Key('processing-status-failed')), findsNothing);
  });

  testWidgets(
    'folder Retry flips each failed row to tagged as that analyze finishes',
    (tester) async {
      const shared = '/albums/retry_live';
      final a = fixtureItem(
        id: 'live_a',
        sourceRef: 'file://$shared/a.jpg',
        analysisRef: 'ref_a',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.failed,
      );
      final b = fixtureItem(
        id: 'live_b',
        sourceRef: 'file://$shared/b.jpg',
        analysisRef: 'ref_b',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.failed,
      );
      final items = FakeItemsRepository(items: [a, b]);
      final jobs = FakeJobsRepository(
        libraryItems: items,
        onAnalyzed: items.replaceItem,
        analyzeDelay: const Duration(milliseconds: 40),
      );
      await _pumpLibrary(tester, items: items, jobs: jobs);

      await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-row-live_a')), findsOneWidget);
      expect(find.byKey(const Key('item-row-live_b')), findsOneWidget);
      expect(
        find.byKey(const Key('processing-status-failed')),
        findsNWidgets(2),
      );

      await tester.ensureVisible(
        find.byKey(const Key('source-group-retry-$shared')),
      );
      await tester.tap(find.byKey(const Key('source-group-retry-$shared')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('processing-status-tagged')), findsOneWidget);
      expect(find.byKey(const Key('processing-status-failed')), findsOneWidget);

      await tester.pumpAndSettle();
      expect(jobs.analyzedItemIds, ['live_a', 'live_b']);
      expect(find.byKey(const Key('processing-status-failed')), findsNothing);
      expect(
        find.byKey(const Key('processing-status-tagged')),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    'folder Retry credit reject shows banner and snackbar without retrying',
    (tester) async {
      const shared = '/albums/retry_credits';
      final tagged = fixtureItem(
        id: 'credit_ok',
        sourceRef: 'file://$shared/ok.jpg',
        analysisRef: 'ref_ok',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.tagged,
      );
      final failed = fixtureItem(
        id: 'credit_fail',
        sourceRef: 'file://$shared/fail.jpg',
        analysisRef: 'ref_fail',
        analysisRefState: AnalysisRefState.ready,
        processingStatus: ProcessingStatus.failed,
      );
      final items = FakeItemsRepository(items: [tagged, failed]);
      final jobs = FakeJobsRepository(
        libraryItems: items,
        analyzeError: ApiException(
          statusCode: 409,
          code: 'insufficientCredits',
          message: 'Not enough credits for this analysis',
        ),
      );
      await _pumpLibrary(
        tester,
        items: items,
        jobs: jobs,
        usage: FakeUsageRepository(
          summary: fixtureUsageSummary(
            creditAdmission: true,
            remainingCredits: 40,
            lowCreditWarning: true,
          ),
        ),
      );

      await tester.ensureVisible(
        find.byKey(const Key('source-group-retry-$shared')),
      );
      await tester.tap(find.byKey(const Key('source-group-retry-$shared')));
      await tester.pumpAndSettle();

      expect(jobs.analyzeCallCount, 1);
      expect(find.byKey(const Key('folder-retry-credits')), findsOneWidget);
      expect(find.text('Not enough credits for this analysis'), findsWidgets);
      expect(
        find.byKey(const Key('usage-banner-insufficient-credits')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('folder-retry-done')), findsNothing);
    },
  );

  testWidgets(
    'folder ingest continue flips each pending row to tagged as analyze finishes',
    (tester) async {
      const shared = '/albums/live_ingest';
      final a = fixtureItem(
        id: 'ing_a',
        sourceRef: 'file://$shared/a.jpg',
        processingStatus: ProcessingStatus.pending,
      );
      final b = fixtureItem(
        id: 'ing_b',
        sourceRef: 'file://$shared/b.jpg',
        processingStatus: ProcessingStatus.pending,
      );
      final items = FakeItemsRepository(items: [a, b]);
      final jobs = FakeJobsRepository(
        libraryItems: items,
        onAnalyzed: items.replaceItem,
        analyzeDelay: const Duration(milliseconds: 40),
      );

      final table = LibraryTableController(
        itemsRepository: items,
        commentsRepository: FakeCommentsRepository(),
        knowledgeConcurrency: 1,
      );

      await _pumpLibrary(
        tester,
        items: items,
        jobs: jobs,
        extraOverrides: [
          libraryTableControllerProvider.overrideWith((ref) => table),
          folderIngestQueueProvider.overrideWith((ref) {
            return _continueQueue(
              items: items,
              jobs: jobs,
              onItemUpdated: table.adoptItem,
            );
          }),
        ],
      );

      await tester.tap(find.byKey(const Key('source-group-toggle-$shared')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-row-ing_a')), findsOneWidget);
      expect(find.byKey(const Key('item-row-ing_b')), findsOneWidget);
      expect(
        find.byKey(const Key('processing-status-pending')),
        findsNWidgets(2),
      );

      final ctx = tester.element(find.byType(ItemsListPage));
      final queue = ProviderScope.containerOf(
        ctx,
      ).read(folderIngestQueueProvider);
      await queue.restoreIncompleteFromLibrary();
      expect(queue.jobs, isNotEmpty);
      expect(queue.jobs.single.continueExistingOnly, isTrue);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        table.allRows
            .where((r) => r.item.processingStatus == ProcessingStatus.tagged)
            .length,
        1,
      );
      expect(queue.hasActiveJobs, isTrue);
      expect(find.byKey(const Key('processing-status-tagged')), findsOneWidget);
      expect(
        find.byKey(const Key('processing-status-pending')),
        findsOneWidget,
      );

      await tester.pumpAndSettle();
      expect(jobs.analyzedItemIds, ['ing_a', 'ing_b']);
      expect(find.byKey(const Key('processing-status-pending')), findsNothing);
      expect(
        find.byKey(const Key('processing-status-tagged')),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    'Add from folder prompts when leaf is owned; Cancel leaves ownership',
    (tester) async {
      final owned = fixtureItem(
        id: 'owned_1',
        sourceRef: 'file:///albums/Owned/1.jpg',
        processingStatus: ProcessingStatus.tagged,
      );
      final items = FakeItemsRepository(items: [owned]);
      final jobs = FakeJobsRepository();
      final store = MemoryCollectionsStore(
        const CollectionsFile(
          collections: [
            Collection(
              id: 'c-other',
              name: 'Vacation',
              leafFolders: ['/albums/Owned'],
            ),
            Collection(id: 'c-open', name: 'Trip', leafFolders: []),
          ],
          currentCollectionId: 'c-open',
        ),
      );

      await _pumpLibrary(
        tester,
        items: items,
        jobs: jobs,
        extraOverrides: [
          collectionsStoreProvider.overrideWithValue(store),
          folderPickerProvider.overrideWithValue(() async => '/albums/Owned'),
          folderIngestQueueProvider.overrideWith((ref) {
            return FolderIngestQueue(
              itemsRepository: items,
              jobsRepository: jobs,
              isUsageBlocked: () => false,
              enumerateFolder: (_) async => const [],
              contentHasher: (path) async => 'hash-$path',
              perceptualHasher: (path) async => null,
              physicalMemoryBytes: () async => 16 * 1024 * 1024 * 1024,
              currentCollectionId: () {
                final cols = ref.read(collectionsControllerProvider);
                return cols.sessionReady ? cols.current.id : null;
              },
              onLibraryMembershipPublish:
                  (
                    folderPath, {
                    collectionId,
                    claimFromOtherCollections = const {},
                  }) async {
                    await publishCollectionMembershipFromLibrary(
                      items: items,
                      cols: ref.read(collectionsControllerProvider),
                      table: ref.read(libraryTableControllerProvider),
                      claimUnderFolder: folderPath,
                      claimForCollectionId: collectionId,
                      stealFolders: claimFromOtherCollections,
                    );
                  },
            );
          }),
        ],
      );

      await tester.tap(find.byKey(const Key('add-from-folder')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('collection-folder-claim-dialog')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('collection-folder-claim-cancel')));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(ItemsListPage));
      final cols = ProviderScope.containerOf(
        ctx,
      ).read(collectionsControllerProvider);
      expect(cols.ownerCollectionId('/albums/Owned'), 'c-other');
      expect(cols.current.leafFolders, isNot(contains('/albums/Owned')));
      final queue = ProviderScope.containerOf(
        ctx,
      ).read(folderIngestQueueProvider);
      expect(queue.jobs, isNotEmpty);
      expect(queue.jobs.last.claimFromOtherCollections, isEmpty);
    },
  );

  testWidgets('Add from folder Move here steals the owned leaf', (
    tester,
  ) async {
    final owned = fixtureItem(
      id: 'owned_1',
      sourceRef: 'file:///albums/Owned/1.jpg',
      processingStatus: ProcessingStatus.tagged,
    );
    final items = FakeItemsRepository(items: [owned]);
    final jobs = FakeJobsRepository();
    final store = MemoryCollectionsStore(
      const CollectionsFile(
        collections: [
          Collection(
            id: 'c-other',
            name: 'Vacation',
            leafFolders: ['/albums/Owned'],
          ),
          Collection(id: 'c-open', name: 'Trip', leafFolders: []),
        ],
        currentCollectionId: 'c-open',
      ),
    );

    await _pumpLibrary(
      tester,
      items: items,
      jobs: jobs,
      extraOverrides: [
        collectionsStoreProvider.overrideWithValue(store),
        folderPickerProvider.overrideWithValue(() async => '/albums/Owned'),
        folderIngestQueueProvider.overrideWith((ref) {
          return FolderIngestQueue(
            itemsRepository: items,
            jobsRepository: jobs,
            isUsageBlocked: () => false,
            enumerateFolder: (_) async => const [],
            contentHasher: (path) async => 'hash-$path',
            perceptualHasher: (path) async => null,
            physicalMemoryBytes: () async => 16 * 1024 * 1024 * 1024,
            currentCollectionId: () {
              final cols = ref.read(collectionsControllerProvider);
              return cols.sessionReady ? cols.current.id : null;
            },
            onLibraryMembershipPublish:
                (
                  folderPath, {
                  collectionId,
                  claimFromOtherCollections = const {},
                }) async {
                  await publishCollectionMembershipFromLibrary(
                    items: items,
                    cols: ref.read(collectionsControllerProvider),
                    table: ref.read(libraryTableControllerProvider),
                    claimUnderFolder: folderPath,
                    claimForCollectionId: collectionId,
                    stealFolders: claimFromOtherCollections,
                  );
                },
          );
        }),
      ],
    );

    await tester.tap(find.byKey(const Key('add-from-folder')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('collection-folder-claim-move')));
    await tester.pumpAndSettle();

    final ctx = tester.element(find.byType(ItemsListPage));
    final cols = ProviderScope.containerOf(
      ctx,
    ).read(collectionsControllerProvider);
    expect(cols.ownerCollectionId('/albums/Owned'), 'c-open');
    expect(
      cols.catalog.collections.firstWhere((c) => c.id == 'c-other').leafFolders,
      isEmpty,
    );
  });

  testWidgets('Views menu save / load / All / update / delete', (tester) async {
    final a = fixtureItem(id: 'a', processingStatus: ProcessingStatus.tagged);
    final b = fixtureItem(id: 'b', processingStatus: ProcessingStatus.tagged);
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(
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
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('library-filter')), 'Ada');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-a')), findsNothing);

    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-save-as')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('view-name-field')),
      'Ada only',
    );
    await tester.tap(find.byKey(const Key('view-name-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Ada only'), findsWidgets);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ada only'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    expect(find.byKey(const Key('item-row-a')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('library-filter')))
          .controller
          ?.text,
      'Ada',
    );

    await tester.enterText(find.byKey(const Key('library-filter')), 'Sam');
    await tester.pumpAndSettle();
    expect(find.text('Ada only*'), findsWidgets);

    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-update')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ada only'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsNothing);

    // Delete acts on the current view and returns to All.
    expect(find.byKey(const Key('item-row-b')), findsNothing);
    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('view-delete-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-row-a')), findsOneWidget);
    expect(find.byKey(const Key('item-row-b')), findsOneWidget);
    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Ada only'), findsNothing);
  });

  Future<void> saveViewAs(
    WidgetTester tester,
    String filterText,
    String name,
  ) async {
    await tester.enterText(find.byKey(const Key('library-filter')), filterText);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('views-menu-save-as')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('view-name-field')), name);
    await tester.tap(find.byKey(const Key('view-name-confirm')));
    await tester.pumpAndSettle();
  }

  testWidgets('Views selector lists All first, then every view A-Z, uncapped', (
    tester,
  ) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    final names = [
      'beta',
      'Alpha',
      'charlie',
      for (var i = 1; i <= 10; i++) 'Zed$i',
    ];
    for (var i = 0; i < names.length; i++) {
      await saveViewAs(tester, 'q$i', names[i]);
    }
    final cols = ProviderScope.containerOf(
      tester.element(find.byType(TagKinDesktopApp)),
    ).read(collectionsControllerProvider);

    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();

    final rows = tester
        .widgetList<MenuItemButton>(
          find.byWidgetPredicate(
            (w) =>
                w is MenuItemButton &&
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('views-menu-'),
          ),
        )
        .map((w) => (w.key! as ValueKey<String>).value)
        .toList();
    // All first, then one row per saved view (more than the old cap of 10).
    expect(rows.first, 'views-menu-all');
    expect(rows.length, 1 + cols.views.length);
    expect(cols.views.length, greaterThan(10));
    expect(
      cols.views.map((v) => v.name).toList(),
      [...cols.views.map((v) => v.name)]..sort(
        (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
      ),
    );
    for (final v in cols.views) {
      expect(find.byKey(Key('views-menu-view-${v.id}')), findsOneWidget);
    }
    // The popup stays a bounded, scrollable height however many views exist.
    final viewport = find
        .ancestor(
          of: find.byKey(const Key('views-menu-all')),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    expect(tester.getSize(viewport).height, lessThanOrEqualTo(360));
  });

  testWidgets('Views selector checks the current view and has no Manage views '
      'or recent wording', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('views-menu-check-all')), findsOneWidget);
    expect(find.text('Manage views…'), findsNothing);
    expect(find.byKey(const Key('views-menu-manage')), findsNothing);
    expect(find.textContaining('ecent'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await saveViewAs(tester, 'one', 'Alpha');
    await saveViewAs(tester, 'two', 'Beta');
    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
    final checks = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('views-menu-check-'),
    );
    expect(checks, findsOneWidget);
    expect(find.byKey(const Key('views-menu-check-all')), findsNothing);
  });

  testWidgets('View actions menu holds the actions; Rename / Delete are '
      'disabled on All', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();

    for (final key in [
      'views-menu-save-as',
      'views-menu-update',
      'views-menu-rename',
      'views-menu-delete',
      'views-menu-export',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.byKey(const Key('views-menu-all')), findsNothing);
    expect(find.byKey(const Key('views-menu-manage')), findsNothing);
    bool enabled(String key) =>
        tester.widget<PopupMenuItem<Object?>>(find.byKey(Key(key))).enabled;
    expect(enabled('views-menu-save-as'), isTrue);
    expect(enabled('views-menu-update'), isFalse);
    expect(enabled('views-menu-rename'), isFalse);
    expect(enabled('views-menu-delete'), isFalse);
    expect(enabled('views-menu-export'), isTrue);
  });

  testWidgets('Rename and Delete enable on a named view', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await saveViewAs(tester, 'one', 'Alpha');
    await tester.tap(find.byKey(const Key('library-view-actions')));
    await tester.pumpAndSettle();
    bool enabled(String key) =>
        tester.widget<PopupMenuItem<Object?>>(find.byKey(Key(key))).enabled;
    expect(enabled('views-menu-rename'), isTrue);
    expect(enabled('views-menu-delete'), isTrue);
  });

  Future<void> saveManyViews(WidgetTester tester, int count) async {
    for (var i = 1; i <= count; i++) {
      await saveViewAs(tester, 'q$i', 'Trip${i.toString().padLeft(2, '0')}');
    }
  }

  Future<void> openSelector(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('library-views-menu')));
    await tester.pumpAndSettle();
  }

  testWidgets('Views selector rows are compact', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await saveViewAs(tester, 'one', 'Alpha');
    await openSelector(tester);
    expect(
      tester.getSize(find.byKey(const Key('views-menu-all'))).height,
      lessThanOrEqualTo(36),
    );
    final alpha = find.byWidgetPredicate(
      (w) =>
          w is MenuItemButton &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('views-menu-view-'),
    );
    expect(tester.getSize(alpha.first).height, lessThanOrEqualTo(36));
  });

  testWidgets('Views selector search is hidden up to 12 views, shown above', (
    tester,
  ) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    // Typing the first filter from All auto-saves View01, so 11 + 1 = 12.
    await saveManyViews(tester, 11);
    final cols = ProviderScope.containerOf(
      tester.element(find.byType(TagKinDesktopApp)),
    ).read(collectionsControllerProvider);
    expect(cols.views, hasLength(12));
    await openSelector(tester);
    expect(find.byKey(const Key('views-menu-search')), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await saveViewAs(tester, 'q12', 'Trip12');
    expect(cols.views, hasLength(13));
    await openSelector(tester);
    expect(find.byKey(const Key('views-menu-search')), findsOneWidget);
  });

  testWidgets('Views selector search filters by name', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await saveManyViews(tester, 13);
    await openSelector(tester);

    await tester.enterText(find.byKey(const Key('views-menu-search')), 'trip1');
    await tester.pumpAndSettle();
    // Trip10..Trip13 only; All is hidden because "trip1" does not match it.
    expect(find.byKey(const Key('views-menu-all')), findsNothing);
    Finder viewRows() => find.byWidgetPredicate(
      (w) =>
          w is MenuItemButton &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('views-menu-view-'),
    );
    expect(viewRows(), findsNWidgets(4));

    await tester.enterText(find.byKey(const Key('views-menu-search')), 'zzz');
    await tester.pumpAndSettle();
    expect(viewRows(), findsNothing);
    expect(find.byKey(const Key('views-menu-no-match')), findsOneWidget);
    expect(find.text('No matching views'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('views-menu-search')), 'ALL');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('views-menu-all')), findsOneWidget);
  });

  testWidgets('Views selector Enter picks the first match', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await saveManyViews(tester, 13);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TagKinDesktopApp)),
    );
    await openSelector(tester);
    await tester.enterText(find.byKey(const Key('views-menu-search')), 'trip05');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final cols = container.read(collectionsControllerProvider);
    final trip05 = cols.views.firstWhere((v) => v.name == 'Trip05');
    expect(cols.current.currentViewId, trip05.id);
    expect(find.byKey(const Key('views-menu-search')), findsNothing);
  });

  testWidgets('Views selector search resets on reopen', (tester) async {
    await _pumpLibrary(
      tester,
      items: FakeItemsRepository(items: [fixtureItem(id: 'a')]),
    );
    await saveManyViews(tester, 13);
    await openSelector(tester);
    await tester.enterText(find.byKey(const Key('views-menu-search')), 'trip05');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await openSelector(tester);
    final field = tester.widget<TextField>(
      find.byKey(const Key('views-menu-search')),
    );
    expect(field.controller!.text, isEmpty);
    expect(find.byKey(const Key('views-menu-all')), findsOneWidget);
  });
}
