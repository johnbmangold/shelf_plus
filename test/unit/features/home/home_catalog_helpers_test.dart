import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

BookSummary _book({
  required String id,
  required String title,
  List<String> authors = const <String>[],
  List<SeriesRef> series = const <SeriesRef>[],
  List<String> genres = const <String>[],
  int addedAtMs = 0,
  BookProgress? progress,
}) {
  return BookSummary(
    id: id,
    serverId: 'srv-1',
    libraryId: 'lib-1',
    title: title,
    authorsDisplay: authors.join(', '),
    authorNames: authors,
    narratorsDisplay: '',
    narratorNames: const <String>[],
    seriesRefs: series,
    genres: genres,
    durationSec: 3600,
    numChapters: 10,
    hasCover: false,
    addedAtMs: addedAtMs,
    progress: progress,
  );
}

void main() {
  group('LibraryCatalogHelpers Home grouping', () {
    test('groupByGenre deduplicates case-insensitively and sorts by count', () {
      final books = <BookSummary>[
        _book(
          id: '1',
          title: 'Unsouled',
          genres: const <String>['Fantasy', 'Progression', 'fantasy'],
        ),
        _book(
          id: '2',
          title: 'Blackflame',
          genres: const <String>['Fantasy', 'LitRPG'],
        ),
        _book(id: '3', title: 'Dune', genres: const <String>['Sci-Fi', '  ']),
      ];

      final genres = LibraryCatalogHelpers.groupByGenre(books);
      check(genres.map((g) => g.name).toList())
          .deepEquals(<String>['Fantasy', 'LitRPG', 'Progression', 'Sci-Fi']);
      check(genres.first.books.map((b) => b.title).toList())
          .deepEquals(<String>['Blackflame', 'Unsouled']);
    });

    test('groupBySeriesByRecency ranks by progress activity then addedAt', () {
      final books = <BookSummary>[
        _book(
          id: '1',
          title: 'Book A',
          series: const <SeriesRef>[
            SeriesRef(id: 's1', name: 'Old Series', sequence: '1'),
          ],
          addedAtMs: 100,
        ),
        _book(
          id: '2',
          title: 'Book B',
          series: const <SeriesRef>[
            SeriesRef(id: 's2', name: 'New Series', sequence: '1'),
          ],
          addedAtMs: 500,
        ),
        _book(
          id: '3',
          title: 'Book C',
          series: const <SeriesRef>[
            SeriesRef(id: 's3', name: 'Active Series', sequence: '1'),
          ],
          addedAtMs: 200,
          progress: const BookProgress(
            positionSec: 100,
            durationSec: 3600,
            progress: 0.1,
            isFinished: false,
            hideFromContinueListening: false,
            updatedAtMs: 900,
          ),
        ),
      ];

      final series = LibraryCatalogHelpers.groupBySeriesByRecency(books);
      check(series.map((s) => s.name).toList())
          .deepEquals(<String>['Active Series', 'New Series', 'Old Series']);
    });

    test('groupByAuthorByActivity ranks by progress then book count', () {
      final books = <BookSummary>[
        _book(id: '1', title: 'A1', authors: const <String>['Prolific']),
        _book(id: '2', title: 'A2', authors: const <String>['Prolific']),
        _book(id: '3', title: 'B1', authors: const <String>['Single']),
        _book(
          id: '4',
          title: 'C1',
          authors: const <String>['Active Author'],
          progress: const BookProgress(
            positionSec: 50,
            durationSec: 3600,
            progress: 0.05,
            isFinished: false,
            hideFromContinueListening: false,
            updatedAtMs: 1000,
          ),
        ),
      ];

      final authors = LibraryCatalogHelpers.groupByAuthorByActivity(books);
      check(authors.map((a) => a.name).toList())
          .deepEquals(<String>['Active Author', 'Prolific', 'Single']);
    });

    test(
      'groupBySeriesByRecency and groupByAuthorByActivity apply tie-breakers',
      () {
        final books = <BookSummary>[
          _book(
            id: '1',
            title: 'Zeta 1',
            authors: const <String>['Zara'],
            series: const <SeriesRef>[
              SeriesRef(id: 's-z', name: 'Zeta', sequence: '1'),
            ],
            addedAtMs: 100,
          ),
          _book(
            id: '2',
            title: 'Alpha 1',
            authors: const <String>['Adam'],
            series: const <SeriesRef>[
              SeriesRef(id: 's-a', name: 'Alpha', sequence: '1'),
            ],
            addedAtMs: 100,
          ),
          _book(
            id: '3',
            title: 'Mid 1',
            authors: const <String>['Maya'],
            series: const <SeriesRef>[
              SeriesRef(id: 's-m', name: 'Mid', sequence: '1'),
            ],
            addedAtMs: 200,
          ),
        ];

        final series = LibraryCatalogHelpers.groupBySeriesByRecency(books);
        check(series.map((s) => s.name).toList())
            .deepEquals(<String>['Mid', 'Alpha', 'Zeta']);

        final authors = LibraryCatalogHelpers.groupByAuthorByActivity(books);
        check(authors.map((a) => a.name).toList())
            .deepEquals(<String>['Maya', 'Adam', 'Zara']);
      },
    );
  });

  group('DescriptionFormatter', () {
    test('preserves paragraph breaks, bullets, and decodes HTML entities', () {
      const raw =
          '<p>First paragraph with <b>bold</b> &amp; &ldquo;quotes&rdquo;.</p> '
          '<p>Second&nbsp;paragraph<br/>with line break &mdash; nice&#33;</p> '
          '<ul><li>Item one</li><li>Item two</li></ul>';

      final formatted = DescriptionFormatter.format(raw);
      check(formatted).equals(
        'First paragraph with bold & “quotes”.\n\n'
        'Second paragraph\n'
        'with line break — nice!\n\n'
        '• Item one\n'
        '• Item two',
      );
    });

    test('handles plain text and empty input cleanly', () {
      check(DescriptionFormatter.format('')).equals('');
      check(DescriptionFormatter.format('Line 1\r\n\r\n\r\n\r\nLine 2   here'))
          .equals('Line 1\n\nLine 2 here');
    });
  });
}
