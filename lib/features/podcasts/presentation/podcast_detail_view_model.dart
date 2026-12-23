import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';

/// ViewModel managing podcast detail screen state: show metadata, reactive
/// episode list, filtering/sorting, per-show settings, and download policy
/// evaluation.
class PodcastDetailViewModel extends ChangeNotifier {
  /// Creates a [PodcastDetailViewModel].
  new({
    required this._itemId,
    required this._session,
    required this._libraryRepository,
    required this._downloadController,
    required this._playbackPreferences,
    required this._loadImageHeaders,
    required this._logger,
  });

  final String _itemId;
  final ServerSession _session;
  final LibraryRepository _libraryRepository;
  final DownloadController _downloadController;
  final PlaybackPreferencesController _playbackPreferences;
  final Future<Map<String, String>> Function() _loadImageHeaders;
  final AppLogger _logger;

  StreamSubscription<BookDetail?>? _detailSub;
  StreamSubscription<List<PodcastEpisodeSummary>>? _episodesSub;
  StreamSubscription<PodcastShowSettings?>? _settingsSub;

  BookSummary? _show;
  List<PodcastEpisodeSummary> _episodes = const <PodcastEpisodeSummary>[];
  PodcastShowSettings? _showSettings;
  Map<String, String> _imageHeaders = const <String, String>{};
  PodcastEpisodeFilter _filter = PodcastEpisodeFilter.all;
  PodcastEpisodeSort _sort = PodcastEpisodeSort.newestFirst;
  bool _isSyncing = false;
  bool _disposed = false;

  /// Cached podcast show summary, or `null` while loading.
  BookSummary? get show => _show;

  /// All cached episodes for this show.
  List<PodcastEpisodeSummary> get allEpisodes => _episodes;

  /// Per-show override settings (`null` means inheriting global settings).
  PodcastShowSettings? get showSettings => _showSettings;

  /// Effective auto-download count combining show override and global default.
  int get effectiveAutoDownloadCount =>
      _showSettings?.autoDownloadCount ??
      _playbackPreferences.podcastAutoDownloadCount;

  /// Effective auto-delete played flag combining override and global default.
  bool get effectiveAutoDeletePlayed =>
      _showSettings?.autoDeletePlayed ??
      _playbackPreferences.podcastAutoDeletePlayed;

  /// Authenticated HTTP headers for cover art.
  Map<String, String> get imageHeaders => _imageHeaders;

  /// Active episode filter.
  PodcastEpisodeFilter get filter => _filter;

  /// Active episode sort order.
  PodcastEpisodeSort get sort => _sort;

  /// Whether a server detail refresh is currently running.
  bool get isSyncing => _isSyncing;

  /// Subpath-safe cover URL for the podcast show, or `null` if absent.
  String? get coverUrl {
    final s = _show;
    if (s == null || !s.hasCover) return null;
    return AbsApiClient.buildCoverUrl(baseUrl: _session.baseUrl, itemId: s.id);
  }

  /// Filtered and sorted episodes for display.
  List<PodcastEpisodeSummary> get visibleEpisodes {
    final filtered =
        _episodes
            .where((ep) {
              switch (_filter) {
                case PodcastEpisodeFilter.all:
                  return true;
                case PodcastEpisodeFilter.unplayed:
                  return !ep.isFinished;
                case PodcastEpisodeFilter.inProgress:
                  return ep.isInProgress;
                case PodcastEpisodeFilter.downloaded:
                  final task = _downloadController.taskForEpisode(
                    _itemId,
                    ep.id,
                  );
                  return task != null &&
                      task.status == DownloadStatus.completed.name;
              }
            })
            .toList(growable: true)
          ..sort((a, b) {
            final cmp = a.publishedAtMs.compareTo(b.publishedAtMs);
            final resolved = cmp != 0
                ? cmp
                : a.addedAtMs.compareTo(b.addedAtMs);
            return _sort == PodcastEpisodeSort.newestFirst
                ? -resolved
                : resolved;
          });
    return List<PodcastEpisodeSummary>.unmodifiable(filtered);
  }

  /// Returns the current [DownloadTask] for [episodeId], if any.
  DownloadTask? downloadTaskFor(String episodeId) =>
      _downloadController.taskForEpisode(_itemId, episodeId);

  /// Starts reactive streams and optionally triggers a server detail sync.
  void start({bool autoFetchDetail = true}) {
    _downloadController.addListener(_onExternalChange);
    _playbackPreferences.addListener(_onExternalChange);

    _detailSub = _libraryRepository
        .watchBookDetail(_session.serverId, _itemId)
        .listen((detail) {
          if (_disposed) return;
          _show = detail?.book;
          notifyListeners();
        });
    _episodesSub = _libraryRepository
        .watchPodcastEpisodes(_session.serverId, _itemId)
        .listen((episodes) {
          if (_disposed) return;
          _episodes = episodes;
          notifyListeners();
        });
    _settingsSub = _libraryRepository
        .watchPodcastSettings(_session.serverId, _itemId)
        .listen((settings) {
          if (_disposed) return;
          _showSettings = settings;
          notifyListeners();
        });
    unawaited(_loadHeaders());
    if (autoFetchDetail) {
      unawaited(refresh());
    }
  }

  Future<void> _loadHeaders() async {
    final headers = await _loadImageHeaders();
    if (_disposed) return;
    _imageHeaders = headers;
    notifyListeners();
  }

  void _onExternalChange() {
    if (!_disposed) notifyListeners();
  }

  /// Refreshes expanded podcast metadata & episodes from the server, then
  /// applies auto-download and auto-cleanup policies.
  Future<void> refresh() async {
    if (_disposed || _isSyncing) return;
    _isSyncing = true;
    notifyListeners();
    try {
      await _libraryRepository.syncBookDetail(_session, _itemId);
      if (_disposed) return;
      final freshDetail = await _libraryRepository
          .watchBookDetail(_session.serverId, _itemId)
          .first;
      final freshEpisodes = await _libraryRepository
          .watchPodcastEpisodes(_session.serverId, _itemId)
          .first;
      final currentShow = freshDetail?.book ?? _show;
      if (!_disposed && currentShow != null) {
        await _downloadController.applyPodcastPoliciesForShow(
          podcast: currentShow,
          episodes: freshEpisodes,
          effectiveAutoDownloadCount: effectiveAutoDownloadCount,
          effectiveAutoDeletePlayed: effectiveAutoDeletePlayed,
        );
      }
    } on Object catch (err) {
      _logger.warning(
        'Failed to refresh podcast $_itemId: $err',
        scope: 'podcasts',
      );
    } finally {
      if (!_disposed) {
        _isSyncing = false;
        notifyListeners();
      }
    }
  }

  /// Updates the active episode filter.
  void setFilter(PodcastEpisodeFilter value) {
    if (_filter == value) return;
    _filter = value;
    notifyListeners();
  }

  /// Toggles between newest-first and oldest-first sorting.
  void toggleSort() {
    _sort = _sort == PodcastEpisodeSort.newestFirst
        ? PodcastEpisodeSort.oldestFirst
        : PodcastEpisodeSort.newestFirst;
    notifyListeners();
  }

  /// Saves per-show override [settings] for this podcast.
  Future<void> saveShowSettings(PodcastShowSettings settings) async {
    await _libraryRepository.savePodcastSettings(
      _session.serverId,
      _itemId,
      settings,
    );
  }

  /// Marks [episode] as finished or unfinished.
  Future<void> setEpisodeFinished(
    PodcastEpisodeSummary episode, {
    required bool isFinished,
  }) async {
    await _libraryRepository.setEpisodeFinished(
      _session,
      _itemId,
      episode.id,
      isFinished: isFinished,
      durationSec: episode.durationSec,
    );
    if (isFinished && effectiveAutoDeletePlayed) {
      await _downloadController.deleteEpisodeDownload(_itemId, episode.id);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _downloadController.removeListener(_onExternalChange);
    _playbackPreferences.removeListener(_onExternalChange);
    unawaited(_detailSub?.cancel());
    unawaited(_episodesSub?.cancel());
    unawaited(_settingsSub?.cancel());
    super.dispose();
  }
}
