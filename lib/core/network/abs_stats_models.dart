import 'package:flutter/foundation.dart';

/// DTO for `GET /api/me/listening-stats`.
@immutable
class AbsListeningStatsDto {
  /// Creates an [AbsListeningStatsDto].
  const new({
    required this.totalTimeSec,
    required this.todaySec,
    required this.days,
    required this.dayOfWeek,
    required this.items,
    required this.recentSessions,
  });

  /// Parses an [AbsListeningStatsDto] from JSON.
  factory fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    final days = <String, double>{};
    if (rawDays is Map) {
      for (final entry in rawDays.entries) {
        final key = entry.key.toString();
        final value = (entry.value as num?)?.toDouble();
        if (value != null && value >= 0) {
          days[key] = value;
        }
      }
    }

    final rawDow = json['dayOfWeek'];
    final dayOfWeek = <String, double>{};
    if (rawDow is Map) {
      for (final entry in rawDow.entries) {
        final key = entry.key.toString();
        final value = (entry.value as num?)?.toDouble();
        if (value != null && value >= 0) {
          dayOfWeek[key] = value;
        }
      }
    }

    final rawItems = json['items'];
    final items = <AbsItemListeningStatDto>[];
    if (rawItems is Map) {
      for (final entry in rawItems.values) {
        if (entry is Map<String, dynamic>) {
          items.add(AbsItemListeningStatDto.fromJson(entry));
        }
      }
    }

    final rawSessions = json['recentSessions'];
    final sessions = <AbsListeningSessionDto>[];
    if (rawSessions is List) {
      for (final entry in rawSessions) {
        if (entry is Map<String, dynamic>) {
          sessions.add(AbsListeningSessionDto.fromJson(entry));
        }
      }
    }

    return AbsListeningStatsDto(
      totalTimeSec: (json['totalTime'] as num?)?.toDouble() ?? 0,
      todaySec: (json['today'] as num?)?.toDouble() ?? 0,
      days: Map<String, double>.unmodifiable(days),
      dayOfWeek: Map<String, double>.unmodifiable(dayOfWeek),
      items: List<AbsItemListeningStatDto>.unmodifiable(items),
      recentSessions: List<AbsListeningSessionDto>.unmodifiable(sessions),
    );
  }

  /// All-time listening duration in seconds.
  final double totalTimeSec;

  /// Listening duration today in seconds.
  final double todaySec;

  /// Map of `YYYY-MM-DD` to listening seconds.
  final Map<String, double> days;

  /// Map of weekday name to listening seconds.
  final Map<String, double> dayOfWeek;

  /// Per-item listening totals.
  final List<AbsItemListeningStatDto> items;

  /// Recent playback sessions reported by the server.
  final List<AbsListeningSessionDto> recentSessions;
}

/// Per-item listening total inside [AbsListeningStatsDto].
@immutable
class AbsItemListeningStatDto {
  /// Creates an [AbsItemListeningStatDto].
  const new({
    required this.id,
    required this.timeListeningSec,
    this.title,
    this.author,
  });

  /// Parses an [AbsItemListeningStatDto] from JSON.
  factory fromJson(Map<String, dynamic> json) {
    final metadata = json['mediaMetadata'];
    final title = metadata is Map<String, dynamic>
        ? metadata['title'] as String?
        : null;
    final author = metadata is Map<String, dynamic>
        ? metadata['authorName'] as String?
        : null;
    return AbsItemListeningStatDto(
      id: json['id'] as String? ?? '',
      timeListeningSec: (json['timeListening'] as num?)?.toDouble() ?? 0,
      title: title,
      author: author,
    );
  }

  /// Library item ID.
  final String id;

  /// Total time listened in seconds.
  final double timeListeningSec;

  /// Optional book title.
  final String? title;

  /// Optional author name.
  final String? author;
}

/// Recent listening session DTO inside [AbsListeningStatsDto].
@immutable
class AbsListeningSessionDto {
  /// Creates an [AbsListeningSessionDto].
  const new({
    required this.id,
    required this.libraryItemId,
    required this.displayTitle,
    required this.timeListeningSec,
    required this.startedAtMs,
    this.displayAuthor,
  });

  /// Parses an [AbsListeningSessionDto] from JSON.
  factory fromJson(Map<String, dynamic> json) {
    return AbsListeningSessionDto(
      id: json['id'] as String? ?? '',
      libraryItemId: json['libraryItemId'] as String? ?? '',
      displayTitle: json['displayTitle'] as String? ?? 'Audiobook',
      displayAuthor: json['displayAuthor'] as String?,
      timeListeningSec: (json['timeListening'] as num?)?.toDouble() ?? 0,
      startedAtMs: (json['startedAt'] as num?)?.toInt() ?? 0,
    );
  }

  /// Session ID.
  final String id;

  /// Library item ID.
  final String libraryItemId;

  /// Display title.
  final String displayTitle;

  /// Optional display author.
  final String? displayAuthor;

  /// Session duration listened in seconds.
  final double timeListeningSec;

  /// UTC epoch milliseconds when the session started.
  final int startedAtMs;
}
