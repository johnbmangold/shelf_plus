import 'package:flutter/foundation.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

/// Supported sort orders for a podcast's episode list.
enum PodcastEpisodeSort {
  /// Newest published episodes first.
  newestFirst,

  /// Oldest published episodes first.
  oldestFirst,
}

/// Supported filters for a podcast's episode list.
enum PodcastEpisodeFilter {
  /// Show all episodes.
  all,

  /// Show unplayed episodes (`!isFinished`).
  unplayed,

  /// Show episodes currently in progress.
  inProgress,

  /// Show episodes downloaded on device.
  downloaded,
}

/// Domain model representing a single podcast episode and its listening state.
@immutable
class PodcastEpisodeSummary {
  /// Creates a [PodcastEpisodeSummary].
  const new({
    required this.id,
    required this.serverId,
    required this.libraryItemId,
    required this.title,
    required this.publishedAtMs,
    required this.addedAtMs,
    required this.durationSec,
    required this.sizeBytes,
    required this.audioIno,
    required this.audioFilename,
    this.subtitle,
    this.description,
    this.season,
    this.episodeNumber,
    this.audioMimeType,
    this.chapters = const <ChapterInfo>[],
    this.progress,
  });

  /// Episode ID.
  final String id;

  /// Owning server profile ID.
  final String serverId;

  /// Owning podcast library item ID.
  final String libraryItemId;

  /// Episode title.
  final String title;

  /// Optional episode subtitle.
  final String? subtitle;

  /// Optional episode show notes/description.
  final String? description;

  /// Optional season identifier.
  final String? season;

  /// Optional episode number string.
  final String? episodeNumber;

  /// Publish timestamp in UTC epoch milliseconds.
  final int publishedAtMs;

  /// Server-added timestamp in UTC epoch milliseconds.
  final int addedAtMs;

  /// Episode audio duration in seconds.
  final double durationSec;

  /// Episode audio file size in bytes.
  final int sizeBytes;

  /// Server audio file `ino` identifier.
  final String audioIno;

  /// Original audio filename.
  final String audioFilename;

  /// Optional audio MIME type.
  final String? audioMimeType;

  /// Episode chapters.
  final List<ChapterInfo> chapters;

  /// Optional episode-level listening progress.
  final BookProgress? progress;

  /// Whether this episode is marked finished.
  bool get isFinished => progress?.isFinished ?? false;

  /// Whether this episode is actively in progress.
  bool get isInProgress => progress?.isInProgress ?? false;
}

/// Per-show override settings for podcast download & cleanup automation.
///
/// A `null` field indicates that the global preference should be inherited.
@immutable
class PodcastShowSettings {
  /// Creates a [PodcastShowSettings].
  const new({this.autoDownloadCount, this.autoDeletePlayed});

  /// Override for latest unplayed episodes to auto-download (`0` = off).
  final int? autoDownloadCount;

  /// Override for deleting downloaded episodes once marked played.
  final bool? autoDeletePlayed;
}
