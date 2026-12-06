import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/podcasts/presentation/podcast_detail_screen.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_abs_socket_service.dart';
import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/fake_cover_theme_extractor.dart';
import '../../../fakes/fake_download_transport.dart';
import '../../../fakes/fake_library_repository.dart';
import '../../../fakes/fake_shake_detector.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';

void main() {
  testWidgets('PodcastDetailScreen renders episodes, filters, and settings', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    final logger = AppLogger();
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: 'https://abs.example.com',
      displayName: 'ABS',
      userId: 'u1',
      username: 'alice',
      supportsRefreshTokens: false,
    );
    final authRepo = FakeAuthRepository(activeSession: session);
    final authController = AuthController(authRepository: authRepo);
    await authController.initialize();

    final apiClient = AbsApiClient.create(
      loadBaseUrl: () async => session.baseUrl,
      loadTokens: () async => const AuthTokens(accessToken: 'tok'),
      saveTokens: (_) async {},
      loadCustomHeaders: () async => const <String, String>{},
      onSessionExpired: () async {},
      logger: logger,
    );
    final credentialsStore = AuthCredentialsStore(
      database: db,
      secureStorage: InMemorySecureStorageService(),
    );
    final connectivity = FakeConnectivityService();
    final downloadController = DownloadController(
      apiClient: apiClient,
      database: db,
      authController: authController,
      connectivityService: connectivity,
      transport: FakeDownloadTransport(),
      logger: logger,
    );
    final prefs = PlaybackPreferencesController(database: db);
    final playerController = PlayerController(
      apiClient: apiClient,
      database: db,
      authController: authController,
      credentialsStore: credentialsStore,
      engine: FakeAudioPlayerEngine(),
      socketService: FakeAbsSocketService(),
      coverThemeExtractor: FakeCoverThemeExtractor(),
      logger: logger,
      downloadController: downloadController,
      playbackPreferences: prefs,
      shakeDetector: FakeShakeDetector(),
    );

    const show = BookSummary(
      id: 'pod-1',
      serverId: 'srv-1',
      libraryId: 'lib-pod',
      mediaType: 'podcast',
      title: 'Flutter Weekly',
      authorsDisplay: 'Dash',
      authorNames: <String>['Dash'],
      narratorsDisplay: '',
      narratorNames: <String>[],
      seriesRefs: <SeriesRef>[],
      genres: <String>[],
      durationSec: 0,
      numChapters: 0,
      hasCover: false,
      addedAtMs: 1000,
    );
    final repo = FakeLibraryRepository(books: const <BookSummary>[show])
      ..episodesByShowId['pod-1'] = const <PodcastEpisodeSummary>[
        PodcastEpisodeSummary(
          id: 'ep-1',
          serverId: 'srv-1',
          libraryItemId: 'pod-1',
          title: 'Episode 1: Foundations',
          publishedAtMs: 1700000000000,
          addedAtMs: 1700000000000,
          durationSec: 1800,
          sizeBytes: 5000000,
          audioIno: 'ino-1',
          audioFilename: 'ep1.mp3',
          progress: BookProgress(
            positionSec: 1800,
            durationSec: 1800,
            progress: 1,
            isFinished: true,
            hideFromContinueListening: false,
            updatedAtMs: 1700000005000,
          ),
        ),
        PodcastEpisodeSummary(
          id: 'ep-2',
          serverId: 'srv-1',
          libraryItemId: 'pod-1',
          title: 'Episode 2: Podcasts',
          publishedAtMs: 1700100000000,
          addedAtMs: 1700100000000,
          durationSec: 2400,
          sizeBytes: 6000000,
          audioIno: 'ino-2',
          audioFilename: 'ep2.mp3',
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(useGoogleFonts: false),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PodcastDetailScreen(
          itemId: 'pod-1',
          libraryRepository: repo,
          authController: authController,
          downloadController: downloadController,
          playerController: playerController,
          playbackPreferences: prefs,
          loadImageHeaders: () async => const <String, String>{},
          logger: logger,
          onOpenPlayer: () {},
          enableNetworkImages: false,
          autoFetchDetail: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    check(find.text('Flutter Weekly').evaluate().length).isGreaterOrEqual(1);
    check(find.text('Episode 2: Podcasts').evaluate().length).equals(1);
    check(find.text('Episode 1: Foundations').evaluate().length).equals(1);

    // Filter to Unplayed hides finished Episode 1.
    await tester.tap(find.text('Unplayed'));
    await tester.pumpAndSettle();
    check(find.text('Episode 2: Podcasts').evaluate().length).equals(1);
    check(find.text('Episode 1: Foundations').evaluate()).isEmpty;

    // Exercise In progress, Downloaded, All filters and sort toggle.
    await tester.tap(find.text('In progress'));
    await tester.pumpAndSettle();
    check(find.text('No episodes match this filter.').evaluate().length)
        .equals(1);

    await tester.tap(find.text('Downloaded'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Newest'));
    await tester.pumpAndSettle();
    check(find.text('Oldest').evaluate().length).equals(1);

    // Open per-show podcast settings sheet and change overrides.
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    check(find.text('Podcast settings').evaluate().length).equals(1);
    await tester.tap(find.text('Latest 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto-delete played episodes'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Mark episode as played via popup menu.
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as unplayed'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    playerController.dispose();
    downloadController.dispose();
    prefs.dispose();
    authController.dispose();
    await connectivity.dispose();
    await db.close();
  });
}
