import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:shelf_plus/core/database/tables/app_preferences_table.dart';
import 'package:shelf_plus/core/database/tables/bookmarks_table.dart';
import 'package:shelf_plus/core/database/tables/chapters_table.dart';
import 'package:shelf_plus/core/database/tables/collections_table.dart';
import 'package:shelf_plus/core/database/tables/download_tasks_table.dart';
import 'package:shelf_plus/core/database/tables/downloaded_tracks_table.dart';
import 'package:shelf_plus/core/database/tables/ebook_progress_table.dart';
import 'package:shelf_plus/core/database/tables/libraries_table.dart';
import 'package:shelf_plus/core/database/tables/library_items_table.dart';
import 'package:shelf_plus/core/database/tables/listening_queue_entries_table.dart';
import 'package:shelf_plus/core/database/tables/local_import_folders_table.dart';
import 'package:shelf_plus/core/database/tables/media_progress_table.dart';
import 'package:shelf_plus/core/database/tables/pending_sync_mutations_table.dart';
import 'package:shelf_plus/core/database/tables/playback_history_table.dart';
import 'package:shelf_plus/core/database/tables/playlists_table.dart';
import 'package:shelf_plus/core/database/tables/podcast_episodes_table.dart';
import 'package:shelf_plus/core/database/tables/podcast_settings_table.dart';
import 'package:shelf_plus/core/database/tables/server_profiles_table.dart';

part 'app_database.g.dart';

/// Joined row pairing a cached [LibraryItem] with its optional
/// [MediaProgressEntry].
class LibraryItemWithProgress {
  /// Creates a [LibraryItemWithProgress].
  const new({required this.item, this.progress});

  /// Cached library item row.
  final LibraryItem item;

  /// Optional progress entry for the item.
  final MediaProgressEntry? progress;
}

/// Joined row pairing a [DownloadTask] with its [LibraryItem] and optional
/// [MediaProgressEntry].
class DownloadedBookRow {
  /// Creates a [DownloadedBookRow].
  const new({required this.task, required this.item, this.progress});

  /// Download queue task state.
  final DownloadTask task;

  /// Associated cached library item.
  final LibraryItem item;

  /// Associated progress entry, if any.
  final MediaProgressEntry? progress;
}

/// Joined row pairing a conflicted [MediaProgressEntry] with its [LibraryItem].
class ConflictedProgressRow {
  /// Creates a [ConflictedProgressRow].
  const new({required this.item, required this.progress});

  /// Associated cached library item.
  final LibraryItem item;

  /// Conflicted progress entry (`syncState == 'conflict'`).
  final MediaProgressEntry progress;
}

/// Joined row pairing a cached [PodcastEpisode] with its optional
/// [MediaProgressEntry].
class PodcastEpisodeWithProgress {
  /// Creates a [PodcastEpisodeWithProgress].
  const new({required this.episode, this.progress});

  /// Cached podcast episode row.
  final PodcastEpisode episode;

  /// Optional episode-level progress entry.
  final MediaProgressEntry? progress;
}

/// Local SQLite database powered by Drift with FTS5 full-text search.
@DriftDatabase(
  tables: <Type>[
    ServerProfiles,
    Libraries,
    LibraryItems,
    Chapters,
    MediaProgressEntries,
    Bookmarks,
    Collections,
    PlaybackHistoryEntries,
    DownloadTasks,
    DownloadedTracks,
    PendingSyncMutations,
    AppPreferences,
    ListeningQueueEntries,
    Playlists,
    PodcastEpisodes,
    PodcastSettings,
    EbookProgressEntries,
    LocalImportFolders,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Opens the persistent on-device database, or wraps a custom [executor].
  new([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'shelf_plus'));

  /// Creates an isolated in-memory database for unit and widget tests.
  factory inMemory() => AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createFtsTable();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(libraries);
        await m.createTable(libraryItems);
        await m.createTable(chapters);
        await m.createTable(mediaProgressEntries);
        await m.createTable(bookmarks);
        await m.createTable(collections);
        await _createFtsTable();
      }
      if (from < 3) {
        await m.createTable(playbackHistoryEntries);
      }
      if (from < 4) {
        await m.createTable(downloadTasks);
        await m.createTable(downloadedTracks);
        await m.createTable(pendingSyncMutations);
        await m.createTable(appPreferences);
      }
      if (from < 5) {
        await m.alterTable(
          TableMigration(
            serverProfiles,
            newColumns: <GeneratedColumn<Object>>[serverProfiles.isLocal],
          ),
        );
      }
      if (from < 6) {
        await m.createTable(listeningQueueEntries);
        await m.createTable(playlists);
      }
      if (from < 7) {
        await m.createTable(podcastEpisodes);
        await m.createTable(podcastSettings);
        await m.createTable(ebookProgressEntries);
        await m.createTable(localImportFolders);
        if (from >= 5 && !await _hasColumn('server_profiles', 'is_local')) {
          await m.addColumn(serverProfiles, serverProfiles.isLocal);
        }
        if (from >= 2) {
          await m.addColumn(libraryItems, libraryItems.ebookIno);
          await m.addColumn(libraryItems, libraryItems.ebookFormat);
          await m.addColumn(libraryItems, libraryItems.ebookSizeBytes);
          await m.addColumn(libraryItems, libraryItems.ebookLocalPath);
          await m.addColumn(libraryItems, libraryItems.localCoverPath);
          await m.alterTable(
            TableMigration(
              mediaProgressEntries,
              newColumns: <GeneratedColumn<Object>>[
                mediaProgressEntries.episodeId,
              ],
            ),
          );
        }
        if (from >= 3) {
          await m.addColumn(
            playbackHistoryEntries,
            playbackHistoryEntries.episodeId,
          );
        }
        if (from >= 4) {
          await m.addColumn(
            pendingSyncMutations,
            pendingSyncMutations.episodeId,
          );
          await m.alterTable(
            TableMigration(
              downloadTasks,
              newColumns: <GeneratedColumn<Object>>[downloadTasks.episodeId],
            ),
          );
          await m.alterTable(
            TableMigration(
              downloadedTracks,
              newColumns: <GeneratedColumn<Object>>[downloadedTracks.episodeId],
            ),
          );
        }
        if (from >= 6) {
          await m.addColumn(
            listeningQueueEntries,
            listeningQueueEntries.episodeId,
          );
        }
      }
    },
  );

  Future<bool> _hasColumn(String tableName, String columnName) async {
    final rows = await customSelect('PRAGMA table_info($tableName)').get();
    return rows.any((row) => row.read<String>('name') == columnName);
  }

  Future<void> _createFtsTable() async {
    await customStatement('''
      CREATE VIRTUAL TABLE IF NOT EXISTS library_items_fts USING fts5(
        server_id UNINDEXED,
        item_id UNINDEXED,
        library_id UNINDEXED,
        title,
        subtitle,
        authors,
        narrators,
        series_name,
        tags
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // ServerProfiles
  // ---------------------------------------------------------------------------

  /// Returns the currently active [ServerProfile], or `null` if signed out.
  Future<ServerProfile?> getActiveServer() {
    return (select(serverProfiles)
          ..where((tbl) => tbl.isActive.equals(true))
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches the currently active [ServerProfile].
  Stream<ServerProfile?> watchActiveServer() {
    return (select(serverProfiles)
          ..where((tbl) => tbl.isActive.equals(true))
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Finds a stored server profile by its normalized [baseUrl].
  Future<ServerProfile?> findServerByUrl(String baseUrl) {
    return (select(serverProfiles)
          ..where((tbl) => tbl.baseUrl.equals(baseUrl))
          ..limit(1))
        .getSingleOrNull();
  }

  /// Finds a stored server profile by its normalized [baseUrl] and [userId].
  Future<ServerProfile?> findServerByUrlAndUser(String baseUrl, String userId) {
    return (select(serverProfiles)
          ..where(
            (tbl) => tbl.baseUrl.equals(baseUrl) & tbl.userId.equals(userId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// Returns all saved [ServerProfile] rows ordered with the active server
  /// first, followed by most recently connected.
  Future<List<ServerProfile>> getAllServers() {
    return (select(serverProfiles)
          ..orderBy(<OrderingTerm Function(ServerProfiles)>[
            (tbl) => OrderingTerm.desc(tbl.isActive),
            (tbl) => OrderingTerm.desc(tbl.lastConnectedAt),
          ]))
        .get();
  }

  /// Watches all saved [ServerProfile] rows ordered with the active server
  /// first, followed by most recently connected.
  Stream<List<ServerProfile>> watchAllServers() {
    return (select(serverProfiles)
          ..orderBy(<OrderingTerm Function(ServerProfiles)>[
            (tbl) => OrderingTerm.desc(tbl.isActive),
            (tbl) => OrderingTerm.desc(tbl.lastConnectedAt),
          ]))
        .watch();
  }

  /// Marks [serverId] as the sole active server profile and returns it, or
  /// `null` if no matching row exists.
  Future<ServerProfile?> setActiveServerById(String serverId) {
    return transaction(() async {
      final target = await (select(
        serverProfiles,
      )..where((tbl) => tbl.id.equals(serverId))).getSingleOrNull();
      if (target == null) return null;
      await update(serverProfiles)
          .write(const ServerProfilesCompanion(isActive: Value(false)));
      final now = DateTime.now().toUtc();
      await (update(
        serverProfiles,
      )..where((tbl) => tbl.id.equals(serverId))).write(
        ServerProfilesCompanion(
          isActive: const Value(true),
          lastConnectedAt: Value(now),
        ),
      );
      return await (select(
        serverProfiles,
      )..where((tbl) => tbl.id.equals(serverId))).getSingleOrNull();
    });
  }

  /// Persists [companion] and marks it as the sole active server profile.
  Future<void> saveActiveServer(ServerProfilesCompanion companion) {
    return transaction(() async {
      await update(serverProfiles)
          .write(const ServerProfilesCompanion(isActive: Value(false)));
      await into(
        serverProfiles,
      ).insertOnConflictUpdate(companion.copyWith(isActive: const Value(true)));
    });
  }

  /// Marks all server profiles inactive without deleting cached metadata.
  Future<void> clearActiveServer() {
    return update(serverProfiles)
        .write(const ServerProfilesCompanion(isActive: Value(false)));
  }

  /// Deletes the server profile identified by [id] and all cached metadata,
  /// FTS5 entries, downloads, and sync mutations scoped to that server.
  Future<void> deleteServer(String id) {
    return transaction(() async {
      await customStatement(
        'DELETE FROM library_items_fts WHERE server_id = ?',
        <Object>[id],
      );
      await (delete(libraries)..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        libraryItems,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(chapters)..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        mediaProgressEntries,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(bookmarks)..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(collections)..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        playbackHistoryEntries,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        downloadTasks,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        downloadedTracks,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        pendingSyncMutations,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        listeningQueueEntries,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(playlists)..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        podcastEpisodes,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        podcastSettings,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(
        ebookProgressEntries,
      )..where((tbl) => tbl.serverId.equals(id))).go();
      await (delete(serverProfiles)..where((tbl) => tbl.id.equals(id))).go();
    });
  }

  /// Removes cached items in [libraryId] whose IDs are not in [keepIds], along
  /// with their FTS5 rows, chapters, progress, and bookmarks.
  Future<void> pruneLibraryItemsNotIn(
    String serverId,
    String libraryId,
    Set<String> keepIds,
  ) {
    return transaction(() async {
      final existing =
          await (select(libraryItems)..where(
                (tbl) =>
                    tbl.serverId.equals(serverId) &
                    tbl.libraryId.equals(libraryId),
              ))
              .get();
      final staleIds = existing
          .map((item) => item.id)
          .where((id) => !keepIds.contains(id))
          .toList(growable: false);
      if (staleIds.isEmpty) return;
      for (final itemId in staleIds) {
        await customStatement(
          'DELETE FROM library_items_fts WHERE server_id = ? AND item_id = ?',
          <Object>[serverId, itemId],
        );
      }
      await (delete(libraryItems)..where(
            (tbl) => tbl.serverId.equals(serverId) & tbl.id.isIn(staleIds),
          ))
          .go();
      await (delete(chapters)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(mediaProgressEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(bookmarks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(podcastEpisodes)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(podcastSettings)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(ebookProgressEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(downloadTasks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(downloadedTracks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(pendingSyncMutations)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(listeningQueueEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
      await (delete(playbackHistoryEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.isIn(staleIds),
          ))
          .go();
    });
  }

  /// Removes cached items, FTS5 rows, and collections belonging to libraries
  /// no longer present in [activeLibraryIds].
  Future<void> pruneOrphanedLibrariesData(
    String serverId,
    Set<String> activeLibraryIds,
  ) {
    return transaction(() async {
      final allItems = await (select(
        libraryItems,
      )..where((tbl) => tbl.serverId.equals(serverId))).get();
      final orphanedItems = allItems
          .where((item) => !activeLibraryIds.contains(item.libraryId))
          .toList(growable: false);
      if (orphanedItems.isNotEmpty) {
        final orphanedIds = orphanedItems
            .map((item) => item.id)
            .toList(growable: false);
        for (final itemId in orphanedIds) {
          await customStatement(
            'DELETE FROM library_items_fts WHERE server_id = ? AND item_id = ?',
            <Object>[serverId, itemId],
          );
        }
        await (delete(libraryItems)..where(
              (tbl) => tbl.serverId.equals(serverId) & tbl.id.isIn(orphanedIds),
            ))
            .go();
        await (delete(chapters)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
        await (delete(mediaProgressEntries)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
        await (delete(bookmarks)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
        await (delete(podcastEpisodes)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
        await (delete(podcastSettings)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
        await (delete(ebookProgressEntries)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.isIn(orphanedIds),
            ))
            .go();
      }
      if (activeLibraryIds.isEmpty) {
        await (delete(
          collections,
        )..where((tbl) => tbl.serverId.equals(serverId))).go();
        await (delete(
          playlists,
        )..where((tbl) => tbl.serverId.equals(serverId))).go();
      } else {
        await (delete(collections)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryId.isNotIn(activeLibraryIds),
            ))
            .go();
        await (delete(playlists)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryId.isNotIn(activeLibraryIds),
            ))
            .go();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Libraries
  // ---------------------------------------------------------------------------

  /// Watches all cached libraries for [serverId], ordered by `displayOrder`.
  Stream<List<Library>> watchLibraries(String serverId) {
    return (select(libraries)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(Libraries)>[
            (tbl) => OrderingTerm.asc(tbl.displayOrder),
            (tbl) => OrderingTerm.asc(tbl.name),
          ]))
        .watch();
  }

  /// Replaces the cached libraries list for [serverId].
  Future<void> replaceLibraries(
    String serverId,
    List<LibrariesCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(
        libraries,
      )..where((tbl) => tbl.serverId.equals(serverId))).go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(libraries, entries));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // LibraryItems & FTS5
  // ---------------------------------------------------------------------------

  /// Upserts [entries] into `library_items` and synchronizes
  /// `library_items_fts` in a single transaction.
  Future<void> upsertLibraryItems(
    String serverId,
    List<LibraryItemsCompanion> entries,
  ) {
    if (entries.isEmpty) return Future<void>.value();
    return transaction(() async {
      for (final entry in entries) {
        await into(libraryItems).insertOnConflictUpdate(entry);
        final itemId = entry.id.value;
        final libraryId = entry.libraryId.value;
        final title = entry.title.value;
        final subtitle = entry.subtitle.present
            ? (entry.subtitle.value ?? '')
            : '';
        final authors = entry.authors.present ? entry.authors.value : '';
        final narrators = entry.narrators.present ? entry.narrators.value : '';
        final seriesName = entry.seriesName.present
            ? (entry.seriesName.value ?? '')
            : '';
        final tags = entry.tagsJson.present
            ? _decodeTagsForFts(entry.tagsJson.value)
            : '';

        await customStatement(
          'DELETE FROM library_items_fts WHERE server_id = ? AND item_id = ?',
          <Object>[serverId, itemId],
        );
        await customStatement(
          '''
          INSERT INTO library_items_fts (
            server_id, item_id, library_id, title, subtitle, authors,
            narrators, series_name, tags
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          <Object>[
            serverId,
            itemId,
            libraryId,
            title,
            subtitle,
            authors,
            narrators,
            seriesName,
            tags,
          ],
        );
      }
    });
  }

  /// Removes an item and all associated FTS, chapter, progress, and bookmark
  /// rows for [serverId] and [itemId].
  Future<void> deleteLibraryItem(String serverId, String itemId) {
    return transaction(() async {
      await customStatement(
        'DELETE FROM library_items_fts WHERE server_id = ? AND item_id = ?',
        <Object>[serverId, itemId],
      );
      await (delete(chapters)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(mediaProgressEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(bookmarks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(playbackHistoryEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(downloadTasks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(downloadedTracks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(pendingSyncMutations)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(listeningQueueEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(podcastEpisodes)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(podcastSettings)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(ebookProgressEntries)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId),
          ))
          .go();
      await (delete(libraryItems)..where(
            (tbl) => tbl.serverId.equals(serverId) & tbl.id.equals(itemId),
          ))
          .go();
    });
  }

  /// Watches cached library items with joined progress for [serverId],
  /// optionally filtered by [libraryId].
  Stream<List<LibraryItemWithProgress>> watchItemsWithProgress(
    String serverId, {
    String? libraryId,
  }) {
    final query = select(libraryItems).join(<Join<HasResultSet, dynamic>>[
      leftOuterJoin(
        mediaProgressEntries,
        mediaProgressEntries.serverId.equalsExp(libraryItems.serverId) &
            mediaProgressEntries.libraryItemId.equalsExp(libraryItems.id) &
            mediaProgressEntries.episodeId.equals(''),
      ),
    ]);

    var filter = libraryItems.serverId.equals(serverId);
    if (libraryId != null) {
      filter = filter & libraryItems.libraryId.equals(libraryId);
    }
    query
      ..where(filter)
      ..orderBy(<OrderingTerm>[OrderingTerm.asc(libraryItems.title)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => LibraryItemWithProgress(
              item: row.readTable(libraryItems),
              progress: row.readTableOrNull(mediaProgressEntries),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Watches a single [LibraryItemWithProgress] for [serverId] and [itemId].
  Stream<LibraryItemWithProgress?> watchItemWithProgress(
    String serverId,
    String itemId,
  ) {
    final query =
        select(libraryItems).join(<Join<HasResultSet, dynamic>>[
          leftOuterJoin(
            mediaProgressEntries,
            mediaProgressEntries.serverId.equalsExp(libraryItems.serverId) &
                mediaProgressEntries.libraryItemId.equalsExp(libraryItems.id) &
                mediaProgressEntries.episodeId.equals(''),
          ),
        ])..where(
          libraryItems.serverId.equals(serverId) &
              libraryItems.id.equals(itemId),
        );

    return query.watchSingleOrNull().map(
      (row) => row == null
          ? null
          : LibraryItemWithProgress(
              item: row.readTable(libraryItems),
              progress: row.readTableOrNull(mediaProgressEntries),
            ),
    );
  }

  /// Performs an instant FTS5 prefix search across title, subtitle, authors,
  /// narrators, series name, and tags, ranked by BM25 relevance.
  Future<List<LibraryItemWithProgress>> searchLibraryItemsFts({
    required String serverId,
    required String query,
    String? libraryId,
  }) async {
    final ftsQuery = buildFtsMatchQuery(query);
    if (ftsQuery.isEmpty) {
      return const <LibraryItemWithProgress>[];
    }

    final sql = StringBuffer(
      'SELECT item_id FROM library_items_fts '
      'WHERE library_items_fts MATCH ? AND server_id = ?',
    );
    final args = <Variable<Object>>[
      Variable.withString(ftsQuery),
      Variable.withString(serverId),
    ];
    if (libraryId != null) {
      sql.write(' AND library_id = ?');
      args.add(Variable.withString(libraryId));
    }
    sql.write(' ORDER BY bm25(library_items_fts) LIMIT 100');

    final rows = await customSelect(sql.toString(), variables: args).get();
    if (rows.isEmpty) {
      return const <LibraryItemWithProgress>[];
    }

    final orderedIds = rows
        .map((row) => row.read<String>('item_id'))
        .toList(growable: false);

    final joined =
        await (select(libraryItems).join(<Join<HasResultSet, dynamic>>[
              leftOuterJoin(
                mediaProgressEntries,
                mediaProgressEntries.serverId.equalsExp(libraryItems.serverId) &
                    mediaProgressEntries.libraryItemId.equalsExp(
                      libraryItems.id,
                    ) &
                    mediaProgressEntries.episodeId.equals(''),
              ),
            ])..where(
              libraryItems.serverId.equals(serverId) &
                  libraryItems.id.isIn(orderedIds),
            ))
            .get();

    final byId = <String, LibraryItemWithProgress>{};
    for (final row in joined) {
      final item = row.readTable(libraryItems);
      byId[item.id] = LibraryItemWithProgress(
        item: item,
        progress: row.readTableOrNull(mediaProgressEntries),
      );
    }

    return <LibraryItemWithProgress>[for (final id in orderedIds) ?byId[id]];
  }

  /// Converts arbitrary user input into a safe FTS5 prefix `MATCH` expression.
  static String buildFtsMatchQuery(String rawQuery) {
    final cleaned = rawQuery
        .replaceAll(RegExp(r'[^\p{L}\p{N}_]+', unicode: true), ' ')
        .trim();
    if (cleaned.isEmpty) return '';
    final tokens = cleaned
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .map((token) => '"$token"*');
    return tokens.join(' ');
  }

  static String _decodeTagsForFts(String tagsJson) {
    try {
      final decoded = jsonDecode(tagsJson);
      if (decoded is List) {
        return decoded.whereType<String>().join(' ');
      }
    } on FormatException {
      // Ignore malformed tag JSON.
    }
    return '';
  }

  // ---------------------------------------------------------------------------
  // Chapters
  // ---------------------------------------------------------------------------

  /// Watches chapters for [serverId] and [libraryItemId] ordered by index.
  Stream<List<Chapter>> watchChapters(String serverId, String libraryItemId) {
    return (select(chapters)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..orderBy(<OrderingTerm Function(Chapters)>[
            (tbl) => OrderingTerm.asc(tbl.chapterIndex),
          ]))
        .watch();
  }

  /// Replaces cached chapters for [serverId] and [libraryItemId].
  Future<void> replaceChapters(
    String serverId,
    String libraryItemId,
    List<ChaptersCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(chapters)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          ))
          .go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(chapters, entries));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // MediaProgressEntries
  // ---------------------------------------------------------------------------

  /// Upserts [entries] into `media_progress_entries`.
  Future<void> upsertMediaProgressEntries(
    List<MediaProgressEntriesCompanion> entries,
  ) {
    if (entries.isEmpty) return Future<void>.value();
    return transaction(() async {
      for (final entry in entries) {
        await into(mediaProgressEntries).insertOnConflictUpdate(entry);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Bookmarks
  // ---------------------------------------------------------------------------

  /// Watches bookmarks for [serverId] and [libraryItemId] ordered by timestamp.
  Stream<List<Bookmark>> watchBookmarks(String serverId, String libraryItemId) {
    return (select(bookmarks)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..orderBy(<OrderingTerm Function(Bookmarks)>[
            (tbl) => OrderingTerm.asc(tbl.timeSec),
          ]))
        .watch();
  }

  /// Replaces synced bookmarks for [serverId], preserving local notes for
  /// matching `(libraryItemId, timeSec)` entries as well as unsynced offline
  /// bookmark creates/deletes queued in [pendingSyncMutations].
  Future<void> replaceBookmarksForServer(
    String serverId,
    List<BookmarksCompanion> entries,
  ) {
    return transaction(() async {
      final existing = await (select(
        bookmarks,
      )..where((tbl) => tbl.serverId.equals(serverId))).get();
      final pendingMutations =
          await (select(pendingSyncMutations)..where(
                (tbl) =>
                    tbl.serverId.equals(serverId) &
                    tbl.mutationType.isIn(const <String>[
                      'bookmarkCreate',
                      'bookmarkDelete',
                    ]),
              ))
              .get();

      final pendingCreates = <(String, double)>{};
      final pendingDeletes = <(String, double)>{};
      for (final m in pendingMutations) {
        try {
          final decoded = jsonDecode(m.payloadJson) as Map<String, dynamic>;
          final timeSec = (decoded['timeSec'] as num?)?.toDouble();
          if (timeSec == null) continue;
          final key = (m.libraryItemId, timeSec);
          if (m.mutationType == 'bookmarkCreate') {
            pendingCreates.add(key);
          } else {
            pendingDeletes.add(key);
          }
        } on Object {
          // Ignore malformed payload JSON.
        }
      }

      final notesByKey = <(String, double), String?>{
        for (final row in existing)
          if (row.note != null && row.note!.isNotEmpty)
            (row.libraryItemId, row.timeSec): row.note,
      };
      final existingByKey = <(String, double), Bookmark>{
        for (final row in existing) (row.libraryItemId, row.timeSec): row,
      };

      await (delete(
        bookmarks,
      )..where((tbl) => tbl.serverId.equals(serverId))).go();

      final insertedKeys = <(String, double)>{};
      final merged = <BookmarksCompanion>[];
      for (final entry in entries) {
        final key = (entry.libraryItemId.value, entry.timeSec.value);
        if (pendingDeletes.contains(key)) continue;
        insertedKeys.add(key);
        final existingNote = notesByKey[key];
        if (existingNote == null ||
            (entry.note.present && entry.note.value != null)) {
          merged.add(entry);
        } else {
          merged.add(entry.copyWith(note: Value<String?>(existingNote)));
        }
      }

      for (final key in pendingCreates) {
        if (insertedKeys.contains(key) || pendingDeletes.contains(key)) {
          continue;
        }
        final localRow = existingByKey[key];
        if (localRow == null) continue;
        merged.add(
          BookmarksCompanion.insert(
            serverId: localRow.serverId,
            libraryItemId: localRow.libraryItemId,
            timeSec: localRow.timeSec,
            title: localRow.title,
            note: Value<String?>(localRow.note),
            createdAtMs: Value<int>(localRow.createdAtMs),
          ),
        );
      }

      if (merged.isNotEmpty) {
        await batch((b) => b.insertAll(bookmarks, merged));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Collections
  // ---------------------------------------------------------------------------

  /// Watches cached collections for [serverId] and [libraryId].
  Stream<List<Collection>> watchCollections(String serverId, String libraryId) {
    return (select(collections)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) & tbl.libraryId.equals(libraryId),
          )
          ..orderBy(<OrderingTerm Function(Collections)>[
            (tbl) => OrderingTerm.asc(tbl.name),
          ]))
        .watch();
  }

  /// Replaces cached collections for [serverId] and [libraryId].
  Future<void> replaceCollections(
    String serverId,
    String libraryId,
    List<CollectionsCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(collections)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) & tbl.libraryId.equals(libraryId),
          ))
          .go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(collections, entries));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Phase 3 Playback Progress, Bookmarks, and History
  // ---------------------------------------------------------------------------

  /// Updates local playback progress for [serverId], [libraryItemId], and
  /// optional [episodeId] (`''` for audiobooks).
  Future<void> updateLocalProgress({
    required String serverId,
    required String libraryItemId,
    required double positionSec,
    required double durationSec,
    required int updatedAtMs,
    String episodeId = '',
    bool markSynced = false,
  }) {
    final safePos = positionSec < 0 ? 0.0 : positionSec;
    return transaction(() async {
      final existing =
          await (select(mediaProgressEntries)..where(
                (tbl) =>
                    tbl.serverId.equals(serverId) &
                    tbl.libraryItemId.equals(libraryItemId) &
                    tbl.episodeId.equals(episodeId),
              ))
              .getSingleOrNull();
      final resolvedDuration = durationSec > 0
          ? durationSec
          : (existing?.durationSec ?? 0.0);
      final ratio = resolvedDuration > 0
          ? (safePos / resolvedDuration).clamp(0.0, 1.0)
          : 0.0;
      final finished = resolvedDuration > 0 && safePos >= resolvedDuration - 1;
      await into(mediaProgressEntries).insertOnConflictUpdate(
        MediaProgressEntriesCompanion.insert(
          serverId: serverId,
          libraryItemId: libraryItemId,
          episodeId: Value<String>(episodeId),
          durationSec: Value<double>(resolvedDuration),
          localPositionSec: Value<double>(safePos),
          serverPositionSec: Value<double>(
            markSynced ? safePos : (existing?.serverPositionSec ?? 0.0),
          ),
          lastSyncedPositionSec: Value<double>(
            markSynced ? safePos : (existing?.lastSyncedPositionSec ?? 0.0),
          ),
          progress: Value<double>(ratio),
          isFinished: Value<bool>(finished),
          hideFromContinueListening: Value<bool>(
            existing?.hideFromContinueListening ?? false,
          ),
          localUpdatedAtMs: Value<int>(updatedAtMs),
          serverUpdatedAtMs: Value<int>(
            markSynced ? updatedAtMs : (existing?.serverUpdatedAtMs ?? 0),
          ),
          syncState: Value<String>(markSynced ? 'synced' : 'pendingPush'),
        ),
      );
    });
  }

  /// Inserts or updates a single [entry] bookmark.
  Future<void> upsertBookmark(BookmarksCompanion entry) {
    return into(bookmarks).insertOnConflictUpdate(entry);
  }

  /// Deletes the bookmark at [timeSec] for [serverId] and [libraryItemId].
  Future<void> deleteBookmark(
    String serverId,
    String libraryItemId,
    double timeSec,
  ) {
    return (delete(bookmarks)..where(
          (tbl) =>
              tbl.serverId.equals(serverId) &
              tbl.libraryItemId.equals(libraryItemId) &
              tbl.timeSec.equals(timeSec),
        ))
        .go();
  }

  /// Watches playback jump history for [serverId], [libraryItemId], and
  /// optional [episodeId], ordered newest-first.
  Stream<List<PlaybackHistoryEntry>> watchPlaybackHistory(
    String serverId,
    String libraryItemId, {
    String episodeId = '',
  }) {
    return (select(playbackHistoryEntries)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId) &
                tbl.episodeId.equals(episodeId),
          )
          ..orderBy(<OrderingTerm Function(PlaybackHistoryEntries)>[
            (tbl) => OrderingTerm.desc(tbl.createdAtMs),
            (tbl) => OrderingTerm.desc(tbl.id),
          ]))
        .watch();
  }

  /// Records a playback jump history entry and retains at most 100 entries
  /// per item (and episode).
  Future<void> recordPlaybackHistory({
    required String serverId,
    required String libraryItemId,
    required double positionSec,
    required String reason,
    required int createdAtMs,
    String episodeId = '',
    int maxEntries = 100,
  }) {
    return transaction(() async {
      await into(playbackHistoryEntries).insert(
        PlaybackHistoryEntriesCompanion.insert(
          serverId: serverId,
          libraryItemId: libraryItemId,
          episodeId: Value<String>(episodeId),
          positionSec: positionSec,
          reason: reason,
          createdAtMs: createdAtMs,
        ),
      );
      final overflow =
          await (select(playbackHistoryEntries)
                ..where(
                  (tbl) =>
                      tbl.serverId.equals(serverId) &
                      tbl.libraryItemId.equals(libraryItemId) &
                      tbl.episodeId.equals(episodeId),
                )
                ..orderBy(<OrderingTerm Function(PlaybackHistoryEntries)>[
                  (tbl) => OrderingTerm.desc(tbl.createdAtMs),
                  (tbl) => OrderingTerm.desc(tbl.id),
                ])
                ..limit(1000, offset: maxEntries))
              .get();
      if (overflow.isNotEmpty) {
        final ids = overflow.map((e) => e.id).toList(growable: false);
        await (delete(
          playbackHistoryEntries,
        )..where((tbl) => tbl.id.isIn(ids))).go();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Phase 4 AppPreferences
  // ---------------------------------------------------------------------------

  /// Reads a preference value by [key], or returns `null` if unset.
  Future<String?> getPreference(String key) async {
    final row = await (select(
      appPreferences,
    )..where((tbl) => tbl.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Stores or overwrites preference [key] with [value].
  Future<void> setPreference(String key, String value) {
    return into(appPreferences).insertOnConflictUpdate(
      AppPreferencesCompanion.insert(key: key, value: value),
    );
  }

  // ---------------------------------------------------------------------------
  // Phase 4 DownloadTasks & DownloadedTracks
  // ---------------------------------------------------------------------------

  /// Watches download tasks joined with their library items and progress.
  Stream<List<DownloadedBookRow>> watchDownloadedBooks(String serverId) {
    final query =
        select(downloadTasks).join(<Join<HasResultSet, dynamic>>[
            innerJoin(
              libraryItems,
              libraryItems.serverId.equalsExp(downloadTasks.serverId) &
                  libraryItems.id.equalsExp(downloadTasks.libraryItemId),
            ),
            leftOuterJoin(
              mediaProgressEntries,
              mediaProgressEntries.serverId.equalsExp(downloadTasks.serverId) &
                  mediaProgressEntries.libraryItemId.equalsExp(
                    downloadTasks.libraryItemId,
                  ) &
                  mediaProgressEntries.episodeId.equalsExp(
                    downloadTasks.episodeId,
                  ),
            ),
          ])
          ..where(downloadTasks.serverId.equals(serverId))
          ..orderBy(<OrderingTerm>[
            OrderingTerm.desc(downloadTasks.updatedAtMs),
          ]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => DownloadedBookRow(
              task: row.readTable(downloadTasks),
              item: row.readTable(libraryItems),
              progress: row.readTableOrNull(mediaProgressEntries),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Watches all [DownloadTask] rows for [serverId].
  Stream<List<DownloadTask>> watchDownloadTasks(String serverId) {
    return (select(downloadTasks)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(DownloadTasks)>[
            (tbl) => OrderingTerm.desc(tbl.updatedAtMs),
          ]))
        .watch();
  }

  /// Fetches all [DownloadTask] rows for [serverId].
  Future<List<DownloadTask>> getDownloadTasks(String serverId) {
    return (select(downloadTasks)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(DownloadTasks)>[
            (tbl) => OrderingTerm.desc(tbl.updatedAtMs),
          ]))
        .get();
  }

  /// Watches a single [DownloadTask] for [serverId], [itemId], and optional
  /// [episodeId].
  Stream<DownloadTask?> watchDownloadTask(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) {
    return (select(downloadTasks)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          )
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Fetches a single [DownloadTask] for [serverId], [itemId], and optional
  /// [episodeId].
  Future<DownloadTask?> getDownloadTask(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) {
    return (select(downloadTasks)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// Inserts or updates a [DownloadTask].
  Future<void> upsertDownloadTask(DownloadTasksCompanion entry) {
    return into(downloadTasks).insertOnConflictUpdate(entry);
  }

  /// Partially updates an existing [DownloadTask] for [serverId], [itemId],
  /// and optional [episodeId].
  Future<void> updateDownloadTask(
    String serverId,
    String itemId,
    DownloadTasksCompanion entry, {
    String episodeId = '',
  }) {
    return (update(downloadTasks)..where(
          (tbl) =>
              tbl.serverId.equals(serverId) &
              tbl.libraryItemId.equals(itemId) &
              tbl.episodeId.equals(episodeId),
        ))
        .write(entry);
  }

  /// Deletes both the [DownloadTask] and all [DownloadedTracks] for [itemId]
  /// and optional [episodeId].
  Future<void> deleteDownloadForBook(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) {
    return transaction(() async {
      await (delete(downloadedTracks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          ))
          .go();
      await (delete(downloadTasks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          ))
          .go();
    });
  }

  /// Returns ordered [DownloadedTrack] rows for [serverId], [itemId], and
  /// optional [episodeId].
  Future<List<DownloadedTrack>> getDownloadedTracks(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) {
    return (select(downloadedTracks)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          )
          ..orderBy(<OrderingTerm Function(DownloadedTracks)>[
            (tbl) => OrderingTerm.asc(tbl.trackIndex),
          ]))
        .get();
  }

  /// Replaces the [DownloadedTrack] entries for [serverId], [itemId], and
  /// optional [episodeId].
  Future<void> replaceDownloadedTracks(
    String serverId,
    String itemId,
    List<DownloadedTracksCompanion> tracks, {
    String episodeId = '',
  }) {
    return transaction(() async {
      await (delete(downloadedTracks)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          ))
          .go();
      if (tracks.isNotEmpty) {
        await batch((b) => b.insertAll(downloadedTracks, tracks));
      }
    });
  }

  /// Updates byte progress and completion status for a single track.
  Future<void> updateDownloadedTrackProgress({
    required String serverId,
    required String libraryItemId,
    required int trackIndex,
    required int downloadedBytes,
    String episodeId = '',
    int? expectedBytes,
    bool? isComplete,
  }) {
    return (update(downloadedTracks)..where(
          (tbl) =>
              tbl.serverId.equals(serverId) &
              tbl.libraryItemId.equals(libraryItemId) &
              tbl.episodeId.equals(episodeId) &
              tbl.trackIndex.equals(trackIndex),
        ))
        .write(
          DownloadedTracksCompanion(
            downloadedBytes: Value<int>(downloadedBytes),
            expectedBytes: expectedBytes == null
                ? const Value<int>.absent()
                : Value<int>(expectedBytes),
            isComplete: isComplete == null
                ? const Value<bool>.absent()
                : Value<bool>(isComplete),
          ),
        );
  }

  // ---------------------------------------------------------------------------
  // Phase 4 Offline Sync & Conflicts
  // ---------------------------------------------------------------------------

  /// Returns the cached [MediaProgressEntry] for [serverId], [itemId], and
  /// optional [episodeId].
  Future<MediaProgressEntry?> getMediaProgress(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) {
    return (select(mediaProgressEntries)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(itemId) &
                tbl.episodeId.equals(episodeId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches all progress conflicts (`syncState == 'conflict'`) for [serverId].
  Stream<List<ConflictedProgressRow>> watchConflictedProgress(String serverId) {
    final query =
        select(mediaProgressEntries).join(<Join<HasResultSet, dynamic>>[
            innerJoin(
              libraryItems,
              libraryItems.serverId.equalsExp(mediaProgressEntries.serverId) &
                  libraryItems.id.equalsExp(mediaProgressEntries.libraryItemId),
            ),
          ])
          ..where(
            mediaProgressEntries.serverId.equals(serverId) &
                mediaProgressEntries.syncState.equals('conflict'),
          )
          ..orderBy(<OrderingTerm>[
            OrderingTerm.desc(mediaProgressEntries.localUpdatedAtMs),
          ]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => ConflictedProgressRow(
              item: row.readTable(libraryItems),
              progress: row.readTable(mediaProgressEntries),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Enqueues an offline sync mutation, coalescing duplicate `'progress'`
  /// mutations for the same item and episode so only the latest listening
  /// position ships.
  Future<void> enqueueSyncMutation({
    required String serverId,
    required String libraryItemId,
    required String mutationType,
    required String payloadJson,
    required int createdAtMs,
    String episodeId = '',
  }) {
    return transaction(() async {
      if (mutationType == 'progress') {
        await (delete(pendingSyncMutations)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.libraryItemId.equals(libraryItemId) &
                  tbl.episodeId.equals(episodeId) &
                  tbl.mutationType.equals('progress'),
            ))
            .go();
      }
      await into(pendingSyncMutations).insert(
        PendingSyncMutationsCompanion.insert(
          serverId: serverId,
          libraryItemId: libraryItemId,
          episodeId: Value<String>(episodeId),
          mutationType: mutationType,
          payloadJson: payloadJson,
          createdAtMs: createdAtMs,
        ),
      );
    });
  }

  /// Returns all queued offline mutations for [serverId] in FIFO order.
  Future<List<PendingSyncMutation>> getPendingSyncMutations(String serverId) {
    return (select(pendingSyncMutations)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(PendingSyncMutations)>[
            (tbl) => OrderingTerm.asc(tbl.id),
          ]))
        .get();
  }

  /// Watches the pending offline mutation count for [serverId].
  Stream<int> watchPendingSyncCount(String serverId) {
    final query = select(pendingSyncMutations)
      ..where((tbl) => tbl.serverId.equals(serverId));
    return query.watch().map((rows) => rows.length);
  }

  /// Removes a flushed mutation by [id].
  Future<void> deleteSyncMutation(int id) {
    return (delete(
      pendingSyncMutations,
    )..where((tbl) => tbl.id.equals(id))).go();
  }

  /// Removes any queued `'progress'` or `'localSession'` mutations for
  /// [serverId] and [itemId] (optionally scoped to [episodeId]).
  Future<void> deleteProgressMutationsForItem(
    String serverId,
    String itemId, {
    String? episodeId,
  }) {
    return (delete(pendingSyncMutations)..where((tbl) {
          final base =
              tbl.serverId.equals(serverId) &
              tbl.libraryItemId.equals(itemId) &
              tbl.mutationType.isIn(const <String>['progress', 'localSession']);
          if (episodeId == null) return base;
          return base & tbl.episodeId.equals(episodeId);
        }))
        .go();
  }

  /// Increments retry count and records [error] for mutation [id].
  Future<void> markSyncMutationFailed(int id, String error) {
    return customStatement(
      'UPDATE pending_sync_mutations '
      'SET retry_count = retry_count + 1, last_error = ? '
      'WHERE id = ?',
      <Object>[error, id],
    );
  }

  // ---------------------------------------------------------------------------
  // ListeningQueueEntries
  // ---------------------------------------------------------------------------

  /// Watches the ordered Up Next queue entries for [serverId].
  Stream<List<ListeningQueueEntry>> watchListeningQueue(String serverId) {
    return (select(listeningQueueEntries)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(ListeningQueueEntries)>[
            (tbl) => OrderingTerm.asc(tbl.sortOrder),
            (tbl) => OrderingTerm.asc(tbl.id),
          ]))
        .watch();
  }

  /// Returns the ordered Up Next queue entries for [serverId].
  Future<List<ListeningQueueEntry>> getListeningQueue(String serverId) {
    return (select(listeningQueueEntries)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(ListeningQueueEntries)>[
            (tbl) => OrderingTerm.asc(tbl.sortOrder),
            (tbl) => OrderingTerm.asc(tbl.id),
          ]))
        .get();
  }

  /// Replaces the Up Next queue for [serverId] with [entries] in one
  /// transaction.
  Future<void> replaceListeningQueue(
    String serverId,
    List<ListeningQueueEntriesCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(
        listeningQueueEntries,
      )..where((tbl) => tbl.serverId.equals(serverId))).go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(listeningQueueEntries, entries));
      }
    });
  }

  /// Clears all Up Next queue entries for [serverId].
  Future<void> clearListeningQueue(String serverId) {
    return (delete(
      listeningQueueEntries,
    )..where((tbl) => tbl.serverId.equals(serverId))).go();
  }

  // ---------------------------------------------------------------------------
  // Playlists & Collection Write Helpers
  // ---------------------------------------------------------------------------

  /// Watches cached playlists for [serverId] and [libraryId].
  Stream<List<Playlist>> watchPlaylists(String serverId, String libraryId) {
    return (select(playlists)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) & tbl.libraryId.equals(libraryId),
          )
          ..orderBy(<OrderingTerm Function(Playlists)>[
            (tbl) => OrderingTerm.asc(tbl.name),
          ]))
        .watch();
  }

  /// Replaces cached playlists for [serverId] and [libraryId].
  Future<void> replacePlaylistsForLibrary(
    String serverId,
    String libraryId,
    List<PlaylistsCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(playlists)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) & tbl.libraryId.equals(libraryId),
          ))
          .go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(playlists, entries));
      }
    });
  }

  /// Upserts a single [Playlist] row.
  Future<void> upsertPlaylist(PlaylistsCompanion entry) {
    return into(playlists).insertOnConflictUpdate(entry);
  }

  /// Deletes a single cached playlist for [serverId] and [playlistId].
  Future<void> deletePlaylist(String serverId, String playlistId) {
    return (delete(playlists)..where(
          (tbl) => tbl.serverId.equals(serverId) & tbl.id.equals(playlistId),
        ))
        .go();
  }

  /// Upserts a single [Collection] row.
  Future<void> upsertCollection(CollectionsCompanion entry) {
    return into(collections).insertOnConflictUpdate(entry);
  }

  /// Deletes a single cached collection for [serverId] and [collectionId].
  Future<void> deleteCollection(String serverId, String collectionId) {
    return (delete(collections)..where(
          (tbl) => tbl.serverId.equals(serverId) & tbl.id.equals(collectionId),
        ))
        .go();
  }

  // ---------------------------------------------------------------------------
  // Listening Stats Offline Fallback Queries
  // ---------------------------------------------------------------------------

  /// Returns recent playback history entries for [serverId], newest first.
  Future<List<PlaybackHistoryEntry>> getPlaybackHistoryForServer(
    String serverId, {
    int limit = 200,
  }) {
    return (select(playbackHistoryEntries)
          ..where((tbl) => tbl.serverId.equals(serverId))
          ..orderBy(<OrderingTerm Function(PlaybackHistoryEntries)>[
            (tbl) => OrderingTerm.desc(tbl.createdAtMs),
          ])
          ..limit(limit))
        .get();
  }

  /// Returns the count of finished books for [serverId].
  Future<int> getFinishedBookCount(String serverId) async {
    final rows =
        await (select(mediaProgressEntries)..where(
              (tbl) =>
                  tbl.serverId.equals(serverId) &
                  tbl.episodeId.equals('') &
                  tbl.isFinished.equals(true),
            ))
            .get();
    return rows.length;
  }

  /// Returns a map of `itemId -> title` for cached library items on [serverId].
  Future<Map<String, String>> getLibraryItemTitles(String serverId) async {
    final rows = await (select(
      libraryItems,
    )..where((tbl) => tbl.serverId.equals(serverId))).get();
    return <String, String>{for (final row in rows) row.id: row.title};
  }

  // ---------------------------------------------------------------------------
  // Phase 10 Podcasts, E-Books & Local Import Folders
  // ---------------------------------------------------------------------------

  /// Watches cached [PodcastEpisode] rows joined with their episode-level
  /// [MediaProgressEntry] for [serverId] and [libraryItemId], ordered newest
  /// published first.
  Stream<List<PodcastEpisodeWithProgress>> watchPodcastEpisodesWithProgress(
    String serverId,
    String libraryItemId,
  ) {
    final query =
        select(podcastEpisodes).join(<Join<HasResultSet, dynamic>>[
            leftOuterJoin(
              mediaProgressEntries,
              mediaProgressEntries.serverId.equalsExp(
                    podcastEpisodes.serverId,
                  ) &
                  mediaProgressEntries.libraryItemId.equalsExp(
                    podcastEpisodes.libraryItemId,
                  ) &
                  mediaProgressEntries.episodeId.equalsExp(podcastEpisodes.id),
            ),
          ])
          ..where(
            podcastEpisodes.serverId.equals(serverId) &
                podcastEpisodes.libraryItemId.equals(libraryItemId),
          )
          ..orderBy(<OrderingTerm>[
            OrderingTerm.desc(podcastEpisodes.publishedAtMs),
            OrderingTerm.desc(podcastEpisodes.addedAtMs),
          ]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => PodcastEpisodeWithProgress(
              episode: row.readTable(podcastEpisodes),
              progress: row.readTableOrNull(mediaProgressEntries),
            ),
          )
          .toList(growable: false),
    );
  }

  /// Replaces cached podcast episodes for [serverId] and [libraryItemId].
  Future<void> replacePodcastEpisodes(
    String serverId,
    String libraryItemId,
    List<PodcastEpisodesCompanion> entries,
  ) {
    return transaction(() async {
      await (delete(podcastEpisodes)..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          ))
          .go();
      if (entries.isNotEmpty) {
        await batch((b) => b.insertAll(podcastEpisodes, entries));
      }
    });
  }

  /// Returns per-show [PodcastSetting] overrides for [serverId] and
  /// [libraryItemId], or `null` if using global defaults.
  Future<PodcastSetting?> getPodcastSettings(
    String serverId,
    String libraryItemId,
  ) {
    return (select(podcastSettings)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches per-show [PodcastSetting] overrides for [serverId] and
  /// [libraryItemId].
  Stream<PodcastSetting?> watchPodcastSettings(
    String serverId,
    String libraryItemId,
  ) {
    return (select(podcastSettings)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Inserts or updates per-show [PodcastSetting] overrides.
  Future<void> upsertPodcastSettings(PodcastSettingsCompanion entry) {
    return into(podcastSettings).insertOnConflictUpdate(entry);
  }

  /// Returns the cached [EbookProgressEntry] for [serverId] and
  /// [libraryItemId], or `null` if unread.
  Future<EbookProgressEntry?> getEbookProgress(
    String serverId,
    String libraryItemId,
  ) {
    return (select(ebookProgressEntries)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  /// Watches the cached [EbookProgressEntry] for [serverId] and
  /// [libraryItemId].
  Stream<EbookProgressEntry?> watchEbookProgress(
    String serverId,
    String libraryItemId,
  ) {
    return (select(ebookProgressEntries)
          ..where(
            (tbl) =>
                tbl.serverId.equals(serverId) &
                tbl.libraryItemId.equals(libraryItemId),
          )
          ..limit(1))
        .watchSingleOrNull();
  }

  /// Inserts or updates an [EbookProgressEntry].
  Future<void> upsertEbookProgress(EbookProgressEntriesCompanion entry) {
    return into(ebookProgressEntries).insertOnConflictUpdate(entry);
  }

  /// Updates only the cached local e-book file path for [serverId] and
  /// [itemId].
  Future<void> updateEbookLocalPath(
    String serverId,
    String itemId,
    String? localPath,
  ) {
    return (update(libraryItems)..where(
          (tbl) => tbl.serverId.equals(serverId) & tbl.id.equals(itemId),
        ))
        .write(
          LibraryItemsCompanion(ebookLocalPath: Value<String?>(localPath)),
        );
  }

  /// Watches all registered [LocalImportFolder] rows ordered by display name.
  Stream<List<LocalImportFolder>> watchLocalImportFolders() {
    return (select(localImportFolders)
          ..orderBy(<OrderingTerm Function(LocalImportFolders)>[
            (tbl) => OrderingTerm.asc(tbl.displayName),
          ]))
        .watch();
  }

  /// Returns all registered [LocalImportFolder] rows ordered by display name.
  Future<List<LocalImportFolder>> getLocalImportFolders() {
    return (select(localImportFolders)
          ..orderBy(<OrderingTerm Function(LocalImportFolders)>[
            (tbl) => OrderingTerm.asc(tbl.displayName),
          ]))
        .get();
  }

  /// Inserts or updates a [LocalImportFolder].
  Future<void> upsertLocalImportFolder(LocalImportFoldersCompanion entry) {
    return into(localImportFolders).insertOnConflictUpdate(entry);
  }

  /// Deletes a registered [LocalImportFolder] by [id].
  Future<void> deleteLocalImportFolder(String id) {
    return (delete(localImportFolders)..where((tbl) => tbl.id.equals(id))).go();
  }
}
