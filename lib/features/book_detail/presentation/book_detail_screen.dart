import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/theme/dynamic_cover_theme_service.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/theme/theme_controller.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/book_detail/presentation/book_detail_view_model.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Book Detail screen featuring dynamic cover-art theming, editorial header,
/// action buttons, and Overview / Chapters / Bookmarks tabs.
class BookDetailScreen extends StatefulWidget {
  /// Creates a [BookDetailScreen].
  const new({
    required this.itemId,
    required this.libraryRepository,
    required this.authController,
    required this.coverThemeExtractor,
    required this.themeController,
    required this.loadImageHeaders,
    required this.logger,
    this.playerController,
    this.downloadController,
    this.listeningQueueController,
    this.onOpenPlayer,
    this.onOpenEbook,
    this.enableNetworkImages = true,
    this.autoFetchDetail = true,
    this.embedded = false,
    super.key,
  });

  /// Library item ID to display.
  final String itemId;

  /// Library repository supplying reactive item details.
  final LibraryRepository libraryRepository;

  /// Auth controller supplying the active server session.
  final AuthController authController;

  /// Service extracting dynamic cover palettes.
  final CoverThemeExtractor coverThemeExtractor;

  /// App theme controller (used to preserve true-black AMOLED surfaces).
  final ThemeController themeController;

  /// Callback returning authenticated cover headers.
  final Future<Map<String, String>> Function() loadImageHeaders;

  /// Application logger.
  final AppLogger logger;

  /// Optional application player controller used when starting playback.
  final PlayerController? playerController;

  /// Optional download manager enabling offline downloads from Book Detail.
  final DownloadController? downloadController;

  /// Optional Up Next listening queue controller.
  final ListeningQueueController? listeningQueueController;

  /// Callback opening the full-screen audio player route.
  final VoidCallback? onOpenPlayer;

  /// Optional callback opening the companion e-book reader route.
  final VoidCallback? onOpenEbook;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  /// Whether expanded chapters should be fetched automatically when missing.
  final bool autoFetchDetail;

  /// Whether this screen is embedded inside a split-pane detail panel.
  final bool embedded;

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  BookDetailViewModel? _viewModel;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    if (!_started) {
      _started = true;
      final session = widget.authController.session;
      if (session != null) {
        _viewModel =
            BookDetailViewModel(
              libraryRepository: widget.libraryRepository,
              coverThemeExtractor: widget.coverThemeExtractor,
              session: session,
              itemId: widget.itemId,
              loadImageHeaders: widget.loadImageHeaders,
              logger: widget.logger,
            )..start(
              brightness: brightness,
              autoFetchDetail: widget.autoFetchDetail,
            );
      }
    } else {
      _viewModel?.updateBrightness(brightness);
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  ThemeData _applyDynamicPalette(
    ThemeData baseTheme,
    ColorScheme? dynamicScheme,
  ) {
    if (dynamicScheme == null) return baseTheme;

    final isAmoled =
        baseTheme.brightness == Brightness.dark &&
        widget.themeController.isAmoled;
    final adjustedScheme = isAmoled
        ? dynamicScheme.copyWith(
            surface: Colors.black,
            surfaceContainerLowest: Colors.black,
            surfaceContainerLow: const Color(0xFF0A0A0B),
            surfaceContainer: const Color(0xFF111113),
          )
        : dynamicScheme;

    final baseTokens = baseTheme.extension<ShelfThemeTokens>();
    final updatedTokens = baseTokens?.copyWith(
      progressFill: adjustedScheme.primary,
    );

    return baseTheme.copyWith(
      colorScheme: adjustedScheme,
      scaffoldBackgroundColor: isAmoled ? Colors.black : adjustedScheme.surface,
      appBarTheme: baseTheme.appBarTheme.copyWith(
        backgroundColor: isAmoled ? Colors.black : adjustedScheme.surface,
        foregroundColor: adjustedScheme.onSurface,
      ),
      extensions: updatedTokens != null
          ? <ThemeExtension<dynamic>>[updatedTokens]
          : baseTheme.extensions.values,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _viewModel;
    final baseTheme = Theme.of(context);

    if (vm == null) {
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: !widget.embedded),
        body: Center(child: Text(l10n.bookDetailNotFound)),
      );
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final themed = _applyDynamicPalette(baseTheme, vm.dynamicScheme);
        return AnimatedTheme(
          data: themed,
          child: Builder(
            builder: (themedContext) {
              final detail = vm.detail;
              if (!vm.hasLoadedInitial) {
                return Scaffold(
                  appBar: AppBar(automaticallyImplyLeading: !widget.embedded),
                  body: const Center(child: CircularProgressIndicator()),
                );
              }
              if (detail == null) {
                return Scaffold(
                  appBar: AppBar(automaticallyImplyLeading: !widget.embedded),
                  body: Center(child: Text(l10n.bookDetailNotFound)),
                );
              }
              return _BookDetailView(
                detail: detail,
                coverUrl: vm.coverUrl,
                headers: vm.imageHeaders,
                enableNetworkImages: widget.enableNetworkImages,
                isLoadingDetail: vm.isLoadingDetail,
                embedded: widget.embedded,
                playerController: widget.playerController,
                downloadController: widget.downloadController,
                listeningQueueController: widget.listeningQueueController,
                libraryRepository: widget.libraryRepository,
                authController: widget.authController,
                onOpenPlayer: widget.onOpenPlayer,
                onOpenEbook: widget.onOpenEbook,
              );
            },
          ),
        );
      },
    );
  }
}

class _BookDetailView extends StatelessWidget {
  const new({
    required this.detail,
    required this.coverUrl,
    required this.headers,
    required this.enableNetworkImages,
    required this.isLoadingDetail,
    this.embedded = false,
    this.playerController,
    this.downloadController,
    this.listeningQueueController,
    this.libraryRepository,
    this.authController,
    this.onOpenPlayer,
    this.onOpenEbook,
  });

  final BookDetail detail;
  final String? coverUrl;
  final Map<String, String> headers;
  final bool enableNetworkImages;
  final bool isLoadingDetail;
  final bool embedded;
  final PlayerController? playerController;
  final DownloadController? downloadController;
  final ListeningQueueController? listeningQueueController;
  final LibraryRepository? libraryRepository;
  final AuthController? authController;
  final VoidCallback? onOpenPlayer;
  final VoidCallback? onOpenEbook;

  Future<void> _handleOverflowAction(
    BuildContext context,
    String action,
    BookSummary book,
    bool isFinished,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final session = authController?.session;
    switch (action) {
      case 'toggle_finished':
        if (libraryRepository == null || session == null) return;
        await libraryRepository!.setBookFinished(
          session,
          book.id,
          isFinished: !isFinished,
          durationSec: book.durationSec,
        );
        if (!context.mounted) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                isFinished
                    ? l10n.bookDetailMarkedUnfinished
                    : l10n.bookDetailMarkedFinished,
              ),
            ),
          );
      case 'play_next':
        await listeningQueueController?.enqueueNext(book.id);
        if (!context.mounted) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.queueAddedNext)));
      case 'add_queue':
        await listeningQueueController?.enqueueLast(book.id);
        if (!context.mounted) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.queueAddedLast)));
      case 'add_to_list':
        if (libraryRepository == null || session == null) return;
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => _AddToListSheet(
            book: book,
            libraryRepository: libraryRepository!,
            authController: authController!,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final book = detail.book;
    final isInProgress = book.progress?.isInProgress ?? false;
    final isFinished = book.progress?.isFinished ?? false;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !embedded,
          title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            PopupMenuButton<String>(
              key: const Key('book_detail_more_menu'),
              onSelected: (action) => unawaited(
                _handleOverflowAction(context, action, book, isFinished),
              ),
              itemBuilder: (context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  key: const Key('book_detail_toggle_finished_action'),
                  value: 'toggle_finished',
                  child: Text(
                    isFinished
                        ? l10n.bookDetailMarkUnfinished
                        : l10n.bookDetailMarkFinished,
                  ),
                ),
                if (listeningQueueController !=
                    null) ...<PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    key: const Key('book_detail_play_next_action'),
                    value: 'play_next',
                    child: Text(l10n.queuePlayNext),
                  ),
                  PopupMenuItem<String>(
                    key: const Key('book_detail_add_to_queue_action'),
                    value: 'add_queue',
                    child: Text(l10n.queueAddToQueue),
                  ),
                ],
                if (libraryRepository != null &&
                    authController?.session != null)
                  PopupMenuItem<String>(
                    key: const Key('book_detail_add_to_list_action'),
                    value: 'add_to_list',
                    child: Text(l10n.bookDetailAddToPlaylistOrCollection),
                  ),
              ],
            ),
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        BookCoverImage(
                          title: book.title,
                          size: 124,
                          coverUrl: coverUrl,
                          localCoverPath: book.localCoverPath,
                          headers: headers,
                          enableNetworkImage: enableNetworkImages,
                          borderRadius: 16,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                book.title,
                                style: theme.textTheme.headlineSmall,
                              ),
                              if (book.subtitle != null) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  book.subtitle!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: tokens.subtleMetaText,
                                  ),
                                ),
                              ],
                              if (book.authorsDisplay.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 8),
                                Text(
                                  book.authorsDisplay,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                              if (book.narratorsDisplay.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  l10n.bookDetailNarratedBy(
                                    book.narratorsDisplay,
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: tokens.subtleMetaText,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                isInProgress
                                    ? l10n.bookTimeLeft(
                                        DurationFormatter.formatShort(
                                          book.remainingSec,
                                        ),
                                      )
                                    : DurationFormatter.formatShort(
                                        book.durationSec,
                                      ),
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
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('book_detail_play_button'),
                            onPressed: playerController == null
                                ? null
                                : () {
                                    unawaited(
                                      playerController!.playBook(
                                        book,
                                        chapters: detail.chapters,
                                      ),
                                    );
                                    onOpenPlayer?.call();
                                  },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              isInProgress
                                  ? l10n.bookDetailResume
                                  : l10n.bookDetailPlay,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _BookDownloadButton(
                          book: book,
                          downloadController: downloadController,
                        ),
                      ],
                    ),
                    _BookDownloadStatusBanner(
                      bookId: book.id,
                      downloadController: downloadController,
                    ),
                    if (book.hasEbook && onOpenEbook != null) ...<Widget>[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('book_detail_read_ebook_button'),
                          onPressed: onOpenEbook,
                          icon: const Icon(Icons.menu_book_rounded),
                          label: Text(l10n.bookDetailReadEbook),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarHeaderDelegate(
                TabBar(
                  tabs: <Widget>[
                    Tab(text: l10n.bookDetailOverviewTab),
                    Tab(text: l10n.bookDetailChaptersTab),
                    Tab(text: l10n.bookDetailBookmarksTab),
                  ],
                ),
                backgroundColor: theme.scaffoldBackgroundColor,
              ),
            ),
          ],
          body: TabBarView(
            children: <Widget>[
              _OverviewTab(book: book),
              _ChaptersTab(
                chapters: detail.chapters,
                isLoading: isLoadingDetail,
                onTapChapter: playerController == null
                    ? null
                    : (chapter) {
                        unawaited(
                          playerController!.playBook(
                            book,
                            chapters: detail.chapters,
                            startPositionSec: chapter.startSec,
                          ),
                        );
                        onOpenPlayer?.call();
                      },
              ),
              _BookmarksTab(
                bookmarks: detail.bookmarks,
                onTapBookmark: playerController == null
                    ? null
                    : (bookmark) {
                        unawaited(
                          playerController!.playBook(
                            book,
                            chapters: detail.chapters,
                            startPositionSec: bookmark.timeSec,
                          ),
                        );
                        onOpenPlayer?.call();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  const new(this.tabBar, {required this.backgroundColor});

  final TabBar tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(color: backgroundColor, child: tabBar);
  }

  @override
  bool shouldRebuild(_TabBarHeaderDelegate oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.tabBar != tabBar;
  }
}

class _OverviewTab extends StatelessWidget {
  const new({required this.book});

  final BookSummary book;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    final rawDescription = book.description;
    final formattedDescription =
        rawDescription != null && rawDescription.trim().isNotEmpty
        ? DescriptionFormatter.format(rawDescription)
        : '';

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        _ExpandableDescription(
          text: formattedDescription.isNotEmpty
              ? formattedDescription
              : l10n.bookDetailNoDescription,
        ),
        const SizedBox(height: 20),
        Builder(
          builder: (context) {
            final rows = <Widget>[
              if (book.seriesName != null)
                ListTile(
                  title: Text(l10n.bookDetailSeriesLabel),
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      book.seriesSequence != null
                          ? '${book.seriesName} #${book.seriesSequence}'
                          : book.seriesName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tokens.subtleMetaText,
                      ),
                    ),
                  ),
                ),
              if (book.publisher != null)
                ListTile(
                  title: Text(l10n.bookDetailPublisherLabel),
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      book.publisher!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: tokens.subtleMetaText,
                      ),
                    ),
                  ),
                ),
              if (book.publishedYear != null)
                ListTile(
                  title: Text(l10n.bookDetailPublishedLabel),
                  trailing: Text(
                    book.publishedYear!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                  ),
                ),
              if (book.genres.isNotEmpty)
                ListTile(
                  title: Text(l10n.bookDetailGenresLabel),
                  subtitle: Text(book.genres.join(', ')),
                ),
            ];
            if (rows.isEmpty) return const SizedBox.shrink();
            return Card(
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < rows.length; i++) ...<Widget>[
                    rows[i],
                    if (i < rows.length - 1) const Divider(),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ExpandableDescription extends StatefulWidget {
  const new({required this.text});

  final String text;

  @override
  State<_ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<_ExpandableDescription> {
  static const int _collapsedMaxLines = 5;

  bool _expanded = false;

  @override
  void didUpdateWidget(covariant _ExpandableDescription oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final baseStyle = theme.textTheme.bodyMedium;
    final style = baseStyle?.copyWith(height: 1.5);
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _collapsedMaxLines,
          textDirection: textDirection,
          textScaler: textScaler,
        )..layout(maxWidth: constraints.maxWidth);

        final exceeds = painter.didExceedMaxLines;
        final isCollapsed = exceeds && !_expanded;
        final fadeColor = theme.scaffoldBackgroundColor;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Stack(
                children: <Widget>[
                  Text(
                    widget.text,
                    style: style,
                    maxLines: isCollapsed ? _collapsedMaxLines : null,
                    overflow: isCollapsed
                        ? TextOverflow.clip
                        : TextOverflow.visible,
                  ),
                  if (isCollapsed)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 36,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                fadeColor.withValues(alpha: 0),
                                fadeColor,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (exceeds) ...<Widget>[
              const SizedBox(height: 4),
              TextButton.icon(
                key: const Key('book_detail_description_toggle'),
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                iconAlignment: IconAlignment.end,
                icon: Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                ),
                label: Text(
                  _expanded ? l10n.bookDetailShowLess : l10n.bookDetailReadMore,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ChaptersTab extends StatelessWidget {
  const new({
    required this.chapters,
    required this.isLoading,
    this.onTapChapter,
  });

  final List<ChapterInfo> chapters;
  final bool isLoading;
  final ValueChanged<ChapterInfo>? onTapChapter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    if (chapters.isEmpty) {
      return Center(
        child: isLoading
            ? const CircularProgressIndicator()
            : Text(
                l10n.bookDetailNoChapters,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: tokens.subtleMetaText,
                ),
              ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: chapters.length,
      separatorBuilder: (context, index) => const Divider(),
      itemBuilder: (context, index) {
        final chapter = chapters[index];
        return ListTile(
          title: Text(chapter.title),
          onTap: onTapChapter == null ? null : () => onTapChapter!(chapter),
          trailing: Text(
            DurationFormatter.formatTimestamp(chapter.startSec),
            style: AppTheme.tabularFigureStyle(
              theme.textTheme.labelMedium!.copyWith(
                color: tokens.subtleMetaText,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BookmarksTab extends StatelessWidget {
  const new({required this.bookmarks, this.onTapBookmark});

  final List<BookmarkEntry> bookmarks;
  final ValueChanged<BookmarkEntry>? onTapBookmark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    if (bookmarks.isEmpty) {
      return Center(
        child: Text(
          l10n.bookDetailNoBookmarks,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: tokens.subtleMetaText,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: bookmarks.length,
      separatorBuilder: (context, index) => const Divider(),
      itemBuilder: (context, index) {
        final bookmark = bookmarks[index];
        return ListTile(
          leading: const Icon(Icons.bookmark_outline),
          title: Text(bookmark.title),
          subtitle: bookmark.note != null ? Text(bookmark.note!) : null,
          onTap: onTapBookmark == null ? null : () => onTapBookmark!(bookmark),
          trailing: Text(
            DurationFormatter.formatTimestamp(bookmark.timeSec),
            style: AppTheme.tabularFigureStyle(
              theme.textTheme.labelMedium!.copyWith(
                color: tokens.subtleMetaText,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BookDownloadButton extends StatelessWidget {
  const new({required this.book, required this.downloadController});

  final BookSummary book;
  final DownloadController? downloadController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = downloadController;
    if (controller == null) {
      return OutlinedButton.icon(
        key: const Key('book_detail_download_button'),
        onPressed: null,
        icon: const Icon(Icons.download_outlined),
        label: Text(l10n.bookDetailDownload),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final task = controller.taskForBook(book.id);
        final status = task == null ? null : parseDownloadStatus(task.status);
        final icon = switch (status) {
          DownloadStatus.completed => Icons.download_done_rounded,
          DownloadStatus.downloading ||
          DownloadStatus.queued => Icons.pause_rounded,
          DownloadStatus.paused ||
          DownloadStatus.failed => Icons.refresh_rounded,
          null => Icons.download_outlined,
        };
        final percent = task != null && task.totalBytes > 0
            ? ((task.bytesDownloaded / task.totalBytes) * 100)
                  .clamp(0, 100)
                  .round()
            : null;
        final label = switch (status) {
          DownloadStatus.completed => l10n.downloadsStatusCompleted,
          DownloadStatus.downloading =>
            percent != null ? '$percent%' : l10n.downloadsStatusDownloading,
          DownloadStatus.queued => l10n.downloadsStatusQueued,
          DownloadStatus.paused => l10n.downloadsResume,
          DownloadStatus.failed => l10n.downloadsRetry,
          null => l10n.bookDetailDownload,
        };
        return OutlinedButton.icon(
          key: const Key('book_detail_download_button'),
          onPressed: () {
            switch (status) {
              case DownloadStatus.completed:
                unawaited(_confirmDeleteDownload(context, controller));
              case DownloadStatus.downloading:
              case DownloadStatus.queued:
                unawaited(controller.pauseDownload(book.id));
              case DownloadStatus.paused:
              case DownloadStatus.failed:
                unawaited(controller.resumeDownload(book.id));
              case null:
                unawaited(controller.enqueueDownload(book));
            }
          },
          icon: Icon(icon),
          label: Text(label),
        );
      },
    );
  }

  Future<void> _confirmDeleteDownload(
    BuildContext context,
    DownloadController controller,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.downloadsDeleteTitle),
        content: Text(l10n.downloadsDeleteBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.downloadsCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.downloadsDelete),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await controller.cancelAndDeleteDownload(book.id);
    }
  }
}

class _BookDownloadStatusBanner extends StatelessWidget {
  const new({required this.bookId, required this.downloadController});

  final String bookId;
  final DownloadController? downloadController;

  @override
  Widget build(BuildContext context) {
    final controller = downloadController;
    if (controller == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final task = controller.taskForBook(bookId);
        if (task == null) return const SizedBox.shrink();
        final status = parseDownloadStatus(task.status);
        if (status == DownloadStatus.failed) {
          final message = (task.errorMessage?.trim().isNotEmpty ?? false)
              ? task.errorMessage!.trim()
              : l10n.downloadsStatusFailed;
          return Padding(
            key: const Key('book_detail_download_error'),
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (status == DownloadStatus.paused &&
            task.errorMessage == DownloadController.waitingForWifiMarker) {
          return Padding(
            key: const Key('book_detail_download_waiting_wifi'),
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.wifi_off_rounded,
                  size: 16,
                  color: tokens.subtleMetaText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.downloadsWaitingForWifi,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

class _AddToListSheet extends StatelessWidget {
  const new({
    required this.book,
    required this.libraryRepository,
    required this.authController,
  });

  final BookSummary book;
  final LibraryRepository libraryRepository;
  final AuthController authController;

  Future<void> _runMutation(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Object catch (err) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = authController.session;
    if (session == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final canEditCollections =
        session.userType == 'admin' || session.userType == 'root';

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.bookDetailAddToPlaylistOrCollection,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(l10n.libraryTabPlaylists, style: theme.textTheme.labelLarge),
              StreamBuilder<List<BookPlaylist>>(
                stream: libraryRepository.watchPlaylists(
                  session.serverId,
                  book.libraryId,
                ),
                builder: (context, snapshot) {
                  final playlists = snapshot.data ?? const <BookPlaylist>[];
                  if (playlists.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(l10n.libraryNoGroups),
                    );
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (final pl in playlists)
                        CheckboxListTile(
                          title: Text(pl.name),
                          value: pl.books.any((b) => b.id == book.id),
                          onChanged: (checked) {
                            if (checked ?? false) {
                              unawaited(
                                _runMutation(
                                  context,
                                  () => libraryRepository.addPlaylistItem(
                                    session,
                                    playlistId: pl.id,
                                    itemId: book.id,
                                  ),
                                ),
                              );
                            } else {
                              unawaited(
                                _runMutation(
                                  context,
                                  () => libraryRepository.removePlaylistItem(
                                    session,
                                    playlistId: pl.id,
                                    itemId: book.id,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  );
                },
              ),
              if (canEditCollections) ...<Widget>[
                const Divider(),
                Text(
                  l10n.libraryTabCollections,
                  style: theme.textTheme.labelLarge,
                ),
                StreamBuilder<List<BookCollection>>(
                  stream: libraryRepository.watchCollections(
                    session.serverId,
                    book.libraryId,
                  ),
                  builder: (context, snapshot) {
                    final cols = snapshot.data ?? const <BookCollection>[];
                    if (cols.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(l10n.libraryNoGroups),
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final col in cols)
                          CheckboxListTile(
                            title: Text(col.name),
                            value: col.books.any((b) => b.id == book.id),
                            onChanged: (checked) {
                              if (checked ?? false) {
                                unawaited(
                                  _runMutation(
                                    context,
                                    () => libraryRepository.addBookToCollection(
                                      session,
                                      collectionId: col.id,
                                      bookId: book.id,
                                    ),
                                  ),
                                );
                              } else {
                                unawaited(
                                  _runMutation(
                                    context,
                                    () => libraryRepository
                                        .removeBookFromCollection(
                                          session,
                                          collectionId: col.id,
                                          bookId: book.id,
                                        ),
                                  ),
                                );
                              }
                            },
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
