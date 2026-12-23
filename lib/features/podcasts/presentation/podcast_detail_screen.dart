import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/podcasts/presentation/podcast_detail_view_model.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Detail screen for an Audiobookshelf podcast show, displaying episode lists,
/// filtering/sorting, per-show download settings, and playback/download
/// actions.
class PodcastDetailScreen extends StatefulWidget {
  /// Creates a [PodcastDetailScreen].
  const new({
    required this.itemId,
    required this.libraryRepository,
    required this.authController,
    required this.downloadController,
    required this.playerController,
    required this.playbackPreferences,
    required this.loadImageHeaders,
    required this.logger,
    required this.onOpenPlayer,
    this.enableNetworkImages = true,
    this.autoFetchDetail = true,
    this.embedded = false,
    super.key,
  });

  /// Podcast library item ID.
  final String itemId;

  /// Library repository supplying show metadata and episodes.
  final LibraryRepository libraryRepository;

  /// Active auth controller providing the current session.
  final AuthController authController;

  /// Offline download controller for episode downloads & policies.
  final DownloadController downloadController;

  /// Global audio player controller.
  final PlayerController playerController;

  /// Global playback/podcast preferences controller.
  final PlaybackPreferencesController playbackPreferences;

  /// Callback returning authenticated cover image headers.
  final Future<Map<String, String>> Function() loadImageHeaders;

  /// Structured application logger.
  final AppLogger logger;

  /// Callback invoked to open the full-screen player.
  final VoidCallback onOpenPlayer;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  /// Whether to automatically fetch expanded show details on open.
  final bool autoFetchDetail;

  /// Whether this screen is embedded inside a split-pane detail panel.
  final bool embedded;

  @override
  State<PodcastDetailScreen> createState() => _PodcastDetailScreenState();
}

class _PodcastDetailScreenState extends State<PodcastDetailScreen> {
  PodcastDetailViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    final session = widget.authController.session;
    if (session != null) {
      _viewModel = PodcastDetailViewModel(
        itemId: widget.itemId,
        session: session,
        libraryRepository: widget.libraryRepository,
        downloadController: widget.downloadController,
        playbackPreferences: widget.playbackPreferences,
        loadImageHeaders: widget.loadImageHeaders,
        logger: widget.logger,
      )..start(autoFetchDetail: widget.autoFetchDetail);
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  Future<void> _showPodcastSettingsSheet(PodcastDetailViewModel vm) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final current = vm.showSettings;
            final theme = Theme.of(context);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.podcastSettingsTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.settingsPodcastAutoDownload,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        ChoiceChip(
                          label: Text(l10n.podcastSettingsUseGlobal),
                          selected: current?.autoDownloadCount == null,
                          onSelected: (_) => unawaited(
                            vm.saveShowSettings(
                              PodcastShowSettings(
                                autoDeletePlayed: current?.autoDeletePlayed,
                              ),
                            ),
                          ),
                        ),
                        for (final count
                            in PlaybackPreferencesController
                                .podcastAutoDownloadOptions)
                          ChoiceChip(
                            label: Text(
                              count == 0
                                  ? l10n.settingsPodcastAutoDownloadOff
                                  : l10n.settingsPodcastAutoDownloadCount(
                                      count,
                                    ),
                            ),
                            selected: current?.autoDownloadCount == count,
                            onSelected: (_) => unawaited(
                              vm.saveShowSettings(
                                PodcastShowSettings(
                                  autoDownloadCount: count,
                                  autoDeletePlayed: current?.autoDeletePlayed,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.settingsPodcastAutoDeletePlayed),
                      subtitle: Text(
                        l10n.settingsPodcastAutoDeletePlayedSubtitle,
                      ),
                      value: vm.effectiveAutoDeletePlayed,
                      onChanged: (value) => unawaited(
                        vm.saveShowSettings(
                          PodcastShowSettings(
                            autoDownloadCount: current?.autoDownloadCount,
                            autoDeletePlayed: value,
                          ),
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _viewModel;
    if (vm == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final show = vm.show;
        final episodes = vm.visibleEpisodes;
        final theme = Theme.of(context);
        final tokens = context.shelfTokens;

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !widget.embedded,
            title: Text(show?.title ?? l10n.podcastShowsTab),
            actions: <Widget>[
              IconButton(
                tooltip: l10n.podcastSettingsTitle,
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => unawaited(_showPodcastSettingsSheet(vm)),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: vm.refresh,
            child: CustomScrollView(
              slivers: <Widget>[
                if (show != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          BookCoverImage(
                            title: show.title,
                            size: 104,
                            coverUrl: vm.coverUrl,
                            headers: vm.imageHeaders,
                            enableNetworkImage: widget.enableNetworkImages,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  show.title,
                                  style: theme.textTheme.titleLarge,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (show.authorsDisplay.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    show.authorsDisplay,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: tokens.subtleMetaText,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  l10n.podcastEpisodesCount(
                                    vm.allEpisodes.length,
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      children: <Widget>[
                        _filterChip(
                          vm,
                          PodcastEpisodeFilter.all,
                          l10n.podcastFilterAll,
                        ),
                        const SizedBox(width: 8),
                        _filterChip(
                          vm,
                          PodcastEpisodeFilter.unplayed,
                          l10n.podcastFilterUnplayed,
                        ),
                        const SizedBox(width: 8),
                        _filterChip(
                          vm,
                          PodcastEpisodeFilter.inProgress,
                          l10n.podcastFilterInProgress,
                        ),
                        const SizedBox(width: 8),
                        _filterChip(
                          vm,
                          PodcastEpisodeFilter.downloaded,
                          l10n.podcastFilterDownloaded,
                        ),
                        const SizedBox(width: 12),
                        ActionChip(
                          avatar: const Icon(Icons.swap_vert_rounded, size: 18),
                          label: Text(
                            vm.sort == PodcastEpisodeSort.newestFirst
                                ? l10n.podcastSortNewest
                                : l10n.podcastSortOldest,
                          ),
                          onPressed: vm.toggleSort,
                        ),
                      ],
                    ),
                  ),
                ),
                if (episodes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(
                        l10n.podcastNoEpisodes,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                      ),
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: episodes.length,
                    separatorBuilder: (context, _) =>
                        Divider(height: 1, color: tokens.hairlineBorder),
                    itemBuilder: (context, index) {
                      final ep = episodes[index];
                      final task = vm.downloadTaskFor(ep.id);
                      return _EpisodeTile(
                        episode: ep,
                        downloadStatus: task?.status,
                        onPlay: show == null
                            ? null
                            : () {
                                unawaited(
                                  widget.playerController.playEpisode(show, ep),
                                );
                                widget.onOpenPlayer();
                              },
                        onDownloadToggle: show == null
                            ? null
                            : () {
                                if (task != null &&
                                    task.status ==
                                        DownloadStatus.completed.name) {
                                  unawaited(
                                    widget.downloadController
                                        .deleteEpisodeDownload(show.id, ep.id),
                                  );
                                } else {
                                  unawaited(
                                    widget.downloadController
                                        .enqueueEpisodeDownload(show, ep),
                                  );
                                }
                              },
                        onToggleFinished: () => unawaited(
                          vm.setEpisodeFinished(ep, isFinished: !ep.isFinished),
                        ),
                      );
                    },
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _filterChip(
    PodcastDetailViewModel vm,
    PodcastEpisodeFilter filter,
    String label,
  ) {
    return FilterChip(
      label: Text(label),
      selected: vm.filter == filter,
      onSelected: (_) => vm.setFilter(filter),
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  const new({
    required this.episode,
    required this.downloadStatus,
    required this.onPlay,
    required this.onDownloadToggle,
    required this.onToggleFinished,
  });

  final PodcastEpisodeSummary episode;
  final String? downloadStatus;
  final VoidCallback? onPlay;
  final VoidCallback? onDownloadToggle;
  final VoidCallback onToggleFinished;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final isDownloaded = downloadStatus == DownloadStatus.completed.name;
    final isQueuedOrActive =
        downloadStatus == DownloadStatus.queued.name ||
        downloadStatus == DownloadStatus.downloading.name;

    final metaParts = <String>[];
    if (episode.publishedAtMs > 0) {
      metaParts.add(
        DateFormat.yMMMd().format(
          DateTime.fromMillisecondsSinceEpoch(episode.publishedAtMs),
        ),
      );
    }
    if (episode.durationSec > 0) {
      final mins = (episode.durationSec / 60).round();
      metaParts.add('${mins}m');
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      episode.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: episode.isFinished
                            ? tokens.subtleMetaText
                            : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (metaParts.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        metaParts.join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.subtleMetaText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.bookDetailPlay,
                icon: const Icon(Icons.play_circle_fill_rounded),
                color: theme.colorScheme.primary,
                onPressed: onPlay,
              ),
              IconButton(
                tooltip: isDownloaded
                    ? l10n.downloadsDelete
                    : l10n.bookDetailDownload,
                icon: Icon(
                  isDownloaded
                      ? Icons.download_done_rounded
                      : isQueuedOrActive
                      ? Icons.downloading_rounded
                      : Icons.download_for_offline_outlined,
                ),
                onPressed: onDownloadToggle,
              ),
              PopupMenuButton<String>(
                onSelected: (_) => onToggleFinished(),
                itemBuilder: (context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'toggle',
                    child: Text(
                      episode.isFinished
                          ? l10n.podcastMarkUnplayed
                          : l10n.podcastMarkPlayed,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (episode.progress != null &&
              episode.progress!.progress > 0 &&
              !episode.isFinished) ...<Widget>[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: episode.progress!.progress.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: tokens.progressTrack,
              valueColor: AlwaysStoppedAnimation<Color>(tokens.progressFill),
            ),
          ],
        ],
      ),
    );
  }
}
