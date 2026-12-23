import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_library_models.dart';
import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/sync/domain/progress_conflict_resolver.dart';

/// Drift-backed offline-first implementation of [LibraryRepository].
class LibraryRepositoryImpl implements LibraryRepository {
  /// Creates a [LibraryRepositoryImpl].
  const new({
    required this._apiClient,
    required this._database,
    required this._logger,
  });

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final AppLogger _logger;

  @override
  Stream<List<LibrarySummary>> watchLibraries(String serverId) {
    return _database
        .watchLibraries(serverId)
        .map(
          (rows) => rows
              .map(
                (row) => LibrarySummary(
                  id: row.id,
                  name: row.name,
                  mediaType: row.mediaType,
                  icon: row.icon,
                  displayOrder: row.displayOrder,
                ),
              )
              .toList(growable: false),
        );
  }

  @override
  Stream<List<BookSummary>> watchBooks(String serverId, {String? libraryId}) {
    return _database
        .watchItemsWithProgress(serverId, libraryId: libraryId)
        .map((rows) => rows.map(_mapBookSummary).toList(growable: false));
  }

  @override
  Stream<BookDetail?> watchBookDetail(String serverId, String itemId) {
    return Stream<BookDetail?>.multi((controller) {
      LibraryItemWithProgress? currentItem;
      var currentChapters = const <Chapter>[];
      var currentBookmarks = const <Bookmark>[];
      var hasItem = false;
      var hasChapters = false;
      var hasBookmarks = false;

      void emit() {
        if (controller.isClosed || !hasItem || !hasChapters || !hasBookmarks) {
          return;
        }
        final itemRow = currentItem;
        if (itemRow == null) {
          controller.add(null);
          return;
        }
        controller.add(
          BookDetail(
            book: _mapBookSummary(itemRow),
            chapters: currentChapters
                .map(
                  (c) => ChapterInfo(
                    index: c.chapterIndex,
                    title: c.title,
                    startSec: c.startSec,
                    endSec: c.endSec,
                  ),
                )
                .toList(growable: false),
            bookmarks: currentBookmarks
                .map(
                  (b) => BookmarkEntry(
                    timeSec: b.timeSec,
                    title: b.title,
                    note: b.note,
                    createdAtMs: b.createdAtMs,
                  ),
                )
                .toList(growable: false),
          ),
        );
      }

      final itemSub = _database.watchItemWithProgress(serverId, itemId).listen((
        row,
      ) {
        currentItem = row;
        hasItem = true;
        emit();
      }, onError: controller.addError);

      final chapterSub = _database.watchChapters(serverId, itemId).listen((
        rows,
      ) {
        currentChapters = rows;
        hasChapters = true;
        emit();
      }, onError: controller.addError);

      final bookmarkSub = _database.watchBookmarks(serverId, itemId).listen((
        rows,
      ) {
        currentBookmarks = rows;
        hasBookmarks = true;
        emit();
      }, onError: controller.addError);

      controller.onCancel = () async {
        await itemSub.cancel();
        await chapterSub.cancel();
        await bookmarkSub.cancel();
      };
    });
  }

  @override
  Stream<List<BookCollection>> watchCollections(
    String serverId,
    String libraryId,
  ) {
    return Stream<List<BookCollection>>.multi((controller) {
      var latestCollections = const <Collection>[];
      var latestBooks = const <BookSummary>[];
      var hasCollections = false;
      var hasBooks = false;

      void emit() {
        if (controller.isClosed || !hasCollections || !hasBooks) return;
        final byId = <String, BookSummary>{
          for (final book in latestBooks) book.id: book,
        };
        final mapped = latestCollections
            .map((c) {
              final ids = _decodeStringList(c.bookIdsJson);
              final books = <BookSummary>[for (final id in ids) ?byId[id]];
              return BookCollection(
                id: c.id,
                libraryId: c.libraryId,
                name: c.name,
                description: c.description,
                books: List<BookSummary>.unmodifiable(books),
              );
            })
            .toList(growable: false);
        controller.add(List<BookCollection>.unmodifiable(mapped));
      }

      final colSub = _database.watchCollections(serverId, libraryId).listen((
        rows,
      ) {
        latestCollections = rows;
        hasCollections = true;
        emit();
      }, onError: controller.addError);

      final bookSub = watchBooks(serverId, libraryId: libraryId).listen((rows) {
        latestBooks = rows;
        hasBooks = true;
        emit();
      }, onError: controller.addError);

      controller.onCancel = () async {
        await colSub.cancel();
        await bookSub.cancel();
      };
    });
  }

  @override
  Future<List<BookSummary>> searchBooks({
    required String serverId,
    required String query,
    String? libraryId,
  }) async {
    final rows = await _database.searchLibraryItemsFts(
      serverId: serverId,
      query: query,
      libraryId: libraryId,
    );
    return rows.map(_mapBookSummary).toList(growable: false);
  }

  @override
  Future<void> syncAll(ServerSession session) async {
    if (session.isLocal) return;
    final serverId = session.serverId;
    final baseUrl = session.baseUrl;
    _logger.info(
      'Starting library sync for ${session.displayName}',
      scope: 'sync',
    );

    final libraries = await _apiClient.fetchLibraries(baseUrl: baseUrl);
    final supportedLibraries = libraries
        .where((lib) => lib.mediaType == 'book' || lib.mediaType == 'podcast')
        .toList(growable: false);

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _database.replaceLibraries(
      serverId,
      supportedLibraries
          .map(
            (lib) => LibrariesCompanion.insert(
              serverId: serverId,
              id: lib.id,
              name: lib.name,
              mediaType: lib.mediaType,
              icon: Value(lib.icon),
              displayOrder: Value(lib.displayOrder),
              lastSyncedAtMs: nowMs,
            ),
          )
          .toList(growable: false),
    );
    await _database.pruneOrphanedLibrariesData(
      serverId,
      supportedLibraries.map((lib) => lib.id).toSet(),
    );

    for (final library in supportedLibraries) {
      await _syncLibraryPages(
        serverId: serverId,
        baseUrl: baseUrl,
        libraryId: library.id,
      );
      if (library.mediaType == 'book') {
        await _syncLibraryCollections(
          serverId: serverId,
          baseUrl: baseUrl,
          libraryId: library.id,
        );
        try {
          await _syncLibraryPlaylists(
            serverId: serverId,
            baseUrl: baseUrl,
            libraryId: library.id,
          );
        } on Object catch (err) {
          _logger.fine(
            'Ignoring playlist sync error for ${library.id}: $err',
            scope: 'sync',
          );
        }
      }
    }

    final me = await _apiClient.fetchMe(baseUrl: baseUrl);
    final mergedProgress = <MediaProgressEntriesCompanion>[];
    for (final p in me.mediaProgress) {
      final episodeId = p.episodeId ?? '';
      final local = await _database.getMediaProgress(
        serverId,
        p.libraryItemId,
        episodeId: episodeId,
      );
      final merged = ProgressConflictResolver.mergeToCompanion(
        serverId: serverId,
        remote: p,
        local: local,
      );
      mergedProgress.add(merged);
      if (merged.syncState.value == 'conflict' &&
          local != null &&
          local.syncState != 'conflict') {
        await _recordConflictHistory(
          serverId: serverId,
          itemId: p.libraryItemId,
          localPositionSec: local.localPositionSec,
          serverPositionSec: p.currentTimeSec,
        );
      }
    }
    await _database.upsertMediaProgressEntries(mergedProgress);
    await _database.replaceBookmarksForServer(
      serverId,
      me.bookmarks
          .map(
            (b) => BookmarksCompanion.insert(
              serverId: serverId,
              libraryItemId: b.libraryItemId,
              timeSec: b.timeSec,
              title: b.title,
              createdAtMs: Value(b.createdAtMs),
            ),
          )
          .toList(growable: false),
    );

    _logger.info(
      'Completed library sync (${supportedLibraries.length} libraries)',
      scope: 'sync',
    );
  }

  Future<void> _syncLibraryPages({
    required String serverId,
    required String baseUrl,
    required String libraryId,
  }) async {
    var page = 0;
    var fetchedCount = 0;
    var total = 1;
    final syncedItemIds = <String>{};

    while (fetchedCount < total) {
      final result = await _apiClient.fetchLibraryItems(
        baseUrl: baseUrl,
        libraryId: libraryId,
        page: page,
      );
      total = result.total;
      if (result.items.isEmpty) break;

      final companions = result.items
          .map((dto) => _itemCompanionFromDto(serverId, dto))
          .toList(growable: false);
      await _database.upsertLibraryItems(serverId, companions);

      for (final dto in result.items) {
        syncedItemIds.add(dto.id);
        if (dto.chapters.isNotEmpty) {
          await _replaceChaptersFromDto(serverId, dto);
        }
        if (dto.episodes.isNotEmpty) {
          await _replacePodcastEpisodesFromDto(serverId, dto);
        }
      }

      fetchedCount += result.items.length;
      page++;
    }

    await _database.pruneLibraryItemsNotIn(serverId, libraryId, syncedItemIds);
  }

  Future<void> _syncLibraryCollections({
    required String serverId,
    required String baseUrl,
    required String libraryId,
  }) async {
    final collections = await _apiClient.fetchCollections(
      baseUrl: baseUrl,
      libraryId: libraryId,
    );
    await _database.replaceCollections(
      serverId,
      libraryId,
      collections
          .map(
            (c) => CollectionsCompanion.insert(
              serverId: serverId,
              id: c.id,
              libraryId: c.libraryId.isNotEmpty ? c.libraryId : libraryId,
              name: c.name,
              description: Value(c.description),
              bookIdsJson: Value(jsonEncode(c.bookIds)),
              updatedAtMs: Value(c.updatedAtMs),
            ),
          )
          .toList(growable: false),
    );
  }

  Future<void> _syncLibraryPlaylists({
    required String serverId,
    required String baseUrl,
    required String libraryId,
  }) async {
    final playlists = await _apiClient.fetchPlaylists(
      baseUrl: baseUrl,
      libraryId: libraryId,
    );
    await _database.replacePlaylistsForLibrary(
      serverId,
      libraryId,
      playlists
          .map(
            (p) => PlaylistsCompanion.insert(
              serverId: serverId,
              id: p.id,
              libraryId: p.libraryId.isNotEmpty ? p.libraryId : libraryId,
              name: p.name,
              description: Value(p.description),
              itemsJson: Value(jsonEncode(p.itemIds)),
              updatedAtMs: Value(p.updatedAtMs),
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Stream<List<BookPlaylist>> watchPlaylists(String serverId, String libraryId) {
    return Stream<List<BookPlaylist>>.multi((controller) {
      var latestPlaylists = const <Playlist>[];
      var latestBooks = const <BookSummary>[];
      var hasPlaylists = false;
      var hasBooks = false;

      void emit() {
        if (controller.isClosed || !hasPlaylists || !hasBooks) return;
        final byId = <String, BookSummary>{
          for (final book in latestBooks) book.id: book,
        };
        final mapped = latestPlaylists
            .map((p) {
              final ids = _decodeStringList(p.itemsJson);
              final books = <BookSummary>[for (final id in ids) ?byId[id]];
              return BookPlaylist(
                id: p.id,
                libraryId: p.libraryId,
                name: p.name,
                description: p.description,
                books: List<BookSummary>.unmodifiable(books),
              );
            })
            .toList(growable: false);
        controller.add(mapped);
      }

      final playlistsSub = _database.watchPlaylists(serverId, libraryId).listen(
        (rows) {
          latestPlaylists = rows;
          hasPlaylists = true;
          emit();
        },
        onError: controller.addError,
      );

      final booksSub = watchBooks(serverId, libraryId: libraryId).listen((
        rows,
      ) {
        latestBooks = rows;
        hasBooks = true;
        emit();
      }, onError: controller.addError);

      controller.onCancel = () async {
        await playlistsSub.cancel();
        await booksSub.cancel();
      };
    });
  }

  @override
  Future<void> setBookFinished(
    ServerSession session,
    String itemId, {
    required bool isFinished,
    double? durationSec,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await _database.getMediaProgress(session.serverId, itemId);
    final resolvedDuration = durationSec ?? existing?.durationSec ?? 0;
    final nextPos = isFinished ? resolvedDuration : 0.0;
    final nextProgress = isFinished ? 1.0 : 0.0;

    await _database.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
      MediaProgressEntriesCompanion.insert(
        serverId: session.serverId,
        libraryItemId: itemId,
        localPositionSec: Value(nextPos),
        serverPositionSec: Value(nextPos),
        lastSyncedPositionSec: Value(nextPos),
        durationSec: Value(resolvedDuration),
        progress: Value(nextProgress),
        isFinished: Value(isFinished),
        localUpdatedAtMs: Value(nowMs),
        serverUpdatedAtMs: Value(nowMs),
        syncState: const Value('synced'),
      ),
    ]);

    if (session.isLocal) return;

    try {
      await _apiClient.patchMediaProgress(
        baseUrl: session.baseUrl,
        itemId: itemId,
        currentTimeSec: nextPos,
        durationSec: resolvedDuration,
        isFinished: isFinished,
      );
    } on Object catch (err) {
      _logger.warning(
        'Offline or failed marking $itemId finished=$isFinished; '
        'queueing: $err',
        scope: 'sync',
      );
      await _database.upsertMediaProgressEntries(
        <MediaProgressEntriesCompanion>[
          MediaProgressEntriesCompanion.insert(
            serverId: session.serverId,
            libraryItemId: itemId,
            localPositionSec: Value(nextPos),
            serverPositionSec: Value(existing?.serverPositionSec ?? 0),
            lastSyncedPositionSec: Value(existing?.lastSyncedPositionSec ?? 0),
            durationSec: Value(resolvedDuration),
            progress: Value(nextProgress),
            isFinished: Value(isFinished),
            localUpdatedAtMs: Value(nowMs),
            serverUpdatedAtMs: Value(existing?.serverUpdatedAtMs ?? 0),
            syncState: const Value('pendingPush'),
          ),
        ],
      );
      await _database.enqueueSyncMutation(
        serverId: session.serverId,
        libraryItemId: itemId,
        mutationType: 'progress',
        payloadJson: jsonEncode(<String, Object?>{
          'currentTimeSec': nextPos,
          'durationSec': resolvedDuration,
          'isFinished': isFinished,
        }),
        createdAtMs: nowMs,
      );
    }
  }

  @override
  Future<BookPlaylist> createPlaylist(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> itemIds = const <String>[],
  }) async {
    final dto = await _apiClient.createPlaylist(
      baseUrl: session.baseUrl,
      libraryId: libraryId,
      name: name,
      description: description,
      itemIds: itemIds,
    );
    await _upsertPlaylistDto(
      session.serverId,
      dto,
      fallbackLibraryId: libraryId,
    );
    return BookPlaylist(
      id: dto.id,
      libraryId: dto.libraryId.isNotEmpty ? dto.libraryId : libraryId,
      name: dto.name,
      description: dto.description,
      books: const <BookSummary>[],
    );
  }

  @override
  Future<void> updatePlaylist(
    ServerSession session, {
    required String playlistId,
    String? name,
    String? description,
    List<String>? itemIds,
  }) async {
    final dto = await _apiClient.updatePlaylist(
      baseUrl: session.baseUrl,
      playlistId: playlistId,
      name: name,
      description: description,
      itemIds: itemIds,
    );
    await _upsertPlaylistDto(session.serverId, dto);
  }

  @override
  Future<void> deletePlaylist(ServerSession session, String playlistId) async {
    await _apiClient.deletePlaylist(
      baseUrl: session.baseUrl,
      playlistId: playlistId,
    );
    await _database.deletePlaylist(session.serverId, playlistId);
  }

  @override
  Future<void> addPlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  }) async {
    final dto = await _apiClient.addPlaylistItem(
      baseUrl: session.baseUrl,
      playlistId: playlistId,
      libraryItemId: itemId,
    );
    await _upsertPlaylistDto(session.serverId, dto);
  }

  @override
  Future<void> removePlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  }) async {
    final dto = await _apiClient.removePlaylistItem(
      baseUrl: session.baseUrl,
      playlistId: playlistId,
      libraryItemId: itemId,
    );
    await _upsertPlaylistDto(session.serverId, dto);
  }

  @override
  Future<BookCollection> createCollection(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> bookIds = const <String>[],
  }) async {
    final dto = await _apiClient.createCollection(
      baseUrl: session.baseUrl,
      libraryId: libraryId,
      name: name,
      description: description,
      bookIds: bookIds,
    );
    await _upsertCollectionDto(
      session.serverId,
      dto,
      fallbackLibraryId: libraryId,
    );
    return BookCollection(
      id: dto.id,
      libraryId: dto.libraryId.isNotEmpty ? dto.libraryId : libraryId,
      name: dto.name,
      description: dto.description,
      books: const <BookSummary>[],
    );
  }

  @override
  Future<void> updateCollection(
    ServerSession session, {
    required String collectionId,
    String? name,
    String? description,
    List<String>? bookIds,
  }) async {
    final dto = await _apiClient.updateCollection(
      baseUrl: session.baseUrl,
      collectionId: collectionId,
      name: name,
      description: description,
      bookIds: bookIds,
    );
    await _upsertCollectionDto(session.serverId, dto);
  }

  @override
  Future<void> deleteCollection(
    ServerSession session,
    String collectionId,
  ) async {
    await _apiClient.deleteCollection(
      baseUrl: session.baseUrl,
      collectionId: collectionId,
    );
    await _database.deleteCollection(session.serverId, collectionId);
  }

  @override
  Future<void> addBookToCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  }) async {
    final dto = await _apiClient.addBookToCollection(
      baseUrl: session.baseUrl,
      collectionId: collectionId,
      bookId: bookId,
    );
    await _upsertCollectionDto(session.serverId, dto);
  }

  @override
  Future<void> removeBookFromCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  }) async {
    final dto = await _apiClient.removeBookFromCollection(
      baseUrl: session.baseUrl,
      collectionId: collectionId,
      bookId: bookId,
    );
    await _upsertCollectionDto(session.serverId, dto);
  }

  Future<void> _upsertPlaylistDto(
    String serverId,
    AbsPlaylistDto dto, {
    String fallbackLibraryId = '',
  }) {
    return _database.upsertPlaylist(
      PlaylistsCompanion.insert(
        serverId: serverId,
        id: dto.id,
        libraryId: dto.libraryId.isNotEmpty ? dto.libraryId : fallbackLibraryId,
        name: dto.name,
        description: Value(dto.description),
        itemsJson: Value(jsonEncode(dto.itemIds)),
        updatedAtMs: Value(dto.updatedAtMs),
      ),
    );
  }

  Future<void> _upsertCollectionDto(
    String serverId,
    AbsCollectionDto dto, {
    String fallbackLibraryId = '',
  }) {
    return _database.upsertCollection(
      CollectionsCompanion.insert(
        serverId: serverId,
        id: dto.id,
        libraryId: dto.libraryId.isNotEmpty ? dto.libraryId : fallbackLibraryId,
        name: dto.name,
        description: Value(dto.description),
        bookIdsJson: Value(jsonEncode(dto.bookIds)),
        updatedAtMs: Value(dto.updatedAtMs),
      ),
    );
  }

  @override
  Future<void> syncBookDetail(ServerSession session, String itemId) async {
    if (session.isLocal) return;
    final dto = await _apiClient.fetchItemExpanded(
      baseUrl: session.baseUrl,
      itemId: itemId,
    );
    await _database.upsertLibraryItems(
      session.serverId,
      <LibraryItemsCompanion>[_itemCompanionFromDto(session.serverId, dto)],
    );
    await _replaceChaptersFromDto(session.serverId, dto);
    if (dto.mediaType == 'podcast' || dto.episodes.isNotEmpty) {
      await _replacePodcastEpisodesFromDto(session.serverId, dto);
    }
  }

  @override
  Future<void> handleSocketEvent(String serverId, AbsSocketEvent event) async {
    switch (event) {
      case LibraryItemUpdatedEvent(:final item):
      case LibraryItemAddedEvent(:final item):
        if (item.mediaType != 'book' && item.mediaType != 'podcast') return;
        await _database.upsertLibraryItems(serverId, <LibraryItemsCompanion>[
          _itemCompanionFromDto(serverId, item),
        ]);
        if (item.chapters.isNotEmpty) {
          await _replaceChaptersFromDto(serverId, item);
        }
        if (item.episodes.isNotEmpty) {
          await _replacePodcastEpisodesFromDto(serverId, item);
        }
      case LibraryItemRemovedEvent(:final itemId):
        await _database.deleteLibraryItem(serverId, itemId);
      case PlaylistUpdatedEvent(:final playlist):
        await _upsertPlaylistDto(serverId, playlist);
      case PlaylistRemovedEvent(:final playlistId):
        await _database.deletePlaylist(serverId, playlistId);
      case CollectionUpdatedEvent(:final collection):
        await _upsertCollectionDto(serverId, collection);
      case CollectionRemovedEvent(:final collectionId):
        await _database.deleteCollection(serverId, collectionId);
      case UserProgressUpdatedEvent(:final progress):
        final local = await _database.getMediaProgress(
          serverId,
          progress.libraryItemId,
          episodeId: progress.episodeId ?? '',
        );
        final merged = ProgressConflictResolver.mergeToCompanion(
          serverId: serverId,
          remote: progress,
          local: local,
        );
        await _database.upsertMediaProgressEntries(
          <MediaProgressEntriesCompanion>[merged],
        );
        if (merged.syncState.value == 'conflict' &&
            local != null &&
            local.syncState != 'conflict') {
          await _recordConflictHistory(
            serverId: serverId,
            itemId: progress.libraryItemId,
            localPositionSec: local.localPositionSec,
            serverPositionSec: progress.currentTimeSec,
          );
        }
    }
  }

  Future<void> _recordConflictHistory({
    required String serverId,
    required String itemId,
    required double localPositionSec,
    required double serverPositionSec,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _database.recordPlaybackHistory(
      serverId: serverId,
      libraryItemId: itemId,
      positionSec: localPositionSec,
      reason: 'conflict_device',
      createdAtMs: nowMs,
    );
    await _database.recordPlaybackHistory(
      serverId: serverId,
      libraryItemId: itemId,
      positionSec: serverPositionSec,
      reason: 'conflict_server',
      createdAtMs: nowMs + 1,
    );
  }

  Future<void> _replaceChaptersFromDto(String serverId, AbsBookItemDto dto) {
    return _database.replaceChapters(serverId, dto.id, <ChaptersCompanion>[
      for (var i = 0; i < dto.chapters.length; i++)
        ChaptersCompanion.insert(
          serverId: serverId,
          libraryItemId: dto.id,
          chapterIndex: i,
          title: dto.chapters[i].title.isNotEmpty
              ? dto.chapters[i].title
              : 'Chapter ${i + 1}',
          startSec: dto.chapters[i].start,
          endSec: dto.chapters[i].end,
        ),
    ]);
  }

  LibraryItemsCompanion _itemCompanionFromDto(
    String serverId,
    AbsBookItemDto dto,
  ) {
    final authorNames = dto.authors.map((a) => a.name).toList(growable: false);
    final primarySeries = dto.series.isNotEmpty ? dto.series.first : null;

    return LibraryItemsCompanion.insert(
      serverId: serverId,
      id: dto.id,
      libraryId: dto.libraryId,
      mediaType: Value(dto.mediaType),
      title: dto.title,
      subtitle: Value(dto.subtitle),
      authors: Value(authorNames.join(', ')),
      authorsJson: Value(jsonEncode(authorNames)),
      narrators: Value(dto.narrators.join(', ')),
      narratorsJson: Value(jsonEncode(dto.narrators)),
      seriesName: Value(primarySeries?.name),
      seriesSequence: Value(primarySeries?.sequence),
      seriesJson: Value(
        jsonEncode(dto.series.map((s) => s.toJson()).toList(growable: false)),
      ),
      genresJson: Value(jsonEncode(dto.genres)),
      tagsJson: Value(jsonEncode(dto.tags)),
      description: Value(dto.description),
      publisher: Value(dto.publisher),
      publishedYear: Value(dto.publishedYear),
      durationSec: Value(dto.durationSec),
      numChapters: Value(dto.numChapters),
      hasCover: Value(dto.hasCover),
      addedAtMs: Value(dto.addedAtMs),
      updatedAtMs: Value(dto.updatedAtMs),
      ebookIno: Value(dto.ebookFile?.ino),
      ebookFormat: Value(dto.ebookFile?.ebookFormat),
      ebookSizeBytes: Value(dto.ebookFile?.sizeBytes),
    );
  }

  BookSummary _mapBookSummary(LibraryItemWithProgress row) {
    final item = row.item;
    final progressRow = row.progress;

    return BookSummary(
      id: item.id,
      serverId: item.serverId,
      libraryId: item.libraryId,
      mediaType: item.mediaType,
      title: item.title,
      subtitle: item.subtitle,
      authorsDisplay: item.authors,
      authorNames: _decodeStringList(item.authorsJson),
      narratorsDisplay: item.narrators,
      narratorNames: _decodeStringList(item.narratorsJson),
      seriesName: item.seriesName,
      seriesSequence: item.seriesSequence,
      seriesRefs: _decodeSeriesRefs(item.seriesJson),
      genres: _decodeStringList(item.genresJson),
      description: item.description,
      publisher: item.publisher,
      publishedYear: item.publishedYear,
      durationSec: item.durationSec,
      numChapters: item.numChapters,
      hasCover: item.hasCover,
      addedAtMs: item.addedAtMs,
      ebookIno: item.ebookIno,
      ebookFormat: item.ebookFormat,
      ebookSizeBytes: item.ebookSizeBytes,
      ebookLocalPath: item.ebookLocalPath,
      localCoverPath: item.localCoverPath,
      progress: progressRow == null
          ? null
          : BookProgress(
              positionSec: progressRow.localPositionSec,
              durationSec: progressRow.durationSec > 0
                  ? progressRow.durationSec
                  : item.durationSec,
              progress: progressRow.progress,
              isFinished: progressRow.isFinished,
              hideFromContinueListening: progressRow.hideFromContinueListening,
              updatedAtMs: progressRow.localUpdatedAtMs > 0
                  ? progressRow.localUpdatedAtMs
                  : progressRow.serverUpdatedAtMs,
            ),
    );
  }

  List<String> _decodeStringList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toList(growable: false);
      }
    } on FormatException {
      // Ignore malformed cached JSON.
    }
    return const <String>[];
  }

  @override
  Stream<List<PodcastEpisodeSummary>> watchPodcastEpisodes(
    String serverId,
    String itemId,
  ) {
    return _database
        .watchPodcastEpisodesWithProgress(serverId, itemId)
        .map((rows) => rows.map(_mapPodcastEpisode).toList(growable: false));
  }

  @override
  Stream<PodcastShowSettings?> watchPodcastSettings(
    String serverId,
    String itemId,
  ) {
    return _database
        .watchPodcastSettings(serverId, itemId)
        .map(
          (row) => row == null
              ? null
              : PodcastShowSettings(
                  autoDownloadCount: row.autoDownloadCount,
                  autoDeletePlayed: row.autoDeletePlayed,
                ),
        );
  }

  @override
  Future<void> savePodcastSettings(
    String serverId,
    String itemId,
    PodcastShowSettings settings,
  ) {
    return _database.upsertPodcastSettings(
      PodcastSettingsCompanion.insert(
        serverId: serverId,
        libraryItemId: itemId,
        autoDownloadCount: Value<int?>(settings.autoDownloadCount),
        autoDeletePlayed: Value<bool?>(settings.autoDeletePlayed),
      ),
    );
  }

  @override
  Future<void> setEpisodeFinished(
    ServerSession session,
    String itemId,
    String episodeId, {
    required bool isFinished,
    double? durationSec,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await _database.getMediaProgress(
      session.serverId,
      itemId,
      episodeId: episodeId,
    );
    final resolvedDuration = durationSec ?? existing?.durationSec ?? 0;
    final nextPos = isFinished ? resolvedDuration : 0.0;
    final nextProgress = isFinished ? 1.0 : 0.0;

    await _database.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
      MediaProgressEntriesCompanion.insert(
        serverId: session.serverId,
        libraryItemId: itemId,
        episodeId: Value<String>(episodeId),
        localPositionSec: Value<double>(nextPos),
        serverPositionSec: Value<double>(nextPos),
        lastSyncedPositionSec: Value<double>(nextPos),
        durationSec: Value<double>(resolvedDuration),
        progress: Value<double>(nextProgress),
        isFinished: Value<bool>(isFinished),
        localUpdatedAtMs: Value<int>(nowMs),
        serverUpdatedAtMs: Value<int>(nowMs),
        syncState: const Value<String>('synced'),
      ),
    ]);

    if (session.isLocal) return;

    try {
      await _apiClient.patchMediaProgress(
        baseUrl: session.baseUrl,
        itemId: itemId,
        episodeId: episodeId,
        currentTimeSec: nextPos,
        durationSec: resolvedDuration,
        isFinished: isFinished,
      );
    } on Object catch (err) {
      _logger.warning(
        'Offline or failed marking episode $itemId/$episodeId '
        'finished=$isFinished; queueing: $err',
        scope: 'sync',
      );
      await _database.upsertMediaProgressEntries(
        <MediaProgressEntriesCompanion>[
          MediaProgressEntriesCompanion.insert(
            serverId: session.serverId,
            libraryItemId: itemId,
            episodeId: Value<String>(episodeId),
            localPositionSec: Value<double>(nextPos),
            serverPositionSec: Value<double>(existing?.serverPositionSec ?? 0),
            lastSyncedPositionSec: Value<double>(
              existing?.lastSyncedPositionSec ?? 0,
            ),
            durationSec: Value<double>(resolvedDuration),
            progress: Value<double>(nextProgress),
            isFinished: Value<bool>(isFinished),
            localUpdatedAtMs: Value<int>(nowMs),
            serverUpdatedAtMs: Value<int>(existing?.serverUpdatedAtMs ?? 0),
            syncState: const Value<String>('pendingPush'),
          ),
        ],
      );
      await _database.enqueueSyncMutation(
        serverId: session.serverId,
        libraryItemId: itemId,
        episodeId: episodeId,
        mutationType: 'progress',
        payloadJson: jsonEncode(<String, Object?>{
          'currentTime': nextPos,
          'duration': resolvedDuration,
          'isFinished': isFinished,
          'episodeId': episodeId,
        }),
        createdAtMs: nowMs,
      );
    }
  }

  Future<void> _replacePodcastEpisodesFromDto(
    String serverId,
    AbsBookItemDto dto,
  ) {
    return _database.replacePodcastEpisodes(
      serverId,
      dto.id,
      dto.episodes
          .map(
            (ep) => PodcastEpisodesCompanion.insert(
              serverId: serverId,
              libraryItemId: dto.id,
              id: ep.id,
              title: ep.title,
              subtitle: Value<String?>(ep.subtitle),
              description: Value<String?>(ep.description),
              season: Value<String?>(ep.season),
              episodeNumber: Value<String?>(ep.episodeNumber),
              publishedAtMs: Value<int>(ep.publishedAtMs),
              addedAtMs: Value<int>(ep.addedAtMs),
              durationSec: Value<double>(ep.durationSec),
              sizeBytes: Value<int>(ep.sizeBytes),
              audioIno: Value<String>(ep.audioIno),
              audioFilename: Value<String>(ep.audioFilename),
              audioMimeType: Value<String?>(ep.audioMimeType),
              chaptersJson: Value<String>(
                jsonEncode(<Map<String, Object?>>[
                  for (var i = 0; i < ep.chapters.length; i++)
                    <String, Object?>{
                      'index': i,
                      'title': ep.chapters[i].title,
                      'start': ep.chapters[i].start,
                      'end': ep.chapters[i].end,
                    },
                ]),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  PodcastEpisodeSummary _mapPodcastEpisode(PodcastEpisodeWithProgress row) {
    final ep = row.episode;
    final progressRow = row.progress;
    return PodcastEpisodeSummary(
      id: ep.id,
      serverId: ep.serverId,
      libraryItemId: ep.libraryItemId,
      title: ep.title,
      subtitle: ep.subtitle,
      description: ep.description,
      season: ep.season,
      episodeNumber: ep.episodeNumber,
      publishedAtMs: ep.publishedAtMs,
      addedAtMs: ep.addedAtMs,
      durationSec: ep.durationSec,
      sizeBytes: ep.sizeBytes,
      audioIno: ep.audioIno,
      audioFilename: ep.audioFilename,
      audioMimeType: ep.audioMimeType,
      chapters: _decodeEpisodeChapters(ep.chaptersJson),
      progress: progressRow == null
          ? null
          : BookProgress(
              positionSec: progressRow.localPositionSec,
              durationSec: progressRow.durationSec > 0
                  ? progressRow.durationSec
                  : ep.durationSec,
              progress: progressRow.progress,
              isFinished: progressRow.isFinished,
              hideFromContinueListening: progressRow.hideFromContinueListening,
              updatedAtMs: progressRow.localUpdatedAtMs > 0
                  ? progressRow.localUpdatedAtMs
                  : progressRow.serverUpdatedAtMs,
            ),
    );
  }

  List<ChapterInfo> _decodeEpisodeChapters(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(
              (m) => ChapterInfo(
                index: (m['index'] as num?)?.toInt() ?? 0,
                title: m['title'] as String? ?? '',
                startSec: (m['start'] as num?)?.toDouble() ?? 0,
                endSec: (m['end'] as num?)?.toDouble() ?? 0,
              ),
            )
            .toList(growable: false);
      }
    } on FormatException {
      // Ignore malformed cached chapter JSON.
    }
    return const <ChapterInfo>[];
  }

  List<SeriesRef> _decodeSeriesRefs(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(
              (m) => SeriesRef(
                id: m['id'] as String? ?? '',
                name: m['name'] as String? ?? '',
                sequence: m['sequence']?.toString(),
              ),
            )
            .where((s) => s.name.isNotEmpty)
            .toList(growable: false);
      }
    } on FormatException {
      // Ignore malformed cached JSON.
    }
    return const <SeriesRef>[];
  }
}
