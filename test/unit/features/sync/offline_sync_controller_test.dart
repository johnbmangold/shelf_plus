import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_library_models.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/sync/domain/progress_conflict_resolver.dart';
import 'package:shelf_plus/features/sync/presentation/offline_sync_controller.dart';

import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';
import '../../../fakes/mock_abs_server.dart';

void main() {
  Future<void> waitUntil(
    bool Function() predicate, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!predicate()) {
      if (DateTime.now().isAfter(deadline)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  }

  group('OfflineSyncController', () {
    late MockAbsServer server;
    late AppDatabase db;
    late FakeConnectivityService connectivity;
    late AuthController authController;
    late OfflineSyncController syncController;
    late DateTime clock;

    setUp(() async {
      server = await MockAbsServer.start();
      clock = DateTime.utc(2026, 6, 1, 12);
      db = AppDatabase.inMemory();
      final storage = InMemorySecureStorageService();
      final credentialsStore = AuthCredentialsStore(
        database: db,
        secureStorage: storage,
      );
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: server.baseUrl,
          displayName: 'Test ABS',
          username: 'reader',
          userId: 'abs-user-1',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: clock,
        ),
      );
      await credentialsStore.saveTokensForServer(
        'srv-1',
        AuthTokens(
          accessToken: server.currentAccessToken,
          refreshToken: server.currentRefreshToken,
        ),
      );
      await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'item-1',
          libraryId: 'lib-main',
          title: 'Project Hail Mary',
        ),
      ]);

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
      authController = AuthController(
        authRepository: authRepo,
        initialStatus: AuthStatus.authenticated,
        initialSession: ServerSession(
          serverId: 'srv-1',
          baseUrl: server.baseUrl,
          displayName: 'Test ABS',
          userId: 'abs-user-1',
          username: 'reader',
          supportsRefreshTokens: true,
        ),
      );
      connectivity = FakeConnectivityService(
        initialStatus: NetworkConnectionType.offline,
      );
      syncController = OfflineSyncController(
        apiClient: apiClient,
        database: db,
        authController: authController,
        connectivityService: connectivity,
        logger: logger,
        now: () => clock,
      );
    });

    tearDown(() async {
      syncController.dispose();
      await connectivity.dispose();
      authController.dispose();
      await db.close();
      await server.close();
    });

    test(
      'coalesces progress mutations while offline and flushes on reconnect',
      () async {
        await syncController.enqueueProgressSync(
          itemId: 'item-1',
          currentTimeSec: 300,
          durationSec: 3600,
          isFinished: false,
        );
        await syncController.enqueueProgressSync(
          itemId: 'item-1',
          currentTimeSec: 450,
          durationSec: 3600,
          isFinished: false,
        );
        await syncController.enqueueBookmarkCreate(
          itemId: 'item-1',
          timeSec: 450,
          title: 'Offline note',
        );
        await syncController.enqueueBookmarkDelete(
          itemId: 'item-1',
          timeSec: 120,
        );

        await waitUntil(() => syncController.pendingCount == 3);
        // 1 coalesced progress + 1 bookmarkCreate + 1 bookmarkDelete = 3.
        check(syncController.pendingCount).equals(3);

        // Transitions offline -> wifi triggers automatic flush.
        connectivity.setStatus(NetworkConnectionType.wifi);
        await waitUntil(
          () => syncController.pendingCount == 0 && !syncController.isFlushing,
        );

        check(syncController.pendingCount).equals(0);
        check(server.patchedProgress.length).equals(1);
        check(server.patchedProgress.first['currentTime']).equals(450);
        check(server.createdBookmarks.length).equals(1);
        check(server.deletedBookmarkPaths.length).equals(1);
      },
    );

    test(
      'resolves conflicts cleanly for keepDevice and useServer choices',
      () async {
        connectivity.setStatus(NetworkConnectionType.wifi);
        await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
          ProgressConflictResolver.mergeToCompanion(
            serverId: 'srv-1',
            remote: const AbsMediaProgressDto(
              libraryItemId: 'item-1',
              durationSec: 3600,
              currentTimeSec: 1400,
              progress: 1400 / 3600,
              isFinished: false,
              hideFromContinueListening: false,
              lastUpdateMs: 9000,
            ),
            local: const MediaProgressEntry(
              serverId: 'srv-1',
              libraryItemId: 'item-1',
              episodeId: '',
              durationSec: 3600,
              localPositionSec: 850,
              serverPositionSec: 100,
              lastSyncedPositionSec: 100,
              progress: 850 / 3600,
              isFinished: false,
              hideFromContinueListening: false,
              localUpdatedAtMs: 8000,
              serverUpdatedAtMs: 7000,
              syncState: 'pendingPush',
            ),
          ),
        ]);
        await waitUntil(() => syncController.hasConflicts);
        check(syncController.hasConflicts).isTrue;

        await syncController.resolveConflict(
          itemId: 'item-1',
          choice: ConflictResolutionChoice.keepDevice,
        );
        await waitUntil(() => !syncController.hasConflicts);
        check(syncController.hasConflicts).isFalse;
        check(server.patchedProgress.last['currentTime']).equals(850);

        // Re-create a conflict and choose useServer.
        await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
          MediaProgressEntriesCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'item-1',
            durationSec: const Value<double>(3600),
            localPositionSec: const Value<double>(900),
            serverPositionSec: const Value<double>(1600),
            lastSyncedPositionSec: const Value<double>(850),
            syncState: const Value<String>('conflict'),
          ),
        ]);
        await syncController.resolveConflict(
          itemId: 'item-1',
          choice: ConflictResolutionChoice.useServer,
        );
        final updated = await db.getMediaProgress('srv-1', 'item-1');
        check(updated?.localPositionSec).equals(1600);
        check(updated?.syncState).equals('synced');

        // Verify both conflicting positions were preserved in playback history.
        final history = await db.watchPlaybackHistory('srv-1', 'item-1').first;
        check(
          history.any(
            (h) => h.reason == 'conflict_device' && h.positionSec == 900,
          ),
        ).isTrue;
        check(
          history.any(
            (h) => h.reason == 'conflict_server' && h.positionSec == 1600,
          ),
        ).isTrue;
      },
    );

    test('resolves podcast episode conflicts scoped by episodeId', () async {
      await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'item-1',
          episodeId: const Value<String>('ep-1'),
          durationSec: const Value<double>(1800),
          localPositionSec: const Value<double>(600),
          serverPositionSec: const Value<double>(900),
          lastSyncedPositionSec: const Value<double>(100),
          syncState: const Value<String>('conflict'),
        ),
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'item-1',
          episodeId: const Value<String>('ep-2'),
          durationSec: const Value<double>(1800),
          localPositionSec: const Value<double>(250),
          serverPositionSec: const Value<double>(250),
          lastSyncedPositionSec: const Value<double>(250),
          syncState: const Value<String>('synced'),
        ),
      ]);

      await syncController.resolveConflict(
        itemId: 'item-1',
        episodeId: 'ep-1',
        choice: ConflictResolutionChoice.useServer,
      );

      final ep1 = await db.getMediaProgress(
        'srv-1',
        'item-1',
        episodeId: 'ep-1',
      );
      final ep2 = await db.getMediaProgress(
        'srv-1',
        'item-1',
        episodeId: 'ep-2',
      );
      check(ep1?.localPositionSec).equals(900);
      check(ep1?.syncState).equals('synced');
      check(ep2?.localPositionSec).equals(250);
      check(ep2?.syncState).equals('synced');
    });

    test('replays UUIDv4 LocalPlaybackSession, falls back on 404, and retries '
        'transient 503 with exponential backoff', () async {
      // 1. Queue a local session offline and replay via /api/syncLocalSession.
      final session = await syncController.enqueueLocalSession(
        itemId: 'item-1',
        startTimeSec: 120,
        currentTimeSec: 420,
        durationSec: 3600,
        timeListeningSec: 300,
        isFinished: false,
      );
      check(session).isNotNull();
      check(session!.id.length).equals(36);

      // Simulate one transient 503 failure before succeeding.
      server.failNextSyncCount = 1;
      connectivity.setStatus(NetworkConnectionType.wifi);
      await waitUntil(
        () => server.failNextSyncCount == 0 && !syncController.isFlushing,
      );

      final failedRows = await db.getPendingSyncMutations('srv-1');
      check(failedRows.length).equals(1);
      check(failedRows.first.retryCount).equals(1);
      check(OfflineSyncController.retryBackoffForAttempt(0))
          .equals(const Duration(seconds: 2));
      check(OfflineSyncController.retryBackoffForAttempt(3))
          .equals(const Duration(seconds: 16));
      check(OfflineSyncController.retryBackoffForAttempt(10))
          .equals(const Duration(seconds: 300));

      // Retry succeeds via /api/syncLocalSession.
      await syncController.flushPendingMutations();
      check(server.syncedLocalSessions.length).equals(1);
      check(server.syncedLocalSessions.first['id']).equals(session.id);
      check(server.syncedLocalSessions.first['currentTime']).equals(420);

      // 2. When /api/syncLocalSession returns 404, fall back to PATCH.
      server.failSyncLocalSessionWith404 = true;
      await syncController.enqueueLocalSession(
        itemId: 'item-1',
        startTimeSec: 420,
        currentTimeSec: 600,
        durationSec: 3600,
        timeListeningSec: 180,
        isFinished: false,
      );
      await syncController.flushPendingMutations();
      await waitUntil(
        () => syncController.pendingCount == 0 && !syncController.isFlushing,
      );
      check(server.patchedProgress.length).equals(1);
      check(server.patchedProgress.first['currentTime']).equals(600);
      check(syncController.pendingCount).equals(0);
    });

    test('detects remote divergence before pushing and preserves conflicted '
        'mutations until resolved', () async {
      // Seed baseline at 100s, local offline advance to 500s, remote advance
      // to 1500s on server.
      await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
        MediaProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'item-1',
          durationSec: const Value<double>(3600),
          localPositionSec: const Value<double>(500),
          serverPositionSec: const Value<double>(100),
          lastSyncedPositionSec: const Value<double>(100),
          progress: const Value<double>(500 / 3600),
          localUpdatedAtMs: Value<int>(clock.millisecondsSinceEpoch),
          serverUpdatedAtMs: Value<int>(clock.millisecondsSinceEpoch - 60000),
          syncState: const Value<String>('pendingPush'),
        ),
      ]);
      server.serverProgressOverrides['item-1'] = <String, Object?>{
        'libraryItemId': 'item-1',
        'currentTime': 1500,
        'duration': 3600,
        'progress': 1500 / 3600,
        'isFinished': false,
        'lastUpdate': clock.millisecondsSinceEpoch,
      };

      await syncController.enqueueLocalSession(
        itemId: 'item-1',
        startTimeSec: 100,
        currentTimeSec: 500,
        durationSec: 3600,
        timeListeningSec: 400,
        isFinished: false,
      );
      await waitUntil(() => syncController.pendingCount == 1);

      connectivity.setStatus(NetworkConnectionType.wifi);
      await waitUntil(() => syncController.hasConflicts);

      // Server progress was NOT overwritten and mutation remains queued.
      check(server.syncedLocalSessions.length).equals(0);
      check(server.patchedProgress.length).equals(0);
      check(syncController.pendingCount).equals(1);

      // Resolving conflict clears the queued progress mutation.
      await syncController.resolveConflict(
        itemId: 'item-1',
        choice: ConflictResolutionChoice.keepDevice,
      );
      await waitUntil(
        () => !syncController.hasConflicts && syncController.pendingCount == 0,
      );
      check(server.patchedProgress.last['currentTime']).equals(500);
    });

    test(
      'does not head-of-line block other items, enforces backoff when '
      'respectBackoff is true, and avoids rewinding newer local progress',
      () async {
        await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
          LibraryItemsCompanion.insert(
            serverId: 'srv-1',
            id: 'item-2',
            libraryId: 'lib-main',
            title: 'Dune',
          ),
        ]);

        // Keep remote server at baseline 0 so conflict resolution allows push.
        server.serverProgressOverrides['item-1'] = <String, Object?>{
          'libraryItemId': 'item-1',
          'currentTime': 0,
          'duration': 3600,
          'progress': 0,
          'isFinished': false,
          'lastUpdate': clock.millisecondsSinceEpoch - 60000,
        };

        // Enqueue an older localSession for item-1 when SQLite already has a
        // newer local position (900s).
        await syncController.enqueueLocalSession(
          itemId: 'item-1',
          startTimeSec: 100,
          currentTimeSec: 300,
          durationSec: 3600,
          timeListeningSec: 200,
          isFinished: false,
        );
        clock = clock.add(const Duration(seconds: 60));
        await db.updateLocalProgress(
          serverId: 'srv-1',
          libraryItemId: 'item-1',
          positionSec: 900,
          durationSec: 3600,
          updatedAtMs: clock.millisecondsSinceEpoch,
        );

        // Enqueue a mutation for item-2 as well.
        await syncController.enqueueBookmarkCreate(
          itemId: 'item-2',
          timeSec: 42,
          title: 'Chapter 1',
        );

        // First mutation (item-1) fails with 503; item-2 should still flush.
        server.failNextSyncCount = 1;
        connectivity.setStatus(NetworkConnectionType.wifi);
        await waitUntil(
          () =>
              server.createdBookmarks.length == 1 && !syncController.isFlushing,
        );
        check(server.createdBookmarks.length).equals(1);
        check(syncController.pendingCount).equals(1);

        // Immediate automatic flush respects backoff and skips item-1.
        await syncController.flushPendingMutations(respectBackoff: true);
        check(server.syncedLocalSessions.length).equals(0);

        // Advancing clock past 2s backoff allows item-1 to flush without
        // rewinding localPositionSec (900s) back to 300s.
        clock = clock.add(const Duration(seconds: 5));
        await syncController.flushPendingMutations(respectBackoff: true);
        check(server.syncedLocalSessions.length).equals(1);
        final progress = await db.getMediaProgress('srv-1', 'item-1');
        check(progress?.localPositionSec).equals(900);
      },
    );
  });
}
