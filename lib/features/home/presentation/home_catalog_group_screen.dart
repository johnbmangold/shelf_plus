import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Category type for [HomeCatalogGroupScreen].
enum CatalogGroupKind {
  /// Books belonging to a specific series, ordered by sequence.
  series,

  /// Books written by a specific author.
  author,

  /// Books tagged with a specific genre.
  genre,
}

/// Parses a route segment [raw] into a [CatalogGroupKind].
CatalogGroupKind parseCatalogGroupKind(String raw) {
  return switch (raw) {
    'series' => CatalogGroupKind.series,
    'author' => CatalogGroupKind.author,
    'genre' => CatalogGroupKind.genre,
    _ => CatalogGroupKind.series,
  };
}

/// Drill-down screen displaying all cached books matching a series, author,
/// or genre selected from the Home tab.
class HomeCatalogGroupScreen extends StatefulWidget {
  /// Creates a [HomeCatalogGroupScreen].
  const new({
    required this.kind,
    required this.groupName,
    required this.libraryRepository,
    required this.authController,
    required this.loadImageHeaders,
    required this.bookDetailRouteBuilder,
    this.podcastDetailRouteBuilder,
    this.enableNetworkImages = true,
    super.key,
  });

  /// Which grouping axis this screen represents.
  final CatalogGroupKind kind;

  /// Display name of the selected series, author, or genre.
  final String groupName;

  /// Library repository supplying reactive cached books.
  final LibraryRepository libraryRepository;

  /// Active auth controller providing the server session.
  final AuthController authController;

  /// Callback returning authenticated cover image headers.
  final Future<Map<String, String>> Function() loadImageHeaders;

  /// Builds the route path for opening a book detail page.
  final String Function(String itemId) bookDetailRouteBuilder;

  /// Builds the route path for opening a podcast detail page.
  final String Function(String itemId)? podcastDetailRouteBuilder;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  @override
  State<HomeCatalogGroupScreen> createState() => _HomeCatalogGroupScreenState();
}

class _HomeCatalogGroupScreenState extends State<HomeCatalogGroupScreen> {
  StreamSubscription<List<BookSummary>>? _booksSub;
  List<BookSummary> _books = const <BookSummary>[];
  Map<String, String> _imageHeaders = const <String, String>{};
  String? _boundServerId;

  @override
  void initState() {
    super.initState();
    widget.authController.addListener(_syncSession);
    _syncSession();
  }

  @override
  void dispose() {
    widget.authController.removeListener(_syncSession);
    unawaited(_booksSub?.cancel());
    super.dispose();
  }

  void _syncSession() {
    final session = widget.authController.session;
    if (session?.serverId == _boundServerId) return;

    unawaited(_booksSub?.cancel());
    _booksSub = null;
    _boundServerId = session?.serverId;

    if (session != null) {
      unawaited(_loadHeaders());
      _booksSub = widget.libraryRepository.watchBooks(session.serverId).listen((
        allBooks,
      ) {
        if (!mounted) return;
        setState(() {
          _books = _filterBooks(allBooks);
        });
      });
    } else if (mounted) {
      setState(() {
        _books = const <BookSummary>[];
      });
    }
  }

  Future<void> _loadHeaders() async {
    final headers = await widget.loadImageHeaders();
    if (!mounted) return;
    setState(() {
      _imageHeaders = headers;
    });
  }

  List<BookSummary> _filterBooks(List<BookSummary> allBooks) {
    final target = widget.groupName.trim().toLowerCase();
    switch (widget.kind) {
      case CatalogGroupKind.series:
        for (final group in LibraryCatalogHelpers.groupBySeries(allBooks)) {
          if (group.name.trim().toLowerCase() == target) {
            return group.books;
          }
        }
        return const <BookSummary>[];
      case CatalogGroupKind.author:
        for (final group in LibraryCatalogHelpers.groupByAuthor(allBooks)) {
          if (group.name.trim().toLowerCase() == target) {
            return group.books;
          }
        }
        return const <BookSummary>[];
      case CatalogGroupKind.genre:
        for (final group in LibraryCatalogHelpers.groupByGenre(allBooks)) {
          if (group.name.trim().toLowerCase() == target) {
            return group.books;
          }
        }
        return const <BookSummary>[];
    }
  }

  String? _coverUrlFor(BookSummary book) {
    final session = widget.authController.session;
    if (session == null || !book.hasCover) return null;
    return AbsApiClient.buildCoverUrl(
      baseUrl: session.baseUrl,
      itemId: book.id,
    );
  }

  String? _seriesSequenceLabel(BookSummary book) {
    if (widget.kind != CatalogGroupKind.series) return null;
    final target = widget.groupName.trim().toLowerCase();
    for (final ref in book.seriesRefs) {
      if (ref.name.trim().toLowerCase() == target &&
          ref.sequence != null &&
          ref.sequence!.trim().isNotEmpty) {
        return '#${ref.sequence!.trim()}';
      }
    }
    if (book.seriesName?.trim().toLowerCase() == target &&
        book.seriesSequence != null &&
        book.seriesSequence!.trim().isNotEmpty) {
      return '#${book.seriesSequence!.trim()}';
    }
    return null;
  }

  void _openBook(BuildContext context, BookSummary book) {
    final builder = book.isPodcast
        ? (widget.podcastDetailRouteBuilder ?? widget.bookDetailRouteBuilder)
        : widget.bookDetailRouteBuilder;
    unawaited(context.push(builder(book.id)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return Scaffold(
      appBar: AppBar(title: Text(widget.groupName)),
      body: AdaptiveCenteredBody(
        maxWidth: 1080,
        child: _books.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.libraryNoMatches,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: _books.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final book = _books[index];
                  return _CatalogGroupBookTile(
                    book: book,
                    sequenceLabel: _seriesSequenceLabel(book),
                    coverUrl: _coverUrlFor(book),
                    headers: _imageHeaders,
                    enableNetworkImages: widget.enableNetworkImages,
                    onTap: () => _openBook(context, book),
                  );
                },
              ),
      ),
    );
  }
}

class _CatalogGroupBookTile extends StatelessWidget {
  const new({
    required this.book,
    required this.sequenceLabel,
    required this.coverUrl,
    required this.headers,
    required this.enableNetworkImages,
    required this.onTap,
  });

  final BookSummary book;
  final String? sequenceLabel;
  final String? coverUrl;
  final Map<String, String> headers;
  final bool enableNetworkImages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final progress = book.progress;
    final isInProgress = progress != null && progress.isInProgress;
    final isFinished = progress?.isFinished ?? false;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('catalog_group_book_${book.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              BookCoverImage(
                title: book.title,
                size: 64,
                borderRadius: 10,
                coverUrl: coverUrl,
                localCoverPath: book.localCoverPath,
                headers: headers,
                enableNetworkImage: enableNetworkImages,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (sequenceLabel != null) ...<Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              sequenceLabel!,
                              style: AppTheme.tabularFigureStyle(
                                theme.textTheme.labelSmall!.copyWith(
                                  color: theme.colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            book.title,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (book.authorsDisplay.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        book.authorsDisplay,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    if (isInProgress) ...<Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: book.completionRatio,
                          minHeight: 4,
                          backgroundColor: tokens.progressTrack,
                          color: tokens.progressFill,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.bookTimeLeft(
                          DurationFormatter.formatShort(book.remainingSec),
                        ),
                        style: AppTheme.tabularFigureStyle(
                          theme.textTheme.labelSmall!.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                        ),
                      ),
                    ] else if (isFinished)
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.check_circle_outline,
                            size: 14,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.bookFinished,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        DurationFormatter.formatShort(book.durationSec),
                        style: AppTheme.tabularFigureStyle(
                          theme.textTheme.labelSmall!.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: tokens.subtleMetaText),
            ],
          ),
        ),
      ),
    );
  }
}
