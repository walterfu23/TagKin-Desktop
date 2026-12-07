import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/library/folder_remove_queue.dart';

import 'fake_items_repository.dart';
import 'fake_jobs_repository.dart';

void main() {
  test('enqueue soft-deletes all ids and bumps libraryRefreshTick', () async {
    final items = FakeItemsRepository(
      items: [
        fixtureItem(id: 'a'),
        fixtureItem(id: 'b'),
      ],
    );
    final jobs = FakeJobsRepository(onDelete: items.removeItem);
    final removedBookmarks = <String>[];
    final queue = FolderRemoveQueue(
      jobsRepository: jobs,
      removeBookmark: (dir) async {
        removedBookmarks.add(dir);
      },
    );

    final result = await queue.enqueue('/albums/trip', ['a', 'b']);
    expect(result, FolderRemoveEnqueueResult.started);
    expect(queue.activeJobCount, 1);
    expect(queue.isRemoving('/albums/trip'), isTrue);

    await pumpEventQueue();

    expect(queue.activeJobCount, 0);
    expect(queue.jobs.single.phase, FolderRemoveJobPhase.done);
    expect(queue.jobs.single.completed, 2);
    expect(jobs.deletedItemIds, ['a', 'b']);
    expect(removedBookmarks, ['/albums/trip']);
    expect(queue.libraryRefreshTick, 1);
  });

  test('remove folder soft-deletes items and leaves the original files', () async {
    final dir = Directory.systemTemp.createTempSync('tagkin-remove-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}/a.jpg')..writeAsBytesSync([1, 2, 3, 4]);
    final before = file.readAsBytesSync();
    final items = FakeItemsRepository(
      items: [fixtureItem(id: 'a', sourceRef: file.uri.toString())],
    );
    final jobs = FakeJobsRepository(onDelete: items.removeItem);
    final queue = FolderRemoveQueue(
      jobsRepository: jobs,
      removeBookmark: (_) async {},
    );

    await queue.enqueue(dir.path, ['a']);
    await pumpEventQueue();

    expect(jobs.deletedItemIds, ['a']);
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), before);
  });

  test('enqueue refuses a path that is already active', () async {
    final jobs = FakeJobsRepository()
      ..deleteDelay = const Duration(milliseconds: 50);
    final queue = FolderRemoveQueue(jobsRepository: jobs);

    expect(
      await queue.enqueue('/albums/trip', ['a', 'b']),
      FolderRemoveEnqueueResult.started,
    );
    expect(
      await queue.enqueue('/albums/trip', ['c']),
      FolderRemoveEnqueueResult.alreadyActive,
    );

    await Future<void>.delayed(const Duration(milliseconds: 150));
    await pumpEventQueue();
    expect(queue.jobs.single.phase, FolderRemoveJobPhase.done);
  });

  test('enqueue with empty ids returns empty', () async {
    final queue = FolderRemoveQueue(jobsRepository: FakeJobsRepository());
    expect(
      await queue.enqueue('/albums/trip', const []),
      FolderRemoveEnqueueResult.empty,
    );
    expect(queue.jobs, isEmpty);
  });

  test('per-item failures are counted; job finishes as done when some succeed',
      () async {
    final jobs = FakeJobsRepository(
      onDelete: (id) {
        if (id == 'b') throw Exception('boom');
      },
    );
    final queue = FolderRemoveQueue(jobsRepository: jobs);
    await queue.enqueue('/albums/x', ['a', 'b']);
    await pumpEventQueue();

    expect(queue.jobs.single.phase, FolderRemoveJobPhase.done);
    expect(queue.jobs.single.failed, 1);
    expect(queue.jobs.single.completed, 2);
    expect(queue.jobs.single.statusLabel, 'Done (1 of 2 failed)');
  });

  test('onFolderRemoved runs after a successful remove', () async {
    final items = FakeItemsRepository(
      items: [
        fixtureItem(id: 'a'),
        fixtureItem(id: 'b'),
      ],
    );
    final jobs = FakeJobsRepository(onDelete: items.removeItem);
    final dropped = <String>[];
    final queue = FolderRemoveQueue(
      jobsRepository: jobs,
      removeBookmark: (_) async {},
      onFolderRemoved: (path) async {
        dropped.add(path);
      },
    );

    await queue.enqueue('/albums/trip', ['a', 'b']);
    await pumpEventQueue();

    expect(dropped, ['/albums/trip']);
    expect(queue.jobs.single.phase, FolderRemoveJobPhase.done);
  });

  test('onFolderRemoved is skipped when every delete fails', () async {
    final jobs = FakeJobsRepository(deleteError: Exception('nope'));
    var called = false;
    final queue = FolderRemoveQueue(
      jobsRepository: jobs,
      onFolderRemoved: (_) async {
        called = true;
      },
    );
    await queue.enqueue('/albums/x', ['a', 'b']);
    await pumpEventQueue();

    expect(called, isFalse);
    expect(queue.jobs.single.phase, FolderRemoveJobPhase.error);
  });
}
