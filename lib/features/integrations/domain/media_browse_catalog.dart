/// Well-known media browse identifiers shared across Android Auto, Apple
/// CarPlay, and voice assistant playback integrations.
abstract final class MediaBrowseIds {
  /// Root browse node identifier (matches `AudioService.browsableRootId`).
  static const String root = 'root';

  /// Recent media browse root identifier (matches `AudioService.recentRootId`).
  static const String recent = 'recent';

  /// Browsable folder listing active in-progress audiobooks.
  static const String continueListening = 'continue_listening';

  /// Browsable folder listing completed offline downloaded audiobooks.
  static const String downloads = 'downloads';

  /// Browsable folder listing cached Audiobookshelf libraries.
  static const String libraries = 'libraries';

  static const String _libraryPrefix = 'library:';
  static const String _bookPrefix = 'book:';

  /// Builds a browsable media ID for the library identified by [id].
  static String libraryId(String id) => '$_libraryPrefix$id';

  /// Builds a playable media ID for the audiobook identified by [itemId].
  static String bookId(String itemId) => '$_bookPrefix$itemId';

  /// Extracts the library ID from [mediaId] if it uses the `library:` prefix.
  static String? parseLibraryId(String mediaId) {
    if (!mediaId.startsWith(_libraryPrefix)) return null;
    final parsed = mediaId.substring(_libraryPrefix.length);
    return parsed.isEmpty ? null : parsed;
  }

  /// Extracts the audiobook item ID from [mediaId] if it uses the `book:`
  /// prefix.
  static String? parseBookId(String mediaId) {
    if (!mediaId.startsWith(_bookPrefix)) return null;
    final parsed = mediaId.substring(_bookPrefix.length);
    return parsed.isEmpty ? null : parsed;
  }
}

/// Platform-agnostic node returned by [MediaBrowseCatalog] representing either
/// a browsable folder or a playable audiobook.
class MediaBrowseEntry {
  /// Creates a [MediaBrowseEntry].
  const new({
    required this.id,
    required this.title,
    required this.playable,
    this.subtitle,
    this.durationSec,
    this.artUri,
    this.artHeaders = const <String, String>{},
    this.extras = const <String, Object?>{},
  });

  /// Unique media identifier within the browse tree.
  final String id;

  /// Primary display title.
  final String title;

  /// Optional secondary display text (e.g., author name).
  final String? subtitle;

  /// Whether selecting this entry starts playback rather than opening children.
  final bool playable;

  /// Optional total audiobook duration in seconds.
  final double? durationSec;

  /// Optional artwork URI for cover display.
  final Uri? artUri;

  /// Optional HTTP headers required to fetch [artUri].
  final Map<String, String> artHeaders;

  /// Optional platform-specific metadata extras.
  final Map<String, Object?> extras;
}

/// Shared catalog interface backing Android Auto, Apple CarPlay, and voice
/// assistant media browsing and search.
abstract interface class MediaBrowseCatalog {
  /// Returns whether an active server session or profile is configured.
  Future<bool> hasActiveServer();

  /// Returns child entries under [parentMediaId].
  Future<List<MediaBrowseEntry>> getChildren(String parentMediaId);

  /// Looks up a single browse entry by [mediaId], or `null` if not found.
  Future<MediaBrowseEntry?> getItem(String mediaId);

  /// Searches cached audiobooks matching [query].
  Future<List<MediaBrowseEntry>> search(String query);
}
