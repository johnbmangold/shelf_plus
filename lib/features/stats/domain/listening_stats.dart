import 'package:flutter/foundation.dart';

/// Single day's listening duration for activity charts.
@immutable
class DailyListeningPoint {
  /// Creates a [DailyListeningPoint].
  const new({required this.dateKey, required this.date, required this.seconds});

  /// Canonical `YYYY-MM-DD` date key.
  final String dateKey;

  /// Calendar date (local midnight).
  final DateTime date;

  /// Total seconds listened on [date].
  final double seconds;
}

/// Summary of a recent listening session displayed on the stats dashboard.
@immutable
class ListeningSessionSummary {
  /// Creates a [ListeningSessionSummary].
  const new({
    required this.libraryItemId,
    required this.title,
    required this.timeListeningSec,
    required this.startedAt,
    this.author,
  });

  /// Library item ID.
  final String libraryItemId;

  /// Book display title.
  final String title;

  /// Optional author display name.
  final String? author;

  /// Seconds listened in this session.
  final double timeListeningSec;

  /// Timestamp when the session occurred.
  final DateTime startedAt;
}

/// Aggregated listening statistics for the dashboard.
@immutable
class ListeningStats {
  /// Creates a [ListeningStats].
  const new({
    required this.totalTimeSec,
    required this.todaySec,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.finishedBooksCount,
    required this.last7Days,
    required this.last30Days,
    required this.recentSessions,
    this.isOfflineFallback = false,
  });

  /// All-time listening time in seconds.
  final double totalTimeSec;

  /// Today's listening time in seconds.
  final double todaySec;

  /// Current consecutive-day listening streak.
  final int currentStreakDays;

  /// Longest consecutive-day listening streak.
  final int longestStreakDays;

  /// Count of finished books on this server.
  final int finishedBooksCount;

  /// Ordered 7-day daily activity points (oldest to newest).
  final List<DailyListeningPoint> last7Days;

  /// Ordered 30-day daily activity points (oldest to newest).
  final List<DailyListeningPoint> last30Days;

  /// Recent listening sessions (newest first).
  final List<ListeningSessionSummary> recentSessions;

  /// Whether these stats were computed from local offline cache.
  final bool isOfflineFallback;
}
