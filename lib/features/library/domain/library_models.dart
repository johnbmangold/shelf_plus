import 'package:material_ui/material_ui.dart';

/// Supported sort orders in the Library browser.
enum BookSortOrder {
  /// Alphabetical by title (A–Z).
  titleAsc,

  /// Alphabetical by primary author (A–Z).
  authorAsc,

  /// Most recently added to Audiobookshelf first.
  addedDesc,

  /// Longest total duration first.
  durationDesc,
}

/// Supported progress filters in the Library browser.
enum BookFilterMode {
  /// Show every book regardless of progress.
  all,

  /// Show books with `0 < progress < 1` and not finished.
  inProgress,

  /// Show books marked finished.
  finished,

  /// Show unstarted books (`position == 0` and not finished).
  notStarted,
}

/// Domain representation of an Audiobookshelf library.
@immutable
class LibrarySummary {
  /// Creates a [LibrarySummary].
  const new({
    required this.id,
    required this.name,
    required this.mediaType,
    required this.icon,
    required this.displayOrder,
  });

  /// Library ID.
  final String id;

  /// Display name.
  final String name;

  /// Media type (`book` in v1).
  final String mediaType;

  /// Icon identifier.
  final String icon;

  /// Sort order.
  final int displayOrder;
}

/// Domain listening progress for an audiobook.
@immutable
class BookProgress {
  /// Creates a [BookProgress].
  const new({
    required this.positionSec,
    required this.durationSec,
    required this.progress,
    required this.isFinished,
    required this.hideFromContinueListening,
    required this.updatedAtMs,
  });

  /// Active listening position in seconds.
  final double positionSec;

  /// Book duration in seconds.
  final double durationSec;

  /// Completion fraction in `[0.0, 1.0]`.
  final double progress;

  /// Whether finished.
  final bool isFinished;

  /// Whether hidden from Continue Listening.
  final bool hideFromContinueListening;

  /// Latest update timestamp (UTC ms).
  final int updatedAtMs;

  /// Remaining seconds left in the audiobook.
  double get remainingSec =>
      (durationSec - positionSec).clamp(0, durationSec).toDouble();

  /// Whether the book is actively in progress.
  bool get isInProgress => !isFinished && positionSec > 0 && progress < 0.999;
}

/// Series reference associated with a book.
@immutable
class SeriesRef {
  /// Creates a [SeriesRef].
  const new({required this.id, required this.name, this.sequence});

  /// Series ID.
  final String id;

  /// Series name.
  final String name;

  /// Sequence string (e.g., `"1"` or `"2.5"`).
  final String? sequence;

  /// Numeric sort key parsed from [sequence], or `null` if non-numeric.
  double? get sequenceNumber =>
      sequence == null ? null : double.tryParse(sequence!.trim());
}

/// Lightweight audiobook model used in shelves, grids, and search results.
@immutable
class BookSummary {
  /// Creates a [BookSummary].
  const new({
    required this.id,
    required this.serverId,
    required this.libraryId,
    required this.title,
    required this.authorsDisplay,
    required this.authorNames,
    required this.narratorsDisplay,
    required this.narratorNames,
    required this.seriesRefs,
    required this.genres,
    required this.durationSec,
    required this.numChapters,
    required this.hasCover,
    required this.addedAtMs,
    this.mediaType = 'book',
    this.subtitle,
    this.seriesName,
    this.seriesSequence,
    this.description,
    this.publisher,
    this.publishedYear,
    this.progress,
    this.ebookIno,
    this.ebookFormat,
    this.ebookSizeBytes,
    this.ebookLocalPath,
    this.localCoverPath,
  });

  /// Library item ID.
  final String id;

  /// Server profile ID.
  final String serverId;

  /// Library ID.
  final String libraryId;

  /// Media type discriminator (`book` or `podcast`).
  final String mediaType;

  /// Whether this library item is a podcast show.
  bool get isPodcast => mediaType == 'podcast';

  /// Book title.
  final String title;

  /// Optional subtitle.
  final String? subtitle;

  /// Display-ready comma-separated authors.
  final String authorsDisplay;

  /// Individual author names.
  final List<String> authorNames;

  /// Display-ready comma-separated narrators.
  final String narratorsDisplay;

  /// Individual narrator names.
  final List<String> narratorNames;

  /// Primary series name.
  final String? seriesName;

  /// Primary series sequence.
  final String? seriesSequence;

  /// All series memberships.
  final List<SeriesRef> seriesRefs;

  /// Genres list.
  final List<String> genres;

  /// Optional synopsis.
  final String? description;

  /// Optional publisher.
  final String? publisher;

  /// Optional published year.
  final String? publishedYear;

  /// Total audio duration in seconds.
  final double durationSec;

  /// Chapter count.
  final int numChapters;

  /// Whether a cover exists on the server.
  final bool hasCover;

  /// Added timestamp (ms).
  final int addedAtMs;

  /// Optional listening progress.
  final BookProgress? progress;

  /// Optional companion e-book file `ino`.
  final String? ebookIno;

  /// Optional companion e-book format (`epub`, `pdf`).
  final String? ebookFormat;

  /// Optional companion e-book size in bytes.
  final int? ebookSizeBytes;

  /// Optional local cached path for the companion e-book.
  final String? ebookLocalPath;

  /// Optional local cover image path for standalone local device items.
  final String? localCoverPath;

  /// Whether this item has a companion e-book available to read.
  bool get hasEbook =>
      (ebookIno != null && ebookIno!.isNotEmpty) ||
      (ebookFormat != null && ebookFormat!.isNotEmpty);

  /// Remaining seconds left.
  double get remainingSec => progress?.remainingSec ?? durationSec;

  /// Completion fraction `[0.0, 1.0]`.
  double get completionRatio {
    if (progress == null) return 0;
    if (progress!.isFinished) return 1;
    if (progress!.progress > 0) return progress!.progress.clamp(0, 1);
    if (durationSec <= 0) return 0;
    return (progress!.positionSec / durationSec).clamp(0, 1);
  }
}

/// Chapter metadata for an audiobook.
@immutable
class ChapterInfo {
  /// Creates a [ChapterInfo].
  const new({
    required this.index,
    required this.title,
    required this.startSec,
    required this.endSec,
  });

  /// Zero-based chapter index.
  final int index;

  /// Chapter title.
  final String title;

  /// Start offset in seconds.
  final double startSec;

  /// End offset in seconds.
  final double endSec;

  /// Chapter duration in seconds.
  double get durationSec => (endSec - startSec).clamp(0, double.infinity);
}

/// User bookmark entry for an audiobook.
@immutable
class BookmarkEntry {
  /// Creates a [BookmarkEntry].
  const new({
    required this.timeSec,
    required this.title,
    required this.createdAtMs,
    this.note,
  });

  /// Timestamp in seconds.
  final double timeSec;

  /// Bookmark title.
  final String title;

  /// Optional extended note.
  final String? note;

  /// Creation timestamp (ms).
  final int createdAtMs;
}

/// Expanded audiobook detail combining summary, chapters, and bookmarks.
@immutable
class BookDetail {
  /// Creates a [BookDetail].
  const new({
    required this.book,
    required this.chapters,
    required this.bookmarks,
  });

  /// Core book summary and metadata.
  final BookSummary book;

  /// Ordered chapters.
  final List<ChapterInfo> chapters;

  /// Ordered bookmarks.
  final List<BookmarkEntry> bookmarks;
}

/// Aggregated series group for the Library Series browser.
@immutable
class SeriesGroup {
  /// Creates a [SeriesGroup].
  const new({required this.name, required this.books});

  /// Series name.
  final String name;

  /// Books ordered by series sequence then title.
  final List<BookSummary> books;
}

/// Aggregated author group for the Library Authors browser.
@immutable
class AuthorGroup {
  /// Creates an [AuthorGroup].
  const new({required this.name, required this.books});

  /// Author name.
  final String name;

  /// Books by this author ordered by title.
  final List<BookSummary> books;
}

/// Domain collection for the Library Collections browser.
@immutable
class BookCollection {
  /// Creates a [BookCollection].
  const new({
    required this.id,
    required this.libraryId,
    required this.name,
    required this.books,
    this.description,
  });

  /// Collection ID.
  final String id;

  /// Library ID.
  final String libraryId;

  /// Collection name.
  final String name;

  /// Optional collection description.
  final String? description;

  /// Books belonging to this collection that are present in local cache.
  final List<BookSummary> books;
}

/// Pure helper for cleaning audiobook HTML/plain descriptions while preserving
/// paragraph breaks for readable display.
abstract final class DescriptionFormatter {
  static final RegExp _doubleBrRegex = RegExp(
    r'(?:<br\s*/?>\s*){2,}',
    caseSensitive: false,
  );
  static final RegExp _singleBrRegex = RegExp(
    r'<br\s*/?>',
    caseSensitive: false,
  );
  static final RegExp _blockEndRegex = RegExp(
    r'</(?:p|div|h[1-6]|blockquote|ul|ol)\s*>',
    caseSensitive: false,
  );
  static final RegExp _listItemRegex = RegExp(
    '<li[^>]*>',
    caseSensitive: false,
  );
  static final RegExp _anyTagRegex = RegExp('<[^>]+>');
  static final RegExp _numericEntityRegex = RegExp('&#(x?[0-9a-fA-F]+);');
  static final RegExp _horizontalSpacesRegex = RegExp(r'[ \t]+');
  static final RegExp _excessiveNewlinesRegex = RegExp(r'\n{3,}');

  /// Cleans [raw] HTML or plain text into readable paragraphs separated by
  /// double newlines.
  static String format(String raw) {
    if (raw.isEmpty) return '';

    var text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    if (text.contains('<')) {
      text = text
          .replaceAll(_doubleBrRegex, '\n\n')
          .replaceAll(_blockEndRegex, '\n\n')
          .replaceAll(_listItemRegex, '\n• ')
          .replaceAll(_singleBrRegex, '\n')
          .replaceAll(_anyTagRegex, '');
    }

    if (text.contains('&')) {
      text = _decodeEntities(text);
    }

    final lines = text
        .split('\n')
        .map((line) => line.replaceAll(_horizontalSpacesRegex, ' ').trim())
        .toList(growable: false);

    return lines.join('\n').replaceAll(_excessiveNewlinesRegex, '\n\n').trim();
  }

  static String _decodeEntities(String input) {
    const named = <String, String>{
      '&nbsp;': ' ',
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&apos;': "'",
      '&mdash;': '—',
      '&ndash;': '–',
      '&hellip;': '…',
      '&rsquo;': '’',
      '&lsquo;': '‘',
      '&rdquo;': '”',
      '&ldquo;': '“',
    };
    var out = input;
    for (final entry in named.entries) {
      if (out.contains(entry.key)) {
        out = out.replaceAll(entry.key, entry.value);
      }
    }
    return out.replaceAllMapped(_numericEntityRegex, (match) {
      final token = match.group(1)!;
      final codePoint = token.startsWith('x') || token.startsWith('X')
          ? int.tryParse(token.substring(1), radix: 16)
          : int.tryParse(token);
      if (codePoint == null || codePoint <= 0 || codePoint > 0x10FFFF) {
        return match.group(0)!;
      }
      return String.fromCharCode(codePoint);
    });
  }
}

/// Pure formatting helpers for audiobook durations and chapter timestamps.
abstract final class DurationFormatter {
  /// Formats [seconds] compactly (for example, `"4h 12m"` or `"38m"`).
  static String formatShort(double seconds) {
    final totalMinutes = (seconds / 60).round().clamp(0, 999999);
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0 && minutes > 0) return '${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h';
    if (minutes > 0) return '${minutes}m';
    return '< 1m';
  }

  /// Formats [seconds] as a tabular timestamp (`HH:MM:SS` or `MM:SS`).
  static String formatTimestamp(double seconds) {
    final total = seconds.floor().clamp(0, 359999);
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final secs = total % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }
}

/// Pure grouping, sorting, and filtering helpers for [BookSummary] lists.
abstract final class LibraryCatalogHelpers {
  /// Filters and sorts [books] according to [filter] and [sort].
  static List<BookSummary> applyFilterAndSort(
    List<BookSummary> books, {
    required BookFilterMode filter,
    required BookSortOrder sort,
  }) {
    final filtered =
        books
            .where((book) {
              final p = book.progress;
              return switch (filter) {
                BookFilterMode.all => true,
                BookFilterMode.inProgress => p != null && p.isInProgress,
                BookFilterMode.finished => p != null && p.isFinished,
                BookFilterMode.notStarted =>
                  p == null || (!p.isFinished && p.positionSec <= 0),
              };
            })
            .toList(growable: true)
          ..sort((a, b) {
            return switch (sort) {
              BookSortOrder.titleAsc => a.title.toLowerCase().compareTo(
                b.title.toLowerCase(),
              ),
              BookSortOrder.authorAsc =>
                a.authorsDisplay.toLowerCase().compareTo(
                  b.authorsDisplay.toLowerCase(),
                ),
              BookSortOrder.addedDesc => b.addedAtMs.compareTo(a.addedAtMs),
              BookSortOrder.durationDesc => b.durationSec.compareTo(
                a.durationSec,
              ),
            };
          });

    return List<BookSummary>.unmodifiable(filtered);
  }

  /// Groups [books] into sorted [SeriesGroup]s ordered by series sequence.
  static List<SeriesGroup> groupBySeries(List<BookSummary> books) {
    final map = <String, List<BookSummary>>{};
    for (final book in books) {
      final refs = book.seriesRefs;
      if (refs.isNotEmpty) {
        for (final ref in refs) {
          if (ref.name.isEmpty) continue;
          map.putIfAbsent(ref.name, () => <BookSummary>[]).add(book);
        }
      } else if (book.seriesName != null && book.seriesName!.isNotEmpty) {
        map.putIfAbsent(book.seriesName!, () => <BookSummary>[]).add(book);
      }
    }

    final groups = <SeriesGroup>[];
    final sortedNames = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    for (final name in sortedNames) {
      final list = map[name]!
        ..sort((a, b) {
          final seqA = _sequenceForSeries(a, name);
          final seqB = _sequenceForSeries(b, name);
          if (seqA != null && seqB != null) {
            final cmp = seqA.compareTo(seqB);
            if (cmp != 0) return cmp;
          } else if (seqA != null) {
            return -1;
          } else if (seqB != null) {
            return 1;
          }
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      groups.add(
        SeriesGroup(name: name, books: List<BookSummary>.unmodifiable(list)),
      );
    }
    return List<SeriesGroup>.unmodifiable(groups);
  }

  /// Groups [books] into sorted [AuthorGroup]s.
  static List<AuthorGroup> groupByAuthor(List<BookSummary> books) {
    final map = <String, List<BookSummary>>{};
    for (final book in books) {
      if (book.authorNames.isEmpty) continue;
      for (final author in book.authorNames) {
        if (author.isEmpty) continue;
        map.putIfAbsent(author, () => <BookSummary>[]).add(book);
      }
    }

    final sortedAuthors = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return List<AuthorGroup>.unmodifiable(<AuthorGroup>[
      for (final author in sortedAuthors)
        AuthorGroup(
          name: author,
          books: List<BookSummary>.unmodifiable(
            map[author]!..sort(
              (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            ),
          ),
        ),
    ]);
  }

  /// Groups [books] into sorted [NarratorGroup]s.
  static List<NarratorGroup> groupByNarrator(List<BookSummary> books) {
    final map = <String, List<BookSummary>>{};
    for (final book in books) {
      if (book.narratorNames.isEmpty) continue;
      for (final narrator in book.narratorNames) {
        if (narrator.isEmpty) continue;
        map.putIfAbsent(narrator, () => <BookSummary>[]).add(book);
      }
    }

    final sortedNarrators = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return List<NarratorGroup>.unmodifiable(<NarratorGroup>[
      for (final narrator in sortedNarrators)
        NarratorGroup(
          name: narrator,
          books: List<BookSummary>.unmodifiable(
            map[narrator]!..sort(
              (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            ),
          ),
        ),
    ]);
  }

  /// Groups [books] into [GenreGroup]s ordered by book count descending then
  /// alphabetically by genre name.
  static List<GenreGroup> groupByGenre(List<BookSummary> books) {
    final map = <String, List<BookSummary>>{};
    final displayNames = <String, String>{};
    for (final book in books) {
      if (book.genres.isEmpty) continue;
      final seenForBook = <String>{};
      for (final raw in book.genres) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty) continue;
        final key = trimmed.toLowerCase();
        if (!seenForBook.add(key)) continue;
        displayNames.putIfAbsent(key, () => trimmed);
        map.putIfAbsent(key, () => <BookSummary>[]).add(book);
      }
    }

    final groups =
        <GenreGroup>[
          for (final entry in map.entries)
            GenreGroup(
              name: displayNames[entry.key]!,
              books: List<BookSummary>.unmodifiable(
                entry.value..sort(
                  (a, b) =>
                      a.title.toLowerCase().compareTo(b.title.toLowerCase()),
                ),
              ),
            ),
        ]..sort((a, b) {
          final countCmp = b.books.length.compareTo(a.books.length);
          if (countCmp != 0) return countCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

    return List<GenreGroup>.unmodifiable(groups);
  }

  /// Groups [books] into [SeriesGroup]s ordered by most recent listening
  /// activity, falling back to most recently added book, then name.
  static List<SeriesGroup> groupBySeriesByRecency(List<BookSummary> books) {
    final groups = groupBySeries(books).toList(growable: true)
      ..sort((a, b) {
        final progressCmp = _latestProgressMs(b.books)
            .compareTo(_latestProgressMs(a.books));
        if (progressCmp != 0) return progressCmp;
        final addedCmp = _latestAddedMs(b.books)
            .compareTo(_latestAddedMs(a.books));
        if (addedCmp != 0) return addedCmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return List<SeriesGroup>.unmodifiable(groups);
  }

  /// Groups [books] into [AuthorGroup]s ordered by most recent listening
  /// activity, then book count descending, then most recently added, then name.
  static List<AuthorGroup> groupByAuthorByActivity(List<BookSummary> books) {
    final groups = groupByAuthor(books).toList(growable: true)
      ..sort((a, b) {
        final progressCmp = _latestProgressMs(b.books)
            .compareTo(_latestProgressMs(a.books));
        if (progressCmp != 0) return progressCmp;
        final countCmp = b.books.length.compareTo(a.books.length);
        if (countCmp != 0) return countCmp;
        final addedCmp = _latestAddedMs(b.books)
            .compareTo(_latestAddedMs(a.books));
        if (addedCmp != 0) return addedCmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return List<AuthorGroup>.unmodifiable(groups);
  }

  static int _latestProgressMs(List<BookSummary> books) {
    var latest = 0;
    for (final book in books) {
      final updated = book.progress?.updatedAtMs ?? 0;
      if (updated > latest) latest = updated;
    }
    return latest;
  }

  static int _latestAddedMs(List<BookSummary> books) {
    var latest = 0;
    for (final book in books) {
      if (book.addedAtMs > latest) latest = book.addedAtMs;
    }
    return latest;
  }

  /// Resolves the next unfinished book after [current] in its primary series,
  /// ordered by numeric sequence then title. Returns `null` if [current] is
  /// not part of a series or has no subsequent unfinished entry.
  static BookSummary? findNextInSeries(
    BookSummary current,
    List<BookSummary> libraryBooks,
  ) {
    final seriesName = current.seriesRefs.isNotEmpty
        ? current.seriesRefs.first.name
        : current.seriesName;
    if (seriesName == null || seriesName.isEmpty) return null;

    final groups = groupBySeries(libraryBooks);
    SeriesGroup? matching;
    for (final group in groups) {
      if (group.name == seriesName) {
        matching = group;
        break;
      }
    }
    if (matching == null) return null;

    final idx = matching.books.indexWhere((b) => b.id == current.id);
    if (idx < 0) return null;

    for (var i = idx + 1; i < matching.books.length; i++) {
      final candidate = matching.books[i];
      if (!(candidate.progress?.isFinished ?? false)) {
        return candidate;
      }
    }
    return null;
  }

  static double? _sequenceForSeries(BookSummary book, String seriesName) {
    for (final ref in book.seriesRefs) {
      if (ref.name == seriesName) return ref.sequenceNumber;
    }
    if (book.seriesName == seriesName && book.seriesSequence != null) {
      return double.tryParse(book.seriesSequence!.trim());
    }
    return null;
  }
}

/// Aggregated genre group derived from cached books.
@immutable
class GenreGroup {
  /// Creates a [GenreGroup].
  const new({required this.name, required this.books});

  /// Genre display name.
  final String name;

  /// Books tagged with [name], sorted alphabetically by title.
  final List<BookSummary> books;
}

/// Grouped audiobook narrator derived from cached books.
@immutable
class NarratorGroup {
  /// Creates a [NarratorGroup].
  const new({required this.name, required this.books});

  /// Narrator display name.
  final String name;

  /// Books narrated by [name], sorted alphabetically by title.
  final List<BookSummary> books;
}

/// User-owned Audiobookshelf playlist hydrated with cached books.
@immutable
class BookPlaylist {
  /// Creates a [BookPlaylist].
  const new({
    required this.id,
    required this.libraryId,
    required this.name,
    required this.books,
    this.description,
  });

  /// Playlist ID.
  final String id;

  /// Owning library ID.
  final String libraryId;

  /// Playlist name.
  final String name;

  /// Optional description.
  final String? description;

  /// Ordered books in this playlist.
  final List<BookSummary> books;
}
