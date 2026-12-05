import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/network/abs_stats_models.dart';
import 'package:shelf_plus/features/stats/domain/listening_stats_calculator.dart';

void main() {
  group('ListeningStatsCalculator', () {
    test('computes current and longest streaks accurately', () {
      final today = DateTime(2026, 12, 5);
      final streaks = ListeningStatsCalculator.computeStreaks(
        const <String, double>{
          '2026-11-01': 300,
          '2026-11-02': 600,
          '2026-11-03': 900,
          '2026-11-04': 450,
          '2026-12-03': 120,
          '2026-12-04': 180,
          '2026-12-05': 240,
        },
        today,
      );

      check(streaks.currentStreak).equals(3);
      check(streaks.longestStreak).equals(4);
    });

    test('counts streak ending yesterday as still active', () {
      final today = DateTime(2026, 12, 5);
      final streaks = ListeningStatsCalculator.computeStreaks(
        const <String, double>{'2026-12-03': 120, '2026-12-04': 180},
        today,
      );

      check(streaks.currentStreak).equals(2);
      check(streaks.longestStreak).equals(2);
    });

    test('builds remote ListeningStats with 7d and 30d series', () {
      final today = DateTime(2026, 12, 5);
      final dto = AbsListeningStatsDto.fromJson(const <String, dynamic>{
        'totalTime': 7200,
        'today': 1800,
        'days': <String, dynamic>{'2026-12-05': 1800},
        'dayOfWeek': <String, dynamic>{'Saturday': 1800},
        'items': <String, dynamic>{},
        'recentSessions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sess-1',
            'libraryItemId': 'book-1',
            'displayTitle': 'Project Hail Mary',
            'displayAuthor': 'Andy Weir',
            'timeListening': 1800,
            'startedAt': 1796486400000,
          },
        ],
      });

      final stats = ListeningStatsCalculator.fromRemote(
        dto: dto,
        finishedBooksCount: 4,
        today: today,
      );

      check(stats.totalTimeSec).equals(7200);
      check(stats.todaySec).equals(1800);
      check(stats.currentStreakDays).equals(1);
      check(stats.finishedBooksCount).equals(4);
      check(stats.last7Days.length).equals(7);
      check(stats.last30Days.length).equals(30);
      check(stats.recentSessions.length).equals(1);
      check(stats.isOfflineFallback).equals(false);
    });
  });
}
