import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/library/presentation/library_view_model.dart';
import 'package:shelf_plus/features/local_media/presentation/local_library_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Library tab supporting Books / Series / Authors / Collections browsing,
/// instant FTS5 offline search, and Sort & Filter options.
class LibraryScreen extends StatefulWidget {
  /// Creates a [LibraryScreen].
  const new({
    required this.libraryRepository,
    required this.authController,
    required this.loadImageHeaders,
    required this.bookDetailRouteBuilder,
    this.podcastDetailRouteBuilder,
    this.detailPaneBuilder,
    this.localLibraryController,
    this.enableNetworkImages = true,
    super.key,
  });

  /// Library repository supplying reactive catalogs and FTS5 search.
  final LibraryRepository libraryRepository;

  /// Active auth controller providing the current server session.
  final AuthController authController;

  /// Callback returning authenticated cover image headers.
  final Future<Map<String, String>> Function() loadImageHeaders;

  /// Builds the route path for opening a book detail page.
  final String Function(String itemId) bookDetailRouteBuilder;

  /// Builds the route path for opening a podcast detail page.
  final String Function(String itemId)? podcastDetailRouteBuilder;

  /// Optional builder rendering an inline detail pane on wide screens.
  final Widget Function(BuildContext context, String itemId, bool isPodcast)?
  detailPaneBuilder;

  /// Optional controller for importing local folders in Local Device Mode.
  final LocalLibraryController? localLibraryController;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  LibraryViewModel? _viewModel;
  String? _boundServerId;
  String? _selectedItemId;
  bool _selectedIsPodcast = false;

  @override
  void initState() {
    super.initState();
    widget.authController.addListener(_syncSessionBinding);
    _syncSessionBinding();
  }

  @override
  void dispose() {
    widget.authController.removeListener(_syncSessionBinding);
    _searchController.dispose();
    _viewModel?.dispose();
    super.dispose();
  }

  void _syncSessionBinding() {
    final session = widget.authController.session;
    if (session?.serverId == _boundServerId) return;

    _viewModel?.dispose();
    _viewModel = null;
    _boundServerId = session?.serverId;
    _selectedItemId = null;
    _selectedIsPodcast = false;

    if (session != null) {
      _viewModel = LibraryViewModel(
        libraryRepository: widget.libraryRepository,
        session: session,
        loadImageHeaders: widget.loadImageHeaders,
      )..start();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _showSortFilterSheet(LibraryViewModel vm) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final theme = Theme.of(context);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.librarySortAndFilter,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.librarySortLabel,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _sortChip(
                          vm,
                          BookSortOrder.titleAsc,
                          l10n.librarySortTitleAsc,
                        ),
                        _sortChip(
                          vm,
                          BookSortOrder.authorAsc,
                          l10n.librarySortAuthorAsc,
                        ),
                        _sortChip(
                          vm,
                          BookSortOrder.addedDesc,
                          l10n.librarySortAddedDesc,
                        ),
                        _sortChip(
                          vm,
                          BookSortOrder.durationDesc,
                          l10n.librarySortDurationDesc,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.libraryFilterLabel,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _filterChip(
                          vm,
                          BookFilterMode.all,
                          l10n.libraryFilterAll,
                        ),
                        _filterChip(
                          vm,
                          BookFilterMode.inProgress,
                          l10n.libraryFilterInProgress,
                        ),
                        _filterChip(
                          vm,
                          BookFilterMode.finished,
                          l10n.libraryFilterFinished,
                        ),
                        _filterChip(
                          vm,
                          BookFilterMode.notStarted,
                          l10n.libraryFilterNotStarted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sortChip(LibraryViewModel vm, BookSortOrder order, String label) {
    return ChoiceChip(
      key: Key('sort_chip_${order.name}'),
      label: Text(label),
      selected: vm.sortOrder == order,
      onSelected: (_) => vm.setSortOrder(order),
    );
  }

  Widget _filterChip(LibraryViewModel vm, BookFilterMode mode, String label) {
    return ChoiceChip(
      key: Key('filter_chip_${mode.name}'),
      label: Text(label),
      selected: vm.filterMode == mode,
      onSelected: (_) => vm.setFilterMode(mode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _viewModel;
    if (vm == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.navLibrary)));
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final selectedGroup = vm.selectedGroupTitle;
        return PopScope(
          canPop: selectedGroup == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && selectedGroup != null) {
              vm.closeGroup();
            }
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final useSplit =
                  AdaptiveLayout.useSplitPane(context) &&
                  constraints.maxWidth >=
                      AdaptiveLayout.minSplitPaneAvailableWidth &&
                  widget.detailPaneBuilder != null;

              final libraryScaffold = Scaffold(
                appBar: AppBar(
                  leading: selectedGroup != null
                      ? IconButton(
                          key: const Key('library_group_back_button'),
                          onPressed: vm.closeGroup,
                          icon: const Icon(Icons.arrow_back),
                        )
                      : null,
                  title: Text(selectedGroup ?? l10n.navLibrary),
                  actions: <Widget>[
                    if ((widget.authController.session?.isLocal ?? false) &&
                        widget.localLibraryController != null)
                      IconButton(
                        key: const Key('library_import_folder_button'),
                        tooltip: l10n.localModeImportFolder,
                        onPressed: () => unawaited(
                          widget.localLibraryController!.pickAndImportFolder(),
                        ),
                        icon: const Icon(Icons.create_new_folder_outlined),
                      ),
                    if (vm.libraries.length > 1)
                      PopupMenuButton<String>(
                        key: const Key('library_switcher_button'),
                        icon: const Icon(Icons.collections_bookmark_outlined),
                        onSelected: (libraryId) {
                          setState(() {
                            _selectedItemId = null;
                            _selectedIsPodcast = false;
                          });
                          vm.selectLibrary(libraryId);
                        },
                        itemBuilder: (context) => <PopupMenuEntry<String>>[
                          for (final lib in vm.libraries)
                            PopupMenuItem<String>(
                              value: lib.id,
                              child: Text(lib.name),
                            ),
                        ],
                      ),
                    IconButton(
                      key: const Key('library_sort_filter_button'),
                      tooltip: l10n.librarySortAndFilter,
                      onPressed: () => unawaited(_showSortFilterSheet(vm)),
                      icon: const Icon(Icons.tune),
                    ),
                  ],
                ),
                body: Column(
                  children: <Widget>[
                    if (selectedGroup == null) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: TextField(
                          key: const Key('library_search_field'),
                          controller: _searchController,
                          onChanged: (value) =>
                              unawaited(vm.updateSearchQuery(value)),
                          decoration: InputDecoration(
                            hintText: l10n.librarySearchHint,
                            prefixIcon: const Icon(Icons.search),
                            border: const OutlineInputBorder(),
                            isDense: true,
                            suffixIcon: vm.isSearching
                                ? IconButton(
                                    key: const Key(
                                      'library_clear_search_button',
                                    ),
                                    tooltip: l10n.libraryClearSearchTooltip,
                                    onPressed: () {
                                      _searchController.clear();
                                      unawaited(vm.updateSearchQuery(''));
                                    },
                                    icon: const Icon(Icons.clear),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      if (!vm.isSearching && !vm.isSelectedLibraryPodcast)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: <Widget>[
                                for (final entry
                                    in <(LibraryBrowseMode, String)>[
                                      (
                                        LibraryBrowseMode.books,
                                        l10n.libraryTabBooks,
                                      ),
                                      (
                                        LibraryBrowseMode.series,
                                        l10n.libraryTabSeries,
                                      ),
                                      (
                                        LibraryBrowseMode.authors,
                                        l10n.libraryTabAuthors,
                                      ),
                                      (
                                        LibraryBrowseMode.narrators,
                                        l10n.libraryTabNarrators,
                                      ),
                                      (
                                        LibraryBrowseMode.collections,
                                        l10n.libraryTabCollections,
                                      ),
                                      (
                                        LibraryBrowseMode.playlists,
                                        l10n.libraryTabPlaylists,
                                      ),
                                    ])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(entry.$2),
                                      selected: vm.browseMode == entry.$1,
                                      showCheckmark: false,
                                      onSelected: (_) =>
                                          vm.setBrowseMode(entry.$1),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    Expanded(
                      child: _buildBody(
                        context,
                        vm,
                        selectedItemId: useSplit ? _selectedItemId : null,
                      ),
                    ),
                  ],
                ),
                floatingActionButton: _buildFab(context, vm),
              );

              if (!useSplit) {
                return libraryScaffold;
              }

              final primaryWidth = AdaptiveLayout.splitPanePrimaryWidth(
                context,
                availableWidth: constraints.maxWidth,
              );
              final hinge = AdaptiveLayout.verticalHingeBoundsOf(context);
              final dividerWidth = hinge != null && hinge.width > 1
                  ? hinge.width
                  : 1.0;

              return Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Row(
                  key: const Key('library_split_pane'),
                  children: <Widget>[
                    SizedBox(width: primaryWidth, child: libraryScaffold),
                    if (dividerWidth > 1)
                      SizedBox(width: dividerWidth)
                    else
                      const VerticalDivider(width: 1, thickness: 1),
                    Expanded(
                      key: const Key('library_detail_pane'),
                      child: _selectedItemId != null
                          ? KeyedSubtree(
                              key: ValueKey<String>(_selectedItemId!),
                              child: widget.detailPaneBuilder!(
                                context,
                                _selectedItemId!,
                                _selectedIsPodcast,
                              ),
                            )
                          : _EmptyDetailPane(
                              message: l10n.librarySelectItemPrompt,
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget? _buildFab(BuildContext context, LibraryViewModel vm) {
    if (vm.selectedGroupTitle != null || vm.isSearching) return null;
    final l10n = AppLocalizations.of(context);
    if (vm.browseMode == LibraryBrowseMode.playlists) {
      return FloatingActionButton.extended(
        key: const Key('library_create_playlist_fab'),
        onPressed: () => unawaited(
          _showNameDialog(
            title: l10n.libraryCreatePlaylistTitle,
            confirmLabel: l10n.libraryCreateAction,
            onSubmit: (name) => vm.createPlaylist(name: name),
          ),
        ),
        icon: const Icon(Icons.playlist_add_rounded),
        label: Text(l10n.libraryNewPlaylist),
      );
    }
    if (vm.browseMode == LibraryBrowseMode.collections &&
        vm.canEditCollections) {
      return FloatingActionButton.extended(
        key: const Key('library_create_collection_fab'),
        onPressed: () => unawaited(
          _showNameDialog(
            title: l10n.libraryCreateCollectionTitle,
            confirmLabel: l10n.libraryCreateAction,
            onSubmit: (name) => vm.createCollection(name: name),
          ),
        ),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: Text(l10n.libraryNewCollection),
      );
    }
    return null;
  }

  Future<void> _confirmAndDelete({
    required String name,
    required Future<void> Function() onDelete,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.libraryDeleteAction),
        content: Text(name),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.settingsCancel),
          ),
          FilledButton(
            key: const Key('library_confirm_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.libraryDeleteAction),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    try {
      await onDelete();
    } on Object catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  Future<void> _showNameDialog({
    required String title,
    required String confirmLabel,
    required Future<void> Function(String name) onSubmit,
    String initialValue = '',
  }) async {
    final submitted = await showDialog<String>(
      context: context,
      builder: (_) => _NameInputDialog(
        title: title,
        confirmLabel: confirmLabel,
        initialValue: initialValue,
      ),
    );
    if (submitted == null || submitted.isEmpty || !mounted) return;
    try {
      await onSubmit(submitted);
    } on Object catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  void _openItem(BuildContext context, String id, {required bool isPodcast}) {
    if (AdaptiveLayout.useSplitPane(context) &&
        widget.detailPaneBuilder != null) {
      setState(() {
        _selectedItemId = id;
        _selectedIsPodcast = isPodcast;
      });
      return;
    }
    final builder = isPodcast
        ? (widget.podcastDetailRouteBuilder ?? widget.bookDetailRouteBuilder)
        : widget.bookDetailRouteBuilder;
    unawaited(context.push(builder(id)));
  }

  Widget _buildBody(
    BuildContext context,
    LibraryViewModel vm, {
    String? selectedItemId,
  }) {
    final l10n = AppLocalizations.of(context);
    final groupBooks = vm.selectedGroupBooks;
    if (groupBooks != null) {
      return _BookList(
        books: groupBooks,
        viewModel: vm,
        enableNetworkImages: widget.enableNetworkImages,
        selectedItemId: selectedItemId,
        onOpenBook: (id) {
          final isPod = groupBooks.any((b) => b.id == id && b.isPodcast);
          _openItem(context, id, isPodcast: isPod);
        },
      );
    }

    if (vm.isSearching || vm.browseMode == LibraryBrowseMode.books) {
      final books = vm.visibleBooks;
      if (books.isEmpty) {
        return _EmptyMessageCard(
          icon: Icons.library_books_outlined,
          title: vm.isSearching
              ? l10n.libraryNoMatches
              : l10n.libraryEmptyTitle,
          subtitle: vm.isSearching
              ? l10n.librarySearchHint
              : l10n.libraryEmptySubtitle,
        );
      }
      return _BookList(
        books: books,
        viewModel: vm,
        enableNetworkImages: widget.enableNetworkImages,
        selectedItemId: selectedItemId,
        onOpenBook: (id) {
          final isPod =
              vm.isSelectedLibraryPodcast ||
              books.any((b) => b.id == id && b.isPodcast);
          _openItem(context, id, isPodcast: isPod);
        },
      );
    }

    switch (vm.browseMode) {
      case LibraryBrowseMode.books:
        return const SizedBox.shrink();
      case LibraryBrowseMode.series:
        final groups = vm.seriesGroups;
        if (groups.isEmpty) {
          return _EmptyMessageCard(
            icon: Icons.collections_bookmark_outlined,
            title: l10n.libraryNoGroups,
            subtitle: l10n.libraryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: groups.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final group = groups[index];
            return Card(
              child: ListTile(
                key: Key('series_group_${group.name}'),
                leading: const Icon(Icons.auto_awesome_motion_outlined),
                title: Text(group.name),
                subtitle: Text(l10n.libraryBookCount(group.books.length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => vm.openGroup(group.name, group.books),
              ),
            );
          },
        );
      case LibraryBrowseMode.authors:
        final authors = vm.authorGroups;
        if (authors.isEmpty) {
          return _EmptyMessageCard(
            icon: Icons.person_outline,
            title: l10n.libraryNoGroups,
            subtitle: l10n.libraryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: authors.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final author = authors[index];
            return Card(
              child: ListTile(
                key: Key('author_group_${author.name}'),
                leading: const Icon(Icons.person_outline),
                title: Text(author.name),
                subtitle: Text(l10n.libraryBookCount(author.books.length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => vm.openGroup(author.name, author.books),
              ),
            );
          },
        );
      case LibraryBrowseMode.narrators:
        final narrators = vm.narratorGroups;
        if (narrators.isEmpty) {
          return _EmptyMessageCard(
            icon: Icons.record_voice_over_outlined,
            title: l10n.libraryNoGroups,
            subtitle: l10n.libraryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: narrators.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final narrator = narrators[index];
            return Card(
              child: ListTile(
                key: Key('narrator_group_${narrator.name}'),
                leading: const Icon(Icons.record_voice_over_outlined),
                title: Text(narrator.name),
                subtitle: Text(l10n.libraryBookCount(narrator.books.length)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => vm.openGroup(narrator.name, narrator.books),
              ),
            );
          },
        );
      case LibraryBrowseMode.collections:
        final cols = vm.collections;
        if (cols.isEmpty) {
          return _EmptyMessageCard(
            icon: Icons.folder_copy_outlined,
            title: l10n.libraryNoGroups,
            subtitle: l10n.libraryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          itemCount: cols.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final col = cols[index];
            return Card(
              child: ListTile(
                key: Key('collection_group_${col.id}'),
                leading: const Icon(Icons.folder_copy_outlined),
                title: Text(col.name),
                subtitle: Text(l10n.libraryBookCount(col.books.length)),
                trailing: vm.canEditCollections
                    ? PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'rename') {
                            unawaited(
                              _showNameDialog(
                                title: l10n.libraryRenameAction,
                                confirmLabel: l10n.librarySaveAction,
                                initialValue: col.name,
                                onSubmit: (name) =>
                                    vm.renameCollection(col.id, name),
                              ),
                            );
                          } else if (action == 'delete') {
                            unawaited(
                              _confirmAndDelete(
                                name: col.name,
                                onDelete: () => vm.deleteCollection(col.id),
                              ),
                            );
                          }
                        },
                        itemBuilder: (context) => <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'rename',
                            child: Text(l10n.libraryRenameAction),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(l10n.libraryDeleteAction),
                          ),
                        ],
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => vm.openGroup(col.name, col.books),
              ),
            );
          },
        );
      case LibraryBrowseMode.playlists:
        final playlists = vm.playlists;
        if (playlists.isEmpty) {
          return _EmptyMessageCard(
            icon: Icons.queue_music_outlined,
            title: l10n.libraryNoGroups,
            subtitle: l10n.libraryEmptySubtitle,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          itemCount: playlists.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final playlist = playlists[index];
            return Card(
              child: ListTile(
                key: Key('playlist_group_${playlist.id}'),
                leading: const Icon(Icons.queue_music_outlined),
                title: Text(playlist.name),
                subtitle: Text(l10n.libraryBookCount(playlist.books.length)),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'rename') {
                      unawaited(
                        _showNameDialog(
                          title: l10n.libraryRenameAction,
                          confirmLabel: l10n.librarySaveAction,
                          initialValue: playlist.name,
                          onSubmit: (name) =>
                              vm.renamePlaylist(playlist.id, name),
                        ),
                      );
                    } else if (action == 'delete') {
                      unawaited(
                        _confirmAndDelete(
                          name: playlist.name,
                          onDelete: () => vm.deletePlaylist(playlist.id),
                        ),
                      );
                    }
                  },
                  itemBuilder: (context) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'rename',
                      child: Text(l10n.libraryRenameAction),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(l10n.libraryDeleteAction),
                    ),
                  ],
                ),
                onTap: () => vm.openGroup(playlist.name, playlist.books),
              ),
            );
          },
        );
    }
  }
}

class _NameInputDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.confirmLabel,
    required this.initialValue,
  });

  final String title;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_NameInputDialog> createState() => _NameInputDialogState();
}

class _NameInputDialogState extends State<_NameInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('library_name_dialog_field'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.libraryNameLabel,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.settingsCancel),
        ),
        FilledButton(
          key: const Key('library_name_dialog_confirm'),
          onPressed: () {
            final trimmed = _controller.text.trim();
            if (trimmed.isEmpty) return;
            Navigator.of(context).pop(trimmed);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _BookList extends StatelessWidget {
  const new({
    required this.books,
    required this.viewModel,
    required this.enableNetworkImages,
    required this.onOpenBook,
    this.selectedItemId,
  });

  final List<BookSummary> books;
  final LibraryViewModel viewModel;
  final bool enableNetworkImages;
  final void Function(String itemId) onOpenBook;
  final String? selectedItemId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: books.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final book = books[index];
        final isFinished = book.progress?.isFinished ?? false;
        final isInProgress = book.progress?.isInProgress ?? false;
        final isSelected = selectedItemId == book.id;

        return Card(
          clipBehavior: Clip.antiAlias,
          color: isSelected ? theme.colorScheme.secondaryContainer : null,
          shape: isSelected
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: theme.colorScheme.primary,
                    width: 1.5,
                  ),
                )
              : null,
          child: InkWell(
            key: Key('library_book_${book.id}'),
            onTap: () => onOpenBook(book.id),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  BookCoverImage(
                    title: book.title,
                    size: 72,
                    coverUrl: viewModel.coverUrlFor(book),
                    localCoverPath: book.localCoverPath,
                    headers: viewModel.imageHeaders,
                    enableNetworkImage: enableNetworkImages,
                    borderRadius: 10,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          book.title,
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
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
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              isFinished
                                  ? l10n.bookFinished
                                  : isInProgress
                                  ? l10n.bookTimeLeft(
                                      DurationFormatter.formatShort(
                                        book.remainingSec,
                                      ),
                                    )
                                  : DurationFormatter.formatShort(
                                      book.durationSec,
                                    ),
                              style: AppTheme.tabularFigureStyle(
                                theme.textTheme.labelSmall!.copyWith(
                                  color: tokens.subtleMetaText,
                                ),
                              ),
                            ),
                            if (book.seriesName != null &&
                                book.seriesName!.isNotEmpty)
                              Text(
                                book.seriesSequence != null
                                    ? '${book.seriesName} '
                                          '#${book.seriesSequence}'
                                    : book.seriesName!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: tokens.subtleMetaText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyMessageCard extends StatelessWidget {
  const new({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 40, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: tokens.subtleMetaText,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyDetailPane extends StatelessWidget {
  const new({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.menu_book_outlined,
              size: 56,
              color: tokens.subtleMetaText,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: theme.textTheme.titleMedium?.copyWith(
                color: tokens.subtleMetaText,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
