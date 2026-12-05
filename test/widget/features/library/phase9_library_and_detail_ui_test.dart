import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/theme/theme_controller.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/auth/presentation/login_screen.dart';
import 'package:shelf_plus/features/book_detail/presentation/book_detail_screen.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/presentation/library_screen.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_cover_theme_extractor.dart';
import '../../../fakes/fake_library_repository.dart';

BookSummary _book(String id, String title) {
  return BookSummary(
    id: id,
    serverId: 'srv-1',
    libraryId: 'lib-1',
    title: title,
    authorsDisplay: 'Author Name',
    authorNames: const <String>['Author Name'],
    narratorsDisplay: 'Ray Porter',
    narratorNames: const <String>['Ray Porter'],
    seriesRefs: const <SeriesRef>[],
    genres: const <String>['Sci-Fi'],
    durationSec: 3600,
    numChapters: 4,
    hasCover: false,
    addedAtMs: 1000,
  );
}

void main() {
  testWidgets(
    'LibraryScreen exercises Narrators, Playlists CRUD, and admin Collections',
    (tester) async {
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'abs.example.com',
        userId: 'u1',
        username: 'admin',
        userType: 'admin',
        defaultLibraryId: 'lib-1',
        supportsRefreshTokens: true,
      );
      final authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
        initialSession: session,
      );
      final book = _book('b1', 'Project Hail Mary');
      final libraryRepo = FakeLibraryRepository(
        libraries: const <LibrarySummary>[
          LibrarySummary(
            id: 'lib-1',
            name: 'Audiobooks',
            mediaType: 'book',
            icon: 'book',
            displayOrder: 0,
          ),
        ],
        books: <BookSummary>[book],
        collections: <BookCollection>[
          BookCollection(
            id: 'col-1',
            libraryId: 'lib-1',
            name: 'Favorites',
            books: <BookSummary>[book],
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LibraryScreen(
            libraryRepository: libraryRepo,
            authController: authController,
            loadImageHeaders: () async => const <String, String>{},
            bookDetailRouteBuilder: (id) => '/book/$id',
            enableNetworkImages: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Narrators'));
      await tester.pumpAndSettle();
      expect(find.text('Ray Porter'), findsOneWidget);

      await tester.ensureVisible(find.text('Playlists'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Playlists'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library_create_playlist_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library_name_dialog_field')),
        'Road Trip',
      );
      await tester.tap(find.byKey(const Key('library_name_dialog_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Road Trip'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library_name_dialog_field')),
        'Weekend Trip',
      );
      await tester.tap(find.byKey(const Key('library_name_dialog_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Weekend Trip'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Weekend Trip'), findsNothing);

      await tester.ensureVisible(find.text('Collections'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Collections'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library_create_collection_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('library_name_dialog_field')),
        'Classics',
      );
      await tester.tap(find.byKey(const Key('library_name_dialog_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Classics'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('library_confirm_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Classics'), findsNothing);

      authController.dispose();
      await libraryRepo.dispose();
    },
  );

  testWidgets(
    'BookDetailScreen overflow menu marks finished, queues, and opens sheet',
    (tester) async {
      final db = AppDatabase.inMemory();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'abs.example.com',
        userId: 'u1',
        username: 'admin',
        userType: 'admin',
        supportsRefreshTokens: true,
      );
      final authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
        initialSession: session,
      );
      final book = _book('b1', 'Project Hail Mary');
      final libraryRepo =
          FakeLibraryRepository(
            books: <BookSummary>[book],
            collections: const <BookCollection>[
              BookCollection(
                id: 'col-1',
                libraryId: 'lib-1',
                name: 'Space Opera',
                books: <BookSummary>[],
              ),
            ],
          )..setPlaylists(<BookPlaylist>[
            const BookPlaylist(
              id: 'pl-1',
              libraryId: 'lib-1',
              name: 'Commute',
              books: <BookSummary>[],
            ),
          ]);
      final queueController = ListeningQueueController(
        database: db,
        authController: authController,
        libraryRepository: libraryRepo,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BookDetailScreen(
            itemId: 'b1',
            libraryRepository: libraryRepo,
            authController: authController,
            coverThemeExtractor: FakeCoverThemeExtractor(),
            themeController: ThemeController(),
            loadImageHeaders: () async => const <String, String>{},
            logger: AppLogger(),
            listeningQueueController: queueController,
            enableNetworkImages: false,
            autoFetchDetail: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('book_detail_more_menu')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('book_detail_toggle_finished_action')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('book_detail_more_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('book_detail_play_next_action')));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
      check(queueController.length).equals(1);

      await tester.tap(find.byKey(const Key('book_detail_more_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('book_detail_add_to_list_action')));
      await tester.pumpAndSettle();
      expect(find.text('Commute'), findsOneWidget);
      expect(find.text('Space Opera'), findsOneWidget);
      await tester.tap(find.text('Commute'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Space Opera'));
      await tester.pumpAndSettle();

      queueController.dispose();
      authController.dispose();
      await libraryRepo.dispose();
      await db.close();
    },
  );

  testWidgets('LoginScreen displays OIDC SSO button when server supports it', (
    tester,
  ) async {
    final authRepo = FakeAuthRepository()
      ..probeResult = const ServerProbeResult(
        normalizedBaseUrl: 'https://abs.example.com',
        isInitialized: true,
        serverVersion: '2.26.0',
        authMethods: <String>['local', 'openid'],
        oidcButtonText: 'Sign in with Authentik',
      );
    final authController = AuthController(
      authRepository: authRepo,
      initialStatus: AuthStatus.unauthenticated,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(useGoogleFonts: false),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginScreen(
          authRepository: authRepo,
          authController: authController,
          diagnosticsRoute: '/diagnostics',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login_server_url_field')),
      'https://abs.example.com',
    );
    await tester.tap(find.byKey(const Key('login_test_connection_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_oidc_button')), findsOneWidget);
    expect(find.text('Sign in with Authentik'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('login_oidc_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login_oidc_button')));
    await tester.pumpAndSettle();
    check(authController.isAuthenticated).equals(true);

    authController.dispose();
  });
}
