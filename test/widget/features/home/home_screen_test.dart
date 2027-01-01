import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

import '../../../fakes/fake_library_repository.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('HomeScreen', () {
    testWidgets(
      'displays Continue Listening hero, shelves, and opens Book Detail',
      (tester) async {
        final fakeRepo = FakeLibraryRepository(
          books: const <BookSummary>[
            AbsLibraryFixtures.bookOne,
            AbsLibraryFixtures.bookTwo,
            AbsLibraryFixtures.bookThree,
          ],
        );
        final deps = createTestDependencies(libraryRepository: fakeRepo);
        await tester.pumpShelfApp(dependencies: deps);

        check(find.text('Continue listening').evaluate().length).equals(1);
        check(find.text('Recently added').evaluate().length).equals(1);
        check(find.text('Project Hail Mary').evaluate().length)
            .isGreaterThan(0);

        await tester.tap(find.byKey(const Key('home_hero_book_item-1')));
        await tester.pumpAndSettle();

        check(find.text('Overview').evaluate().length).equals(1);
        check(find.text('Chapters').evaluate().length).equals(1);
      },
    );

    testWidgets(
      'renders Recent series, Browse by genre, Authors, and navigates to '
      'group detail screens',
      (tester) async {
        final fakeRepo = FakeLibraryRepository(
          books: const <BookSummary>[
            AbsLibraryFixtures.bookOne,
            AbsLibraryFixtures.bookTwo,
            AbsLibraryFixtures.bookThree,
          ],
        );
        final deps = createTestDependencies(libraryRepository: fakeRepo);
        await tester.pumpShelfApp(dependencies: deps);

        final scrollable = find.byType(Scrollable).first;

        // Recent series section & drill-down.
        await tester.scrollUntilVisible(
          find.text('Recent series'),
          200,
          scrollable: scrollable,
        );
        check(find.text('Recent series').evaluate().length).equals(1);
        await tester.tap(find.byKey(const Key('home_series_Cosmic Tales')));
        await tester.pumpAndSettle();

        check(find.text('Cosmic Tales').evaluate().length).equals(1);
        check(find.text('#2').evaluate().length).equals(1);
        check(find.text('Project Hail Mary').evaluate().length).equals(1);

        // Return to Home.
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Browse by genre section & drill-down.
        await tester.scrollUntilVisible(
          find.text('Browse by genre'),
          200,
          scrollable: scrollable,
        );
        check(find.text('Browse by genre').evaluate().length).equals(1);
        await tester.tap(find.byKey(const Key('home_genre_Fantasy')));
        await tester.pumpAndSettle();

        check(find.text('Fantasy').evaluate().length).equals(1);
        check(find.text('Piranesi').evaluate().length).equals(1);

        // Return to Home.
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Authors section & drill-down.
        await tester.scrollUntilVisible(
          find.text('Authors'),
          200,
          scrollable: scrollable,
        );
        check(find.text('Authors').evaluate().length).equals(1);
        await tester.tap(find.byKey(const Key('home_author_Andy Weir')));
        await tester.pumpAndSettle();

        check(find.text('Andy Weir').evaluate().length).isGreaterThan(0);
        check(
          find.byKey(const Key('catalog_group_book_item-1')).evaluate().length,
        ).equals(1);
      },
    );

    testWidgets(
      'shows Downloaded section when offline books are completed and hides '
      'when empty',
      (tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        await db.upsertLibraryItems(
          testAuthenticatedSession.serverId,
          <LibraryItemsCompanion>[
            LibraryItemsCompanion.insert(
              serverId: testAuthenticatedSession.serverId,
              id: AbsLibraryFixtures.bookOne.id,
              libraryId: AbsLibraryFixtures.bookOne.libraryId,
              title: AbsLibraryFixtures.bookOne.title,
              authors: Value<String>(AbsLibraryFixtures.bookOne.authorsDisplay),
              durationSec: Value<double>(
                AbsLibraryFixtures.bookOne.durationSec,
              ),
            ),
          ],
        );
        await db.upsertDownloadTask(
          DownloadTasksCompanion.insert(
            serverId: testAuthenticatedSession.serverId,
            libraryItemId: AbsLibraryFixtures.bookOne.id,
            status: DownloadStatus.completed.name,
            bytesDownloaded: const Value<int>(1024),
            totalBytes: const Value<int>(1024),
            trackCount: const Value<int>(1),
            completedTracks: const Value<int>(1),
            createdAtMs: 1717000000000,
            updatedAtMs: 1717000100000,
          ),
        );

        final fakeRepo = FakeLibraryRepository(
          books: const <BookSummary>[
            AbsLibraryFixtures.bookOne,
            AbsLibraryFixtures.bookTwo,
          ],
        );
        final deps = createTestDependencies(
          database: db,
          libraryRepository: fakeRepo,
        );
        await tester.pumpShelfApp(dependencies: deps);

        await tester.scrollUntilVisible(
          find.text('Downloaded'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        check(find.text('Downloaded').evaluate().length).equals(1);
        check(
          find
              .byKey(const Key('home_downloaded_book_item-1'))
              .evaluate()
              .length,
        ).equals(1);
        check(
          find.byKey(const Key('home_downloaded_see_all')).evaluate().length,
        ).equals(1);
      },
    );

    testWidgets(
      'shows non-blocking offline banner when sync fails with cached books',
      (tester) async {
        final fakeRepo = FakeLibraryRepository(
          books: const <BookSummary>[AbsLibraryFixtures.bookOne],
        )..syncError = Exception('Offline');

        final deps = createTestDependencies(
          libraryRepository: fakeRepo,
          autoSyncOnStart: true,
        );
        await tester.pumpShelfApp(dependencies: deps);

        check(find.text('Offline — showing cached library').evaluate().length)
            .equals(1);
        check(find.text('Project Hail Mary').evaluate().length)
            .isGreaterThan(0);
      },
    );

    testWidgets('meets accessibility guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        final fakeRepo = FakeLibraryRepository(
          books: const <BookSummary>[
            AbsLibraryFixtures.bookOne,
            AbsLibraryFixtures.bookTwo,
          ],
        );
        await tester.pumpShelfApp(
          dependencies: createTestDependencies(libraryRepository: fakeRepo),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        handle.dispose();
      }
    });
  });
}
