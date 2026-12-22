import 'dart:io';

import 'package:checks/checks.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/podcasts/presentation/podcast_detail_view_model.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/fake_download_transport.dart';
import '../../../fakes/fake_library_repository.dart';

class _FailingSyncLibraryRepository extends FakeLibraryRepository {
  new({super.books});

  bool shouldFailSyncDetail = false;

  @override
  Future<void> syncBookDetail(ServerSession session, String itemId) async {
    if (shouldFailSyncDetail) {
      throw StateError('network down');
    }
    await super.syncBookDetail(session, itemId);
  }
}

void main() {
  group('PodcastDetailViewModel', () {
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: 'https://abs.example.com',
      displayName: 'ABS',
      userId: 'u1',
      username: 'alice',
      supportsRefreshTokens: false,
    );

    late AppDatabase db;
    late Directory tempDir;
    late AppLogger logger;
    late FakeConnectivityService connectivity;
    late AuthController authController;
    late DownloadController downloadController;
    late PlaybackPreferencesController prefs;
    late _FailingSyncLibraryRepository repo;

    const show = BookSummary(
      id: 'pod-1',
      serverId: 'srv-1',
      libraryId: 'lib-pod',
      mediaType: 'podcast',
      title: 'Tech Talk',
      authorsDisplay: 'Host',
      authorNames: <String>['Host'],
      narratorsDisplay: '',
      narratorNames: <String>[],
      seriesRefs: <SeriesRef>[],
      genres: <String>[],
      durationSec: 0,
      numChapters: 0,
      hasCover: true,
      addedAtMs: 1000,
    );

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('pod_vm_test_');
      db = AppDatabase.inMemory();
      logger = AppLogger(forwardToDeveloperLog: false);
      connectivity = FakeConnectivityService();
      authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
      );
      await authController.initialize();
      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => session.baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: logger,
      );
      downloadController = DownloadController(
        apiClient: apiClient,
        database: db,
        authController: authController,
        connectivityService: connectivity,
        transport: FakeDownloadTransport(),
        logger: logger,
        getDownloadsRoot: () async => tempDir,
      );
      prefs = PlaybackPreferencesController(database: db);
      await prefs.load();
      repo = _FailingSyncLibraryRepository(books: const <BookSummary>[show])
        ..episodesByShowId['pod-1'] = const <PodcastEpisodeSummary>[
          PodcastEpisodeSummary(
            id: 'ep-1',
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            title: 'Ep 1',
            publishedAtMs: 1000,
            addedAtMs: 100,
            durationSec: 600,
            sizeBytes: 1000,
            audioIno: 'ino-1',
            audioFilename: 'ep1.mp3',
          ),
          PodcastEpisodeSummary(
            id: 'ep-2',
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            title: 'Ep 2',
            publishedAtMs: 1000,
            addedAtMs: 200,
            durationSec: 600,
            sizeBytes: 1000,
            audioIno: 'ino-2',
            audioFilename: 'ep2.mp3',
          ),
        ];
    });

    tearDown(() async {
      downloadController.dispose();
      prefs.dispose();
      authController.dispose();
      await connectivity.dispose();
      await db.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'exposes coverUrl, effective settings, refresh, and auto-delete played',
      () async {
        final vm = PodcastDetailViewModel(
          itemId: 'pod-1',
          session: session,
          libraryRepository: repo,
          downloadController: downloadController,
          playbackPreferences: prefs,
          loadImageHeaders: () async => const <String, String>{'X-Test': '1'},
          logger: logger,
        );
        addTearDown(vm.dispose);

        vm.start(autoFetchDetail: false);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        check(vm.coverUrl).isNotNull();
        check(vm.coverUrl!).contains('/api/items/pod-1/cover');
        check(vm.imageHeaders['X-Test']).equals('1');
        check(vm.effectiveAutoDownloadCount).equals(0);
        check(vm.effectiveAutoDeletePlayed).isTrue;
        check(vm.allEpisodes.length).equals(2);

        // Same publishedAtMs tie-breaks by addedAtMs (newestFirst => ep-2).
        check(vm.visibleEpisodes.first.id).equals('ep-2');
        vm.toggleSort();
        check(vm.visibleEpisodes.first.id).equals('ep-1');

        // Refresh runs syncBookDetail and applies podcast policies.
        await vm.refresh();
        check(repo.syncBookDetailCalls).equals(1);
        check(vm.isSyncing).isFalse;

        // Refresh handles sync errors gracefully.
        repo.shouldFailSyncDetail = true;
        await vm.refresh();
        check(vm.isSyncing).isFalse;
        repo.shouldFailSyncDetail = false;

        // Marking episode finished triggers auto-delete of episode download.
        await db.upsertDownloadTask(
          DownloadTasksCompanion.insert(
            serverId: 'srv-1',
            libraryItemId: 'pod-1',
            episodeId: const Value<String>('ep-1'),
            status: DownloadStatus.completed.name,
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        vm.setFilter(PodcastEpisodeFilter.downloaded);
        check(vm.visibleEpisodes.length).equals(1);
        check(vm.visibleEpisodes.first.id).equals('ep-1');

        await vm.setEpisodeFinished(vm.allEpisodes.first, isFinished: true);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        check(vm.downloadTaskFor('ep-1')).isNull;
      },
    );
  });
}
