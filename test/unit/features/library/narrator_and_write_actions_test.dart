import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

BookSummary _book(String id, List<String> narrators) {
  return BookSummary(
    id: id,
    serverId: 'srv-1',
    libraryId: 'lib-1',
    title: 'Title $id',
    authorsDisplay: 'Author',
    authorNames: const <String>['Author'],
    narratorsDisplay: narrators.join(', '),
    narratorNames: narrators,
    seriesRefs: const <SeriesRef>[],
    genres: const <String>[],
    durationSec: 1200,
    numChapters: 3,
    hasCover: false,
    addedAtMs: 1000,
  );
}

void main() {
  group('LibraryCatalogHelpers.groupByNarrator', () {
    test('groups books by narrator sorted alphabetically', () {
      final groups = LibraryCatalogHelpers.groupByNarrator(<BookSummary>[
        _book('b1', const <String>['Zoe Reader', 'Alex Voice']),
        _book('b2', const <String>['Alex Voice']),
        _book('b3', const <String>[]),
      ]);

      check(groups.length).equals(2);
      check(groups[0].name).equals('Alex Voice');
      check(groups[0].books.length).equals(2);
      check(groups[1].name).equals('Zoe Reader');
      check(groups[1].books.length).equals(1);
    });
  });
}
