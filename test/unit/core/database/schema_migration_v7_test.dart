import 'dart:io';

import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';

void main() {
  group('AppDatabase schema v6 -> v7 migration', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('shelf_plus_v7_mig_');
      dbFile = File('${tempDir.path}${Platform.pathSeparator}test.sqlite');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('preserves v6 rows with defaults and enables episode keys', () async {
      // Seed a v6 database using raw SQL DDL before opening AppDatabase.
      final seedExecutor = NativeDatabase(
        dbFile,
        setup: (rawDb) {
          rawDb
            ..execute('''
                CREATE TABLE server_profiles (
                  id TEXT NOT NULL PRIMARY KEY,
                  base_url TEXT NOT NULL,
                  display_name TEXT NOT NULL,
                  server_version TEXT NULL,
                  user_id TEXT NOT NULL,
                  username TEXT NOT NULL,
                  user_type TEXT NULL,
                  default_library_id TEXT NULL,
                  supports_refresh_tokens INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 0,
                  last_connected_at INTEGER NOT NULL
                )
              ''')
            ..execute('''
                CREATE TABLE libraries (
                  server_id TEXT NOT NULL,
                  id TEXT NOT NULL,
                  name TEXT NOT NULL,
                  media_type TEXT NOT NULL,
                  icon TEXT NOT NULL DEFAULT 'book',
                  display_order INTEGER NOT NULL DEFAULT 0,
                  last_synced_at_ms INTEGER NOT NULL,
                  PRIMARY KEY (server_id, id)
                )
              ''')
            ..execute('''
                CREATE TABLE library_items (
                  server_id TEXT NOT NULL,
                  id TEXT NOT NULL,
                  library_id TEXT NOT NULL,
                  media_type TEXT NOT NULL DEFAULT 'book',
                  title TEXT NOT NULL,
                  subtitle TEXT NULL,
                  authors TEXT NOT NULL DEFAULT '',
                  authors_json TEXT NOT NULL DEFAULT '[]',
                  narrators TEXT NOT NULL DEFAULT '',
                  narrators_json TEXT NOT NULL DEFAULT '[]',
                  series_name TEXT NULL,
                  series_sequence TEXT NULL,
                  series_json TEXT NOT NULL DEFAULT '[]',
                  genres_json TEXT NOT NULL DEFAULT '[]',
                  tags_json TEXT NOT NULL DEFAULT '[]',
                  description TEXT NULL,
                  publisher TEXT NULL,
                  published_year TEXT NULL,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  num_chapters INTEGER NOT NULL DEFAULT 0,
                  has_cover INTEGER NOT NULL DEFAULT 0,
                  added_at_ms INTEGER NOT NULL DEFAULT 0,
                  updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  PRIMARY KEY (server_id, id)
                )
              ''')
            ..execute('''
                CREATE VIRTUAL TABLE library_items_fts USING fts5(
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
              ''')
            ..execute('''
                CREATE TABLE chapters (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  chapter_index INTEGER NOT NULL,
                  title TEXT NOT NULL,
                  start_sec REAL NOT NULL,
                  end_sec REAL NOT NULL,
                  PRIMARY KEY (server_id, library_item_id, chapter_index)
                )
              ''')
            ..execute('''
                CREATE TABLE media_progress_entries (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  local_position_sec REAL NOT NULL DEFAULT 0,
                  server_position_sec REAL NOT NULL DEFAULT 0,
                  last_synced_position_sec REAL NOT NULL DEFAULT 0,
                  progress REAL NOT NULL DEFAULT 0,
                  is_finished INTEGER NOT NULL DEFAULT 0,
                  hide_from_continue_listening INTEGER NOT NULL DEFAULT 0,
                  local_updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  server_updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  sync_state TEXT NOT NULL DEFAULT 'synced',
                  PRIMARY KEY (server_id, library_item_id)
                )
              ''')
            ..execute('''
                CREATE TABLE bookmarks (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  time_sec REAL NOT NULL,
                  title TEXT NOT NULL,
                  note TEXT NULL,
                  created_at_ms INTEGER NOT NULL DEFAULT 0,
                  PRIMARY KEY (server_id, library_item_id, time_sec)
                )
              ''')
            ..execute('''
                CREATE TABLE collections (
                  server_id TEXT NOT NULL,
                  id TEXT NOT NULL,
                  library_id TEXT NOT NULL,
                  name TEXT NOT NULL,
                  description TEXT NULL,
                  book_ids_json TEXT NOT NULL DEFAULT '[]',
                  PRIMARY KEY (server_id, id)
                )
              ''')
            ..execute('''
                CREATE TABLE playback_history_entries (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  position_sec REAL NOT NULL,
                  reason TEXT NOT NULL,
                  created_at_ms INTEGER NOT NULL
                )
              ''')
            ..execute('''
                CREATE TABLE download_tasks (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  status TEXT NOT NULL,
                  bytes_downloaded INTEGER NOT NULL DEFAULT 0,
                  total_bytes INTEGER NOT NULL DEFAULT 0,
                  track_count INTEGER NOT NULL DEFAULT 0,
                  completed_tracks INTEGER NOT NULL DEFAULT 0,
                  error_message TEXT NULL,
                  created_at_ms INTEGER NOT NULL,
                  updated_at_ms INTEGER NOT NULL,
                  PRIMARY KEY (server_id, library_item_id)
                )
              ''')
            ..execute('''
                CREATE TABLE downloaded_tracks (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  track_index INTEGER NOT NULL,
                  ino TEXT NOT NULL,
                  title TEXT NOT NULL,
                  content_url TEXT NOT NULL,
                  local_path TEXT NOT NULL,
                  start_offset_sec REAL NOT NULL DEFAULT 0,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  expected_bytes INTEGER NOT NULL DEFAULT 0,
                  downloaded_bytes INTEGER NOT NULL DEFAULT 0,
                  is_complete INTEGER NOT NULL DEFAULT 0,
                  PRIMARY KEY (server_id, library_item_id, track_index)
                )
              ''')
            ..execute('''
                CREATE TABLE pending_sync_mutations (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  mutation_type TEXT NOT NULL,
                  payload_json TEXT NOT NULL,
                  created_at_ms INTEGER NOT NULL,
                  retry_count INTEGER NOT NULL DEFAULT 0,
                  last_error TEXT NULL
                )
              ''')
            ..execute('''
                CREATE TABLE app_preferences (
                  key TEXT NOT NULL PRIMARY KEY,
                  value TEXT NOT NULL
                )
              ''')
            ..execute('''
                CREATE TABLE listening_queue_entries (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  sort_order INTEGER NOT NULL,
                  added_at_ms INTEGER NOT NULL
                )
              ''')
            ..execute('''
                CREATE TABLE playlists (
                  server_id TEXT NOT NULL,
                  id TEXT NOT NULL,
                  library_id TEXT NOT NULL,
                  name TEXT NOT NULL,
                  description TEXT NULL,
                  book_ids_json TEXT NOT NULL DEFAULT '[]',
                  PRIMARY KEY (server_id, id)
                )
              ''')
            ..execute('''
                INSERT INTO server_profiles (
                  id, base_url, display_name, user_id, username,
                  is_active, last_connected_at
                ) VALUES (
                  'srv-1', 'https://abs.example.com', 'Main ABS',
                  'u1', 'alice', 1, 1700000000
                )
              ''')
            ..execute('''
                INSERT INTO library_items (
                  server_id, id, library_id, title, duration_sec
                ) VALUES (
                  'srv-1', 'book-1', 'lib-1', 'Dune', 36000
                )
              ''')
            ..execute('''
                INSERT INTO media_progress_entries (
                  server_id, library_item_id, duration_sec, local_position_sec,
                  progress
                ) VALUES (
                  'srv-1', 'book-1', 36000, 1200, 0.033
                )
              ''')
            ..execute('''
                INSERT INTO download_tasks (
                  server_id, library_item_id, status, bytes_downloaded,
                  total_bytes, track_count, completed_tracks,
                  created_at_ms, updated_at_ms
                ) VALUES (
                  'srv-1', 'book-1', 'completed', 1000, 1000, 1, 1, 100, 200
                )
              ''')
            ..execute('''
                INSERT INTO downloaded_tracks (
                  server_id, library_item_id, track_index, ino, title,
                  content_url, local_path, is_complete
                ) VALUES (
                  'srv-1', 'book-1', 0, 'ino-1', 'Track 1',
                  '/api/items/book-1/file/ino-1', '/tmp/t1.m4b', 1
                )
              ''')
            ..execute('PRAGMA user_version = 6');
        },
      );

      final db = AppDatabase(seedExecutor);
      addTearDown(db.close);

      // Verify v6 ServerProfile row survived with isLocal == false.
      final server = await db.getActiveServer();
      check(server).isNotNull();
      check(server!.id).equals('srv-1');
      check(server.isLocal).isFalse;

      // Verify v6 LibraryItem row survived with null e-book/local columns.
      final items = await db.watchItemsWithProgress('srv-1').first;
      check(items).length.equals(1);
      check(items.first.item.id).equals('book-1');
      check(items.first.item.ebookIno).isNull;
      check(items.first.item.ebookFormat).isNull;
      check(items.first.item.localCoverPath).isNull;
      check(items.first.progress?.localPositionSec).equals(1200);
      check(items.first.progress?.episodeId).equals('');

      // Verify v6 DownloadTask & DownloadedTrack survived with episodeId == ''.
      final task = await db.getDownloadTask('srv-1', 'book-1');
      check(task).isNotNull();
      check(task!.episodeId).equals('');
      final tracks = await db.getDownloadedTracks('srv-1', 'book-1');
      check(tracks).length.equals(1);
      check(tracks.first.episodeId).equals('');

      // Verify multiple episode progress rows for the same item do not
      // collide or duplicate book-level watchItemsWithProgress results.
      await db.updateLocalProgress(
        serverId: 'srv-1',
        libraryItemId: 'book-1',
        episodeId: 'ep-1',
        positionSec: 45,
        durationSec: 600,
        updatedAtMs: 1000,
      );
      await db.updateLocalProgress(
        serverId: 'srv-1',
        libraryItemId: 'book-1',
        episodeId: 'ep-2',
        positionSec: 120,
        durationSec: 900,
        updatedAtMs: 2000,
      );

      final itemsAfterEpisodes = await db.watchItemsWithProgress('srv-1').first;
      check(itemsAfterEpisodes).length.equals(1);
      check(itemsAfterEpisodes.first.progress?.episodeId).equals('');

      final ep1 = await db.getMediaProgress(
        'srv-1',
        'book-1',
        episodeId: 'ep-1',
      );
      final ep2 = await db.getMediaProgress(
        'srv-1',
        'book-1',
        episodeId: 'ep-2',
      );
      check(ep1?.localPositionSec).equals(45);
      check(ep2?.localPositionSec).equals(120);

      // Verify episode-scoped download tasks do not collide.
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'book-1',
          episodeId: const Value('ep-1'),
          status: 'queued',
          createdAtMs: 300,
          updatedAtMs: 300,
        ),
      );
      final epTask = await db.getDownloadTask(
        'srv-1',
        'book-1',
        episodeId: 'ep-1',
      );
      check(epTask).isNotNull();
      check(epTask!.status).equals('queued');
    });

    test('supports CRUD and cascading deletes for v7 tables', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: 'https://abs.example.com',
          displayName: 'ABS',
          userId: 'u1',
          username: 'alice',
          lastConnectedAt: DateTime.utc(2026),
        ),
      );
      await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'pod-1',
          libraryId: 'lib-pod',
          mediaType: const Value('podcast'),
          title: 'Tech Talk',
        ),
      ]);

      // PodcastEpisodes + joined progress
      await db.replacePodcastEpisodes(
        'srv-1',
        'pod-1',
        <PodcastEpisodesCompanion>[
          PodcastEpisodesCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            id: 'ep-1',
            title: 'Episode 1',
            publishedAtMs: const Value(1000),
            durationSec: const Value(1800),
          ),
          PodcastEpisodesCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            id: 'ep-2',
            title: 'Episode 2',
            publishedAtMs: const Value(2000),
            durationSec: const Value(2400),
          ),
        ],
      );
      await db.updateLocalProgress(
        serverId: 'srv-1',
        libraryItemId: 'pod-1',
        episodeId: 'ep-2',
        positionSec: 300,
        durationSec: 2400,
        updatedAtMs: 5000,
      );

      final episodes = await db
          .watchPodcastEpisodesWithProgress('srv-1', 'pod-1')
          .first;
      check(episodes).length.equals(2);
      check(episodes.first.episode.id).equals('ep-2');
      check(episodes.first.progress?.localPositionSec).equals(300);
      check(episodes.last.episode.id).equals('ep-1');
      check(episodes.last.progress).isNull;

      // PodcastSettings
      await db.upsertPodcastSettings(
        PodcastSettingsCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'pod-1',
          autoDownloadCount: const Value(3),
          autoDeletePlayed: const Value(true),
        ),
      );
      final settings = await db.getPodcastSettings('srv-1', 'pod-1');
      check(settings?.autoDownloadCount).equals(3);
      check(settings?.autoDeletePlayed).equals(true);

      // EbookProgressEntries
      await db.upsertEbookProgress(
        EbookProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'pod-1',
          ebookLocation: const Value('epubcfi(/6/4!/4/2)'),
          progress: const Value(0.42),
          updatedAtMs: const Value(6000),
        ),
      );
      final ebookProg = await db.getEbookProgress('srv-1', 'pod-1');
      check(ebookProg?.ebookLocation).equals('epubcfi(/6/4!/4/2)');
      check(ebookProg?.progress).equals(0.42);

      // LocalImportFolders
      await db.upsertLocalImportFolder(
        LocalImportFoldersCompanion.insert(
          id: 'folder-1',
          path: '/storage/audiobooks',
          displayName: 'Audiobooks',
          lastScannedAtMs: const Value(7000),
        ),
      );
      final folders = await db.getLocalImportFolders();
      check(folders).length.equals(1);
      check(folders.first.displayName).equals('Audiobooks');
      await db.deleteLocalImportFolder('folder-1');
      check(await db.getLocalImportFolders()).isEmpty;

      // Cascading delete on deleteLibraryItem
      await db.deleteLibraryItem('srv-1', 'pod-1');
      check(await db.watchPodcastEpisodesWithProgress('srv-1', 'pod-1').first)
          .isEmpty;
      check(await db.getPodcastSettings('srv-1', 'pod-1')).isNull;
      check(await db.getEbookProgress('srv-1', 'pod-1')).isNull;
    });

    test('upgrades directly from v1 to v7 without duplicate columns', () async {
      final v1File = File('${tempDir.path}${Platform.pathSeparator}v1.sqlite');
      final seedExecutor = NativeDatabase(
        v1File,
        setup: (rawDb) {
          rawDb
            ..execute('''
              CREATE TABLE server_profiles (
                id TEXT NOT NULL PRIMARY KEY,
                base_url TEXT NOT NULL,
                display_name TEXT NOT NULL,
                server_version TEXT NULL,
                user_id TEXT NOT NULL,
                username TEXT NOT NULL,
                user_type TEXT NULL,
                default_library_id TEXT NULL,
                supports_refresh_tokens INTEGER NOT NULL DEFAULT 0,
                is_active INTEGER NOT NULL DEFAULT 0,
                last_connected_at INTEGER NOT NULL
              )
            ''')
            ..execute('''
              INSERT INTO server_profiles (
                id, base_url, display_name, user_id, username,
                is_active, last_connected_at
              ) VALUES (
                'srv-v1', 'https://v1.example.com', 'V1 ABS',
                'u1', 'alice', 1, 1700000000
              )
            ''')
            ..execute('PRAGMA user_version = 1');
        },
      );

      final db = AppDatabase(seedExecutor);
      addTearDown(db.close);

      final server = await db.getActiveServer();
      check(server).isNotNull();
      check(server!.id).equals('srv-v1');
      check(server.isLocal).isFalse;

      // Verify episode-scoped progress mutation coalescing does not clobber
      // sibling episodes.
      await db.enqueueSyncMutation(
        serverId: 'srv-v1',
        libraryItemId: 'pod-1',
        episodeId: 'ep-1',
        mutationType: 'progress',
        payloadJson: '{"currentTime":10}',
        createdAtMs: 100,
      );
      await db.enqueueSyncMutation(
        serverId: 'srv-v1',
        libraryItemId: 'pod-1',
        episodeId: 'ep-2',
        mutationType: 'progress',
        payloadJson: '{"currentTime":20}',
        createdAtMs: 200,
      );
      await db.enqueueSyncMutation(
        serverId: 'srv-v1',
        libraryItemId: 'pod-1',
        episodeId: 'ep-1',
        mutationType: 'progress',
        payloadJson: '{"currentTime":30}',
        createdAtMs: 300,
      );

      final mutations = await db.getPendingSyncMutations('srv-v1');
      check(mutations).length.equals(2);
      check(mutations.map((m) => '${m.episodeId}:${m.payloadJson}').toSet())
          .deepEquals(const <String>{
            'ep-1:{"currentTime":30}',
            'ep-2:{"currentTime":20}',
          });
    });

    test(
      'upgrades from v6 when server_profiles already has is_local column',
      () async {
        final v6WithIsLocal = File(
          '${tempDir.path}${Platform.pathSeparator}v6_with_is_local.sqlite',
        );
        final seedExecutor = NativeDatabase(
          v6WithIsLocal,
          setup: (rawDb) {
            rawDb
              ..execute('''
                CREATE TABLE server_profiles (
                  id TEXT NOT NULL PRIMARY KEY,
                  base_url TEXT NOT NULL,
                  display_name TEXT NOT NULL,
                  server_version TEXT NULL,
                  user_id TEXT NOT NULL,
                  username TEXT NOT NULL,
                  user_type TEXT NULL,
                  default_library_id TEXT NULL,
                  supports_refresh_tokens INTEGER NOT NULL DEFAULT 0,
                  is_active INTEGER NOT NULL DEFAULT 0,
                  is_local INTEGER NOT NULL DEFAULT 0,
                  last_connected_at INTEGER NOT NULL
                )
              ''')
              ..execute('''
                CREATE TABLE library_items (
                  server_id TEXT NOT NULL,
                  id TEXT NOT NULL,
                  library_id TEXT NOT NULL,
                  media_type TEXT NOT NULL DEFAULT 'book',
                  title TEXT NOT NULL,
                  subtitle TEXT NULL,
                  authors TEXT NOT NULL DEFAULT '',
                  authors_json TEXT NOT NULL DEFAULT '[]',
                  narrators TEXT NOT NULL DEFAULT '',
                  narrators_json TEXT NOT NULL DEFAULT '[]',
                  series_name TEXT NULL,
                  series_sequence TEXT NULL,
                  series_json TEXT NOT NULL DEFAULT '[]',
                  genres_json TEXT NOT NULL DEFAULT '[]',
                  tags_json TEXT NOT NULL DEFAULT '[]',
                  description TEXT NULL,
                  publisher TEXT NULL,
                  published_year TEXT NULL,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  num_chapters INTEGER NOT NULL DEFAULT 0,
                  has_cover INTEGER NOT NULL DEFAULT 0,
                  added_at_ms INTEGER NOT NULL DEFAULT 0,
                  updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  PRIMARY KEY (server_id, id)
                )
              ''')
              ..execute('''
                CREATE TABLE media_progress_entries (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  local_position_sec REAL NOT NULL DEFAULT 0,
                  server_position_sec REAL NOT NULL DEFAULT 0,
                  last_synced_position_sec REAL NOT NULL DEFAULT 0,
                  progress REAL NOT NULL DEFAULT 0,
                  is_finished INTEGER NOT NULL DEFAULT 0,
                  hide_from_continue_listening INTEGER NOT NULL DEFAULT 0,
                  local_updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  server_updated_at_ms INTEGER NOT NULL DEFAULT 0,
                  sync_state TEXT NOT NULL DEFAULT 'synced',
                  PRIMARY KEY (server_id, library_item_id)
                )
              ''')
              ..execute('''
                CREATE TABLE playback_history_entries (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  position_sec REAL NOT NULL,
                  reason TEXT NOT NULL,
                  created_at_ms INTEGER NOT NULL
                )
              ''')
              ..execute('''
                CREATE TABLE download_tasks (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  status TEXT NOT NULL,
                  bytes_downloaded INTEGER NOT NULL DEFAULT 0,
                  total_bytes INTEGER NOT NULL DEFAULT 0,
                  track_count INTEGER NOT NULL DEFAULT 0,
                  completed_tracks INTEGER NOT NULL DEFAULT 0,
                  error_message TEXT NULL,
                  created_at_ms INTEGER NOT NULL,
                  updated_at_ms INTEGER NOT NULL,
                  PRIMARY KEY (server_id, library_item_id)
                )
              ''')
              ..execute('''
                CREATE TABLE downloaded_tracks (
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  track_index INTEGER NOT NULL,
                  ino TEXT NOT NULL,
                  title TEXT NOT NULL,
                  content_url TEXT NOT NULL,
                  local_path TEXT NOT NULL,
                  start_offset_sec REAL NOT NULL DEFAULT 0,
                  duration_sec REAL NOT NULL DEFAULT 0,
                  expected_bytes INTEGER NOT NULL DEFAULT 0,
                  downloaded_bytes INTEGER NOT NULL DEFAULT 0,
                  is_complete INTEGER NOT NULL DEFAULT 0,
                  PRIMARY KEY (server_id, library_item_id, track_index)
                )
              ''')
              ..execute('''
                CREATE TABLE pending_sync_mutations (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  mutation_type TEXT NOT NULL,
                  payload_json TEXT NOT NULL,
                  created_at_ms INTEGER NOT NULL,
                  retry_count INTEGER NOT NULL DEFAULT 0,
                  last_error TEXT NULL
                )
              ''')
              ..execute('''
                CREATE TABLE listening_queue_entries (
                  id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
                  server_id TEXT NOT NULL,
                  library_item_id TEXT NOT NULL,
                  sort_order INTEGER NOT NULL,
                  added_at_ms INTEGER NOT NULL
                )
              ''')
              ..execute('''
                INSERT INTO server_profiles (
                  id, base_url, display_name, user_id, username,
                  is_active, is_local, last_connected_at
                ) VALUES (
                  'srv-v6', 'https://v6.example.com', 'V6 ABS',
                  'u1', 'alice', 1, 1, 1700000000
                )
              ''')
              ..execute('PRAGMA user_version = 6');
          },
        );

        final db = AppDatabase(seedExecutor);
        addTearDown(db.close);

        final server = await db.getActiveServer();
        check(server).isNotNull();
        check(server!.id).equals('srv-v6');
        check(server.isLocal).isTrue;
      },
    );
  });

  group('ServerSession.isLocal', () {
    test('participates in equality and hashCode', () {
      const remote = ServerSession(
        serverId: 'local_device',
        baseUrl: 'local://device',
        displayName: 'On This Device',
        userId: 'local',
        username: 'local',
        supportsRefreshTokens: false,
      );
      const local = ServerSession(
        serverId: 'local_device',
        baseUrl: 'local://device',
        displayName: 'On This Device',
        userId: 'local',
        username: 'local',
        supportsRefreshTokens: false,
        isLocal: true,
      );
      const localCopy = ServerSession(
        serverId: 'local_device',
        baseUrl: 'local://device',
        displayName: 'On This Device',
        userId: 'local',
        username: 'local',
        supportsRefreshTokens: false,
        isLocal: true,
      );

      check(remote.isLocal).isFalse;
      check(local.isLocal).isTrue;
      check(local == remote).isFalse;
      check(local).equals(localCopy);
      check(local.hashCode).equals(localCopy.hashCode);
    });
  });
}
