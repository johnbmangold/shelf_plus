import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/domain/download_transport.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_download_policy.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

/// Offline audiobook download manager supporting sequential queue execution,
/// byte-range pause/resume, Wi-Fi-only gating, and finished auto-cleanup.
class DownloadController extends ChangeNotifier {
  /// Creates a [DownloadController].
  new({
    required this._apiClient,
    required this._database,
    required this._authController,
    required this._connectivityService,
    required this._transport,
    required this._logger,
    Future<Directory> Function()? getDownloadsRoot,
    DateTime Function()? now,
  }) : _getDownloadsRoot = getDownloadsRoot ?? _defaultDownloadsRoot,
       _now = now ?? DateTime.now {
    _connectivitySub = _connectivityService.onStatusChanged.listen(
      _onConnectivityChanged,
    );
    _authController.addListener(_handleAuthChanged);
    scheduleMicrotask(() {
      if (!_disposed) {
        unawaited(_ensurePreferencesLoaded());
        _bindServer(_authController.session?.serverId);
      }
    });
  }

  /// Error marker used when a task is paused solely awaiting Wi-Fi.
  static const String waitingForWifiMarker = 'waiting_for_wifi';

  static const String _prefWifiOnly = 'downloads_wifi_only';
  static const String _prefAutoDelete = 'downloads_auto_delete_finished';

  static Future<Directory> _defaultDownloadsRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}downloads');
  }

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final AuthController _authController;
  final ConnectivityService _connectivityService;
  final DownloadTransport _transport;
  final AppLogger _logger;
  final Future<Directory> Function() _getDownloadsRoot;
  final DateTime Function() _now;

  Future<void>? _prefsLoaded;
  StreamSubscription<NetworkConnectionType>? _connectivitySub;
  StreamSubscription<List<DownloadedBookRow>>? _downloadsSub;
  StreamSubscription<List<DownloadTask>>? _tasksSub;

  String? _boundServerId;
  List<DownloadedBookRow> _downloads = const <DownloadedBookRow>[];
  Map<(String, String), DownloadTask> _tasksByKey =
      const <(String, String), DownloadTask>{};
  bool _wifiOnly = true;
  bool _autoDeleteFinished = false;
  bool _isWorkerRunning = false;
  (String, String)? _activeTaskKey;
  Future<void>? _activeDownloadFuture;
  CancelToken? _activeCancelToken;
  String? _activeCancelReason;
  final Set<(String, String)> _deletingTaskKeys = <(String, String)>{};
  bool _disposed = false;

  /// Reactive downloaded & queued books for the active server.
  List<DownloadedBookRow> get downloads => _downloads;

  /// Whether downloads are restricted to Wi-Fi networks.
  bool get wifiOnly => _wifiOnly;

  /// Whether completed books are deleted automatically when marked finished.
  bool get autoDeleteFinished => _autoDeleteFinished;

  /// Total bytes currently consumed by downloaded/partial tasks on this server.
  int get totalBytesUsed =>
      _downloads.fold<int>(0, (sum, row) => sum + row.task.bytesDownloaded);

  /// Returns the [DownloadTask] for [itemId], or `null` if not downloaded.
  DownloadTask? taskForBook(String itemId) => _tasksByKey[(itemId, '')];

  /// Returns the [DownloadTask] for podcast episode [episodeId] of [itemId],
  /// or `null` if not downloaded.
  DownloadTask? taskForEpisode(String itemId, String episodeId) =>
      _tasksByKey[(itemId, episodeId)];

  /// Resolves verified local tracks for offline playback, or returns `null` if
  /// not fully downloaded or files are missing.
  Future<List<DownloadedTrack>?> resolveLocalTracks(
    String serverId,
    String itemId, {
    String episodeId = '',
  }) async {
    final task = await _database.getDownloadTask(
      serverId,
      itemId,
      episodeId: episodeId,
    );
    if (task == null || task.status != DownloadStatus.completed.name) {
      return null;
    }
    final tracks = await _database.getDownloadedTracks(
      serverId,
      itemId,
      episodeId: episodeId,
    );
    if (tracks.isEmpty) return null;
    for (final track in tracks) {
      final file = File(track.localPath);
      if (!track.isComplete || !file.existsSync() || file.lengthSync() <= 0) {
        return null;
      }
    }
    return tracks;
  }

  /// Resolves verified local tracks for a downloaded podcast episode.
  Future<List<DownloadedTrack>?> resolveLocalEpisodeTracks(
    String serverId,
    String itemId,
    String episodeId,
  ) => resolveLocalTracks(serverId, itemId, episodeId: episodeId);

  /// Queues podcast [episode] of [podcast] for offline download.
  Future<void> enqueueEpisodeDownload(
    BookSummary podcast,
    PodcastEpisodeSummary episode,
  ) async {
    await _ensurePreferencesLoaded();
    final session = _authController.session;
    if (session == null || episode.audioIno.isEmpty) return;

    final existing = await _database.getDownloadTask(
      session.serverId,
      podcast.id,
      episodeId: episode.id,
    );
    if (existing != null &&
        existing.status == DownloadStatus.completed.name &&
        await resolveLocalEpisodeTracks(
              session.serverId,
              podcast.id,
              episode.id,
            ) !=
            null) {
      return;
    }

    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    final shouldPauseForWifi =
        _wifiOnly &&
        _connectivityService.currentStatus != NetworkConnectionType.wifi;
    await _database.upsertDownloadTask(
      DownloadTasksCompanion.insert(
        serverId: session.serverId,
        libraryItemId: podcast.id,
        episodeId: Value<String>(episode.id),
        status: shouldPauseForWifi
            ? DownloadStatus.paused.name
            : DownloadStatus.queued.name,
        bytesDownloaded: Value<int>(existing?.bytesDownloaded ?? 0),
        totalBytes: Value<int>(existing?.totalBytes ?? episode.sizeBytes),
        trackCount: const Value<int>(1),
        completedTracks: Value<int>(existing?.completedTracks ?? 0),
        errorMessage: Value<String?>(
          shouldPauseForWifi ? waitingForWifiMarker : null,
        ),
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      ),
    );

    if (!shouldPauseForWifi) {
      unawaited(_processQueue());
    }
  }

  /// Deletes offline files and task state for podcast episode [episodeId].
  Future<void> deleteEpisodeDownload(String itemId, String episodeId) async {
    final session = _authController.session;
    if (session == null || session.isLocal) return;

    final taskKey = (itemId, episodeId);
    _deletingTaskKeys.add(taskKey);
    if (_activeTaskKey == taskKey && _activeCancelToken != null) {
      _activeCancelReason = 'delete';
      _activeCancelToken!.cancel('delete');
      final activeFuture = _activeDownloadFuture;
      if (activeFuture != null) {
        await activeFuture.catchError((_) {});
      }
    }

    try {
      final root = await _getDownloadsRoot();
      final tracks = await _database.getDownloadedTracks(
        session.serverId,
        itemId,
        episodeId: episodeId,
      );
      for (final track in tracks) {
        if (!_isInsideDirectory(track.localPath, root)) continue;
        final file = File(track.localPath);
        if (file.existsSync()) {
          try {
            file.deleteSync();
          } on Object {
            // Ignore best-effort file cleanup errors.
          }
        }
        final partFile = File('${track.localPath}.part');
        if (partFile.existsSync()) {
          try {
            partFile.deleteSync();
          } on Object {
            // Ignore best-effort file cleanup errors.
          }
        }
      }
      await _database.deleteDownloadForBook(
        session.serverId,
        itemId,
        episodeId: episodeId,
      );
    } finally {
      _deletingTaskKeys.remove(taskKey);
    }
  }

  static bool _isInsideDirectory(String filePath, Directory root) {
    final normalizedRoot = root.absolute.path.endsWith(Platform.pathSeparator)
        ? root.absolute.path
        : '${root.absolute.path}${Platform.pathSeparator}';
    return File(filePath).absolute.path.startsWith(normalizedRoot);
  }

  /// Evaluates podcast auto-download and auto-cleanup policies for [podcast].
  Future<void> applyPodcastPoliciesForShow({
    required BookSummary podcast,
    required List<PodcastEpisodeSummary> episodes,
    required int effectiveAutoDownloadCount,
    required bool effectiveAutoDeletePlayed,
  }) async {
    final existingEpisodeIds = <String>{
      for (final entry in _tasksByKey.entries)
        if (entry.key.$1 == podcast.id && entry.key.$2.isNotEmpty) entry.key.$2,
    };
    final downloadedEpisodeIds = <String>{
      for (final entry in _tasksByKey.entries)
        if (entry.key.$1 == podcast.id &&
            entry.key.$2.isNotEmpty &&
            entry.value.status == DownloadStatus.completed.name)
          entry.key.$2,
    };

    final toCleanup = PodcastDownloadPolicy.selectPlayedEpisodesToCleanup(
      episodes: episodes,
      downloadedEpisodeIds: downloadedEpisodeIds,
      autoDeletePlayed: effectiveAutoDeletePlayed,
    );
    for (final episodeId in toCleanup) {
      await deleteEpisodeDownload(podcast.id, episodeId);
    }

    final toDownload = PodcastDownloadPolicy.selectEpisodesToAutoDownload(
      episodes: episodes,
      existingDownloadEpisodeIds: existingEpisodeIds,
      autoDownloadCount: effectiveAutoDownloadCount,
    );
    for (final episode in toDownload) {
      await enqueueEpisodeDownload(podcast, episode);
    }
  }

  /// Queues [book] for offline download and starts transfers if permitted.
  Future<void> enqueueDownload(BookSummary book) async {
    await _ensurePreferencesLoaded();
    final session = _authController.session;
    if (session == null) return;

    final existing = await _database.getDownloadTask(session.serverId, book.id);
    if (existing != null &&
        existing.status == DownloadStatus.completed.name &&
        await resolveLocalTracks(session.serverId, book.id) != null) {
      return;
    }

    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    final shouldPauseForWifi =
        _wifiOnly &&
        _connectivityService.currentStatus != NetworkConnectionType.wifi;
    await _database.upsertDownloadTask(
      DownloadTasksCompanion.insert(
        serverId: session.serverId,
        libraryItemId: book.id,
        status: shouldPauseForWifi
            ? DownloadStatus.paused.name
            : DownloadStatus.queued.name,
        bytesDownloaded: Value<int>(existing?.bytesDownloaded ?? 0),
        totalBytes: Value<int>(existing?.totalBytes ?? 0),
        trackCount: Value<int>(existing?.trackCount ?? 0),
        completedTracks: Value<int>(existing?.completedTracks ?? 0),
        errorMessage: Value<String?>(
          shouldPauseForWifi ? waitingForWifiMarker : null,
        ),
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      ),
    );

    if (!shouldPauseForWifi) {
      unawaited(_processQueue());
    }
  }

  /// Pauses an active or queued download for [itemId] (and optional
  /// [episodeId]), retaining `.part` bytes on disk.
  Future<void> pauseDownload(
    String itemId, {
    String episodeId = '',
    String reason = 'user',
  }) async {
    final session = _authController.session;
    if (session == null) return;

    if (_activeTaskKey == (itemId, episodeId) && _activeCancelToken != null) {
      _activeCancelReason = reason;
      _activeCancelToken!.cancel(reason);
      return;
    }

    final existing = await _database.getDownloadTask(
      session.serverId,
      itemId,
      episodeId: episodeId,
    );
    if (existing == null) return;
    await _database.updateDownloadTask(
      session.serverId,
      itemId,
      DownloadTasksCompanion(
        status: Value<String>(DownloadStatus.paused.name),
        errorMessage: Value<String?>(
          reason == waitingForWifiMarker ? waitingForWifiMarker : null,
        ),
        updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
      ),
      episodeId: episodeId,
    );
  }

  /// Resumes a paused or failed download for [itemId] (and optional
  /// [episodeId]).
  Future<void> resumeDownload(String itemId, {String episodeId = ''}) async {
    await _ensurePreferencesLoaded();
    final session = _authController.session;
    if (session == null) return;
    final existing = await _database.getDownloadTask(
      session.serverId,
      itemId,
      episodeId: episodeId,
    );
    if (existing == null) return;

    final blockedByWifi =
        _wifiOnly &&
        _connectivityService.currentStatus != NetworkConnectionType.wifi;
    await _database.updateDownloadTask(
      session.serverId,
      itemId,
      DownloadTasksCompanion(
        status: Value<String>(
          blockedByWifi
              ? DownloadStatus.paused.name
              : DownloadStatus.queued.name,
        ),
        errorMessage: Value<String?>(
          blockedByWifi ? waitingForWifiMarker : null,
        ),
        updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
      ),
      episodeId: episodeId,
    );
    if (!blockedByWifi) {
      unawaited(_processQueue());
    }
  }

  /// Cancels any active transfer and deletes offline files for [itemId] (or a
  /// single podcast episode when [episodeId] is non-empty).
  Future<void> cancelAndDeleteDownload(
    String itemId, {
    String episodeId = '',
  }) async {
    if (episodeId.isNotEmpty) {
      await deleteEpisodeDownload(itemId, episodeId);
      return;
    }

    final session = _authController.session;
    if (session == null || session.isLocal) return;

    final taskKey = (itemId, '');
    _deletingTaskKeys.add(taskKey);
    if (_activeTaskKey?.$1 == itemId && _activeCancelToken != null) {
      _activeCancelReason = 'delete';
      _activeCancelToken!.cancel('delete');
      final activeFuture = _activeDownloadFuture;
      if (activeFuture != null) {
        await activeFuture.catchError((_) {});
      }
    }

    try {
      final root = await _getDownloadsRoot();
      final itemDir = Directory(
        '${root.path}${Platform.pathSeparator}${session.serverId}'
        '${Platform.pathSeparator}$itemId',
      );
      if (itemDir.existsSync()) {
        await itemDir.delete(recursive: true);
      }
      await _database.deleteDownloadForBook(session.serverId, itemId);
    } finally {
      _deletingTaskKeys.remove(taskKey);
    }
  }

  /// Deletes all downloaded books and pending transfers for the active server.
  Future<void> deleteAllDownloads() async {
    final keys = _downloads
        .map((row) => (row.task.libraryItemId, row.task.episodeId))
        .toList(growable: false);
    for (final (itemId, episodeId) in keys) {
      await cancelAndDeleteDownload(itemId, episodeId: episodeId);
    }
  }

  /// Updates the Wi-Fi-only preference and pauses/resumes active queue items.
  Future<void> setWifiOnly(bool value) async {
    if (_wifiOnly == value) return;
    _wifiOnly = value;
    notifyListeners();
    await _database.setPreference(_prefWifiOnly, value.toString());

    if (value &&
        _connectivityService.currentStatus != NetworkConnectionType.wifi) {
      if (_activeTaskKey != null) {
        await pauseDownload(
          _activeTaskKey!.$1,
          episodeId: _activeTaskKey!.$2,
          reason: waitingForWifiMarker,
        );
      }
      final queued = _downloads
          .where((row) => row.task.status == DownloadStatus.queued.name)
          .toList(growable: false);
      for (final row in queued) {
        await pauseDownload(
          row.task.libraryItemId,
          episodeId: row.task.episodeId,
          reason: waitingForWifiMarker,
        );
      }
    } else if (!value ||
        _connectivityService.currentStatus == NetworkConnectionType.wifi) {
      await _resumeWaitingForWifiTasks();
    }
  }

  /// Updates the auto-delete finished preference.
  Future<void> setAutoDeleteFinished(bool value) async {
    if (_autoDeleteFinished == value) return;
    _autoDeleteFinished = value;
    notifyListeners();
    await _database.setPreference(_prefAutoDelete, value.toString());
  }

  /// Deletes offline files for [itemId] when [autoDeleteFinished] is enabled.
  Future<void> handleBookFinished(String itemId) async {
    await _ensurePreferencesLoaded();
    if (!_autoDeleteFinished) return;
    final session = _authController.session;
    if (session == null || session.isLocal) return;
    final task = await _database.getDownloadTask(session.serverId, itemId);
    if (task != null && task.status == DownloadStatus.completed.name) {
      await cancelAndDeleteDownload(itemId);
    }
  }

  Future<void> _ensurePreferencesLoaded() =>
      _prefsLoaded ??= _loadPreferences();

  Future<void> _loadPreferences() async {
    final wifiRaw = await _database.getPreference(_prefWifiOnly);
    final autoDeleteRaw = await _database.getPreference(_prefAutoDelete);
    if (_disposed) return;
    if (wifiRaw != null) {
      _wifiOnly = wifiRaw == 'true';
    }
    if (autoDeleteRaw != null) {
      _autoDeleteFinished = autoDeleteRaw == 'true';
    }
    notifyListeners();
  }

  Future<void> _processQueue() async {
    await _ensurePreferencesLoaded();
    if (_disposed || _isWorkerRunning) return;
    _isWorkerRunning = true;

    try {
      while (!_disposed) {
        final session = _authController.session;
        if (session == null) break;

        if (_wifiOnly &&
            _connectivityService.currentStatus != NetworkConnectionType.wifi) {
          break;
        }
        if (_connectivityService.currentStatus ==
            NetworkConnectionType.offline) {
          break;
        }

        final tasks = await _database.getDownloadTasks(session.serverId);
        final next =
            tasks
                .where((t) => t.status == DownloadStatus.queued.name)
                .toList(growable: false)
              ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
        if (next.isEmpty) break;

        final downloadFuture = _downloadBook(
          serverId: session.serverId,
          baseUrl: session.baseUrl,
          task: next.first,
        );
        _activeDownloadFuture = downloadFuture;
        try {
          await downloadFuture;
        } finally {
          if (_activeDownloadFuture == downloadFuture) {
            _activeDownloadFuture = null;
          }
        }
      }
    } finally {
      _isWorkerRunning = false;
    }
  }

  bool _isDeletingTask(String itemId, String episodeId) =>
      _deletingTaskKeys.contains((itemId, episodeId)) ||
      _deletingTaskKeys.contains((itemId, ''));

  Future<void> _downloadBook({
    required String serverId,
    required String baseUrl,
    required DownloadTask task,
  }) async {
    final itemId = task.libraryItemId;
    final episodeId = task.episodeId;
    if (_isDeletingTask(itemId, episodeId)) return;

    _activeTaskKey = (itemId, episodeId);
    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;
    _activeCancelReason = null;

    try {
      var tracks = await _database.getDownloadedTracks(
        serverId,
        itemId,
        episodeId: episodeId,
      );
      if (tracks.isEmpty) {
        final expanded = await _apiClient.fetchItemExpanded(
          baseUrl: baseUrl,
          itemId: itemId,
        );
        final root = await _getDownloadsRoot();
        final bookDirPath =
            '${root.path}${Platform.pathSeparator}$serverId'
            '${Platform.pathSeparator}$itemId';
        if (episodeId.isNotEmpty) {
          final match = expanded.episodes.where((e) => e.id == episodeId);
          if (match.isEmpty || match.first.audioIno.isEmpty) {
            throw StateError('No downloadable audio file found for episode.');
          }
          final ep = match.first;
          final ext = _extensionForFilename(ep.audioFilename);
          final localPath =
              '$bookDirPath${Platform.pathSeparator}episodes'
              '${Platform.pathSeparator}$episodeId'
              '${Platform.pathSeparator}track_000$ext';
          await _database.replaceDownloadedTracks(
            serverId,
            itemId,
            <DownloadedTracksCompanion>[
              DownloadedTracksCompanion.insert(
                serverId: serverId,
                libraryItemId: itemId,
                episodeId: Value<String>(episodeId),
                trackIndex: 0,
                ino: ep.audioIno,
                title: ep.title,
                contentUrl: '/api/items/$itemId/file/${ep.audioIno}/download',
                localPath: localPath,
                startOffsetSec: const Value<double>(0),
                durationSec: Value<double>(ep.durationSec),
                expectedBytes: Value<int>(ep.sizeBytes),
              ),
            ],
            episodeId: episodeId,
          );
          tracks = await _database.getDownloadedTracks(
            serverId,
            itemId,
            episodeId: episodeId,
          );
        } else {
          if (expanded.chapters.isNotEmpty) {
            await _database.replaceChapters(
              serverId,
              itemId,
              <ChaptersCompanion>[
                for (var i = 0; i < expanded.chapters.length; i++)
                  ChaptersCompanion.insert(
                    serverId: serverId,
                    libraryItemId: itemId,
                    chapterIndex: i,
                    title: expanded.chapters[i].title.isNotEmpty
                        ? expanded.chapters[i].title
                        : 'Chapter ${i + 1}',
                    startSec: expanded.chapters[i].start,
                    endSec: expanded.chapters[i].end,
                  ),
              ],
            );
          }
          final audioFiles = expanded.audioFiles;
          if (audioFiles.isEmpty) {
            throw StateError('No downloadable audio files reported by server.');
          }

          var offset = 0.0;
          final companions = <DownloadedTracksCompanion>[];
          for (var i = 0; i < audioFiles.length; i++) {
            final file = audioFiles[i];
            final ext = _extensionForFilename(file.filename);
            final localPath =
                '$bookDirPath${Platform.pathSeparator}'
                'track_${i.toString().padLeft(3, '0')}$ext';
            companions.add(
              DownloadedTracksCompanion.insert(
                serverId: serverId,
                libraryItemId: itemId,
                trackIndex: i,
                ino: file.ino,
                title: file.title.isNotEmpty ? file.title : 'Track ${i + 1}',
                contentUrl: '/api/items/$itemId/file/${file.ino}/download',
                localPath: localPath,
                startOffsetSec: Value<double>(offset),
                durationSec: Value<double>(file.durationSec),
                expectedBytes: Value<int>(file.sizeBytes),
              ),
            );
            offset += file.durationSec;
          }
          await _database.replaceDownloadedTracks(serverId, itemId, companions);
          tracks = await _database.getDownloadedTracks(serverId, itemId);
        }
      }

      final knownExpectedByIndex = <int, int>{
        for (final t in tracks) t.trackIndex: t.expectedBytes,
      };
      var totalExpected = knownExpectedByIndex.values.fold<int>(
        0,
        (sum, v) => sum + v,
      );
      var totalReceived = tracks.fold<int>(
        0,
        (sum, t) => sum + t.downloadedBytes,
      );
      var completedCount = tracks.where((t) => t.isComplete).length;

      await _database.updateDownloadTask(
        serverId,
        itemId,
        DownloadTasksCompanion(
          status: Value<String>(DownloadStatus.downloading.name),
          bytesDownloaded: Value<int>(totalReceived),
          totalBytes: Value<int>(totalExpected),
          trackCount: Value<int>(tracks.length),
          completedTracks: Value<int>(completedCount),
          errorMessage: const Value<String?>(null),
          updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
        ),
        episodeId: episodeId,
      );

      for (final track in tracks) {
        if (track.isComplete) continue;
        if (cancelToken.isCancelled || _isDeletingTask(itemId, episodeId)) {
          break;
        }

        final url = AbsApiClient.buildAudioFileUrl(
          baseUrl: baseUrl,
          itemId: itemId,
          ino: track.ino,
        );

        final previousTrackBytes = track.downloadedBytes;
        var lastPersistedTrackBytes = previousTrackBytes;

        final result = await _transport.downloadTrack(
          url: url,
          destinationPath: track.localPath,
          existingBytes: previousTrackBytes,
          expectedBytes: track.expectedBytes,
          cancelToken: cancelToken,
          wifiOnly: _wifiOnly,
          onProgress: (received, trackTotal) {
            final expected = track.expectedBytes > 0
                ? track.expectedBytes
                : trackTotal;
            final delta = received - lastPersistedTrackBytes;
            if (delta < 0) return;
            lastPersistedTrackBytes = received;
            totalReceived += delta;
            if (track.expectedBytes == 0 && expected > 0) {
              knownExpectedByIndex[track.trackIndex] = expected;
              totalExpected = knownExpectedByIndex.values.fold<int>(
                0,
                (sum, v) => sum + v,
              );
            }
            unawaited(
              _persistProgressSnapshot(
                serverId: serverId,
                itemId: itemId,
                episodeId: episodeId,
                trackIndex: track.trackIndex,
                trackBytes: received,
                expectedTrackBytes: expected,
                totalDownloaded: totalReceived,
                totalExpected: totalExpected,
              ),
            );
          },
        );

        final finalDelta = result.totalBytes - lastPersistedTrackBytes;
        if (finalDelta > 0) {
          totalReceived += finalDelta;
        }
        completedCount++;
        await _database.updateDownloadedTrackProgress(
          serverId: serverId,
          libraryItemId: itemId,
          episodeId: episodeId,
          trackIndex: track.trackIndex,
          downloadedBytes: result.totalBytes,
          expectedBytes: result.totalBytes,
          isComplete: true,
        );
      }

      if (cancelToken.isCancelled || _isDeletingTask(itemId, episodeId)) {
        if (!_isDeletingTask(itemId, episodeId)) {
          await _markPaused(
            serverId,
            itemId,
            totalReceived,
            episodeId: episodeId,
          );
        }
        return;
      }

      final finalTracks = await _database.getDownloadedTracks(
        serverId,
        itemId,
        episodeId: episodeId,
      );
      final finalBytes = finalTracks.fold<int>(
        0,
        (sum, t) => sum + t.downloadedBytes,
      );
      await _database.updateDownloadTask(
        serverId,
        itemId,
        DownloadTasksCompanion(
          status: Value<String>(DownloadStatus.completed.name),
          bytesDownloaded: Value<int>(finalBytes),
          totalBytes: Value<int>(finalBytes),
          trackCount: Value<int>(finalTracks.length),
          completedTracks: Value<int>(finalTracks.length),
          errorMessage: const Value<String?>(null),
          updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
        ),
        episodeId: episodeId,
      );
    } on DioException catch (err) {
      if (CancelToken.isCancel(err) || cancelToken.isCancelled) {
        if (!_isDeletingTask(itemId, episodeId)) {
          final currentTracks = await _database.getDownloadedTracks(
            serverId,
            itemId,
            episodeId: episodeId,
          );
          final sumBytes = currentTracks.fold<int>(
            0,
            (sum, t) => sum + t.downloadedBytes,
          );
          await _markPaused(serverId, itemId, sumBytes, episodeId: episodeId);
        }
      } else {
        await _markFailed(
          serverId,
          itemId,
          err.message ?? 'Download failed',
          episodeId: episodeId,
        );
      }
    } on Object catch (err, stackTrace) {
      if (cancelToken.isCancelled && !_isDeletingTask(itemId, episodeId)) {
        final currentTracks = await _database.getDownloadedTracks(
          serverId,
          itemId,
          episodeId: episodeId,
        );
        final sumBytes = currentTracks.fold<int>(
          0,
          (sum, t) => sum + t.downloadedBytes,
        );
        await _markPaused(serverId, itemId, sumBytes, episodeId: episodeId);
      } else if (!_isDeletingTask(itemId, episodeId)) {
        _logger.warning(
          'Download failed for $itemId',
          scope: 'downloads',
          error: err,
          stackTrace: stackTrace,
        );
        await _markFailed(
          serverId,
          itemId,
          _formatErrorMessage(err),
          episodeId: episodeId,
        );
      }
    } finally {
      _activeTaskKey = null;
      _activeCancelToken = null;
      _activeCancelReason = null;
    }
  }

  Future<void> _persistProgressSnapshot({
    required String serverId,
    required String itemId,
    required int trackIndex,
    required int trackBytes,
    required int expectedTrackBytes,
    required int totalDownloaded,
    required int totalExpected,
    String episodeId = '',
  }) async {
    if (_disposed || _isDeletingTask(itemId, episodeId)) return;
    await _database.updateDownloadedTrackProgress(
      serverId: serverId,
      libraryItemId: itemId,
      episodeId: episodeId,
      trackIndex: trackIndex,
      downloadedBytes: trackBytes,
      expectedBytes: expectedTrackBytes > 0 ? expectedTrackBytes : null,
    );
    await _database.updateDownloadTask(
      serverId,
      itemId,
      DownloadTasksCompanion(
        bytesDownloaded: Value<int>(totalDownloaded),
        totalBytes: Value<int>(totalExpected),
        updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
      ),
      episodeId: episodeId,
    );
  }

  Future<void> _markPaused(
    String serverId,
    String itemId,
    int bytes, {
    String episodeId = '',
  }) {
    final reason = _activeCancelReason == waitingForWifiMarker
        ? waitingForWifiMarker
        : null;
    return _database.updateDownloadTask(
      serverId,
      itemId,
      DownloadTasksCompanion(
        status: Value<String>(DownloadStatus.paused.name),
        bytesDownloaded: Value<int>(bytes),
        errorMessage: Value<String?>(reason),
        updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
      ),
      episodeId: episodeId,
    );
  }

  Future<void> _markFailed(
    String serverId,
    String itemId,
    String message, {
    String episodeId = '',
  }) {
    return _database.updateDownloadTask(
      serverId,
      itemId,
      DownloadTasksCompanion(
        status: Value<String>(DownloadStatus.failed.name),
        errorMessage: Value<String?>(message),
        updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
      ),
      episodeId: episodeId,
    );
  }

  Future<void> _resumeWaitingForWifiTasks() async {
    final session = _authController.session;
    if (session == null) return;
    final tasks = await _database.getDownloadTasks(session.serverId);
    final waiting = tasks
        .where(
          (task) =>
              task.status == DownloadStatus.paused.name &&
              task.errorMessage == waitingForWifiMarker,
        )
        .toList(growable: false);
    for (final task in waiting) {
      await _database.updateDownloadTask(
        session.serverId,
        task.libraryItemId,
        DownloadTasksCompanion(
          status: Value<String>(DownloadStatus.queued.name),
          errorMessage: const Value<String?>(null),
          updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
        ),
        episodeId: task.episodeId,
      );
    }
    if (waiting.isNotEmpty) {
      unawaited(_processQueue());
    }
  }

  Future<void> _handleOnlineReconnect() async {
    await _resumeWaitingForWifiTasks();
    await _processQueue();
  }

  void _onConnectivityChanged(NetworkConnectionType next) {
    if (_wifiOnly && next != NetworkConnectionType.wifi) {
      if (_activeTaskKey != null) {
        unawaited(
          pauseDownload(
            _activeTaskKey!.$1,
            episodeId: _activeTaskKey!.$2,
            reason: waitingForWifiMarker,
          ),
        );
      }
      final queued = _downloads
          .where((row) => row.task.status == DownloadStatus.queued.name)
          .toList(growable: false);
      for (final row in queued) {
        unawaited(
          pauseDownload(
            row.task.libraryItemId,
            episodeId: row.task.episodeId,
            reason: waitingForWifiMarker,
          ),
        );
      }
      return;
    }
    if (next == NetworkConnectionType.wifi ||
        (!_wifiOnly && next != NetworkConnectionType.offline)) {
      unawaited(_handleOnlineReconnect());
    }
  }

  void _handleAuthChanged() {
    _bindServer(_authController.session?.serverId);
  }

  void _bindServer(String? serverId) {
    if (_boundServerId == serverId) return;
    _boundServerId = serverId;
    if (_activeTaskKey != null && _activeCancelToken != null) {
      _activeCancelReason = 'signOut';
      _activeCancelToken!.cancel('signOut');
    }
    unawaited(_downloadsSub?.cancel());
    unawaited(_tasksSub?.cancel());
    _downloadsSub = null;
    _tasksSub = null;

    if (serverId == null) {
      _downloads = const <DownloadedBookRow>[];
      _tasksByKey = const <(String, String), DownloadTask>{};
      if (!_disposed) notifyListeners();
      return;
    }

    _downloadsSub = _database.watchDownloadedBooks(serverId).listen((rows) {
      if (_disposed) return;
      _downloads = rows;
      notifyListeners();
    });
    _tasksSub = _database.watchDownloadTasks(serverId).listen((tasks) {
      if (_disposed) return;
      _tasksByKey = <(String, String), DownloadTask>{
        for (final task in tasks) (task.libraryItemId, task.episodeId): task,
      };
      notifyListeners();
    });
    unawaited(_recoverInterruptedDownloads(serverId));
  }

  Future<void> _recoverInterruptedDownloads(String serverId) async {
    await _ensurePreferencesLoaded();
    if (_disposed || _boundServerId != serverId) return;
    final tasks = await _database.getDownloadTasks(serverId);
    if (_disposed || _boundServerId != serverId) return;

    final blockedByWifi =
        _wifiOnly &&
        _connectivityService.currentStatus != NetworkConnectionType.wifi;
    var hasQueued = false;
    for (final task in tasks) {
      if (task.status == DownloadStatus.downloading.name) {
        await _database.updateDownloadTask(
          serverId,
          task.libraryItemId,
          DownloadTasksCompanion(
            status: Value<String>(
              blockedByWifi
                  ? DownloadStatus.paused.name
                  : DownloadStatus.queued.name,
            ),
            errorMessage: Value<String?>(
              blockedByWifi ? waitingForWifiMarker : null,
            ),
            updatedAtMs: Value<int>(_now().toUtc().millisecondsSinceEpoch),
          ),
          episodeId: task.episodeId,
        );
        if (!blockedByWifi) hasQueued = true;
      } else if (task.status == DownloadStatus.queued.name) {
        hasQueued = true;
      }
    }
    if (hasQueued && !blockedByWifi) {
      unawaited(_processQueue());
    }
  }

  static String _formatErrorMessage(Object err) {
    if (err is StateError) {
      return err.message;
    }
    final raw = err.toString().trim();
    const prefix = 'Bad state: ';
    if (raw.startsWith(prefix)) {
      return raw.substring(prefix.length).trim();
    }
    return raw.isEmpty ? 'Download failed' : raw;
  }

  static String _extensionForFilename(String filename) {
    final dotIndex = filename.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < filename.length - 1) {
      return filename.substring(dotIndex);
    }
    return '.m4b';
  }

  @override
  void dispose() {
    _disposed = true;
    _authController.removeListener(_handleAuthChanged);
    unawaited(_connectivitySub?.cancel());
    unawaited(_downloadsSub?.cancel());
    unawaited(_tasksSub?.cancel());
    _activeCancelToken?.cancel('disposed');
    super.dispose();
  }
}
