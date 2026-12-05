import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';

/// Manages the persisted Up Next listening queue scoped to the active server.
class ListeningQueueController extends ChangeNotifier {
  /// Creates a [ListeningQueueController].
  new({
    required this._database,
    required this._authController,
    required this._libraryRepository,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _authController.addListener(_handleAuthChanged);
    _bindToServer(_authController.session?.serverId);
  }

  final AppDatabase _database;
  final AuthController _authController;
  final LibraryRepository _libraryRepository;
  final DateTime Function() _now;

  String? _boundServerId;
  StreamSubscription<List<ListeningQueueEntry>>? _queueSub;
  StreamSubscription<List<BookSummary>>? _booksSub;
  List<ListeningQueueEntry> _rawEntries = const <ListeningQueueEntry>[];
  Map<String, BookSummary> _booksById = const <String, BookSummary>{};
  List<BookSummary> _items = const <BookSummary>[];
  bool _disposed = false;

  /// Ordered list of queued books resolved against the local library cache.
  List<BookSummary> get items => _items;

  /// Number of items currently in the queue.
  int get length => _items.length;

  /// Whether the queue has no items.
  bool get isEmpty => _items.isEmpty;

  /// Inserts [itemId] at the front of the queue (deduplicating if present).
  Future<void> enqueueNext(String itemId) async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return;
    final current = await _database.getListeningQueue(serverId);
    if (_disposed) return;
    final ids = <String>[
      itemId,
      for (final entry in current)
        if (entry.libraryItemId != itemId) entry.libraryItemId,
    ];
    await _persistOrder(serverId, ids);
  }

  /// Appends [itemId] to the end of the queue (deduplicating if present).
  Future<void> enqueueLast(String itemId) async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return;
    final current = await _database.getListeningQueue(serverId);
    if (_disposed) return;
    final ids = <String>[
      for (final entry in current)
        if (entry.libraryItemId != itemId) entry.libraryItemId,
      itemId,
    ];
    await _persistOrder(serverId, ids);
  }

  /// Removes the queued item at [index].
  Future<void> removeAt(int index) async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return;
    final current = await _database.getListeningQueue(serverId);
    if (_disposed || index < 0 || index >= current.length) return;
    final ids = current.map((e) => e.libraryItemId).toList()..removeAt(index);
    await _persistOrder(serverId, ids);
  }

  /// Reorders the queued item from [oldIndex] to [newIndex] (following
  /// `ReorderableListView` index conventions).
  Future<void> reorder(int oldIndex, int newIndex) async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return;
    final current = await _database.getListeningQueue(serverId);
    if (_disposed || oldIndex < 0 || oldIndex >= current.length) return;
    var target = newIndex;
    if (target > oldIndex) {
      target -= 1;
    }
    if (target < 0 || target >= current.length || target == oldIndex) return;
    final ids = current.map((e) => e.libraryItemId).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(target, moved);
    await _persistOrder(serverId, ids);
  }

  /// Removes all entries from the active server's queue.
  Future<void> clear() async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return;
    await _database.clearListeningQueue(serverId);
  }

  /// Pops and returns the first queued library item ID, or `null` if empty.
  Future<String?> popNext() async {
    final serverId = _authController.session?.serverId;
    if (_disposed || serverId == null) return null;
    final current = await _database.getListeningQueue(serverId);
    if (_disposed || current.isEmpty) return null;
    final nextId = current.first.libraryItemId;
    final remaining = current
        .skip(1)
        .map((e) => e.libraryItemId)
        .toList(growable: false);
    await _persistOrder(serverId, remaining);
    return nextId;
  }

  Future<void> _persistOrder(String serverId, List<String> itemIds) {
    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    final companions = <ListeningQueueEntriesCompanion>[
      for (var i = 0; i < itemIds.length; i++)
        ListeningQueueEntriesCompanion.insert(
          serverId: serverId,
          libraryItemId: itemIds[i],
          sortOrder: i,
          addedAtMs: nowMs,
        ),
    ];
    return _database.replaceListeningQueue(serverId, companions);
  }

  void _handleAuthChanged() {
    _bindToServer(_authController.session?.serverId);
  }

  void _bindToServer(String? serverId) {
    if (_boundServerId == serverId) return;
    _boundServerId = serverId;
    unawaited(_queueSub?.cancel());
    unawaited(_booksSub?.cancel());
    _queueSub = null;
    _booksSub = null;
    _rawEntries = const <ListeningQueueEntry>[];
    _booksById = const <String, BookSummary>{};
    _items = const <BookSummary>[];

    if (serverId == null) {
      if (!_disposed) notifyListeners();
      return;
    }

    _queueSub = _database.watchListeningQueue(serverId).listen((entries) {
      if (_disposed) return;
      _rawEntries = entries;
      _rebuildItems();
    });
    _booksSub = _libraryRepository.watchBooks(serverId).listen((books) {
      if (_disposed) return;
      _booksById = <String, BookSummary>{
        for (final book in books) book.id: book,
      };
      _rebuildItems();
    });
  }

  void _rebuildItems() {
    _items = List<BookSummary>.unmodifiable(<BookSummary>[
      for (final entry in _rawEntries) ?_booksById[entry.libraryItemId],
    ]);
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authController.removeListener(_handleAuthChanged);
    unawaited(_queueSub?.cancel());
    unawaited(_booksSub?.cancel());
    super.dispose();
  }
}
