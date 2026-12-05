import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_sheet.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_library_repository.dart';

BookSummary _book(String id, String title) {
  return BookSummary(
    id: id,
    serverId: 'srv-1',
    libraryId: 'lib-1',
    title: title,
    authorsDisplay: 'Author',
    authorNames: const <String>['Author'],
    narratorsDisplay: 'Narrator',
    narratorNames: const <String>['Narrator'],
    seriesRefs: const <SeriesRef>[],
    genres: const <String>[],
    durationSec: 3600,
    numChapters: 5,
    hasCover: false,
    addedAtMs: 1000,
  );
}

void main() {
  testWidgets(
    'ListeningQueueSheet shows empty state, preview, and queue items',
    (tester) async {
      final db = AppDatabase.inMemory();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'abs.example.com',
        userId: 'u1',
        username: 'reader',
        supportsRefreshTokens: true,
      );
      final authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
        initialSession: session,
      );
      final b1 = _book('b1', 'Dune');
      final b2 = _book('b2', 'Dune Messiah');
      final libraryRepo = FakeLibraryRepository(books: <BookSummary>[b1, b2]);
      final queueController = ListeningQueueController(
        database: db,
        authController: authController,
        libraryRepository: libraryRepo,
      );

      String? playedId;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListeningQueueSheet(
              queueController: queueController,
              nextInSeriesPreview: b2,
              onPlayItem: (id) async {
                playedId = id;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your queue is empty'), findsOneWidget);
      expect(find.text('Dune Messiah'), findsOneWidget);

      await queueController.enqueueLast('b1');
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsOneWidget);

      await tester.tap(find.byKey(const Key('queue_remove_b1')));
      await tester.pumpAndSettle();
      check(queueController.isEmpty).equals(true);
      check(playedId).equals(null);

      queueController.dispose();
      authController.dispose();
      await libraryRepo.dispose();
      await db.close();
    },
  );
}
