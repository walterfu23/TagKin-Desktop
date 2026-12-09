import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:tagkin_desktop/api/comments_repository.dart';
import 'package:tagkin_desktop/api/items_repository.dart';
import 'package:tagkin_desktop/api/persons_repository.dart';
import 'package:tagkin_desktop/app_shell.dart'
    show
        commentsRepositoryProvider,
        itemsRepositoryProvider,
        personsRepositoryProvider;
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/library/local_thumb_cache.dart';
import 'package:tagkin_desktop/persons/collection.dart';
import 'package:tagkin_desktop/persons/face_crop_folder_scope.dart';
import 'package:tagkin_desktop/review/key_period_offsets.dart';
import 'package:tagkin_desktop/review/knowledge_grouping.dart';
import 'package:tagkin_desktop/review/local_media_resolver.dart';
import 'package:tagkin_desktop/where/where_label_resolver.dart';
import 'package:tagkin_desktop/where/where_place_label.dart';
import 'package:tagkin_desktop/ui/alpha_order.dart';

/// Columns that support header sorting on the library table.
enum LibrarySortColumn { who, what, where, source, comment, type, status }

/// Folders Hide-column filter (view-local hidden items/folders). Default
/// [visible] matches "hidden rows stay out of Folders".
enum HiddenItemsFilter { visible, hidden, both }

/// One sort key in a multi-column sort stack.
class LibrarySortKey {
  const LibrarySortKey(this.column, {this.ascending = true});

  final LibrarySortColumn column;
  final bool ascending;

  LibrarySortKey toggled() => LibrarySortKey(column, ascending: !ascending);
}

/// One row in the library list after path grouping (header or item).
sealed class LibraryVisibleEntry {
  const LibraryVisibleEntry();
}

/// Collapse/expand header for a shared parent directory (2+ items).
class LibraryPathGroupHeader extends LibraryVisibleEntry {
  const LibraryPathGroupHeader({
    required this.dir,
    required this.label,
    required this.count,
    required this.collapsed,
    this.depth = 0,
  });

  /// Absolute directory path (toggle / identity key).
  final String dir;

  /// Display label (absolute at top level, relative when nested).
  final String label;
  final int count;
  final bool collapsed;
  final int depth;
}

/// An item row under the path tree.
class LibraryItemEntry extends LibraryVisibleEntry {
  const LibraryItemEntry({
    required this.row,
    required this.sourceDisplay,
    this.depth = 0,
    this.period,
  });

  final LibraryTableRow row;

  /// Source column text (full path, relative path, or basename).
  final String sourceDisplay;
  final int depth;

  /// When set, this visible row is one key period of [row] (2+ periods).
  final KeyPeriodKnowledge? period;

  /// True when [sourceDisplay] is not the full [LibraryTableRow.sourceLabel].
  bool get showBasenameOnly => sourceDisplay != row.sourceLabel;
}

/// Folders cells for one video key period (Who/What/Where/Comment).
class PeriodFolderSummary {
  const PeriodFolderSummary({
    required this.period,
    this.who = const [],
    this.what = const [],
    this.whatLabels = const [],
    this.whereRaw = const [],
    this.whereEntries = const [],
    this.comments = const [],
  });

  final KeyPeriodKnowledge period;
  final List<String> who;
  final List<String> what;

  /// `Person.name — activity` for the What cell. [what] stays the raw words.
  final List<String> whatLabels;
  final List<String> whereRaw;
  final List<WhereDisplay> whereEntries;
  final List<String> comments;

  PeriodFolderSummary copyWith({
    KeyPeriodKnowledge? period,
    List<String>? who,
    List<String>? what,
    List<String>? whatLabels,
    List<String>? whereRaw,
    List<WhereDisplay>? whereEntries,
    List<String>? comments,
  }) {
    return PeriodFolderSummary(
      period: period ?? this.period,
      who: who ?? this.who,
      what: what ?? this.what,
      whatLabels: whatLabels ?? this.whatLabels,
      whereRaw: whereRaw ?? this.whereRaw,
      whereEntries: whereEntries ?? this.whereEntries,
      comments: comments ?? this.comments,
    );
  }
}

/// View-model for one library table row.
class LibraryTableRow {
  const LibraryTableRow({
    required this.item,
    this.who = const [],
    this.what = const [],
    this.whatLabels = const [],
    this.whereEntries = const [],
    this.whereRaw = const [],
    this.comments = const [],
    this.keyPeriods = const [],
    this.periodThumbs = const {},
    this.periodSummaries = const [],
    this.periodComments = const {},
    this.knowledge,
    this.commentRecords = const [],
    this.knowledgeLoaded = false,
    this.commentsLoaded = false,
    this.heldBadgeStatus,
    this.thumb,
  });

  final Item item;
  final List<String> who;
  final List<String> what;

  /// `Person.name — activity` for the What cell. [what] stays the raw words.
  final List<String> whatLabels;

  /// Structured where labels (GPS reverse-geocoded when applicable).
  final List<WhereDisplay> whereEntries;

  /// Joined where labels for filter / sort.
  List<String> get where => [for (final e in whereEntries) e.label];

  /// Raw where tag values (for re-resolving after prefs change).
  final List<String> whereRaw;
  final List<String> comments;

  /// Video key periods from `/knowledge` (empty for photos / before load).
  final List<KeyPeriodKnowledge> keyPeriods;

  /// Stills for Folders period tiles (`resolveKeyPeriod`), keyed by period id.
  final Map<String, LocalThumbResult> periodThumbs;

  /// Per-period Who/What/Where for Folders rows when there are 2+ periods.
  final List<PeriodFolderSummary> periodSummaries;

  /// Key-period comment bodies, keyed by period id (filled from comments GET).
  final Map<String, List<String>> periodComments;

  /// Full knowledge for this row once `/knowledge` has been applied.
  /// Inline Folders editors and the edit-mode hover labels read it.
  final ItemKnowledge? knowledge;

  /// Comments from the item comments GET, including key-period comments.
  final List<Comment> commentRecords;
  final bool knowledgeLoaded;
  final bool commentsLoaded;

  /// Status shown on Folders while [item] is `tagged` but knowledge has not
  /// been applied yet (ingest/Retry). Null → `processing`.
  final ProcessingStatus? heldBadgeStatus;
  final LocalThumbResult? thumb;

  PeriodFolderSummary? summaryFor(KeyPeriodKnowledge? period) {
    if (period == null) return null;
    for (final summary in periodSummaries) {
      if (summary.period.id == period.id) return summary;
    }
    return null;
  }

  /// Folders Status cell: hold `tagged` until who/what/where are applied.
  ProcessingStatus get foldersBadgeStatus {
    if (item.processingStatus == ProcessingStatus.tagged && !knowledgeLoaded) {
      return heldBadgeStatus ?? ProcessingStatus.processing;
    }
    return item.processingStatus;
  }

  String get sourceLabel {
    final ref = item.sourceRef;
    if (ref == null || ref.isEmpty) return '';
    final path = localPathFromSourceRef(ref);
    if (path == null) return ref;
    return normalizeLeafFolder(path);
  }

  /// Parent directory of [sourceLabel], or '' when missing / not a path.
  String get sourceDir {
    final label = sourceLabel;
    if (label.isEmpty) return '';
    final dir = p.posix.dirname(label);
    // dirname of a bare filename is '.' — treat as no shared folder key.
    if (dir.isEmpty || dir == '.') return '';
    return dir;
  }

  String get sourceFileName {
    final label = sourceLabel;
    if (label.isEmpty) return '';
    return p.basename(label);
  }

  LibraryTableRow copyWith({
    Item? item,
    List<String>? who,
    List<String>? what,
    List<String>? whatLabels,
    List<WhereDisplay>? whereEntries,
    List<String>? whereRaw,
    List<String>? comments,
    List<KeyPeriodKnowledge>? keyPeriods,
    Map<String, LocalThumbResult>? periodThumbs,
    List<PeriodFolderSummary>? periodSummaries,
    Map<String, List<String>>? periodComments,
    ItemKnowledge? knowledge,
    List<Comment>? commentRecords,
    bool? knowledgeLoaded,
    bool? commentsLoaded,
    ProcessingStatus? heldBadgeStatus,
    LocalThumbResult? thumb,
  }) {
    return LibraryTableRow(
      item: item ?? this.item,
      who: who ?? this.who,
      what: what ?? this.what,
      whatLabels: whatLabels ?? this.whatLabels,
      whereEntries: whereEntries ?? this.whereEntries,
      whereRaw: whereRaw ?? this.whereRaw,
      comments: comments ?? this.comments,
      keyPeriods: keyPeriods ?? this.keyPeriods,
      periodThumbs: periodThumbs ?? this.periodThumbs,
      periodSummaries: periodSummaries ?? this.periodSummaries,
      periodComments: periodComments ?? this.periodComments,
      knowledge: knowledge ?? this.knowledge,
      commentRecords: commentRecords ?? this.commentRecords,
      knowledgeLoaded: knowledgeLoaded ?? this.knowledgeLoaded,
      commentsLoaded: commentsLoaded ?? this.commentsLoaded,
      heldBadgeStatus: heldBadgeStatus ?? this.heldBadgeStatus,
      thumb: thumb ?? this.thumb,
    );
  }
}

/// Loads items + knowledge/comment summaries and owns client-side table state.
class LibraryTableController extends ChangeNotifier {
  LibraryTableController({
    required this.itemsRepository,
    required this.commentsRepository,
    this.personsRepository,
    LocalThumbCache? thumbCache,
    WhereLabelResolver? whereLabelResolver,
    int pageSize = 50,
    this.knowledgeConcurrency = 6,
  }) : _thumbCache = thumbCache ?? LocalThumbCache(),
       _whereLabels = whereLabelResolver ?? WhereLabelResolver(),
       // Public name pageSize is the constructor API.
       // ignore: prefer_initializing_formals
       _pageSize = pageSize;

  final ItemsRepository itemsRepository;
  final CommentsRepository commentsRepository;
  final PersonsRepository? personsRepository;
  final LocalThumbCache _thumbCache;
  final WhereLabelResolver _whereLabels;
  Map<String, String> _personNamesById = {};
  List<Person> _persons = const [];
  int _pageSize;
  final int knowledgeConcurrency;

  int get pageSize => _pageSize;

  set pageSize(int value) {
    final next = value.clamp(2, 200);
    if (next == _pageSize) return;
    _pageSize = next;
    if (pageIndex >= pageCount && pageCount > 0) {
      pageIndex = pageCount - 1;
    }
    _notify();
  }

  bool _disposed = false;
  bool _notifyQueued = false;

  /// Notifies listeners. A call during build, layout, or unmount is delivered
  /// after this frame so listeners do not [markNeedsBuild] while the tree is
  /// locked. Unit tests that drive the controller without a binding notify
  /// immediately.
  void _notify() {
    if (_disposed) return;
    final SchedulerBinding? binding = _schedulerBindingOrNull();
    if (binding != null &&
        binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_notifyQueued) return;
      _notifyQueued = true;
      binding.addPostFrameCallback((_) {
        _notifyQueued = false;
        if (!_disposed) notifyListeners();
      });
      return;
    }
    notifyListeners();
  }

  static SchedulerBinding? _schedulerBindingOrNull() {
    try {
      return SchedulerBinding.instance;
    } on FlutterError {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    // Drop in-flight load / warmers so they cannot notify after dispose
    // (autoDispose provider + unawaited _warmKnowledge on sign-out / test teardown).
    _loadGeneration = (_loadGeneration ?? 0) + 1;
    super.dispose();
  }

  List<LibraryTableRow> _rows = const [];
  Object? error;
  bool loading = false;
  bool knowledgeWarming = false;

  /// True once [load] has settled (success or error) at least once. Callers
  /// that need real rows before computing a baseline (e.g. Folders
  /// auto-expand) should await [ensureLoaded] first instead of reading
  /// [allRows] immediately after sign-in / mint.
  bool hasLoadedOnce = false;
  Future<void>? _loadFuture;

  /// Awaits the first [load] (kicking one off if none has ever run/is in
  /// flight); no-ops on later calls. Dedupes with a concurrent caller (e.g.
  /// [ItemsListPage.initState]) that also triggers the initial load.
  Future<void> ensureLoaded() {
    if (_disposed || hasLoadedOnce) return Future.value();
    return _loadFuture ??= load();
  }

  String filterQuery = '';
  ProcessingStatus? statusFilter;
  List<LibrarySortKey> sortKeys = const [];
  int pageIndex = 0;

  /// Folders Hide-column filter (view-local hidden items/folders). Default
  /// Both. In-memory (not a [DesktopPrefs] entry) — inspect-only, not written
  /// to a View.
  HiddenItemsFilter _hiddenItemsFilter = HiddenItemsFilter.both;

  HiddenItemsFilter get hiddenItemsFilter => _hiddenItemsFilter;

  void setHiddenItemsFilter(HiddenItemsFilter value) {
    if (value == _hiddenItemsFilter) return;
    _hiddenItemsFilter = value;
    pageIndex = 0;
    _notify();
  }

  /// Who column header filter (person/who-tag names). In-memory, per table
  /// session (not a [DesktopPrefs] entry). Empty = no filter. Applied to
  /// whatever population the other Folders filters (collection scope, text
  /// query, Visible/Hidden/Both) are currently showing — see
  /// [_rowsBase] / [availableWhoNames].
  Set<String> _whoFilterNames = const {};

  Set<String> get whoFilterNames => _whoFilterNames;

  /// false = Match Any (OR, default); true = Match All (AND).
  bool _whoFilterMatchAll = false;

  bool get whoFilterMatchAll => _whoFilterMatchAll;

  void setWhoFilter({Set<String>? names, bool? matchAll}) {
    if (names != null) _whoFilterNames = Set<String>.from(names);
    if (matchAll != null) _whoFilterMatchAll = matchAll;
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// Where column filter (display labels, city first). Same shape as the Who
  /// filter: empty = none; Match Any (default) or Match All.
  Set<String> _whereFilterNames = const {};
  bool _whereFilterMatchAll = false;

  Set<String> get whereFilterNames => _whereFilterNames;
  bool get whereFilterMatchAll => _whereFilterMatchAll;

  void setWhereFilter({Set<String>? names, bool? matchAll}) {
    if (names != null) _whereFilterNames = Set<String>.from(names);
    if (matchAll != null) _whereFilterMatchAll = matchAll;
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// What column filter (activity words). Same shape as the Who filter.
  Set<String> _whatFilterNames = const {};
  bool _whatFilterMatchAll = false;

  Set<String> get whatFilterNames => _whatFilterNames;
  bool get whatFilterMatchAll => _whatFilterMatchAll;

  void setWhatFilter({Set<String>? names, bool? matchAll}) {
    if (names != null) _whatFilterNames = Set<String>.from(names);
    if (matchAll != null) _whatFilterMatchAll = matchAll;
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// Captured-date range as `yyyy-MM-dd` local days, inclusive; either end
  /// may be null (open). While a range is set, an item with no captured date
  /// is left out.
  String? _capturedFrom;
  String? _capturedTo;

  String? get capturedFrom => _capturedFrom;
  String? get capturedTo => _capturedTo;

  /// Replaces both ends. A value that is not a real `yyyy-MM-dd` date is
  /// treated as open. Call with no arguments to clear the range.
  void setCapturedRange({String? from, String? to}) {
    _capturedFrom = _normalizeDay(from);
    _capturedTo = _normalizeDay(to);
    pageIndex = 0;
    _notifyViewMutation();
  }

  static final RegExp _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static String? _normalizeDay(String? value) {
    if (value == null || !_dayPattern.hasMatch(value)) return null;
    return DateTime.tryParse(value) == null ? null : value;
  }

  /// Local `yyyy-MM-dd` day of [item]'s captured time, or null.
  static String? _capturedDay(Item item) {
    final raw = item.capturedAt;
    if (raw == null || raw.isEmpty) return null;
    final at = DateTime.tryParse(raw)?.toLocal();
    if (at == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)}';
  }

  /// Filters beyond the Hide column that narrow the table: text query,
  /// status, Who, Where, What, and the captured-date range.
  int get activeFilterCount {
    var n = 0;
    if (filterQuery.trim().isNotEmpty) n++;
    if (statusFilter != null) n++;
    if (_whoFilterNames.isNotEmpty) n++;
    if (_whereFilterNames.isNotEmpty) n++;
    if (_whatFilterNames.isNotEmpty) n++;
    if (_capturedFrom != null || _capturedTo != null) n++;
    return n;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  /// Clears every filter counted by [activeFilterCount]. The Hide column and
  /// items or folders hidden in the view are left as they are.
  Future<void> clearFilters() async {
    final hadStatus = statusFilter != null;
    filterQuery = '';
    statusFilter = null;
    _whoFilterNames = const {};
    _whoFilterMatchAll = false;
    _whereFilterNames = const {};
    _whereFilterMatchAll = false;
    _whatFilterNames = const {};
    _whatFilterMatchAll = false;
    _capturedFrom = null;
    _capturedTo = null;
    pageIndex = 0;
    if (hadStatus) await load();
    _notifyViewMutation();
  }

  /// All is never dirty: it is not a saved view. Star only named views.
  /// Hide-column Visible/Hidden/Both is inspect-only and does not dirty.
  bool get isActiveViewModified {
    if (activeViewId == null) return false;
    final current = persistableViewFilters();
    final snap = _activeViewSnapshot;
    if (snap == null) return current != LibraryViewFilters.all;
    return current != snap;
  }

  /// Active named view id, or null for the built-in All view.
  String? activeViewId;

  LibraryViewFilters? _activeViewSnapshot;

  LibraryViewFilters? get activeViewSnapshot => _activeViewSnapshot;

  /// When true, [commitActiveView] no-ops so apply/load does not mint views.
  bool viewCommitPaused = false;
  int _viewCommitPauseDepth = 0;

  Future<T> runViewCommitPaused<T>(Future<T> Function() action) async {
    _viewCommitPauseDepth++;
    viewCommitPaused = true;
    try {
      return await action();
    } finally {
      _viewCommitPauseDepth--;
      if (_viewCommitPauseDepth == 0) viewCommitPaused = false;
    }
  }

  /// Called after a real View mutation (filter / hide-unhide / sort), not
  /// after load, expand, or collection membership changes.
  ///
  /// Returns the in-flight auto-mint (All → ViewNN) so undo can snapshot
  /// after that write finishes.
  Future<void> Function()? onViewFiltersChanged;

  Future<void>? _viewCommitTail;

  void _scheduleViewCommit() {
    final prev = _viewCommitTail ?? Future<void>.value();
    _viewCommitTail = prev
        .catchError((Object _) {})
        .then((_) => _emitViewFiltersChanged());
  }

  Future<void> _emitViewFiltersChanged() {
    final hook = onViewFiltersChanged;
    if (hook == null) return Future<void>.value();
    return hook();
  }

  /// Waits for every view-commit scheduled by mutations so far.
  Future<void> awaitPendingViewCommit() async {
    final tail = _viewCommitTail;
    if (tail != null) await tail;
  }

  void _notifyViewMutation() {
    _notify();
    _scheduleViewCommit();
  }

  void setActiveView(String? id, LibraryViewFilters? snapshot) {
    activeViewId = id;
    _activeViewSnapshot = snapshot;
    _notify();
  }

  /// Folder paths hidden in the current view (item [Item.isHidden] unchanged).
  Set<String> _hiddenFolders = const {};

  Set<String> get hiddenFolders => _hiddenFolders;

  /// Item ids hidden in the current view (not [Item.isHidden]).
  Set<String> _hiddenItemIds = const {};

  Set<String> get hiddenItemIds => _hiddenItemIds;

  bool isItemHiddenInView(String itemId) => _hiddenItemIds.contains(itemId);

  void setItemHiddenInView(String itemId, {required bool hidden}) {
    if (itemId.isEmpty) return;
    final next = Set<String>.from(_hiddenItemIds);
    if (hidden) {
      if (!next.add(itemId)) return;
    } else {
      if (!next.remove(itemId)) return;
    }
    _hiddenItemIds = next;
    pageIndex = 0;
    _notifyViewMutation();
  }

  bool isFolderHidden(String dir) {
    final key = normalizeLeafFolder(dir);
    if (key.isEmpty) return false;
    return _hiddenFolders.contains(key);
  }

  void setFolderHidden(String dir, {required bool hidden}) {
    final key = normalizeLeafFolder(dir);
    if (key.isEmpty) return;
    final next = Set<String>.from(_hiddenFolders);
    if (hidden) {
      if (!next.add(key)) return;
    } else {
      if (!next.remove(key)) return;
    }
    _hiddenFolders = next;
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// When non-null, only rows whose leaf folder is in this set are shown.
  Set<String>? collectionLeafFolders;

  /// Item ids with who/where/comment expanded in the table.
  final Set<String> expandedWho = {};
  final Set<String> expandedWhere = {};
  final Set<String> expandedComments = {};

  /// Parent dirs the user has expanded (multi-item groups default collapsed).
  /// Sibling-folder parents (2+ child directories) are auto-seeded into this set.
  final Set<String> expandedSourceDirs = {};

  /// Open folders last restored from the collection page look.
  /// [captureCollectionLibraryUi] reports this, not the live set, so a
  /// folder expand or collapse does not dirty the collection.
  List<String> _collectionExpandedBaseline = const [];

  /// Multi-child folder parents already considered for auto-expand this session.
  /// Prevents re-expanding after the user collapses one.
  final Set<String> _seededBranchParents = {};

  int? _loadGeneration;

  /// Live ingest/retry patches. [load] must not revert these to a stale
  /// `GET /items` snapshot (pending overlapping an in-flight analyze).
  final Map<String, Item> _adoptedById = {};

  /// Per-id fetch generation so a slower warm cannot overwrite a newer apply.
  final Map<String, int> _knowledgeSeq = {};
  final Map<String, int> _commentsSeq = {};

  List<LibraryTableRow> get allRows => _rows;

  LibraryTableRow? rowById(String itemId) {
    for (final r in _rows) {
      if (r.item.id == itemId) return r;
    }
    return null;
  }

  /// Cached key periods when `/knowledge` has already been applied; otherwise
  /// fetches (same path as table warm-up) and returns the refreshed list.
  Future<List<KeyPeriodKnowledge>> ensureKeyPeriods(String itemId) async {
    if (_disposed) return const [];
    final existing = rowById(itemId);
    if (existing == null) return const [];
    if (existing.knowledgeLoaded) return existing.keyPeriods;
    await _fetchAndApplyKnowledge(itemId);
    if (_disposed) return const [];
    return rowById(itemId)?.keyPeriods ?? const [];
  }

  /// Local path of the sample still the face boxes were measured on: the
  /// period at [period] (or a video's only period), at `sampleTimestampMs`.
  /// Null with no sample time — a different frame would put boxes off the face.
  Future<String?> faceStillPath(
    String itemId,
    KeyPeriodKnowledge? period,
  ) async {
    final row = rowById(itemId);
    if (_disposed || row == null || row.item.type != ItemType.video) {
      return null;
    }
    final target =
        period ?? (row.keyPeriods.length == 1 ? row.keyPeriods.first : null);
    final ms = target?.sampleTimestampMs;
    if (target == null || ms == null) return null;
    final thumb = await _thumbCache.resolveKeyPeriod(
      row.item,
      keyPeriodId: target.id,
      timestampMs: ms < 0 ? 0 : ms,
    );
    return thumb.hasImage ? thumb.path : null;
  }

  bool _underHiddenFolder(LibraryTableRow r) {
    if (_hiddenFolders.isEmpty) return false;
    final path = localPathFromSourceRef(r.item.sourceRef) ?? r.sourceLabel;
    if (path.isEmpty) return false;
    for (final folder in _hiddenFolders) {
      if (pathIsUnderFolder(path, folder)) return true;
    }
    return false;
  }

  bool _itemHiddenInView(LibraryTableRow r) =>
      _hiddenItemIds.contains(r.item.id);

  /// True when [r] is hidden in this view: hidden item, or under a hidden
  /// folder. Export Views always leaves these out, whatever the Hide column
  /// filter says.
  bool isRowHiddenInView(LibraryTableRow r) =>
      _itemHiddenInView(r) || _underHiddenFolder(r);

  /// Rows after the filters that are not column facets and before sort:
  /// collection scope, text query, Visible/Hidden/Both, and
  /// view-local hidden folders and hidden item ids. The Who / Where / What /
  /// date facets then narrow this population ([_applyFacets]); each facet's
  /// checklist ([availableWhoNames] and friends) is drawn from the rows left
  /// by every other facet, so e.g. switching the Hide-column dropdown to
  /// **Hidden** scopes both the checklists and the filters to hidden rows.
  List<LibraryTableRow> get _rowsBase {
    var list = List<LibraryTableRow>.from(_rows);
    final collectionFolders = collectionLeafFolders;
    if (collectionFolders != null) {
      list = list.where((r) {
        final folder = leafFolderFromItem(r.item);
        return folder != null && collectionFolders.contains(folder);
      }).toList();
    }
    final q = filterQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((r) {
        final hay = [
          r.item.type.wire,
          r.item.processingStatus.wire,
          r.sourceLabel,
          ...r.who,
          ...r.what,
          ...r.where,
          ...r.comments,
          ...r.periodComments.values.expand((c) => c),
          r.item.capturedAt ?? '',
        ].join(' ').toLowerCase();
        return hay.contains(q);
      }).toList();
    }
    switch (_hiddenItemsFilter) {
      case HiddenItemsFilter.visible:
        list = list
            .where((r) => !_itemHiddenInView(r) && !_underHiddenFolder(r))
            .toList();
      case HiddenItemsFilter.hidden:
        list = list
            .where((r) => _itemHiddenInView(r) || _underHiddenFolder(r))
            .toList();
      case HiddenItemsFilter.both:
        break;
    }
    return list;
  }

  static bool _matchesNames(
    Iterable<String> have,
    Set<String> want,
    bool matchAll,
  ) {
    if (want.isEmpty) return true;
    final names = have.toSet();
    return matchAll ? want.every(names.contains) : want.any(names.contains);
  }

  bool _inCapturedRange(LibraryTableRow r) {
    final from = _capturedFrom;
    final to = _capturedTo;
    if (from == null && to == null) return true;
    final day = _capturedDay(r.item);
    if (day == null) return false;
    if (from != null && day.compareTo(from) < 0) return false;
    if (to != null && day.compareTo(to) > 0) return false;
    return true;
  }

  /// Applies the Who, Where, What, and date facets to [list], leaving out the
  /// facet named by [skip] (so its own checklist is not narrowed by itself).
  List<LibraryTableRow> _applyFacets(
    List<LibraryTableRow> list, {
    String? skip,
  }) {
    return list.where((r) {
      if (skip != 'who' &&
          !_matchesNames(r.who, _whoFilterNames, _whoFilterMatchAll)) {
        return false;
      }
      if (skip != 'where' &&
          !_matchesNames(r.where, _whereFilterNames, _whereFilterMatchAll)) {
        return false;
      }
      if (skip != 'what' &&
          !_matchesNames(r.what, _whatFilterNames, _whatFilterMatchAll)) {
        return false;
      }
      if (skip != 'date' && !_inCapturedRange(r)) return false;
      return true;
    }).toList();
  }

  Set<String> _availableNames(
    String facet,
    Iterable<String> Function(LibraryTableRow r) pick,
  ) {
    final rows = _applyFacets(_rowsBase, skip: facet);
    final names = <String>{for (final r in rows) ...pick(r)};
    return sortedAlphaBy(names, (n) => n).toSet();
  }

  /// Distinct Who names available to pick in the Who filter checklist, drawn
  /// from the population surviving every other active Folders filter —
  /// A–Z, case-insensitive.
  Set<String> get availableWhoNames => _availableNames('who', (r) => r.who);

  /// Distinct Where labels for the Where filter checklist (same rules).
  Set<String> get availableWhereNames =>
      _availableNames('where', (r) => r.where);

  /// Distinct What (activity) words for the What filter checklist.
  Set<String> get availableWhatNames => _availableNames('what', (r) => r.what);

  List<LibraryTableRow> get filteredSorted {
    var list = _applyFacets(_rowsBase);
    if (sortKeys.isNotEmpty) {
      list = List<LibraryTableRow>.from(list)
        ..sort((a, b) {
          for (final key in sortKeys) {
            final cmp = _compare(a, b, key.column);
            if (cmp != 0) return key.ascending ? cmp : -cmp;
          }
          return a.item.id.compareTo(b.item.id);
        });
    }
    return list;
  }

  /// Visible list rows after nested path grouping (headers + shown item rows).
  List<LibraryVisibleEntry> get visibleEntries {
    return _buildPathGroupedEntries(
      items: filteredSorted,
      expandedSourceDirs: expandedSourceDirs,
    );
  }

  /// Visible entry count (used for pagination).
  int get totalFiltered => visibleEntries.length;

  int get pageCount {
    final n = totalFiltered;
    if (n == 0) return 1;
    return ((n - 1) ~/ pageSize) + 1;
  }

  List<LibraryVisibleEntry> get visiblePageEntries {
    final all = visibleEntries;
    if (all.isEmpty) return const [];
    final start = pageIndex * pageSize;
    if (start >= all.length) return const [];
    final end = (start + pageSize).clamp(0, all.length);
    return all.sublist(start, end);
  }

  /// Replace a loaded row's [Item] (folder Retry, ingest upload/analyze).
  /// Preserves thumbs / who / what / where already on the row.
  /// Inserts a row when the id is not loaded yet (first fetch still in flight).
  ///
  /// When status becomes `tagged`, Folders keeps the previous badge until
  /// who/what/where are fetched for this id.
  void adoptItem(Item item) {
    _adoptedById[item.id] = item;
    final goingTagged = item.processingStatus == ProcessingStatus.tagged;
    final idx = _rows.indexWhere((r) => r.item.id == item.id);
    if (idx < 0) {
      _rows = [
        ..._rows,
        LibraryTableRow(
          item: item,
          heldBadgeStatus: goingTagged ? ProcessingStatus.processing : null,
        ),
      ];
      _notify();
      if (goingTagged) unawaited(_fetchAndApplyKnowledge(item.id));
      return;
    }
    if (!goingTagged) {
      _replaceRow(item.id, (r) => r.copyWith(item: item));
      return;
    }
    _replaceRow(item.id, (r) {
      final held = r.item.processingStatus == ProcessingStatus.tagged
          ? (r.heldBadgeStatus ?? ProcessingStatus.processing)
          : r.item.processingStatus;
      return r.copyWith(
        item: item,
        knowledgeLoaded: false,
        heldBadgeStatus: held,
      );
    });
    unawaited(_fetchAndApplyKnowledge(item.id));
  }

  /// Re-fetch Item + who/what/where + comments for one Folders row (item
  /// detail Save / leave, including when detail was opened from Faces).
  Future<void> refreshRowSummaries(String itemId) {
    return refreshRowSummariesFor([itemId]);
  }

  /// Re-fetch Item + who/what/where + comments for loaded Folders rows.
  ///
  /// Ids that are not in the table are skipped. Person names are fetched
  /// once, then each remaining id is refreshed (alike-face Save siblings).
  Future<void> refreshRowSummariesFor(Iterable<String> itemIds) async {
    if (_disposed) return;
    final ids = <String>[];
    final seen = <String>{};
    for (final id in itemIds) {
      if (!seen.add(id)) continue;
      if (!_rows.any((r) => r.item.id == id)) continue;
      ids.add(id);
    }
    if (ids.isEmpty) return;
    for (final itemId in ids) {
      _replaceRow(
        itemId,
        (r) => r.copyWith(
          who: const [],
          what: const [],
          whereEntries: const [],
          whereRaw: const [],
          comments: const [],
          keyPeriods: const [],
          periodThumbs: const {},
          periodSummaries: const [],
          periodComments: const {},
          knowledgeLoaded: false,
          commentsLoaded: false,
          heldBadgeStatus: r.item.processingStatus == ProcessingStatus.tagged
              ? ProcessingStatus.tagged
              : r.heldBadgeStatus,
        ),
      );
    }
    await _refreshPersonNames();
    for (final itemId in ids) {
      if (_disposed || !_rows.any((r) => r.item.id == itemId)) continue;
      try {
        final fetched = await itemsRepository.getItem(itemId);
        if (_disposed || !_rows.any((r) => r.item.id == itemId)) continue;
        final live = _resolveLiveItem(fetched);
        _adoptedById[itemId] = live;
        _replaceRow(itemId, (r) => r.copyWith(item: live));
        await _fetchAndApplyKnowledge(itemId);
        if (_disposed || !_rows.any((r) => r.item.id == itemId)) continue;
        await _fetchAndApplyComments(itemId);
      } catch (_) {
        if (_disposed) return;
        _replaceRow(
          itemId,
          (r) => r.copyWith(knowledgeLoaded: true, commentsLoaded: true),
        );
      }
    }
  }

  /// Drop in-flight knowledge/comment fetches and show [knowledge] / [comments]
  /// on the row immediately. A later [refreshRowCellsQuiet] confirms them.
  void adoptRowDetails(
    String itemId, {
    ItemKnowledge? knowledge,
    List<Comment>? comments,
  }) {
    if (_disposed) return;
    if (!_rows.any((r) => r.item.id == itemId)) return;
    if (knowledge != null) _bumpSeq(_knowledgeSeq, itemId);
    if (comments != null) _bumpSeq(_commentsSeq, itemId);
    final grouped = knowledge == null
        ? null
        : groupDisplayTagsByDimension(knowledge);
    final itemWhere = knowledge == null
        ? const <String>[]
        : groupItemLevelTagsByDimension(
            knowledge.tags,
          )['where']!.map((tag) => tag.value).toList();
    _replaceRow(itemId, (r) {
      if (knowledge == null && comments == null) return r;
      final periodComments = comments == null
          ? r.periodComments
          : _commentBodiesByPeriod(comments);
      return r.copyWith(
        knowledge: knowledge,
        who: knowledge == null
            ? null
            : whoColumnValues(knowledge, _personNamesById),
        what: grouped == null
            ? null
            : grouped['what']!.map((tag) => tag.value).toList(),
        whatLabels: grouped == null
            ? null
            : whatColumnLabels(grouped['what']!, _personNamesById),
        whereRaw: grouped == null
            ? null
            : grouped['where']!.map((tag) => tag.value).toList(),
        keyPeriods: knowledge?.keyPeriods,
        periodSummaries: knowledge == null
            ? null
            : _folderPeriodSummaries(
                knowledge: knowledge,
                itemWhereRaw: itemWhere,
                periodComments: periodComments,
              ),
        comments: comments == null
            ? null
            : [
                for (final comment in comments)
                  if (comment.keyPeriodId == null && comment.deletedAt == null)
                    comment.body,
              ],
        periodComments: comments == null ? null : periodComments,
        commentRecords: comments,
        knowledgeLoaded: knowledge == null ? null : true,
        commentsLoaded: comments == null ? null : true,
      );
    });
  }

  Map<String, List<String>> _commentBodiesByPeriod(List<Comment> comments) {
    final byPeriod = <String, List<String>>{};
    for (final comment in comments) {
      if (comment.deletedAt != null) continue;
      final periodId = comment.keyPeriodId;
      if (periodId == null) continue;
      byPeriod.putIfAbsent(periodId, () => []).add(comment.body);
    }
    return byPeriod;
  }

  /// Re-fetch who/what/where/comments without blanking the row to "…".
  ///
  /// Inline cell edits use this so the table stays readable while the new
  /// values land. Ids that are not loaded are skipped.
  Future<void> refreshRowCellsQuiet(Iterable<String> itemIds) async {
    if (_disposed) return;
    final ids = <String>[];
    final seen = <String>{};
    for (final id in itemIds) {
      if (!seen.add(id)) continue;
      if (!_rows.any((r) => r.item.id == id)) continue;
      ids.add(id);
    }
    if (ids.isEmpty) return;
    await _refreshPersonNames();
    for (final itemId in ids) {
      if (_disposed || !_rows.any((r) => r.item.id == itemId)) continue;
      await _fetchAndApplyKnowledge(itemId);
      if (_disposed || !_rows.any((r) => r.item.id == itemId)) continue;
      await _fetchAndApplyComments(itemId);
    }
  }

  /// Drop cached place labels so an edited where tag resolves again.
  void clearWhereLabelCache() {
    _whereLabels.clearCache();
  }

  static int _processingRank(ProcessingStatus status) {
    switch (status) {
      case ProcessingStatus.pending:
        return 0;
      case ProcessingStatus.awaitingModelAccess:
        return 1;
      case ProcessingStatus.processing:
        return 2;
      case ProcessingStatus.tagged:
      case ProcessingStatus.failed:
      case ProcessingStatus.cancelled:
      case ProcessingStatus.refused:
        return 3;
    }
  }

  Item _resolveLiveItem(Item fetched) {
    final adopted = _adoptedById[fetched.id];
    if (adopted == null) return fetched;
    if (_processingRank(adopted.processingStatus) >=
        _processingRank(fetched.processingStatus)) {
      return adopted;
    }
    return fetched;
  }

  /// Item rows on the current visible page (excludes path group headers).
  /// One [LibraryTableRow] per item even when a video expands to period rows.
  List<LibraryTableRow> get pageRows {
    final seen = <String>{};
    return [
      for (final e in visiblePageEntries)
        if (e is LibraryItemEntry && seen.add(e.row.item.id)) e.row,
    ];
  }

  Future<void> load() async {
    if (_disposed) return;
    final gen = DateTime.now().microsecondsSinceEpoch;
    _loadGeneration = gen;
    final showSpinner = !hasLoadedOnce;
    if (showSpinner) {
      loading = true;
      error = null;
      _notify();
    } else {
      error = null;
    }

    try {
      try {
        final items = await itemsRepository.listItems(status: statusFilter);
        if (_loadGeneration != gen) return;
        _thumbCache.clear();
        expandedWho.clear();
        expandedWhere.clear();
        expandedComments.clear();
        final previousById = {for (final r in _rows) r.item.id: r};
        // Keep folder expand/collapse across reload (e.g. after delete).
        // Prefer live-adopted status so an overlapping GET cannot revert tagged.
        _rows = [
          for (final item in items)
            previousById[item.id]?.copyWith(item: _resolveLiveItem(item)) ??
                LibraryTableRow(item: _resolveLiveItem(item)),
        ];
        _pruneExpandedSourceDirs();
        _autoExpandSiblingFolderParents(filteredSorted);
        pageIndex = 0;
        loading = false;
        hasLoadedOnce = true;
        _notify();

        if (_disposed || _loadGeneration != gen) return;
        await _refreshPersonNames();
        if (_disposed || _loadGeneration != gen) return;

        unawaited(_warmThumbs(gen));
        unawaited(_warmKnowledge(gen));
        unawaited(_warmComments(gen));
      } catch (e) {
        if (_loadGeneration != gen) return;
        error = e;
        loading = false;
        hasLoadedOnce = true;
        _notify();
      }
    } finally {
      _loadFuture = null;
    }
  }

  void setFilterQuery(String value) {
    filterQuery = value;
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// Snapshot of Folders look for the open collection.
  CollectionLibraryUi captureCollectionLibraryUi() {
    return CollectionLibraryUi(
      filterQuery: filterQuery,
      statusFilter: statusFilter?.wire,
      sortKeys: [
        for (final k in sortKeys)
          CollectionSortKey(k.column.name, ascending: k.ascending),
      ],
      expandedDirs: _collectionExpandedBaseline,
    );
  }

  /// Restore expanded folder rows from the collection page look.
  /// Query / status / sort live on Views; All is every collection item.
  Future<void> applyCollectionLibraryUi(CollectionLibraryUi ui) async {
    pageIndex = 0;
    _collectionExpandedBaseline = List<String>.from(ui.expandedDirs);
    expandedSourceDirs
      ..clear()
      ..addAll(ui.expandedDirs);
    final branches = _multiChildFolderParentPaths(filteredSorted);
    if (ui.expandedDirs.isEmpty) {
      expandedSourceDirs.addAll(branches);
    }
    _seededBranchParents
      ..clear()
      ..addAll(branches);
    _notify();
  }

  /// Snapshot of Folders filters/sort for a saved View.
  LibraryViewFilters captureViewFilters() {
    final who = whoFilterNames.toList()..sort(compareLabelsAlpha);
    return LibraryViewFilters(
      filterQuery: filterQuery,
      statusFilter: statusFilter?.wire,
      whoNames: who,
      whoMatchAll: whoFilterMatchAll,
      whereNames: (whereFilterNames.toList()..sort(compareLabelsAlpha)),
      whereMatchAll: whereFilterMatchAll,
      whatNames: (whatFilterNames.toList()..sort(compareLabelsAlpha)),
      whatMatchAll: whatFilterMatchAll,
      capturedFrom: _capturedFrom,
      capturedTo: _capturedTo,
      hiddenItemsFilter: hiddenItemsFilter.name,
      sortKeys: [
        for (final k in sortKeys)
          CollectionSortKey(k.column.name, ascending: k.ascending),
      ],
      hiddenFolders: (hiddenFolders.toList()..sort()),
      hiddenItemIds: (hiddenItemIds.toList()..sort()),
      expandedDirs: _expandedDirsForPersist(),
    );
  }

  /// Null when the live open set is the automatic sibling-folder expand,
  /// so All and an untouched view do not store a list.
  List<String>? _expandedDirsForPersist() {
    final live = expandedSourceDirs.toList()..sort();
    final automatic = _multiChildFolderParentPaths(filteredSorted).toList()
      ..sort();
    if (live.length == automatic.length) {
      final auto = automatic.toSet();
      if (live.every(auto.contains)) return null;
    }
    return live;
  }

  /// Snapshot written to a View: Hide-column stays inspect-only.
  LibraryViewFilters persistableViewFilters() {
    final current = captureViewFilters();
    final hide = activeViewId == null
        ? HiddenItemsFilter.both.name
        : (activeViewSnapshot?.hiddenItemsFilter ??
              HiddenItemsFilter.both.name);
    return current.copyWith(hiddenItemsFilter: hide);
  }

  /// Restore Folders filters/sort from a View.
  Future<void> applyLibraryViewFilters(LibraryViewFilters f) async {
    filterQuery = f.filterQuery;
    pageIndex = 0;
    sortKeys = [
      for (final k in f.sortKeys)
        if (_sortColumnFromName(k.column) != null)
          LibrarySortKey(
            _sortColumnFromName(k.column)!,
            ascending: k.ascending,
          ),
    ];
    _whoFilterNames = Set<String>.from(f.whoNames);
    _whoFilterMatchAll = f.whoMatchAll;
    _whereFilterNames = Set<String>.from(f.whereNames);
    _whereFilterMatchAll = f.whereMatchAll;
    _whatFilterNames = Set<String>.from(f.whatNames);
    _whatFilterMatchAll = f.whatMatchAll;
    _capturedFrom = _normalizeDay(f.capturedFrom);
    _capturedTo = _normalizeDay(f.capturedTo);
    HiddenItemsFilter nextHidden = HiddenItemsFilter.both;
    for (final v in HiddenItemsFilter.values) {
      if (v.name == f.hiddenItemsFilter) {
        nextHidden = v;
        break;
      }
    }
    _hiddenItemsFilter = nextHidden;
    _hiddenFolders = {
      for (final d in f.hiddenFolders)
        if (normalizeLeafFolder(d) case final k when k.isNotEmpty) k,
    };
    _hiddenItemIds = {
      for (final id in f.hiddenItemIds)
        if (id.isNotEmpty) id,
    };
    ProcessingStatus? nextStatus;
    final raw = f.statusFilter;
    if (raw != null && raw.isNotEmpty) {
      try {
        nextStatus = ProcessingStatus.fromWire(raw);
      } catch (_) {
        nextStatus = null;
      }
    }
    if (nextStatus != statusFilter) {
      statusFilter = nextStatus;
      await load();
    }
    _applyViewExpandedDirs(f.expandedDirs);
    _notify();
  }

  /// [dirs] null restores the automatic expand. An explicit list replaces
  /// the open set and seeds branch parents so a later reload does not reopen
  /// a folder this view collapsed.
  void _applyViewExpandedDirs(List<String>? dirs) {
    final branches = _multiChildFolderParentPaths(filteredSorted);
    expandedSourceDirs
      ..clear()
      ..addAll(dirs ?? branches);
    _seededBranchParents
      ..clear()
      ..addAll(branches);
  }

  static LibrarySortColumn? _sortColumnFromName(String name) {
    for (final c in LibrarySortColumn.values) {
      if (c.name == name) return c;
    }
    return null;
  }

  void setCollectionLeafFolders(Set<String>? folders) {
    final prev = collectionLeafFolders;
    if (prev == null && folders == null) return;
    if (prev != null &&
        folders != null &&
        prev.length == folders.length &&
        prev.containsAll(folders)) {
      return;
    }
    collectionLeafFolders = folders;
    pageIndex = 0;
    _autoExpandSiblingFolderParents(filteredSorted);
    _notify();
  }

  Future<void> setStatusFilter(ProcessingStatus? status) async {
    statusFilter = status;
    await load();
    _scheduleViewCommit();
  }

  /// Click a column header (Cliptorium-style).
  ///
  /// [multiColumn] false: cycle primary asc → desc → none (single key).
  /// [multiColumn] true: append as next key, or cycle that key asc → desc → remove.
  void toggleSort(LibrarySortColumn column, {bool multiColumn = false}) {
    if (!multiColumn) {
      if (sortKeys.isNotEmpty && sortKeys.first.column == column) {
        final primary = sortKeys.first;
        if (primary.ascending) {
          sortKeys = [LibrarySortKey(column, ascending: false)];
        } else {
          sortKeys = const [];
        }
      } else {
        sortKeys = [LibrarySortKey(column)];
      }
    } else {
      final idx = sortKeys.indexWhere((k) => k.column == column);
      if (idx < 0) {
        sortKeys = [...sortKeys, LibrarySortKey(column)];
      } else {
        final next = List<LibrarySortKey>.from(sortKeys);
        final key = next[idx];
        if (key.ascending) {
          next[idx] = LibrarySortKey(column, ascending: false);
          sortKeys = next;
        } else {
          next.removeAt(idx);
          sortKeys = next;
        }
      }
    }
    pageIndex = 0;
    _notifyViewMutation();
  }

  /// When multi-column sort is disabled, keep only the primary sort column.
  void enforceSingleColumn() {
    if (sortKeys.length <= 1) return;
    sortKeys = [sortKeys.first];
    pageIndex = 0;
    _notify();
  }

  /// Re-resolve display where labels from loaded knowledge (prefs change).
  Future<void> refreshWhereLabels() async {
    final snapshot = List<LibraryTableRow>.from(_rows);
    for (final row in snapshot) {
      if (!row.knowledgeLoaded) continue;
      final knowledge = row.knowledge;
      if (knowledge == null) continue;
      final itemTags = groupDisplayTagsByDimension(knowledge)['where']!;
      final itemWhere = itemTags.isEmpty
          ? null
          : await _resolveWhereTags(itemTags);
      final periodSummaries = <PeriodFolderSummary>[];
      for (final summary in row.periodSummaries) {
        final tags = _whereTagsForPeriod(knowledge, summary.period);
        if (tags.isEmpty) {
          periodSummaries.add(summary.copyWith(whereEntries: const []));
          continue;
        }
        periodSummaries.add(
          summary.copyWith(whereEntries: await _resolveWhereTags(tags)),
        );
      }
      _replaceRow(
        row.item.id,
        (r) => r.copyWith(
          whereEntries: itemWhere ?? r.whereEntries,
          periodSummaries: periodSummaries,
        ),
      );
    }
  }

  /// City names already stored on loaded rows (suggestions for the City field).
  List<String> cityNames() {
    final seen = <String>{};
    final out = <String>[];
    void add(Tag tag) {
      if (!whereTagIsCity(tag)) return;
      if (parseLatLngTag(tag.value) != null) return;
      final name = tag.value.trim();
      if (name.isEmpty) return;
      if (!seen.add(name.toLowerCase())) return;
      out.add(name);
    }

    for (final row in _rows) {
      final knowledge = row.knowledge;
      if (knowledge == null) continue;
      for (final tag in knowledge.tags) {
        add(tag);
      }
      for (final period in knowledge.keyPeriods) {
        for (final tag in period.tags) {
          add(tag);
        }
      }
    }
    out.sort(compareLabelsAlpha);
    return out;
  }

  Future<List<WhereDisplay>> _resolveWhereTags(List<Tag> tags) {
    return _whereLabels
        .resolveTaggedAll([
          for (final tag in tags) (value: tag.value, city: whereTagIsCity(tag)),
        ])
        .then(collapseWhereDisplays);
  }

  List<Tag> _whereTagsForPeriod(
    ItemKnowledge knowledge,
    KeyPeriodKnowledge period,
  ) {
    final periodTags = groupPeriodTagsByDimension(period)['where']!;
    if (periodTags.isNotEmpty) return periodTags;
    return groupItemLevelTagsByDimension(knowledge.tags)['where']!;
  }

  void setPage(int index) {
    pageIndex = index.clamp(0, pageCount - 1);
    _notify();
  }

  void toggleExpandWho(String itemId) {
    if (!expandedWho.add(itemId)) expandedWho.remove(itemId);
    _notify();
  }

  void toggleExpandWhere(String itemId) {
    if (!expandedWhere.add(itemId)) expandedWhere.remove(itemId);
    _notify();
  }

  void toggleExpandComments(String itemId) {
    if (!expandedComments.add(itemId)) expandedComments.remove(itemId);
    _notify();
  }

  /// Expand or collapse a multi-item source directory group.
  void toggleCollapseSourceDir(String dir) {
    if (!expandedSourceDirs.add(dir)) expandedSourceDirs.remove(dir);
    _notifyViewMutation();
  }

  /// Replace the open path-group folders (Folders undo/redo).
  void replaceExpandedSourceDirs(Iterable<String> dirs) {
    expandedSourceDirs
      ..clear()
      ..addAll(dirs);
    _notify();
  }

  /// Drop expanded folder keys that no longer appear in the loaded rows
  /// (or as ancestors of those paths).
  void _pruneExpandedSourceDirs() {
    if (expandedSourceDirs.isEmpty && _seededBranchParents.isEmpty) return;
    final valid = <String>{};
    final ctx = p.posix;
    for (final row in _rows) {
      var dir = row.sourceDir;
      while (dir.isNotEmpty && dir != '.') {
        valid.add(dir);
        final parent = ctx.dirname(dir);
        if (parent == dir) break;
        dir = parent;
      }
    }
    expandedSourceDirs.removeWhere((d) => !valid.contains(d));
    _seededBranchParents.removeWhere((d) => !valid.contains(d));
  }

  /// First time a parent has 2+ subdirectory children, expand it so sibling
  /// folders are visible. File-only groups (no subdirs) stay collapsed.
  void _autoExpandSiblingFolderParents(List<LibraryTableRow> items) {
    final branches = _multiChildFolderParentPaths(items);
    for (final dir in branches) {
      if (_seededBranchParents.contains(dir)) continue;
      _seededBranchParents.add(dir);
      expandedSourceDirs.add(dir);
    }
    _seededBranchParents.removeWhere((d) => !branches.contains(d));
  }

  /// Absolute paths of directory nodes that have two or more child folders.
  static Set<String> _multiChildFolderParentPaths(List<LibraryTableRow> items) {
    if (items.isEmpty) return {};
    final ctx = p.posix;
    final root = _PathNode(segment: '', absolutePath: '');
    for (final row in items) {
      final dir = row.sourceDir;
      if (dir.isEmpty) continue;
      root.insert(row, dir, ctx);
    }
    final out = <String>{};
    void walk(_PathNode node) {
      if (node.children.length >= 2 && node.absolutePath.isNotEmpty) {
        out.add(node.absolutePath);
      }
      for (final child in node.children.values) {
        walk(child);
      }
    }

    walk(root);
    return out;
  }

  /// Display name for an assigned person, once the persons list has loaded.
  String? personName(String? personId) {
    if (personId == null || personId.isEmpty) return null;
    final name = _personNamesById[personId]?.trim();
    if (name == null || name.isEmpty) return null;
    return name;
  }

  /// Person id → name for What labels. Empty until the persons list loads.
  Map<String, String> get personNamesById => _personNamesById;

  /// Named people for Folders Edit Who dropdowns, A–Z case-insensitive.
  List<Person> get persons => _persons;

  Future<void> _refreshPersonNames() async {
    if (_disposed) return;
    final repo = personsRepository;
    if (repo == null) {
      _applyPersonList(const []);
      return;
    }
    try {
      final people = await repo.listPersons();
      if (_disposed) return;
      _applyPersonList(people);
    } catch (_) {
      if (_disposed) return;
      _applyPersonList(const []);
    }
  }

  void _applyPersonList(List<Person> people) {
    final sorted = sortedAlphaBy(people, (person) => person.name);
    final listChanged = !_samePersons(_persons, sorted);
    _persons = sorted;
    _personNamesById = {for (final person in sorted) person.id: person.name};
    final notified = _recomputeWhatLabels();
    if (listChanged && !notified) _notify();
  }

  bool _samePersons(List<Person> a, List<Person> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].name != b[i].name) return false;
    }
    return true;
  }

  /// Rebuild What display labels from the current person names. The stored
  /// activity words in [LibraryTableRow.what] stay unchanged.
  ///
  /// Returns whether listeners were notified.
  bool _recomputeWhatLabels() {
    if (_rows.isEmpty) return false;
    var changed = false;
    final next = <LibraryTableRow>[];
    for (final row in _rows) {
      final knowledge = row.knowledge;
      if (knowledge == null) {
        next.add(row);
        continue;
      }
      final grouped = groupDisplayTagsByDimension(knowledge);
      final labels = whatColumnLabels(grouped['what']!, _personNamesById);
      final summaries = [
        for (final summary in row.periodSummaries)
          summary.copyWith(
            whatLabels: whatColumnLabelsForPeriod(
              summary.period,
              _personNamesById,
            ),
          ),
      ];
      changed = true;
      next.add(row.copyWith(whatLabels: labels, periodSummaries: summaries));
    }
    if (!changed) return false;
    _rows = next;
    _notify();
    return true;
  }

  Future<void> _warmThumbs(int gen) async {
    if (_disposed || _loadGeneration != gen) return;
    final snapshot = List<LibraryTableRow>.from(_rows);
    for (final row in snapshot) {
      if (_loadGeneration != gen) return;
      final thumb = await _thumbCache.resolve(row.item);
      if (_loadGeneration != gen) return;
      _replaceRow(row.item.id, (r) => r.copyWith(thumb: thumb));
    }
  }

  Future<void> _warmPeriodThumbs(
    String itemId,
    List<KeyPeriodKnowledge> periods, {
    int? loadGen,
    required int knowledgeSeq,
  }) async {
    final tiles = foldersKeyPeriodTiles(periods);
    if (tiles.isEmpty) return;
    for (final period in tiles) {
      if (!_seqCurrent(_knowledgeSeq, itemId, knowledgeSeq, loadGen: loadGen)) {
        return;
      }
      final row = rowById(itemId);
      if (row == null) return;
      if (row.item.type != ItemType.video) return;
      final thumb = await _thumbCache.resolveKeyPeriod(
        row.item,
        keyPeriodId: period.id,
        timestampMs: keyPeriodThumbTimestampMs(period),
      );
      if (!_seqCurrent(_knowledgeSeq, itemId, knowledgeSeq, loadGen: loadGen)) {
        return;
      }
      _replaceRow(itemId, (r) {
        final next = Map<String, LocalThumbResult>.from(r.periodThumbs);
        next[period.id] = thumb;
        return r.copyWith(periodThumbs: next);
      });
    }
  }

  int _bumpSeq(Map<String, int> seqs, String id) =>
      seqs[id] = (seqs[id] ?? 0) + 1;

  bool _seqCurrent(Map<String, int> seqs, String id, int seq, {int? loadGen}) {
    if (_disposed) return false;
    if (loadGen != null && _loadGeneration != loadGen) return false;
    return seqs[id] == seq;
  }

  List<PeriodFolderSummary> _folderPeriodSummaries({
    required ItemKnowledge knowledge,
    required List<String> itemWhereRaw,
    required Map<String, List<String>> periodComments,
    Map<String, List<WhereDisplay>> whereEntriesByPeriodId = const {},
  }) {
    return [
      for (final period in foldersKeyPeriodTiles(knowledge.keyPeriods))
        PeriodFolderSummary(
          period: period,
          who: whoColumnValuesForPeriod(knowledge, period, _personNamesById),
          what: whatColumnValuesForPeriod(period),
          whatLabels: whatColumnLabelsForPeriod(period, _personNamesById),
          whereRaw: whereRawForPeriod(period, itemLevelWhereRaw: itemWhereRaw),
          whereEntries: whereEntriesByPeriodId[period.id] ?? const [],
          comments: periodComments[period.id] ?? const [],
        ),
    ];
  }

  Future<void> _fetchAndApplyKnowledge(String id, {int? loadGen}) async {
    final seq = _bumpSeq(_knowledgeSeq, id);
    ItemKnowledge? parsed;
    try {
      final knowledge = await itemsRepository.getKnowledge(id);
      parsed = knowledge;
      if (!_seqCurrent(_knowledgeSeq, id, seq, loadGen: loadGen)) return;
      final grouped = groupDisplayTagsByDimension(knowledge);
      final itemGrouped = groupItemLevelTagsByDimension(knowledge.tags);
      final whereRaw = grouped['where']!.map((t) => t.value).toList();
      final itemWhereRaw = itemGrouped['where']!.map((t) => t.value).toList();
      _replaceRow(
        id,
        (r) => r.copyWith(
          who: whoColumnValues(knowledge, _personNamesById),
          what: grouped['what']!.map((t) => t.value).toList(),
          whatLabels: whatColumnLabels(grouped['what']!, _personNamesById),
          whereRaw: whereRaw,
          keyPeriods: knowledge.keyPeriods,
          periodThumbs: const {},
          periodSummaries: _folderPeriodSummaries(
            knowledge: knowledge,
            itemWhereRaw: itemWhereRaw,
            periodComments: r.periodComments,
          ),
          knowledge: knowledge,
          knowledgeLoaded: true,
        ),
      );
      unawaited(
        _warmPeriodThumbs(
          id,
          knowledge.keyPeriods,
          loadGen: loadGen,
          knowledgeSeq: seq,
        ),
      );
      final whereEntries = await _resolveWhereTags(grouped['where']!);
      if (!_seqCurrent(_knowledgeSeq, id, seq, loadGen: loadGen)) return;
      final whereByPeriod = <String, List<WhereDisplay>>{};
      for (final period in foldersKeyPeriodTiles(knowledge.keyPeriods)) {
        whereByPeriod[period.id] = await _resolveWhereTags(
          _whereTagsForPeriod(knowledge, period),
        );
        if (!_seqCurrent(_knowledgeSeq, id, seq, loadGen: loadGen)) return;
      }
      _replaceRow(
        id,
        (r) => r.copyWith(
          whereEntries: whereEntries,
          periodSummaries: _folderPeriodSummaries(
            knowledge: knowledge,
            itemWhereRaw: itemWhereRaw,
            periodComments: r.periodComments,
            whereEntriesByPeriodId: whereByPeriod,
          ),
        ),
      );
    } catch (_) {
      if (!_seqCurrent(_knowledgeSeq, id, seq, loadGen: loadGen)) return;
      final knowledge = parsed;
      _replaceRow(id, (r) {
        if (knowledge == null) {
          return r.copyWith(knowledgeLoaded: true);
        }
        return r.copyWith(
          keyPeriods: knowledge.keyPeriods,
          knowledge: knowledge,
          knowledgeLoaded: true,
        );
      });
    }
  }

  Future<void> _fetchAndApplyComments(String id, {int? loadGen}) async {
    final seq = _bumpSeq(_commentsSeq, id);
    try {
      final list = await commentsRepository.listItemComments(id);
      if (!_seqCurrent(_commentsSeq, id, seq, loadGen: loadGen)) return;
      final bodies = list
          .where((c) => c.keyPeriodId == null && c.deletedAt == null)
          .map((c) => c.body)
          .toList();
      final byPeriod = <String, List<String>>{};
      for (final comment in list) {
        if (comment.deletedAt != null) continue;
        final periodId = comment.keyPeriodId;
        if (periodId == null) continue;
        byPeriod.putIfAbsent(periodId, () => []).add(comment.body);
      }
      _replaceRow(
        id,
        (r) => r.copyWith(
          comments: bodies,
          periodComments: byPeriod,
          commentRecords: list,
          commentsLoaded: true,
          periodSummaries: [
            for (final summary in r.periodSummaries)
              summary.copyWith(
                comments: byPeriod[summary.period.id] ?? const [],
              ),
          ],
        ),
      );
    } catch (_) {
      if (!_seqCurrent(_commentsSeq, id, seq, loadGen: loadGen)) return;
      _replaceRow(id, (r) => r.copyWith(commentsLoaded: true));
    }
  }

  Future<void> _warmKnowledge(int gen) async {
    if (_disposed || _loadGeneration != gen) return;
    knowledgeWarming = true;
    _notify();
    final ids = _rows.map((r) => r.item.id).toList();
    var cursor = 0;
    Future<void> worker() async {
      while (true) {
        if (_loadGeneration != gen) return;
        final i = cursor++;
        if (i >= ids.length) return;
        await _fetchAndApplyKnowledge(ids[i], loadGen: gen);
      }
    }

    final workers = List.generate(
      knowledgeConcurrency.clamp(1, 16),
      (_) => worker(),
    );
    await Future.wait(workers);
    if (_loadGeneration != gen) return;
    knowledgeWarming = false;
    _notify();
  }

  Future<void> _warmComments(int gen) async {
    if (_disposed || _loadGeneration != gen) return;
    final ids = _rows.map((r) => r.item.id).toList();
    var cursor = 0;
    Future<void> worker() async {
      while (true) {
        if (_loadGeneration != gen) return;
        final i = cursor++;
        if (i >= ids.length) return;
        await _fetchAndApplyComments(ids[i], loadGen: gen);
      }
    }

    final workers = List.generate(
      knowledgeConcurrency.clamp(1, 16),
      (_) => worker(),
    );
    await Future.wait(workers);
  }

  void _replaceRow(
    String itemId,
    LibraryTableRow Function(LibraryTableRow) map,
  ) {
    final idx = _rows.indexWhere((r) => r.item.id == itemId);
    if (idx < 0) return;
    final next = List<LibraryTableRow>.from(_rows);
    next[idx] = map(next[idx]);
    _rows = next;
    _notify();
  }

  static int _compare(
    LibraryTableRow a,
    LibraryTableRow b,
    LibrarySortColumn column,
  ) {
    String primary(LibraryTableRow r) {
      switch (column) {
        case LibrarySortColumn.who:
          return r.who.join(', ');
        case LibrarySortColumn.what:
          return r.what.join(', ');
        case LibrarySortColumn.where:
          return r.where.join(', ');
        case LibrarySortColumn.source:
          return r.sourceLabel;
        case LibrarySortColumn.comment:
          return r.comments.join(', ');
        case LibrarySortColumn.type:
          return r.item.type.wire;
        case LibrarySortColumn.status:
          return r.item.processingStatus.wire;
      }
    }

    return primary(a).toLowerCase().compareTo(primary(b).toLowerCase());
  }
}

/// Folders table. Do not depend on desktop prefs: that snapshot churns on disk
/// load, and recreating this controller orphans listeners
/// (Views auto-mint, page-look sync) bound to the prior instance. Live prefs
/// are pushed onto the existing controller (Folders listen / Settings).
final libraryTableControllerProvider =
    ChangeNotifierProvider.autoDispose<LibraryTableController>(
      (ref) {
        return LibraryTableController(
          itemsRepository: ref.watch(itemsRepositoryProvider),
          commentsRepository: ref.watch(commentsRepositoryProvider),
          personsRepository: ref.watch(personsRepositoryProvider),
          whereLabelResolver: ref.watch(whereLabelResolverProvider),
        );
      },
      dependencies: [
        itemsRepositoryProvider,
        commentsRepositoryProvider,
        personsRepositoryProvider,
        whereLabelResolverProvider,
      ],
    );

/// Builds a compressed directory trie and flattens it to visible library rows.
List<LibraryVisibleEntry> _buildPathGroupedEntries({
  required List<LibraryTableRow> items,
  required Set<String> expandedSourceDirs,
  p.Context? pathContext,
}) {
  final ctx = pathContext ?? p.posix;
  if (items.isEmpty) return const [];

  final indexOf = <String, int>{
    for (var i = 0; i < items.length; i++) items[i].item.id: i,
  };

  final root = _PathNode(segment: '', absolutePath: '');
  final noPath = <LibraryTableRow>[];
  for (final row in items) {
    final dir = row.sourceDir;
    if (dir.isEmpty) {
      noPath.add(row);
      continue;
    }
    root.insert(row, dir, ctx);
  }

  final out = <LibraryVisibleEntry>[];
  final tops = <_TopEmit>[];

  for (final child in root.children.values) {
    for (final topNode in _collectTopNodes(child)) {
      tops.add(
        _TopEmit(
          sortLabel: leafFolderLabel(topNode.absolutePath),
          tiebreak: topNode.absolutePath,
          emit: (list) => _emitPathNode(
            node: topNode,
            depth: 0,
            parentAbs: null,
            expandedSourceDirs: expandedSourceDirs,
            indexOf: indexOf,
            ctx: ctx,
            out: list,
          ),
        ),
      );
    }
  }
  for (final row in noPath) {
    tops.add(
      _TopEmit(
        sortLabel: row.sourceLabel,
        tiebreak: row.item.id,
        emit: (list) => _emitItemEntries(
          row: row,
          depth: 0,
          sourceDisplay: row.sourceLabel,
          out: list,
        ),
      ),
    );
  }
  tops.sort(_compareTopEmits);
  for (final top in tops) {
    top.emit(out);
  }
  return out;
}

class _TopEmit {
  _TopEmit({
    required this.sortLabel,
    required this.tiebreak,
    required this.emit,
  });

  final String sortLabel;
  final String tiebreak;
  final void Function(List<LibraryVisibleEntry>) emit;
}

int _compareTopEmits(_TopEmit a, _TopEmit b) {
  final byLabel = compareLabelsAlpha(a.sortLabel, b.sortLabel);
  return byLabel != 0 ? byLabel : compareLabelsAlpha(a.tiebreak, b.tiebreak);
}

int _compareFolderNodes(_PathNode a, _PathNode b) {
  final ca = a.compressed;
  final cb = b.compressed;
  final byLabel = compareLabelsAlpha(
    leafFolderLabel(ca.absolutePath),
    leafFolderLabel(cb.absolutePath),
  );
  if (byLabel != 0) return byLabel;
  return compareLabelsAlpha(ca.absolutePath, cb.absolutePath);
}

/// True for `/` or a Windows drive root — never a useful library group header.
bool _isFsRoot(String path) {
  if (path == '/' || path == r'\') return true;
  return RegExp(r'^[A-Za-z]:\\?$').hasMatch(path);
}

/// Top-level forest nodes: skip bare filesystem roots so unrelated trees
/// (e.g. /fixture_a vs /fixture_b) stay separate.
List<_PathNode> _collectTopNodes(_PathNode node) {
  if (_isFsRoot(node.absolutePath) &&
      node.files.isEmpty &&
      node.children.isNotEmpty) {
    return [
      for (final child in node.children.values) ..._collectTopNodes(child),
    ];
  }
  return [node.compressed];
}

class _PathNode {
  _PathNode({required this.segment, required this.absolutePath});

  final String segment;
  final String absolutePath;
  final Map<String, _PathNode> children = {};
  final List<LibraryTableRow> files = [];

  int get itemCount {
    var n = files.length;
    for (final c in children.values) {
      n += c.itemCount;
    }
    return n;
  }

  /// Collapse unary directory chains (single child, no files).
  _PathNode get compressed {
    var n = this;
    while (n.children.length == 1 && n.files.isEmpty) {
      n = n.children.values.single;
    }
    return n;
  }

  void insert(LibraryTableRow row, String dir, p.Context ctx) {
    final parts = ctx.split(ctx.normalize(dir));
    var node = this;
    for (final part in parts) {
      if (part.isEmpty) continue;
      node = node.children.putIfAbsent(part, () {
        final abs = node.absolutePath.isEmpty
            ? part
            : ctx.join(node.absolutePath, part);
        return _PathNode(segment: part, absolutePath: abs);
      });
    }
    node.files.add(row);
  }

  int firstIndex(Map<String, int> indexOf) {
    var best = 1 << 30;
    for (final f in files) {
      final i = indexOf[f.item.id];
      if (i != null && i < best) best = i;
    }
    for (final c in children.values) {
      final i = c.firstIndex(indexOf);
      if (i < best) best = i;
    }
    return best;
  }

  List<LibraryTableRow> allFilesOrdered(Map<String, int> indexOf) {
    final all = <LibraryTableRow>[...files];
    for (final c in children.values) {
      all.addAll(c.allFilesOrdered(indexOf));
    }
    all.sort(
      (a, b) => (indexOf[a.item.id] ?? 0).compareTo(indexOf[b.item.id] ?? 0),
    );
    return all;
  }
}

void _emitPathNode({
  required _PathNode node,
  required int depth,
  required String? parentAbs,
  required Set<String> expandedSourceDirs,
  required Map<String, int> indexOf,
  required p.Context ctx,
  required List<LibraryVisibleEntry> out,
}) {
  final count = node.itemCount;
  if (count < 2) {
    _emitSingletonFiles(
      node: node,
      depth: depth,
      parentAbs: parentAbs,
      indexOf: indexOf,
      ctx: ctx,
      out: out,
    );
    return;
  }

  final label = parentAbs == null || parentAbs.isEmpty
      ? node.absolutePath
      : ctx.relative(node.absolutePath, from: parentAbs);
  final collapsed = !expandedSourceDirs.contains(node.absolutePath);
  out.add(
    LibraryPathGroupHeader(
      dir: node.absolutePath,
      label: label,
      count: count,
      collapsed: collapsed,
      depth: depth,
    ),
  );
  if (collapsed) return;

  _emitPathChildren(
    parent: node,
    depth: depth + 1,
    parentAbs: node.absolutePath,
    expandedSourceDirs: expandedSourceDirs,
    indexOf: indexOf,
    ctx: ctx,
    out: out,
  );
}

void _emitPathChildren({
  required _PathNode parent,
  required int depth,
  required String parentAbs,
  required Set<String> expandedSourceDirs,
  required Map<String, int> indexOf,
  required p.Context ctx,
  required List<LibraryVisibleEntry> out,
}) {
  final kids = parent.children.values.toList()..sort(_compareFolderNodes);
  for (final child in kids) {
    _emitPathNode(
      node: child.compressed,
      depth: depth,
      parentAbs: parentAbs,
      expandedSourceDirs: expandedSourceDirs,
      indexOf: indexOf,
      ctx: ctx,
      out: out,
    );
  }

  final direct = List<LibraryTableRow>.from(parent.files)
    ..sort(
      (a, b) => (indexOf[a.item.id] ?? 0).compareTo(indexOf[b.item.id] ?? 0),
    );
  for (final row in direct) {
    _emitItemEntries(
      row: row,
      depth: depth,
      sourceDisplay: ctx.relative(row.sourceLabel, from: parentAbs),
      out: out,
    );
  }
}

void _emitSingletonFiles({
  required _PathNode node,
  required int depth,
  required String? parentAbs,
  required Map<String, int> indexOf,
  required p.Context ctx,
  required List<LibraryVisibleEntry> out,
}) {
  for (final row in node.allFilesOrdered(indexOf)) {
    final display = parentAbs == null || parentAbs.isEmpty
        ? row.sourceLabel
        : ctx.relative(row.sourceLabel, from: parentAbs);
    _emitItemEntries(row: row, depth: depth, sourceDisplay: display, out: out);
  }
}

void _emitItemEntries({
  required LibraryTableRow row,
  required int depth,
  required String sourceDisplay,
  required List<LibraryVisibleEntry> out,
}) {
  final tiles = foldersKeyPeriodTiles(row.keyPeriods);
  if (tiles.isEmpty) {
    out.add(
      LibraryItemEntry(row: row, depth: depth, sourceDisplay: sourceDisplay),
    );
    return;
  }
  for (final period in tiles) {
    out.add(
      LibraryItemEntry(
        row: row,
        depth: depth,
        sourceDisplay: sourceDisplay,
        period: period,
      ),
    );
  }
}
