import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/home/presentation/home_catalog_group_screen.dart';
import 'package:shelf_plus/features/home/presentation/home_view_model.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Home tab displaying Continue Listening hero, In Progress, Recently Added,
/// Downloaded, Recent Series, Browse by Genre, and Authors shelves backed by
/// the offline-first Drift cache.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const new({
    required this.libraryRepository,
    required this.authController,
    required this.loadImageHeaders,
    required this.logger,
    required this.bookDetailRouteBuilder,
    this.downloadController,
    this.podcastDetailRouteBuilder,
    this.catalogGroupRouteBuilder,
    this.downloadsRoute,
    this.statsRoute,
    this.enableNetworkImages = true,
    this.autoSync = true,
    super.key,
  });

  /// Library repository supplying cached shelves and server sync.
  final LibraryRepository libraryRepository;

  /// Auth controller providing the active server session.
  final AuthController authController;

  /// Optional download controller supplying completed offline books.
  final DownloadController? downloadController;

  /// Callback loading authenticated image headers.
  final Future<Map<String, String>> Function() loadImageHeaders;

  /// Application logger.
  final AppLogger logger;

  /// Builds the route path for opening a book detail page.
  final String Function(String itemId) bookDetailRouteBuilder;

  /// Builds the route path for opening a podcast detail page.
  final String Function(String itemId)? podcastDetailRouteBuilder;

  /// Builds the route path for opening a series, author, or genre group page.
  final String Function(CatalogGroupKind kind, String name)?
  catalogGroupRouteBuilder;

  /// Optional route path for switching to the Downloads tab.
  final String? downloadsRoute;

  /// Optional route path for opening the listening stats dashboard.
  final String? statsRoute;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  /// Whether [HomeViewModel.start] should sync automatically on mount.
  final bool autoSync;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeViewModel? _viewModel;
  String? _boundServerId;

  @override
  void initState() {
    super.initState();
    widget.authController.addListener(_syncSessionBinding);
    _syncSessionBinding();
  }

  @override
  void dispose() {
    widget.authController.removeListener(_syncSessionBinding);
    _viewModel?.dispose();
    super.dispose();
  }

  void _syncSessionBinding() {
    final session = widget.authController.session;
    if (session?.serverId == _boundServerId) return;

    _viewModel?.dispose();
    _viewModel = null;
    _boundServerId = session?.serverId;

    if (session != null) {
      _viewModel = HomeViewModel(
        libraryRepository: widget.libraryRepository,
        session: session,
        loadImageHeaders: widget.loadImageHeaders,
        logger: widget.logger,
        downloadController: widget.downloadController,
      )..start(autoSync: widget.autoSync);
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _viewModel;

    if (vm == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.navHome)));
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.navHome),
            actions: <Widget>[
              if (widget.statsRoute != null)
                IconButton(
                  key: const Key('home_stats_button'),
                  tooltip: l10n.statsTitle,
                  onPressed: () => unawaited(context.push(widget.statsRoute!)),
                  icon: const Icon(Icons.bar_chart_rounded),
                ),
              IconButton(
                key: const Key('home_sync_button'),
                tooltip: l10n.homeSyncTooltip,
                onPressed: vm.isSyncing ? null : () => unawaited(vm.refresh()),
                icon: vm.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: vm.refresh,
            child: vm.isEmpty
                ? _HomeEmptyState(isSyncing: vm.isSyncing)
                : AdaptiveCenteredBody(
                    maxWidth: 1080,
                    child: _HomeContent(
                      viewModel: vm,
                      enableNetworkImages: widget.enableNetworkImages,
                      onOpenBook: (id) {
                        final isPod = vm.isPodcast(id);
                        final builder = isPod
                            ? (widget.podcastDetailRouteBuilder ??
                                  widget.bookDetailRouteBuilder)
                            : widget.bookDetailRouteBuilder;
                        unawaited(context.push(builder(id)));
                      },
                      onOpenGroup: widget.catalogGroupRouteBuilder == null
                          ? null
                          : (kind, name) => unawaited(
                              context.push(
                                widget.catalogGroupRouteBuilder!(kind, name),
                              ),
                            ),
                      onSeeAllDownloads: widget.downloadsRoute == null
                          ? null
                          : () => context.go(widget.downloadsRoute!),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _HomeEmptyState extends StatelessWidget {
  const new({required this.isSyncing});

  final bool isSyncing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: <Widget>[
        const SizedBox(height: 64),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (isSyncing)
                  const CircularProgressIndicator()
                else
                  Icon(
                    Icons.auto_stories_outlined,
                    size: 40,
                    color: theme.colorScheme.primary,
                  ),
                const SizedBox(height: 16),
                Text(
                  l10n.homeEmptyTitle,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.homeEmptySubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: tokens.subtleMetaText,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HomeContent extends StatelessWidget {
  const new({
    required this.viewModel,
    required this.enableNetworkImages,
    required this.onOpenBook,
    this.onOpenGroup,
    this.onSeeAllDownloads,
  });

  final HomeViewModel viewModel;
  final bool enableNetworkImages;
  final void Function(String itemId) onOpenBook;
  final void Function(CatalogGroupKind kind, String name)? onOpenGroup;
  final VoidCallback? onSeeAllDownloads;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final hero = viewModel.heroContinueBook;
    final secondaryInProgress = viewModel.inProgressBooks.skip(1).toList();
    final recent = viewModel.recentlyAddedBooks;
    final downloaded = viewModel.downloadedBooks;
    final series = viewModel.recentSeries;
    final genres = viewModel.topGenres;
    final authors = viewModel.featuredAuthors;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (viewModel.hasSyncError) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.cloud_off_outlined,
                  size: 18,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.homeOfflineBanner,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (hero != null) ...<Widget>[
          _SectionHeader(title: l10n.homeContinueListening),
          const SizedBox(height: 10),
          _HeroContinueCard(
            book: hero,
            coverUrl: viewModel.coverUrlFor(hero),
            headers: viewModel.imageHeaders,
            enableNetworkImages: enableNetworkImages,
            onTap: () => onOpenBook(hero.id),
          ),
          const SizedBox(height: 24),
        ],
        if (secondaryInProgress.isNotEmpty) ...<Widget>[
          _SectionHeader(title: l10n.homeInProgress),
          const SizedBox(height: 10),
          _HorizontalBookShelf(
            books: secondaryInProgress,
            viewModel: viewModel,
            enableNetworkImages: enableNetworkImages,
            onOpenBook: onOpenBook,
          ),
          const SizedBox(height: 24),
        ],
        if (recent.isNotEmpty) ...<Widget>[
          _SectionHeader(title: l10n.homeRecentlyAdded),
          const SizedBox(height: 10),
          _HorizontalBookShelf(
            books: recent,
            viewModel: viewModel,
            enableNetworkImages: enableNetworkImages,
            onOpenBook: onOpenBook,
            subtleMetaColor: tokens.subtleMetaText,
          ),
          const SizedBox(height: 24),
        ],
        if (downloaded.isNotEmpty) ...<Widget>[
          _SectionHeader(
            title: l10n.homeDownloaded,
            actionLabel: onSeeAllDownloads == null ? null : l10n.homeSeeAll,
            actionKey: const Key('home_downloaded_see_all'),
            onAction: onSeeAllDownloads,
          ),
          const SizedBox(height: 10),
          _HorizontalBookShelf(
            books: downloaded,
            viewModel: viewModel,
            enableNetworkImages: enableNetworkImages,
            onOpenBook: onOpenBook,
            keyPrefix: 'home_downloaded_book_',
            showOfflineBadge: true,
            subtleMetaColor: tokens.subtleMetaText,
          ),
          const SizedBox(height: 24),
        ],
        if (series.isNotEmpty) ...<Widget>[
          _SectionHeader(title: l10n.homeRecentSeries),
          const SizedBox(height: 10),
          _SeriesShelf(
            seriesList: series,
            viewModel: viewModel,
            enableNetworkImages: enableNetworkImages,
            onTapSeries: (group) {
              if (onOpenGroup != null) {
                onOpenGroup!(CatalogGroupKind.series, group.name);
              } else if (group.books.isNotEmpty) {
                onOpenBook(group.books.first.id);
              }
            },
          ),
          const SizedBox(height: 24),
        ],
        if (genres.isNotEmpty) ...<Widget>[
          _SectionHeader(title: l10n.homeGenres),
          const SizedBox(height: 10),
          _GenreChipRow(
            genres: genres,
            onTapGenre: (group) {
              if (onOpenGroup != null) {
                onOpenGroup!(CatalogGroupKind.genre, group.name);
              } else if (group.books.isNotEmpty) {
                onOpenBook(group.books.first.id);
              }
            },
          ),
          const SizedBox(height: 24),
        ],
        if (authors.isNotEmpty) ...<Widget>[
          _SectionHeader(title: l10n.homeAuthors),
          const SizedBox(height: 10),
          _AuthorShelf(
            authors: authors,
            viewModel: viewModel,
            enableNetworkImages: enableNetworkImages,
            onTapAuthor: (group) {
              if (onOpenGroup != null) {
                onOpenGroup!(CatalogGroupKind.author, group.name);
              } else if (group.books.isNotEmpty) {
                onOpenBook(group.books.first.id);
              }
            },
          ),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const new({
    required this.title,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
        if (actionLabel != null && onAction != null)
          TextButton(
            key: actionKey,
            onPressed: onAction,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _HeroContinueCard extends StatelessWidget {
  const new({
    required this.book,
    required this.coverUrl,
    required this.headers,
    required this.enableNetworkImages,
    required this.onTap,
  });

  final BookSummary book;
  final String? coverUrl;
  final Map<String, String> headers;
  final bool enableNetworkImages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final remaining = DurationFormatter.formatShort(book.remainingSec);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('home_hero_book_${book.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              BookCoverImage(
                title: book.title,
                size: 96,
                coverUrl: coverUrl,
                localCoverPath: book.localCoverPath,
                headers: headers,
                enableNetworkImage: enableNetworkImages,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      book.title,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (book.authorsDisplay.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        book.authorsDisplay,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: book.completionRatio,
                        minHeight: 6,
                        backgroundColor: tokens.progressTrack,
                        color: tokens.progressFill,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.bookTimeLeft(remaining),
                      style: AppTheme.tabularFigureStyle(
                        theme.textTheme.labelMedium!.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HorizontalBookShelf extends StatelessWidget {
  const new({
    required this.books,
    required this.viewModel,
    required this.enableNetworkImages,
    required this.onOpenBook,
    this.keyPrefix = 'home_shelf_book_',
    this.showOfflineBadge = false,
    this.subtleMetaColor,
  });

  final List<BookSummary> books;
  final HomeViewModel viewModel;
  final bool enableNetworkImages;
  final void Function(String itemId) onOpenBook;
  final String keyPrefix;
  final bool showOfflineBadge;
  final Color? subtleMetaColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5);
    final shelfHeight = 136 + (68 * textScale);

    return SizedBox(
      height: shelfHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: books.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final book = books[index];
          return SizedBox(
            width: 128,
            child: InkWell(
              key: Key('$keyPrefix${book.id}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => onOpenBook(book.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Stack(
                    children: <Widget>[
                      BookCoverImage(
                        title: book.title,
                        size: 128,
                        coverUrl: viewModel.coverUrlFor(book),
                        localCoverPath: book.localCoverPath,
                        headers: viewModel.imageHeaders,
                        enableNetworkImage: enableNetworkImages,
                      ),
                      if (showOfflineBadge)
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface.withValues(
                                alpha: 0.92,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(color: tokens.hairlineBorder),
                            ),
                            child: Icon(
                              Icons.download_done_rounded,
                              size: 14,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    book.title,
                    style: theme.textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (book.authorsDisplay.isNotEmpty)
                    Text(
                      book.authorsDisplay,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: subtleMetaColor ?? tokens.subtleMetaText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SeriesShelf extends StatelessWidget {
  const new({
    required this.seriesList,
    required this.viewModel,
    required this.enableNetworkImages,
    required this.onTapSeries,
  });

  final List<SeriesGroup> seriesList;
  final HomeViewModel viewModel;
  final bool enableNetworkImages;
  final void Function(SeriesGroup group) onTapSeries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5);
    final shelfHeight = 136 + (64 * textScale);

    return SizedBox(
      height: shelfHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: seriesList.length,
        separatorBuilder: (context, index) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final series = seriesList[index];
          final previewBooks = series.books.take(3).toList();
          return SizedBox(
            width: 148,
            child: InkWell(
              key: Key('home_series_${series.name}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => onTapSeries(series),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _StackedSeriesCover(
                    books: previewBooks,
                    viewModel: viewModel,
                    enableNetworkImages: enableNetworkImages,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    series.name,
                    style: theme.textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    l10n.libraryBookCount(series.books.length),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StackedSeriesCover extends StatelessWidget {
  const new({
    required this.books,
    required this.viewModel,
    required this.enableNetworkImages,
  });

  final List<BookSummary> books;
  final HomeViewModel viewModel;
  final bool enableNetworkImages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      height: 128,
      child: Stack(
        children: <Widget>[
          if (books.length >= 3)
            Positioned(
              left: 36,
              top: 8,
              child: Opacity(
                opacity: 0.72,
                child: BookCoverImage(
                  title: books[2].title,
                  size: 112,
                  borderRadius: 10,
                  coverUrl: viewModel.coverUrlFor(books[2]),
                  localCoverPath: books[2].localCoverPath,
                  headers: viewModel.imageHeaders,
                  enableNetworkImage: enableNetworkImages,
                ),
              ),
            ),
          if (books.length >= 2)
            Positioned(
              left: 18,
              top: 4,
              child: Opacity(
                opacity: 0.88,
                child: BookCoverImage(
                  title: books[1].title,
                  size: 120,
                  borderRadius: 11,
                  coverUrl: viewModel.coverUrlFor(books[1]),
                  localCoverPath: books[1].localCoverPath,
                  headers: viewModel.imageHeaders,
                  enableNetworkImage: enableNetworkImages,
                ),
              ),
            ),
          if (books.isNotEmpty)
            Positioned(
              left: 0,
              top: 0,
              child: BookCoverImage(
                title: books[0].title,
                size: 128,
                coverUrl: viewModel.coverUrlFor(books[0]),
                localCoverPath: books[0].localCoverPath,
                headers: viewModel.imageHeaders,
                enableNetworkImage: enableNetworkImages,
              ),
            ),
        ],
      ),
    );
  }
}

class _GenreChipRow extends StatelessWidget {
  const new({required this.genres, required this.onTapGenre});

  final List<GenreGroup> genres;
  final void Function(GenreGroup group) onTapGenre;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var i = 0; i < genres.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            ActionChip(
              key: Key('home_genre_${genres[i].name}'),
              onPressed: () => onTapGenre(genres[i]),
              backgroundColor: tokens.elevatedCardSurface,
              side: BorderSide(color: tokens.hairlineBorder),
              shape: const StadiumBorder(),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(genres[i].name, style: theme.textTheme.labelLarge),
                  const SizedBox(width: 6),
                  Text(
                    '${genres[i].books.length}',
                    style: AppTheme.tabularFigureStyle(
                      theme.textTheme.labelMedium!.copyWith(
                        color: tokens.subtleMetaText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AuthorShelf extends StatelessWidget {
  const new({
    required this.authors,
    required this.viewModel,
    required this.enableNetworkImages,
    required this.onTapAuthor,
  });

  final List<AuthorGroup> authors;
  final HomeViewModel viewModel;
  final bool enableNetworkImages;
  final void Function(AuthorGroup group) onTapAuthor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5);
    final shelfHeight = 86 + (62 * textScale);

    return SizedBox(
      height: shelfHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: authors.length,
        separatorBuilder: (context, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final author = authors[index];
          final leadBook = author.books.isNotEmpty ? author.books.first : null;
          return SizedBox(
            width: 132,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('home_author_${author.name}'),
                onTap: () => onTapAuthor(author),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      BookCoverImage(
                        title: author.name,
                        size: 52,
                        borderRadius: 26,
                        coverUrl: leadBook == null
                            ? null
                            : viewModel.coverUrlFor(leadBook),
                        localCoverPath: leadBook?.localCoverPath,
                        headers: viewModel.imageHeaders,
                        enableNetworkImage: enableNetworkImages,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        author.name,
                        style: theme.textTheme.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.libraryBookCount(author.books.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
