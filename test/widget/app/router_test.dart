import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/app/router.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/presentation/login_screen.dart';
import 'package:shelf_plus/features/book_detail/presentation/book_detail_screen.dart';
import 'package:shelf_plus/features/diagnostics/presentation/diagnostics_screen.dart';
import 'package:shelf_plus/features/ebook_reader/presentation/ebook_reader_screen.dart';
import 'package:shelf_plus/features/player/presentation/full_player_screen.dart';
import 'package:shelf_plus/features/podcasts/presentation/podcast_detail_screen.dart';
import 'package:shelf_plus/features/stats/presentation/stats_screen.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('AppRoutes & createAppRouter', () {
    test('encodes route path builders consistently', () {
      check(AppRoutes.bookDetailPath('book 1')).equals('/book/book%201');
      check(AppRoutes.ebookReaderPath('book 1')).equals('/book/book%201/read');
      check(AppRoutes.podcastDetailPath('pod/1')).equals('/podcast/pod%2F1');
    });

    testWidgets('navigates to all top-level and nested routes', (tester) async {
      final deps = createTestDependencies(
        authRepository: FakeAuthRepository(
          activeSession: testAuthenticatedSession,
        ),
      );
      await deps.authController.initialize();
      final router = createAppRouter(dependencies: deps);
      addTearDown(() {
        router.dispose();
        deps.dispose();
      });

      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      // Authenticated user attempting /login is redirected to /home.
      router.go(AppRoutes.login);
      await tester.pumpAndSettle();
      check(router.routerDelegate.currentConfiguration.uri.path)
          .equals(AppRoutes.home);

      // Book detail route.
      router.go(AppRoutes.bookDetailPath('item-1'));
      await tester.pumpAndSettle();
      check(find.byType(BookDetailScreen).evaluate().length).equals(1);

      // E-book reader route.
      router.go(AppRoutes.ebookReaderPath('item-1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      check(find.byType(EbookReaderScreen).evaluate().length).equals(1);

      // Podcast detail route.
      router.go(AppRoutes.podcastDetailPath('pod-1'));
      await tester.pumpAndSettle();
      check(find.byType(PodcastDetailScreen).evaluate().length).equals(1);

      // Full player route.
      router.go(AppRoutes.player);
      await tester.pumpAndSettle();
      check(find.byType(FullPlayerScreen).evaluate().length).equals(1);

      // Stats route.
      router.go(AppRoutes.stats);
      await tester.pumpAndSettle();
      check(find.byType(StatsScreen).evaluate().length).equals(1);

      // Public diagnostics route.
      router.go(AppRoutes.diagnostics);
      await tester.pumpAndSettle();
      check(find.byType(DiagnosticsScreen).evaluate().length).equals(1);

      // Nested Settings add-server route.
      router.go(AppRoutes.addServer);
      await tester.pumpAndSettle();
      check(find.byType(LoginScreen).evaluate().length).equals(1);
    });
  });
}
