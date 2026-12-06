import 'package:flutter/foundation.dart';

/// Chapter extracted from a local `.m4b` / `.mp3` audiobook file.
@immutable
class LocalScannedChapter {
  /// Creates a [LocalScannedChapter].
  const new({
    required this.title,
    required this.startSec,
    required this.endSec,
  });

  /// Chapter display title.
  final String title;

  /// Start timestamp in seconds.
  final double startSec;

  /// End timestamp in seconds.
  final double endSec;
}

/// Individual local audio track belonging to a scanned audiobook.
@immutable
class LocalScannedTrack {
  /// Creates a [LocalScannedTrack].
  const new({
    required this.index,
    required this.title,
    required this.filePath,
    required this.startOffsetSec,
    required this.durationSec,
    required this.sizeBytes,
  });

  /// Zero-based track index.
  final int index;

  /// Display title.
  final String title;

  /// Absolute path on device storage.
  final String filePath;

  /// Cumulative start offset in seconds.
  final double startOffsetSec;

  /// Track duration in seconds.
  final double durationSec;

  /// Track file size in bytes.
  final int sizeBytes;
}

/// Scanned local audiobook ready to upsert into Drift under `local_device`.
@immutable
class LocalScannedBook {
  /// Creates a [LocalScannedBook].
  const new({
    required this.id,
    required this.title,
    required this.author,
    required this.folderPath,
    required this.durationSec,
    required this.tracks,
    required this.chapters,
    this.coverImageBytes,
    this.coverFilePath,
  });

  /// Stable deterministic item ID derived from the source path.
  final String id;

  /// Audiobook title.
  final String title;

  /// Primary author name (empty if unknown).
  final String author;

  /// Containing folder path.
  final String folderPath;

  /// Total duration in seconds.
  final double durationSec;

  /// Ordered audio tracks.
  final List<LocalScannedTrack> tracks;

  /// Ordered chapters.
  final List<LocalScannedChapter> chapters;

  /// Optional embedded cover artwork bytes.
  final Uint8List? coverImageBytes;

  /// Optional existing cover image file path in the folder.
  final String? coverFilePath;
}

/// Platform directory picker abstraction for standalone local media imports.
abstract interface class LocalDirectoryPicker {
  /// Prompts the user to pick a folder and returns its path, or `null` if
  /// cancelled.
  Future<String?> pickDirectory();
}
