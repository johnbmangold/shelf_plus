import 'dart:async';

import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/integrations/data/drift_media_browse_catalog.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/library/data/library_repository_impl.dart';

import '../../../fakes/in_memory_secure_storage_service.dart';

class _SyncTrackingLibraryRepository extends LibraryRepositoryImpl {
  new({
    required super.apiClient,
    required super.database,
    required super.logger,
    required this.onSyncAll,
  });

  final Future<void> Function(ServerSession session) onSyncAll;
  int syncAllCalls = 0;

  @override
  Future<void> syncAll(ServerSession session) {
    syncAllCalls++;
    return onSyncAll(session);
  }
}

void main() {
  group('MediaBrowseIds', () {
    test('builds and parses library and book identifiers', () {
      check(MediaBrowseIds.libraryId('lib-1')).equals('library:lib-1');
      check(MediaBrowseIds.parseLibraryId('library:lib-1')).equals('lib-1');
      check(MediaBrowseIds.parseLibraryId('library:')).isNull;
      check(MediaBrowseIds.parseLibraryId('book:item-1')).isNull;

      check(MediaBrowseIds.bookId('item-1')).equals('book:item-1');
      check(MediaBrowseIds.parseBookId('book:item-1')).equals('item-1');
      check(MediaBrowseIds.parseBookId('book:')).isNull;
      check(MediaBrowseIds.parseBookId('library:lib-1')).isNull;
    });
  });

  group('DriftMediaBrowseCatalog', () {
    late AppDatabase db;
    late AuthCredentialsStore credentialsStore;
    late AuthController authController;
    late LibraryRepositoryImpl libraryRepo;
    late DriftMediaBrowseCatalog catalog;

    setUp(() async {
      db = AppDatabase.inMemory();
      final storage = InMemorySecureStorageService();
      credentialsStore = AuthCredentialsStore(
        database: db,
        secureStorage: storage,
      );
      final logger = AppLogger(level: Level.FINE, forwardToDeveloperLog: false);
      final apiClient = AbsApiClient.create(
        loadBaseUrl: credentialsStore.loadActiveBaseUrl,
        loadTokens: credentialsStore.loadActiveTokens,
        saveTokens: credentialsStore.saveActiveTokens,
        loadCustomHeaders: credentialsStore.loadActiveCustomHeaders,
        onSessionExpired: () async {},
        logger: logger,
      );
      final authRepo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: credentialsStore,
        logger: logger,
      );
      authController = AuthController(authRepository: authRepo);
      libraryRepo = LibraryRepositoryImpl(
        apiClient: apiClient,
        database: db,
        logger: logger,
      );
      catalog = DriftMediaBrowseCatalog(
        database: db,
        libraryRepository: libraryRepo,
        authController: authController,
        credentialsStore: credentialsStore,
      );
    });

    tearDown(() async {
      authController.dispose();
      await db.close();
    });

    Future<void> seedServerAndLibrary() async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: 'https://abs.example/subpath',
          displayName: 'Home ABS',
          username: 'reader',
          userId: 'u1',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: DateTime.utc(2026, 6),
        ),
      );
      await credentialsStore.saveTokensForServer(
        'srv-1',
        const AuthTokens(accessToken: 'tok-1', refreshToken: 'ref-1'),
      );
      await db.replaceLibraries('srv-1', <LibrariesCompanion>[
        LibrariesCompanion.insert(
          serverId: 'srv-1',
          id: 'lib-1',
          name: 'Audiobooks',
          mediaType: 'book',
          icon: const Value<String>('audiobookshelf'),
          displayOrder: const Value<int>(0),
          lastSyncedAtMs: 1000,
        ),
      ]);
      await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'b-zebra',
          libraryId: 'lib-1',
          title: 'Zebra Tales',
          authors: const Value<String>('Author Z'),
          durationSec: const Value<double>(1200),
          hasCover: const Value<bool>(true),
        ),
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'b-alpha',
          libraryId: 'lib-1',
          title: 'Alpha Journey',
          authors: const Value<String>('Author A'),
          durationSec: const Value<double>(3600),
          hasCover: const Value<bool>(false),
        ),
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'b-hidden',
          libraryId: 'lib-1',
          title: 'Hidden Book',
          authors: const Value<String>('Author H'),
          durationSec: const Value<double>(1800),
        ),
      ]);
      await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-alpha',
          localPositionSec: const Value<double>(300),
          durationSec: const Value<double>(3600),
          progress: const Value<double>(0.08),
          localUpdatedAtMs: const Value<int>(2000),
        ),
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-zebra',
          localPositionSec: const Value<double>(100),
          durationSec: const Value<double>(1200),
          progress: const Value<double>(0.08),
          localUpdatedAtMs: const Value<int>(5000),
        ),
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-hidden',
          localPositionSec: const Value<double>(100),
          durationSec: const Value<double>(1800),
          progress: const Value<double>(0.05),
          hideFromContinueListening: const Value<bool>(true),
          localUpdatedAtMs: const Value<int>(9000),
        ),
      ]);
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-zebra',
          status: 'completed',
          createdAtMs: 4000,
          updatedAtMs: 5000,
        ),
      );
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-alpha',
          status: 'paused',
          createdAtMs: 5000,
          updatedAtMs: 6000,
        ),
      );
    }

    test('returns empty results when no active server is configured', () async {
      check(await catalog.hasActiveServer()).isFalse;
      check(await catalog.getChildren(MediaBrowseIds.root)).isEmpty;
      check(await catalog.getChildren(MediaBrowseIds.recent)).isEmpty;
      check(await catalog.getItem('book:b-zebra')).isNull;
      check(await catalog.search('Zebra')).isEmpty;
    });

    test(
      'exposes root, continue listening, downloads, libraries, and search',
      () async {
        await seedServerAndLibrary();

        // Root folders.
        final root = await catalog.getChildren(MediaBrowseIds.root);
        check(root.map((e) => e.id).toList()).deepEquals(<String>[
          MediaBrowseIds.continueListening,
          MediaBrowseIds.downloads,
          MediaBrowseIds.libraries,
        ]);

        // Continue Listening sorted by updatedAtMs desc, excluding hidden.
        final cont = await catalog.getChildren(
          MediaBrowseIds.continueListening,
        );
        check(cont.map((e) => e.id).toList())
            .deepEquals(<String>['book:b-zebra', 'book:b-alpha']);
        check(cont.first.artUri.toString()).equals(
          'https://abs.example/subpath/api/items/b-zebra/cover?width=600',
        );
        check(cont.first.artHeaders['Authorization']).equals('Bearer tok-1');
        check(cont.last.artUri).isNull;

        // Downloads includes only completed tasks.
        final downloads = await catalog.getChildren(MediaBrowseIds.downloads);
        check(downloads.length).equals(1);
        check(downloads.first.id).equals('book:b-zebra');

        // Libraries & alphabetical books inside a library.
        final libs = await catalog.getChildren(MediaBrowseIds.libraries);
        check(libs.length).equals(1);
        check(libs.first.id).equals('library:lib-1');
        check(libs.first.playable).isFalse;

        final libBooks = await catalog.getChildren('library:lib-1');
        check(
          libBooks.map((e) => e.id).toList(),
        ).deepEquals(<String>['book:b-alpha', 'book:b-hidden', 'book:b-zebra']);

        // Unknown parent returns empty.
        check(await catalog.getChildren('unknown')).isEmpty;

        // getItem handles categories and books.
        final catItem = await catalog.getItem(MediaBrowseIds.downloads);
        check(catItem?.title).equals('Downloads');
        final bookItem = await catalog.getItem('book:b-zebra');
        check(bookItem?.title).equals('Zebra Tales');
        check(await catalog.getItem('book:missing')).isNull;

        // FTS5 search & empty-query fallback to Continue Listening.
        final searchMatches = await catalog.search('Alpha');
        check(searchMatches.length).equals(1);
        check(searchMatches.first.id).equals('book:b-alpha');

        final emptySearch = await catalog.search('   ');
        check(emptySearch.map((e) => e.id).toList())
            .deepEquals(<String>['book:b-zebra', 'book:b-alpha']);

        // Active server check and recent root return in-progress books.
        check(await catalog.hasActiveServer()).isTrue;
        final recent = await catalog.getChildren(MediaBrowseIds.recent);
        check(recent.map((e) => e.id).toList())
            .deepEquals(<String>['book:b-zebra', 'book:b-alpha']);
      },
    );

    test('recent root falls back to downloads then all cached books', () async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: 'https://abs.example',
          displayName: 'Home ABS',
          username: 'reader',
          userId: 'u1',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: DateTime.utc(2026, 6),
        ),
      );
      await db.replaceLibraries('srv-1', <LibrariesCompanion>[
        LibrariesCompanion.insert(
          serverId: 'srv-1',
          id: 'lib-1',
          name: 'Audiobooks',
          mediaType: 'book',
          lastSyncedAtMs: 1000,
        ),
      ]);
      await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'b-two',
          libraryId: 'lib-1',
          title: 'Beta Book',
        ),
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'b-one',
          libraryId: 'lib-1',
          title: 'Alpha Book',
        ),
      ]);

      // No progress and no downloads -> falls back to all books sorted.
      final allFallback = await catalog.getChildren(MediaBrowseIds.recent);
      check(allFallback.map((e) => e.id).toList())
          .deepEquals(<String>['book:b-one', 'book:b-two']);

      // Completed download takes precedence over full library fallback.
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'b-two',
          status: 'completed',
          createdAtMs: 1000,
          updatedAtMs: 2000,
        ),
      );
      final dlFallback = await catalog.getChildren(MediaBrowseIds.recent);
      check(dlFallback.map((e) => e.id).toList())
          .deepEquals(<String>['book:b-two']);
    });

    test('deduplicates cache-miss sync, skips when local data exists, and '
        'swallows offline sync errors', () async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: 'https://abs.example',
          displayName: 'Home ABS',
          username: 'reader',
          userId: 'u1',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: DateTime.utc(2026, 6),
        ),
      );
      final syncStarted = Completer<void>();
      final syncGate = Completer<void>();
      var shouldThrow = false;
      final logger = AppLogger(level: Level.FINE, forwardToDeveloperLog: false);
      final apiClient = AbsApiClient.create(
        loadBaseUrl: credentialsStore.loadActiveBaseUrl,
        loadTokens: credentialsStore.loadActiveTokens,
        saveTokens: credentialsStore.saveActiveTokens,
        loadCustomHeaders: credentialsStore.loadActiveCustomHeaders,
        onSessionExpired: () async {},
        logger: logger,
      );
      final trackingRepo = _SyncTrackingLibraryRepository(
        apiClient: apiClient,
        database: db,
        logger: logger,
        onSyncAll: (session) async {
          if (shouldThrow) {
            throw Exception('offline');
          }
          if (!syncStarted.isCompleted) {
            syncStarted.complete();
          }
          await syncGate.future;
          await db.replaceLibraries(session.serverId, <LibrariesCompanion>[
            LibrariesCompanion.insert(
              serverId: session.serverId,
              id: 'lib-1',
              name: 'Audiobooks',
              mediaType: 'book',
              lastSyncedAtMs: 1000,
            ),
          ]);
          await db.upsertLibraryItems(session.serverId, <LibraryItemsCompanion>[
            LibraryItemsCompanion.insert(
              serverId: session.serverId,
              id: 'b-synced',
              libraryId: 'lib-1',
              title: 'Synced Book',
            ),
          ]);
        },
      );
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example',
        displayName: 'Home ABS',
        username: 'reader',
        userId: 'u1',
        supportsRefreshTokens: true,
      );
      authController.setAuthenticated(session);
      final syncCatalog = DriftMediaBrowseCatalog(
        database: db,
        libraryRepository: trackingRepo,
        authController: authController,
        credentialsStore: credentialsStore,
      );

      // Two concurrent cache-miss queries share one in-flight syncAll call.
      final libsFuture = syncCatalog.getChildren(MediaBrowseIds.libraries);
      final recentFuture = syncCatalog.getChildren(MediaBrowseIds.recent);
      await syncStarted.future;
      await Future<void>.delayed(Duration.zero);
      syncGate.complete();
      final libs = await libsFuture;
      final recent = await recentFuture;
      check(trackingRepo.syncAllCalls).equals(1);
      check(libs.map((e) => e.id).toList())
          .deepEquals(<String>['library:lib-1']);
      check(recent.map((e) => e.id).toList())
          .deepEquals(<String>['book:b-synced']);

      // Subsequent recent query uses local cache without syncing again.
      final cachedRecent = await syncCatalog.getChildren(MediaBrowseIds.recent);
      check(cachedRecent.map((e) => e.id).toList())
          .deepEquals(<String>['book:b-synced']);
      check(trackingRepo.syncAllCalls).equals(1);

      // Offline sync error on another empty server is swallowed gracefully.
      shouldThrow = true;
      authController.setAuthenticated(
        const ServerSession(
          serverId: 'srv-offline',
          baseUrl: 'https://offline.example',
          displayName: 'Offline ABS',
          username: 'reader',
          userId: 'u1',
          supportsRefreshTokens: true,
        ),
      );
      check(await syncCatalog.getChildren(MediaBrowseIds.libraries)).isEmpty;
      check(trackingRepo.syncAllCalls).equals(2);
    });
  });
}
