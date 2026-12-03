/// Immutable playback state snapshot pushed to OS home & lock screen widgets.
class HomeWidgetSnapshot {
  /// Creates a [HomeWidgetSnapshot].
  const new({
    required this.itemId,
    required this.title,
    required this.author,
    required this.progressRatio,
    required this.remainingSec,
    required this.isPlaying,
    required this.updatedAtMs,
    this.chapterTitle,
    this.coverPath,
  });

  /// Active audiobook library item identifier.
  final String itemId;

  /// Active audiobook title.
  final String title;

  /// Active audiobook author display string.
  final String author;

  /// Active chapter title, if known.
  final String? chapterTitle;

  /// Normalized completion fraction in `[0.0, 1.0]`.
  final double progressRatio;

  /// Remaining listening time in seconds.
  final int remainingSec;

  /// Whether playback is currently active.
  final bool isPlaying;

  /// Optional local file path for cached cover artwork.
  final String? coverPath;

  /// UTC epoch milliseconds when this snapshot was produced.
  final int updatedAtMs;

  /// Returns `true` when all user-visible fields match [other], ignoring
  /// [updatedAtMs].
  bool hasSameContent(HomeWidgetSnapshot other) {
    return itemId == other.itemId &&
        title == other.title &&
        author == other.author &&
        chapterTitle == other.chapterTitle &&
        progressRatio == other.progressRatio &&
        remainingSec == other.remainingSec &&
        isPlaying == other.isPlaying &&
        coverPath == other.coverPath;
  }
}

/// Platform-agnostic bridge for pushing active playback state to home and lock
/// screen widgets.
abstract interface class HomeWidgetBridge {
  /// Persists [snapshot] and triggers an OS widget refresh.
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot);

  /// Clears stored widget state and resets widgets to their idle appearance.
  Future<void> clear();
}

/// No-op [HomeWidgetBridge] used in unit/widget tests and unsupported
/// platforms.
class NoOpHomeWidgetBridge implements HomeWidgetBridge {
  /// Creates a [NoOpHomeWidgetBridge].
  const new();

  @override
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot) =>
      Future<void>.value();

  @override
  Future<void> clear() => Future<void>.value();
}
