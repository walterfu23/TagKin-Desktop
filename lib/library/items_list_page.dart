import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/ingest/folder_ingest_queue.dart';
import 'package:tagkin_desktop/ingest/folder_picker.dart';
import 'package:tagkin_desktop/library/folder_remove_queue.dart';
import 'package:tagkin_desktop/library/folders_undo_recorder.dart';
import 'package:tagkin_desktop/library/item_detail_page.dart';
import 'package:tagkin_desktop/library/library_filter_bar.dart';
import 'package:tagkin_desktop/library/library_items_table.dart';
import 'package:tagkin_desktop/limits/server_limits.dart';
import 'package:tagkin_desktop/library/library_table_controller.dart';
import 'package:tagkin_desktop/library/source_reveal.dart';
import 'package:tagkin_desktop/library/views_menu.dart';
import 'package:tagkin_desktop/persons/collection_dialogs.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/face_crop_folder_scope.dart';
import 'package:tagkin_desktop/persons/who_face_linker.dart';
import 'package:tagkin_desktop/credits/credits_navigation.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/undo/undo_shortcuts.dart';
import 'package:tagkin_desktop/ui/async_state_view.dart';
import 'package:tagkin_desktop/usage/credits_remaining.dart';
import 'package:tagkin_desktop/usage/usage_banner.dart';
import 'package:tagkin_desktop/usage/usage_controller.dart';
import 'package:tagkin_desktop/usage/usage_gate.dart';

/// Post-auth Folders home (D2): wide multi-column items table.
///
/// D6 gates the "Add from folder" FAB on [UsageGate.blocked] and shows a
/// warn/blocked [UsageBanner] above the table. Folder ingest and folder remove
/// run in the background; progress is in the shell status banner
/// ([FolderIngestQueue] / [FolderRemoveQueue]).
class ItemsListPage extends ConsumerStatefulWidget {
  const ItemsListPage({super.key});

  @override
  ConsumerState<ItemsListPage> createState() => _ItemsListPageState();
}

class _ItemsListPageState extends ConsumerState<ItemsListPage> {
  int _lastIngestRefreshTick = 0;
  int _lastRemoveRefreshTick = 0;
  FolderIngestQueue? _ingestQueue;
  FolderRemoveQueue? _removeQueue;
  LibraryTableController? _table;
  final Set<String> _retryingFolders = {};
  bool _editMode = false;
  late final TextEditingController _filterController = TextEditingController();
  late final FocusNode _filterFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _filterFocus.addListener(_onFilterFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(usageControllerProvider).load();
      // ensureLoaded (not load) dedupes with the shell's own initial
      // ensureLoaded call for Folders-look baseline capture.
      final table = ref.read(libraryTableControllerProvider);
      _ensureTableListener(table);
      table.ensureLoaded();
      _syncFilterField();
      _applyLivePrefs(ref.read(desktopPrefsProvider));
      _bindIngestQueue(ref.read(folderIngestQueueProvider));
      _bindRemoveQueue(ref.read(folderRemoveQueueProvider));
    });
  }

  void _ensureTableListener(LibraryTableController table) {
    if (identical(_table, table)) return;
    _table?.removeListener(_onTableChanged);
    _table = table;
    table.addListener(_onTableChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncFilterField();
    });
  }

  void _onTableChanged() {
    _syncFilterField();
  }

  void _applyLivePrefs(DesktopPrefs next) {
    if (!mounted) return;
    final table = ref.read(libraryTableControllerProvider);
    table.pageSize = next.libraryPageSize;
  }

  void _syncFilterField() {
    if (!mounted) return;
    final q = _table?.filterQuery ?? '';
    if (_filterController.text == q) return;
    _filterController.value = TextEditingValue(
      text: q,
      selection: TextSelection.collapsed(offset: q.length),
    );
  }

  @override
  void dispose() {
    _table?.removeListener(_onTableChanged);
    _filterFocus.removeListener(_onFilterFocusChanged);
    _filterFocus.dispose();
    _filterController.dispose();
    _ingestQueue?.removeListener(_onIngestQueueChanged);
    _removeQueue?.removeListener(_onRemoveQueueChanged);
    super.dispose();
  }

  void _bindIngestQueue(FolderIngestQueue next) {
    if (identical(_ingestQueue, next)) return;
    final hadPrior = _ingestQueue != null;
    _ingestQueue?.removeListener(_onIngestQueueChanged);
    _ingestQueue = next;
    _lastIngestRefreshTick = next.libraryRefreshTick;
    next.addListener(_onIngestQueueChanged);
    // Catch ticks that landed on a new instance while we held a stale one.
    if (hadPrior || next.libraryRefreshTick > 0) {
      ref.read(libraryTableControllerProvider).load();
    }
  }

  void _bindRemoveQueue(FolderRemoveQueue next) {
    if (identical(_removeQueue, next)) return;
    final hadPrior = _removeQueue != null;
    _removeQueue?.removeListener(_onRemoveQueueChanged);
    _removeQueue = next;
    _lastRemoveRefreshTick = next.libraryRefreshTick;
    next.addListener(_onRemoveQueueChanged);
    if (hadPrior || next.libraryRefreshTick > 0) {
      ref.read(libraryTableControllerProvider).load();
    }
  }

  void _onIngestQueueChanged() {
    if (!mounted) return;
    final queue = _ingestQueue;
    if (queue == null) return;
    if (queue.libraryRefreshTick == _lastIngestRefreshTick) return;
    _lastIngestRefreshTick = queue.libraryRefreshTick;
    ref.read(libraryTableControllerProvider).load();
  }

  void _onRemoveQueueChanged() {
    if (!mounted) return;
    final queue = _removeQueue;
    if (queue == null) return;
    if (queue.libraryRefreshTick == _lastRemoveRefreshTick) return;
    _lastRemoveRefreshTick = queue.libraryRefreshTick;
    ref.read(libraryTableControllerProvider).load();
  }

  void _refreshUsage() {
    final tab = ref.read(activeTopLevelTabProvider);
    if (tab != TopLevelTab.folders) return;
    ref.read(usageControllerProvider).refresh();
  }

  void _retry() {
    ref.read(libraryTableControllerProvider).load();
    ref.read(usageControllerProvider).load();
  }

  Future<void> _openDetail(Item item) async {
    final container = ProviderScope.containerOf(context);
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => UndoSelectableRoute(
          child: UncontrolledProviderScope(
            container: container,
            child: ItemDetailPage(itemId: item.id),
          ),
        ),
      ),
    );
    if (!mounted) return;
    // Always reload: Folders Retry / ingest can change processingStatus
    // on the server, but this table still holds the Item from the last
    // listItems(). Reloading only after delete left the folder view showing
    // "failed" after a successful retry.
    _retry();
  }

  void _onFilterFocusChanged() {
    final table = _table;
    if (table == null || !mounted) return;
    final cols = ref.read(collectionsControllerProvider);
    final undo = ref.read(foldersUndoProvider);
    if (_filterFocus.hasFocus) {
      undo.beginFilterEdit(table, cols);
    } else {
      unawaited(undo.endFilterEdit(table: table, cols: cols));
    }
  }

  void _toggleHiddenItem(Item item) {
    final table = ref.read(libraryTableControllerProvider);
    final hidden = table.isItemHiddenInView(item.id);
    unawaited(
      ref
          .read(foldersUndoProvider)
          .record(
            table: table,
            cols: ref.read(collectionsControllerProvider),
            label: hidden ? 'Unhide item' : 'Hide item',
            mutate: () async {
              table.setItemHiddenInView(item.id, hidden: !hidden);
            },
          ),
    );
  }

  void _setFolderHidden(String dir, {required bool hide}) {
    final table = ref.read(libraryTableControllerProvider);
    unawaited(
      ref
          .read(foldersUndoProvider)
          .record(
            table: table,
            cols: ref.read(collectionsControllerProvider),
            label: hide ? 'Hide folder' : 'Unhide folder',
            mutate: () async {
              table.setFolderHidden(dir, hidden: hide);
            },
          ),
    );
  }

  Future<void> _removeFolderFromList(String dir, int count) async {
    final queue = ref.read(folderRemoveQueueProvider);
    if (queue.isRemoving(dir)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-remove-already-active'),
          content: Text('That folder is already being removed'),
        ),
      );
      return;
    }

    final table = ref.read(libraryTableControllerProvider);
    final ids = itemIdsUnderFolder(
      table.allRows.map((r) => r.item),
      dir,
    ).toList()..sort();
    if (ids.isEmpty) return;

    final result = await queue.enqueue(dir, ids);
    if (!mounted) return;
    if (result == FolderRemoveEnqueueResult.started) {
      ref.read(collectionsControllerProvider).markDirty();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-remove-started'),
          content: Text('Removing folder in the background…'),
        ),
      );
    } else if (result == FolderRemoveEnqueueResult.alreadyActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-remove-already-active'),
          content: Text('That folder is already being removed'),
        ),
      );
    }
  }

  Future<void> _retryFailedInFolder(String dir) async {
    if (_retryingFolders.contains(dir)) return;
    final usage = ref.read(usageControllerProvider);
    if (usage.gate.blocked) {
      if (!mounted) return;
      final creditCopy = usage.gate.notice == UsageNotice.outOfCredits
          ? 'Out of credits'
          : 'Ingest paused.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('folder-retry-blocked'),
          content: Text(
            usage.gate.creditAdmission
                ? creditCopy
                : 'Budget pause blocks new analyze.',
          ),
        ),
      );
      return;
    }

    final table = ref.read(libraryTableControllerProvider);
    final items = [for (final row in table.allRows) row.item];
    final ids = itemIdsUnderFolder(items, dir);
    final toRetry = [
      for (final item in items)
        if (ids.contains(item.id) &&
            item.processingStatus == ProcessingStatus.failed &&
            item.analysisRefState == AnalysisRefState.ready)
          item,
    ];
    if (toRetry.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-retry-none'),
          content: Text('No failed items in this folder to retry.'),
        ),
      );
      return;
    }

    usage.clearAnalyzeReject();
    setState(() => _retryingFolders.add(dir));
    final jobs = ref.read(jobsRepositoryProvider);
    final prefs = ref.read(desktopPrefsProvider);
    final limits = ref.read(serverLimitsProvider);
    final linker = WhoFaceLinker(
      items: ref.read(itemsRepositoryProvider),
      autoConfirmMinConfidencePercent:
          prefs.autoConfirmHighConfidencePersonMatches
          ? prefs.autoConfirmMinConfidencePercent
          : null,
      autoConfirmPercentMin: limits.autoConfirmMinConfidencePercentMin,
      autoConfirmPercentMax: limits.autoConfirmMinConfidencePercentMax,
    );
    var succeeded = 0;
    var stillFailed = 0;
    ApiException? creditReject;
    for (final item in toRetry) {
      try {
        final result = await jobs.analyzeItem(item.id);
        succeeded++;
        if (!mounted) return;
        // Flip this row failed → tagged before face-link / the rest of the
        // batch so the Folders table does not wait for the whole retry.
        table.adoptItem(result.item);
        try {
          await linker.linkWhoFacesForItem(result.item);
        } catch (_) {
          // Linking is best-effort; analyze already succeeded.
        }
      } catch (e) {
        stillFailed++;
        if (e is ApiException && isCreditRejectCode(e.code)) {
          usage.noteAnalyzeReject(e.code, e.message);
          creditReject = e;
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() => _retryingFolders.remove(dir));
    _retry();
    if (creditReject != null) {
      final copy = creditReject.code == 'outOfCredits'
          ? 'Out of credits'
          : creditReject.code == 'paidPaused'
          ? (creditReject.message.isEmpty
                ? 'Ingest paused.'
                : creditReject.message)
          : 'Not enough credits for this analysis';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(key: const Key('folder-retry-credits'), content: Text(copy)),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('folder-retry-done'),
        content: Text(
          stillFailed == 0
              ? 'Retried $succeeded item(s).'
              : 'Retried $succeeded item(s); $stillFailed still failed.',
        ),
      ),
    );
  }

  Future<void> _revealSource(Item item) async {
    final ok = await revealSourceRef(item.sourceRef);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('source-reveal-error'),
          content: Text('Could not reveal original file'),
        ),
      );
    }
  }

  Future<void> _openFolderIngest() async {
    final picker = ref.read(folderPickerProvider);
    String? path;
    try {
      path = await picker();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('folder-pick-error'),
          content: Text('Could not open folder picker: $e'),
        ),
      );
      return;
    }
    if (path == null || !mounted) return;

    var stealFolders = const <String>{};
    final cols = ref.read(collectionsControllerProvider);
    if (cols.sessionReady) {
      final conflicts = cols.folderConflictsUnder(
        path,
        exceptId: cols.current.id,
      );
      if (conflicts.isNotEmpty) {
        final move = await showFolderClaimConflictDialog(
          context,
          currentCollectionName: cols.current.name,
          conflicts: conflicts,
        );
        if (!mounted) return;
        if (move) {
          stealFolders = {
            for (final group in conflicts)
              for (final folder in group.folders) folder,
          };
        }
      }
    }

    ref.read(usageControllerProvider).clearAnalyzeReject();
    final queue = ref.read(folderIngestQueueProvider);
    final result = await queue.enqueue(
      path,
      claimFromOtherCollections: stealFolders,
    );
    if (!mounted) return;
    if (result == FolderIngestEnqueueResult.started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-ingest-started'),
          content: Text('Loading folder in the background…'),
        ),
      );
    } else if (result == FolderIngestEnqueueResult.alreadyActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('folder-ingest-already-active'),
          content: Text(
            'That folder is already loading. Wait until it finishes.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FolderIngestQueue>(folderIngestQueueProvider, (previous, next) {
      _bindIngestQueue(next);
    });
    ref.listen<FolderRemoveQueue>(folderRemoveQueueProvider, (previous, next) {
      _bindRemoveQueue(next);
    });
    // Shared page size — reaches an already-mounted Folders page even when
    // restored on app start.
    ref.listen(desktopPrefsProvider, (previous, next) {
      _applyLivePrefs(next);
    });
    ref.listen<TopLevelTab>(activeTopLevelTabProvider, (previous, next) {
      if (previous == null || previous == next) return;
      if (next != TopLevelTab.folders) return;
      _refreshUsage();
    });
    ref.listen<int>(foldersUsageRefreshTickProvider, (previous, next) {
      if (previous == null || previous == next) return;
      _refreshUsage();
    });
    ref.listen(collectionsControllerProvider, (previous, next) {
      final prevId = previous != null && previous.sessionReady
          ? previous.current.id
          : null;
      final nextId = next.sessionReady ? next.current.id : null;
      if (prevId != nextId) {
        ref.read(foldersUndoProvider).clear();
      }
    });
    final undo = ref.watch(foldersUndoProvider);
    final foldersActive =
        ref.watch(activeTopLevelTabProvider) == TopLevelTab.folders;
    final usage = ref.watch(usageControllerProvider);
    final table = ref.watch(libraryTableControllerProvider);
    _ensureTableListener(table);
    return ActiveUndoHost(
      controller: undo.stack,
      active: foldersActive,
      child: ListenableBuilder(
        listenable: Listenable.merge([usage, table]),
        builder: (context, _) {
          final blocked = usage.gate.blocked;
          return Scaffold(
            primary: false,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                UsageBanner(
                  gate: usage.gate,
                  analyzeRejectCode: usage.analyzeRejectCode,
                  analyzeRejectMessage: usage.analyzeRejectMessage,
                  onBuyCredits: () => pushBuyCreditsPage(context),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const minToolbar = 1100.0;
                      final width = constraints.maxWidth < minToolbar
                          ? minToolbar
                          : constraints.maxWidth;
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: width,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key('library-filter'),
                                  controller: _filterController,
                                  focusNode: _filterFocus,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    prefixIcon: Icon(Icons.search, size: 20),
                                    hintText:
                                        'Filter who, what, where, source, comment…',
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: table.setFilterQuery,
                                  onSubmitted: (_) => _filterFocus.unfocus(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const ViewsMenu(),
                              if (table.knowledgeWarming) ...[
                                const SizedBox(width: 12),
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ],
                              const SizedBox(width: 12),
                              CreditsRemainingChip(
                                creditsRepository: ref.watch(
                                  creditsRepositoryProvider,
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton.icon(
                                key: const Key('folders-edit-toggle'),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => setState(() {
                                  _editMode = !_editMode;
                                }),
                                icon: Icon(
                                  _editMode ? Icons.check : Icons.edit_outlined,
                                ),
                                label: Text(_editMode ? 'Done' : 'Edit'),
                              ),
                              const SizedBox(width: 12),
                              FilledButton.icon(
                                key: const Key('add-from-folder'),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: blocked ? null : _openFolderIngest,
                                icon: const Icon(Icons.drive_folder_upload),
                                label: const Text('Add from folder'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                LibraryFilterBar(table: table),
                Expanded(child: _buildBody(table, retryEnabled: !blocked)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(
    LibraryTableController table, {
    required bool retryEnabled,
  }) {
    if (table.loading && table.allRows.isEmpty) {
      return const AsyncStateView.loading(key: Key('items-loading'));
    }
    if (table.error != null && table.allRows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Could not load items: ${table.error}',
                key: const Key('items-error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('items-retry'),
                onPressed: _retry,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (table.allRows.isEmpty) {
      return const AsyncStateView.empty(
        key: Key('items-empty'),
        message: 'No items yet',
      );
    }

    final removeQueue = ref.watch(folderRemoveQueueProvider);
    return ListenableBuilder(
      listenable: removeQueue,
      builder: (context, _) {
        return LibraryItemsTable(
          controller: table,
          onOpenDetail: _openDetail,
          onHideToggle: _toggleHiddenItem,
          onHideFolder: _setFolderHidden,
          onRemoveFolder: _removeFolderFromList,
          onRevealSource: _revealSource,
          onRetryFolder: _retryFailedInFolder,
          isFolderRemoving: removeQueue.isRemoving,
          isFolderRetrying: _retryingFolders.contains,
          retryEnabled: retryEnabled,
          editMode: _editMode,
        );
      },
    );
  }
}
