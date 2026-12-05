import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_library_repository.dart';

BookSummary _book(
  String id, {
  String? seriesName,
  String? sequence,
  bool isFinished = false,
}) {
  return BookSummary(
    id: id,
    serverId: 'srv-1',
    libraryId: 'lib-1',
    title: 'Book $id',
    authorsDisplay: 'Author',
    authorNames: const <String>['Author'],
    narratorsDisplay: 'Narrator',
    narratorNames: const <String>['Narrator'],
    seriesName: seriesName,
    seriesSequence: sequence,
    seriesRefs: seriesName == null
        ? const <SeriesRef>[]
        : <SeriesRef>[
            SeriesRef(id: 's1', name: seriesName, sequence: sequence),
          ],
    genres: const <String>[],
    durationSec: 3600,
    numChapters: 5,
    hasCover: false,
    addedAtMs: 1000,
    progress: isFinished
        ? const BookProgress(
            positionSec: 3600,
            durationSec: 3600,
            progress: 1,
            isFinished: true,
            hideFromContinueListening: false,
            updatedAtMs: 2000,
          )
        : null,
  );
}

void main() {
  group('ListeningQueueController', () {
    late AppDatabase db;
    late AuthController authController;
    late FakeLibraryRepository libraryRepo;
    late ListeningQueueController controller;

    setUp(() {
      db = AppDatabase.inMemory();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'abs.example.com',
        userId: 'u1',
        username: 'reader',
        supportsRefreshTokens: true,
      );
      authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
        initialSession: session,
      );
      libraryRepo = FakeLibraryRepository(
        books: <BookSummary>[_book('b1'), _book('b2'), _book('b3')],
      );
      controller = ListeningQueueController(
        database: db,
        authController: authController,
        libraryRepository: libraryRepo,
      );
    });

    tearDown(() async {
      controller.dispose();
      authController.dispose();
      await libraryRepo.dispose();
      await db.close();
    });

    test('enqueueLast, enqueueNext, reorder, popNext, and clear', () async {
      await controller.enqueueLast('b1');
      await controller.enqueueLast('b2');
      await controller.enqueueNext('b3');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      check(controller.items.map((b) => b.id).toList())
          .deepEquals(<String>['b3', 'b1', 'b2']);

      await controller.reorder(0, 3);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      check(controller.items.map((b) => b.id).toList())
          .deepEquals(<String>['b1', 'b2', 'b3']);

      final next = await controller.popNext();
      check(next).equals('b1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      check(controller.items.map((b) => b.id).toList())
          .deepEquals(<String>['b2', 'b3']);

      await controller.clear();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      check(controller.isEmpty).equals(true);
    });
  });

  group('LibraryCatalogHelpers.findNextInSeries', () {
    test('returns next unfinished book ordered by sequenceNumber', () {
      final b1 = _book('b1', seriesName: 'Dune', sequence: '1');
      final b2 = _book(
        'b2',
        seriesName: 'Dune',
        sequence: '2',
        isFinished: true,
      );
      final b3 = _book('b3', seriesName: 'Dune', sequence: '3');

      final next = LibraryCatalogHelpers.findNextInSeries(b1, <BookSummary>[
        b3,
        b1,
        b2,
      ]);
      check(next?.id).equals('b3');
    });

    test('returns null when book has no series or is last', () {
      final standalone = _book('solo');
      check(
        LibraryCatalogHelpers.findNextInSeries(standalone, <BookSummary>[
          standalone,
        ]),
      ).equals(null);
    });
  });
}
