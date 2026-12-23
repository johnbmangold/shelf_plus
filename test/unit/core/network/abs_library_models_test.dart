import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/network/abs_library_models.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

void main() {
  group('AbsBookItemDto series parsing', () {
    test('extracts name and sequence from minified seriesName strings', () {
      final cradle11 = AbsBookItemDto.fromJson(const <String, dynamic>{
        'id': 'b11',
        'libraryId': 'lib-1',
        'media': <String, dynamic>{
          'metadata': <String, dynamic>{
            'title': 'Dreadgod',
            'seriesName': 'Cradle #11',
          },
        },
      });
      check(cradle11.series.length).equals(1);
      check(cradle11.series.first.name).equals('Cradle');
      check(cradle11.series.first.sequence).equals('11');

      final dcc8 = AbsBookItemDto.fromJson(const <String, dynamic>{
        'id': 'dcc8',
        'libraryId': 'lib-1',
        'media': <String, dynamic>{
          'metadata': <String, dynamic>{
            'title': 'This Inevitable Ruin',
            'seriesName': 'Dungeon Crawler Carl #8',
          },
        },
      });
      check(dcc8.series.length).equals(1);
      check(dcc8.series.first.name).equals('Dungeon Crawler Carl');
      check(dcc8.series.first.sequence).equals('8');
    });

    test('parses comma-separated seriesName entries and unnumbered series', () {
      final multi = AbsBookItemDto.fromJson(const <String, dynamic>{
        'id': 'b-multi',
        'libraryId': 'lib-1',
        'media': <String, dynamic>{
          'metadata': <String, dynamic>{
            'title': 'Waybound',
            'seriesName': 'Cradle #12, Willverse #15, Favorites',
          },
        },
      });
      check(multi.series.length).equals(3);
      check(multi.series[0].name).equals('Cradle');
      check(multi.series[0].sequence).equals('12');
      check(multi.series[1].name).equals('Willverse');
      check(multi.series[1].sequence).equals('15');
      check(multi.series[2].name).equals('Favorites');
      check(multi.series[2].sequence).isNull;
    });

    test('groups parsed books into one series ordered by sequence', () {
      BookSummary toSummary(AbsBookItemDto dto) => BookSummary(
        id: dto.id,
        serverId: 'srv-1',
        libraryId: dto.libraryId,
        title: dto.title,
        authorsDisplay: '',
        authorNames: const <String>[],
        narratorsDisplay: '',
        narratorNames: const <String>[],
        genres: const <String>[],
        durationSec: 3600,
        numChapters: 1,
        hasCover: false,
        addedAtMs: 0,
        seriesName: dto.series.firstOrNull?.name,
        seriesSequence: dto.series.firstOrNull?.sequence,
        seriesRefs: dto.series
            .map((s) => SeriesRef(id: s.id, name: s.name, sequence: s.sequence))
            .toList(growable: false),
      );

      final b12 = toSummary(
        AbsBookItemDto.fromJson(const <String, dynamic>{
          'id': 'b12',
          'libraryId': 'lib-1',
          'media': <String, dynamic>{
            'metadata': <String, dynamic>{
              'title': 'Waybound',
              'seriesName': 'Cradle #12',
            },
          },
        }),
      );
      final b11 = toSummary(
        AbsBookItemDto.fromJson(const <String, dynamic>{
          'id': 'b11',
          'libraryId': 'lib-1',
          'media': <String, dynamic>{
            'metadata': <String, dynamic>{
              'title': 'Dreadgod',
              'seriesName': 'Cradle #11',
            },
          },
        }),
      );
      final b10 = toSummary(
        AbsBookItemDto.fromJson(const <String, dynamic>{
          'id': 'b10',
          'libraryId': 'lib-1',
          'media': <String, dynamic>{
            'metadata': <String, dynamic>{
              'title': 'Reaper',
              'series': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'ser-cradle',
                  'name': 'Cradle',
                  'sequence': '10',
                },
              ],
            },
          },
        }),
      );

      final groups = LibraryCatalogHelpers.groupBySeries(<BookSummary>[
        b12,
        b10,
        b11,
      ]);
      check(groups.length).equals(1);
      check(groups.first.name).equals('Cradle');
      check(groups.first.books.map((b) => b.id).toList())
          .deepEquals(<String>['b10', 'b11', 'b12']);
    });
  });
}
