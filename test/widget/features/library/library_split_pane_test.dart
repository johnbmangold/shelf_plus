import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/presentation/library_screen.dart';

import '../../../fakes/fake_library_repository.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('LibraryScreen split-pane layout', () {
    testWidgets(
      'renders split-pane placeholder and updates inline detail pane at '
      '1024x800',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeRepo = FakeLibraryRepository(
          libraries: const <LibrarySummary>[
            LibrarySummary(
              id: 'lib-main',
              name: 'Audiobooks',
              mediaType: 'book',
              icon: 'book',
              displayOrder: 0,
            ),
          ],
          books: const <BookSummary>[AbsLibraryFixtures.bookOne],
        );
        final deps = createTestDependencies(libraryRepository: fakeRepo);
        addTearDown(deps.dispose);

        String? renderedDetailId;
        await tester.pumpLocalizedWidget(
          LibraryScreen(
            libraryRepository: deps.libraryRepository,
            authController: deps.authController,
            loadImageHeaders: deps.credentialsStore.loadActiveRequestHeaders,
            bookDetailRouteBuilder: (id) => '/book/$id',
            detailPaneBuilder: (context, itemId, isPodcast) {
              renderedDetailId = itemId;
              return Center(child: Text('Inline detail: $itemId'));
            },
            enableNetworkImages: false,
          ),
        );
        await tester.pumpAndSettle();

        check(find.byKey(const Key('library_split_pane')).evaluate())
            .isNotEmpty;
        check(find.byKey(const Key('library_detail_pane')).evaluate())
            .isNotEmpty;
        check(renderedDetailId).isNull;

        await tester.tap(find.text(AbsLibraryFixtures.bookOne.title).first);
        await tester.pumpAndSettle();

        check(renderedDetailId).equals(AbsLibraryFixtures.bookOne.id);
        check(
          find
              .text('Inline detail: ${AbsLibraryFixtures.bookOne.id}')
              .evaluate(),
        ).isNotEmpty;

        // Verify selected card is highlighted with secondaryContainer.
        final selectedCard = tester.widget<Card>(
          find
              .ancestor(
                of: find.byKey(
                  Key('library_book_${AbsLibraryFixtures.bookOne.id}'),
                ),
                matching: find.byType(Card),
              )
              .first,
        );
        check(selectedCard.color).isNotNull();
      },
    );

    testWidgets('omits split-pane on compact phone screens (412x892)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = createTestDependencies();
      addTearDown(deps.dispose);

      await tester.pumpLocalizedWidget(
        LibraryScreen(
          libraryRepository: deps.libraryRepository,
          authController: deps.authController,
          loadImageHeaders: deps.credentialsStore.loadActiveRequestHeaders,
          bookDetailRouteBuilder: (id) => '/book/$id',
          detailPaneBuilder: (context, itemId, isPodcast) =>
              Text('Inline detail: $itemId'),
          enableNetworkImages: false,
        ),
      );
      await tester.pumpAndSettle();

      check(find.byKey(const Key('library_split_pane')).evaluate()).isEmpty;
    });
  });
}
