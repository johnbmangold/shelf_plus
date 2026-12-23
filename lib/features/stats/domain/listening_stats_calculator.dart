import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/abs_stats_models.dart';
import 'package:shelf_plus/features/stats/domain/listening_stats.dart';

/// Pure-Dart calculator for listening streaks, daily activity charts, and
/// offline fallback stats.
abstract final class ListeningStatsCalculator {
  /// Formats [date] as `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Computes `currentStreak` and `longestStreak` (in days) from a `YYYY-MM-DD`
  /// map of listening seconds relative to [today].
  static ({int currentStreak, int longestStreak}) computeStreaks(
    Map<String, double> days,
    DateTime today,
  ) {
    final activeDates = <DateTime>[];
    for (final entry in days.entries) {
      if (entry.value <= 0) continue;
      final parsed = _parseDateKey(entry.key);
      if (parsed != null) activeDates.add(parsed);
    }
    if (activeDates.isEmpty) {
      return (currentStreak: 0, longestStreak: 0);
    }

    activeDates.sort();
    final unique = <DateTime>[];
    for (final d in activeDates) {
      if (unique.isEmpty || unique.last != d) {
        unique.add(d);
      }
    }

    var longest = 1;
    var run = 1;
    for (var i = 1; i < unique.length; i++) {
      final diff = unique[i].difference(unique[i - 1]).inDays;
      if (diff == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }

    final todayNorm = DateTime.utc(today.year, today.month, today.day);
    final yesterdayNorm = todayNorm.subtract(const Duration(days: 1));
    final activeSet = unique.toSet();

    DateTime? cursor;
    if (activeSet.contains(todayNorm)) {
      cursor = todayNorm;
    } else if (activeSet.contains(yesterdayNorm)) {
      cursor = yesterdayNorm;
    }

    var current = 0;
    while (cursor != null && activeSet.contains(cursor)) {
      current++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return (currentStreak: current, longestStreak: longest);
  }

  /// Builds an ordered list of [dayCount] daily activity points ending on
  /// [today].
  static List<DailyListeningPoint> buildDailySeries(
    Map<String, double> days,
    DateTime today, {
    required int dayCount,
  }) {
    final todayNorm = DateTime.utc(today.year, today.month, today.day);
    return List<DailyListeningPoint>.unmodifiable(<DailyListeningPoint>[
      for (var offset = dayCount - 1; offset >= 0; offset--)
        () {
          final date = todayNorm.subtract(Duration(days: offset));
          final key = formatDateKey(date);
          return DailyListeningPoint(
            dateKey: key,
            date: DateTime(date.year, date.month, date.day),
            seconds: days[key] ?? 0,
          );
        }(),
    ]);
  }

  /// Builds [ListeningStats] from the server's [AbsListeningStatsDto].
  static ListeningStats fromRemote({
    required AbsListeningStatsDto dto,
    required int finishedBooksCount,
    required DateTime today,
  }) {
    final streaks = computeStreaks(dto.days, today);
    final sessions = dto.recentSessions
        .map(
          (s) => ListeningSessionSummary(
            libraryItemId: s.libraryItemId,
            title: s.displayTitle,
            author: s.displayAuthor,
            timeListeningSec: s.timeListeningSec,
            startedAt: DateTime.fromMillisecondsSinceEpoch(
              s.startedAtMs,
              isUtc: true,
            ).toLocal(),
          ),
        )
        .toList(growable: false);

    return ListeningStats(
      totalTimeSec: dto.totalTimeSec,
      todaySec: dto.todaySec,
      currentStreakDays: streaks.currentStreak,
      longestStreakDays: streaks.longestStreak,
      finishedBooksCount: finishedBooksCount,
      last7Days: buildDailySeries(dto.days, today, dayCount: 7),
      last30Days: buildDailySeries(dto.days, today, dayCount: 30),
      recentSessions: List<ListeningSessionSummary>.unmodifiable(sessions),
    );
  }

  /// Builds an offline fallback [ListeningStats] from local
  /// [PlaybackHistoryEntry] rows when the server cannot be reached.
  static ListeningStats fromLocalFallback({
    required List<PlaybackHistoryEntry> history,
    required Map<String, String> titlesByItemId,
    required int finishedBooksCount,
    required DateTime today,
  }) {
    final days = <String, double>{};
    for (final entry in history) {
      final date = DateTime.fromMillisecondsSinceEpoch(
        entry.createdAtMs,
        isUtc: true,
      ).toLocal();
      final key = formatDateKey(date);
      days[key] = (days[key] ?? 0) + 60;
    }
    final streaks = computeStreaks(days, today);
    final todayKey = formatDateKey(today);
    final total = days.values.fold<double>(0, (sum, v) => sum + v);

    final sessions = history
        .take(20)
        .map(
          (e) => ListeningSessionSummary(
            libraryItemId: e.libraryItemId,
            title: titlesByItemId[e.libraryItemId] ?? e.libraryItemId,
            timeListeningSec: 60,
            startedAt: DateTime.fromMillisecondsSinceEpoch(
              e.createdAtMs,
              isUtc: true,
            ).toLocal(),
          ),
        )
        .toList(growable: false);

    return ListeningStats(
      totalTimeSec: total,
      todaySec: days[todayKey] ?? 0,
      currentStreakDays: streaks.currentStreak,
      longestStreakDays: streaks.longestStreak,
      finishedBooksCount: finishedBooksCount,
      last7Days: buildDailySeries(days, today, dayCount: 7),
      last30Days: buildDailySeries(days, today, dayCount: 30),
      recentSessions: List<ListeningSessionSummary>.unmodifiable(sessions),
      isOfflineFallback: true,
    );
  }

  static DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }
}
