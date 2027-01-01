import 'dart:async';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/data/dio_download_transport.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';
import '../../../fakes/mock_abs_server.dart';
import '../../../fixtures/abs_library_fixtures.dart';

Future<void> _waitUntil(
  FutureOr<bool> Function() predicate, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (await predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  group('DownloadController & DioDownloadTransport', () {
    late MockAbsServer server;
    late AppDatabase db;
    late FakeConnectivityService connectivity;
    late AuthController authController;
    late DownloadController downloadController;
    late Directory tempRoot;
    late AbsApiClient apiClient;

    setUp(() async {
      server = await MockAbsServer.start();
      tempRoot = await Directory.systemTemp.createTemp('shelf_plus_dl_unit_');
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
          lastConnectedAt: DateTime.utc(2026, 6),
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
          durationSec: const Value<double>(58200),
          hasCover: const Value<bool>(true),
        ),
      ]);

      final logger = AppLogger(level: Level.FINE, forwardToDeveloperLog: false);
      apiClient = AbsApiClient.create(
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
      connectivity = FakeConnectivityService();
      downloadController = DownloadController(
        apiClient: apiClient,
        database: db,
        authController: authController,
        connectivityService: connectivity,
        transport: DioDownloadTransport(apiClient.authenticatedDio),
        logger: logger,
        getDownloadsRoot: () async => tempRoot,
      );
    });

    tearDown(() async {
      downloadController.dispose();
      await connectivity.dispose();
      authController.dispose();
      await db.close();
      await server.close();
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('downloads multi-track book, resolves local tracks, and honors '
        'auto-delete when finished', () async {
      await downloadController.enqueueDownload(AbsLibraryFixtures.bookOne);
      await _waitUntil(
        () =>
            downloadController.taskForBook('item-1')?.status ==
            DownloadStatus.completed.name,
      );

      final task = downloadController.taskForBook('item-1');
      check(task?.status).equals(DownloadStatus.completed.name);
      check(downloadController.totalBytesUsed).equals(4096);

      final localTracks = await downloadController.resolveLocalTracks(
        'srv-1',
        'item-1',
      );
      check(localTracks).isNotNull();
      check(localTracks!.length).equals(2);
      check(File(localTracks.first.localPath).readAsBytesSync())
          .deepEquals(server.mockAudioBytes);

      await downloadController.setAutoDeleteFinished(true);
      await downloadController.handleBookFinished('item-1');
      await _waitUntil(() => downloadController.taskForBook('item-1') == null);

      check(downloadController.taskForBook('item-1')).isNull;
      check(File(localTracks.first.localPath).existsSync()).isFalse;
    });

    test(
      'resumes partial HTTP Range downloads and enforces Wi-Fi only',
      () async {
        final dest = '${tempRoot.path}/partial_track.m4b';
        final partFile = File('$dest.part');
        await partFile.writeAsBytes(server.mockAudioBytes.sublist(0, 512));

        final transport = DioDownloadTransport(apiClient.authenticatedDio);
        final result = await transport.downloadTrack(
          url: '${server.baseUrl}/api/items/item-1/file/ino-1',
          destinationPath: dest,
          existingBytes: 512,
          cancelToken: CancelToken(),
        );

        check(server.audioFileRangeHeaders.last).equals('bytes=512-');
        check(result.totalBytes).equals(server.mockAudioBytes.length);
        check(File(dest).readAsBytesSync()).deepEquals(server.mockAudioBytes);

        // Cellular when wifiOnly == true puts task into Waiting for Wi-Fi.
        connectivity.setStatus(NetworkConnectionType.cellular);
        await downloadController.enqueueDownload(AbsLibraryFixtures.bookOne);
        await _waitUntil(
          () =>
              downloadController.taskForBook('item-1')?.status ==
              DownloadStatus.paused.name,
        );
        var paused = downloadController.taskForBook('item-1');
        check(paused?.status).equals(DownloadStatus.paused.name);
        check(paused?.errorMessage)
            .equals(DownloadController.waitingForWifiMarker);

        // Restoring Wi-Fi auto-resumes waiting tasks cleanly.
        connectivity.setStatus(NetworkConnectionType.wifi);
        await _waitUntil(
          () =>
              downloadController.taskForBook('item-1')?.status ==
              DownloadStatus.completed.name,
        );
        paused = downloadController.taskForBook('item-1');
        check(paused?.status).equals(DownloadStatus.completed.name);
      },
    );

    test(
      'rejects 0-byte local files and recovers interrupted downloading tasks',
      () async {
        await downloadController.enqueueDownload(AbsLibraryFixtures.bookOne);
        await _waitUntil(
          () =>
              downloadController.taskForBook('item-1')?.status ==
              DownloadStatus.completed.name,
        );
        final tracks = await downloadController.resolveLocalTracks(
          'srv-1',
          'item-1',
        );
        check(tracks).isNotNull();

        // Truncate first track to 0 bytes -> resolveLocalTracks returns null.
        File(tracks!.first.localPath).writeAsBytesSync(const <int>[]);
        check(await downloadController.resolveLocalTracks('srv-1', 'item-1'))
            .isNull;

        // Pre-seed a stuck 'downloading' row and verify a fresh controller
        // recovers it automatically.
        await db.upsertDownloadTask(
          DownloadTasksCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'item-1',
            status: DownloadStatus.downloading.name,
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        );
        final recovered = DownloadController(
          apiClient: apiClient,
          database: db,
          authController: authController,
          connectivityService: connectivity,
          transport: DioDownloadTransport(apiClient.authenticatedDio),
          logger: AppLogger(forwardToDeveloperLog: false),
          getDownloadsRoot: () async => tempRoot,
        );
        addTearDown(recovered.dispose);
        await _waitUntil(() async {
          final current = await db.getDownloadTask('srv-1', 'item-1');
          return current?.status == DownloadStatus.completed.name;
        });
        final task = await db.getDownloadTask('srv-1', 'item-1');
        check(task?.status).equals(DownloadStatus.completed.name);
      },
    );

    test(
      'podcast episode downloads preserve episodeId across Wi-Fi pause/resume',
      () async {
        connectivity.setStatus(NetworkConnectionType.cellular);
        await db.upsertDownloadTask(
          DownloadTasksCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            episodeId: const Value<String>('ep-1'),
            status: DownloadStatus.paused.name,
            errorMessage: const Value<String?>(
              DownloadController.waitingForWifiMarker,
            ),
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        );

        // Pausing/resuming with episodeId targets only that episode row.
        await downloadController.pauseDownload('pod-1', episodeId: 'ep-1');
        var epTask = await db.getDownloadTask(
          'srv-1',
          'pod-1',
          episodeId: 'ep-1',
        );
        check(epTask?.status).equals(DownloadStatus.paused.name);
        check(epTask?.errorMessage).isNull;

        // Re-mark waiting for Wi-Fi and verify reconnecting to Wi-Fi re-queues
        // the episode task instead of ignoring episodeId.
        await db.updateDownloadTask(
          'srv-1',
          'pod-1',
          const DownloadTasksCompanion(
            status: Value<String>('paused'),
            errorMessage: Value<String?>(
              DownloadController.waitingForWifiMarker,
            ),
          ),
          episodeId: 'ep-1',
        );
        connectivity.setStatus(NetworkConnectionType.wifi);
        await _waitUntil(() async {
          final t = await db.getDownloadTask(
            'srv-1',
            'pod-1',
            episodeId: 'ep-1',
          );
          return t != null &&
              t.errorMessage != DownloadController.waitingForWifiMarker;
        });
        epTask = await db.getDownloadTask('srv-1', 'pod-1', episodeId: 'ep-1');
        check(epTask).isNotNull();
        check(epTask!.errorMessage != DownloadController.waitingForWifiMarker)
            .isTrue;
      },
    );

    test('autoDeleteFinished removes completed downloads and setWifiOnly '
        'toggles paused/queued state', () async {
      // Complete a book download first.
      await downloadController.enqueueDownload(AbsLibraryFixtures.bookOne);
      await _waitUntil(
        () =>
            downloadController.taskForBook('item-1')?.status ==
            DownloadStatus.completed.name,
      );
      check(downloadController.taskForBook('item-1')?.status)
          .equals(DownloadStatus.completed.name);

      // With autoDeleteFinished == false, handleBookFinished keeps the task.
      await downloadController.handleBookFinished('item-1');
      check(downloadController.taskForBook('item-1')).isNotNull();

      // Enabling autoDeleteFinished removes completed downloads on finish.
      await downloadController.setAutoDeleteFinished(true);
      check(downloadController.autoDeleteFinished).isTrue;
      await downloadController.handleBookFinished('item-1');
      check(await db.getDownloadTask('srv-1', 'item-1')).isNull;

      // Enqueue on cellular while wifiOnly == true -> paused waitingForWifi.
      connectivity.setStatus(NetworkConnectionType.cellular);
      await downloadController.enqueueDownload(AbsLibraryFixtures.bookOne);
      await _waitUntil(
        () =>
            downloadController.taskForBook('item-1')?.errorMessage ==
            DownloadController.waitingForWifiMarker,
      );
      check(downloadController.taskForBook('item-1')?.errorMessage)
          .equals(DownloadController.waitingForWifiMarker);

      // Disabling wifiOnly resumes waiting tasks over cellular.
      await downloadController.setWifiOnly(false);
      await _waitUntil(
        () =>
            downloadController.taskForBook('item-1')?.status ==
            DownloadStatus.completed.name,
      );
      check(downloadController.taskForBook('item-1')?.status)
          .equals(DownloadStatus.completed.name);

      // deleteAllDownloads clears remaining tasks cleanly.
      await downloadController.deleteAllDownloads();
      check(await db.getDownloadTask('srv-1', 'item-1')).isNull;
    });

    test('enqueueEpisodeDownload, applyPodcastPoliciesForShow, and '
        'cancelAndDeleteDownload handle episodeId cleanly', () async {
      connectivity.setStatus(NetworkConnectionType.cellular);
      const podcast = BookSummary(
        id: 'pod-1',
        serverId: 'srv-1',
        libraryId: 'lib-pod',
        title: 'Tech Pod',
        authorsDisplay: 'Host',
        authorNames: <String>['Host'],
        narratorsDisplay: '',
        narratorNames: <String>[],
        seriesRefs: <SeriesRef>[],
        genres: <String>[],
        durationSec: 0,
        numChapters: 0,
        hasCover: false,
        addedAtMs: 1000,
        mediaType: 'podcast',
      );
      const ep1 = PodcastEpisodeSummary(
        id: 'ep-1',
        serverId: 'srv-1',
        libraryItemId: 'pod-1',
        title: 'Episode 1',
        audioIno: 'ino-ep-1',
        audioFilename: 'ep1.mp3',
        sizeBytes: 2048,
        durationSec: 600,
        publishedAtMs: 1000,
        addedAtMs: 1000,
        progress: BookProgress(
          positionSec: 600,
          durationSec: 600,
          progress: 1,
          isFinished: true,
          hideFromContinueListening: false,
          updatedAtMs: 1500,
        ),
      );
      const ep2 = PodcastEpisodeSummary(
        id: 'ep-2',
        serverId: 'srv-1',
        libraryItemId: 'pod-1',
        title: 'Episode 2',
        audioIno: 'ino-ep-2',
        audioFilename: 'ep2.mp3',
        sizeBytes: 4096,
        durationSec: 900,
        publishedAtMs: 2000,
        addedAtMs: 2000,
      );

      // Seed completed ep-1 on disk and DB.
      final ep1File = File('${tempRoot.path}${Platform.pathSeparator}ep1.mp3')
        ..writeAsBytesSync(<int>[1, 2, 3]);
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'pod-1',
          episodeId: const Value<String>('ep-1'),
          status: DownloadStatus.completed.name,
          bytesDownloaded: const Value<int>(3),
          totalBytes: const Value<int>(3),
          trackCount: const Value<int>(1),
          completedTracks: const Value<int>(1),
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
      );
      await db.replaceDownloadedTracks(
        'srv-1',
        'pod-1',
        <DownloadedTracksCompanion>[
          DownloadedTracksCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            episodeId: const Value<String>('ep-1'),
            trackIndex: 0,
            ino: 'ino-ep-1',
            title: 'Episode 1',
            contentUrl: '/api/items/pod-1/file/ino-ep-1/download',
            localPath: ep1File.path,
            expectedBytes: const Value<int>(3),
            downloadedBytes: const Value<int>(3),
            isComplete: const Value<bool>(true),
          ),
        ],
        episodeId: 'ep-1',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Policy cleans up played ep-1 and auto-downloads unplayed ep-2.
      await downloadController.applyPodcastPoliciesForShow(
        podcast: podcast,
        episodes: const <PodcastEpisodeSummary>[ep1, ep2],
        effectiveAutoDownloadCount: 1,
        effectiveAutoDeletePlayed: true,
      );
      check(await db.getDownloadTask('srv-1', 'pod-1', episodeId: 'ep-1'))
          .isNull;
      check(ep1File.existsSync()).isFalse;
      final ep2Task = await db.getDownloadTask(
        'srv-1',
        'pod-1',
        episodeId: 'ep-2',
      );
      check(ep2Task).isNotNull();
      check(ep2Task!.errorMessage)
          .equals(DownloadController.waitingForWifiMarker);

      // cancelAndDeleteDownload with episodeId deletes only ep-2.
      await downloadController.cancelAndDeleteDownload(
        'pod-1',
        episodeId: 'ep-2',
      );
      check(await db.getDownloadTask('srv-1', 'pod-1', episodeId: 'ep-2'))
          .isNull;
    });
  });
}
