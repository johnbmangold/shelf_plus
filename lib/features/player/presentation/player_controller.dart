import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/core/network/abs_playback_models.dart';
import 'package:shelf_plus/core/network/abs_url_builder.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';
import 'package:shelf_plus/core/theme/dynamic_cover_theme_service.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/integrations/domain/home_widget_bridge.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';
import 'package:shelf_plus/features/player/domain/book_timeline_mapper.dart';
import 'package:shelf_plus/features/player/domain/shake_detector.dart';
import 'package:shelf_plus/features/player/domain/sleep_timer_controller.dart';
import 'package:shelf_plus/features/player/domain/smart_rewind_policy.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';
import 'package:shelf_plus/features/sync/presentation/offline_sync_controller.dart';
import 'package:uuid/uuid.dart';

/// Application-wide audio playback controller coordinating the audio engine,
/// server playback sessions, offline progress/history/bookmarks, smart rewind,
/// sleep timer, and dynamic player cover theming.
class PlayerController extends ChangeNotifier {
  /// Creates a [PlayerController].
  new({
    required this._apiClient,
    required this._database,
    required this._authController,
    required this._credentialsStore,
    required this._engine,
    required this._socketService,
    required this._coverThemeExtractor,
    required this._logger,
    this._downloadController,
    this._offlineSyncController,
    this._playbackPreferences,
    this._libraryRepository,
    this._listeningQueueController,
    HomeWidgetBridge? homeWidgetBridge,
    ShakeDetector? shakeDetector,
    this._smartRewindPolicy = const SmartRewindPolicy(),
    DateTime Function()? now,
    String Function()? deviceIdGenerator,
    this.syncInterval = const Duration(seconds: 15),
  }) : _homeWidgetBridge = homeWidgetBridge ?? const NoOpHomeWidgetBridge(),
       _shakeDetector = shakeDetector ?? SensorsShakeDetector(),
       _now = now ?? DateTime.now,
       _deviceIdGenerator = deviceIdGenerator ?? const Uuid().v4 {
    if (_playbackPreferences != null) {
      _smartRewindEnabled = _playbackPreferences.smartRewindEnabled;
      _playbackPreferences.addListener(_handlePreferencesChanged);
      unawaited(_syncEngineSkipIntervals());
    }
    _sleepTimer = SleepTimerController(
      setVolume: _engine.setVolume,
      pausePlayback: pause,
      resumePlayback: resumeFromSleepGrace,
      onFadeOrGraceChanged: (active) {
        if (active) {
          _shakeDetector.start();
        } else {
          _shakeDetector.stop();
        }
      },
    );
    _sleepTimer.addListener(notifyListeners);
    _shakeSub = _shakeDetector.onShake.listen((_) {
      if (_sleepTimer.isFadeOrGraceActive) {
        unawaited(_sleepTimer.extend());
      }
    });
    _engineSub = _engine.stateStream.listen(_onEngineState);
    _skipNextSub = _engine.onSkipNextRequest.listen((_) {
      unawaited(nextChapter());
    });
    _skipPrevSub = _engine.onSkipPreviousRequest.listen((_) {
      unawaited(previousChapter());
    });
    _playMediaIdSub = _engine.onPlayMediaIdRequest.listen((itemId) {
      unawaited(playBookById(itemId));
    });
    _playSearchSub = _engine.onPlaySearchRequest.listen((query) {
      unawaited(playFromSearchQuery(query));
    });
    _authController.addListener(_handleAuthChanged);
  }

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final AuthController _authController;
  final AuthCredentialsStore _credentialsStore;
  final AudioPlayerEngine _engine;
  final AbsSocketService _socketService;
  final CoverThemeExtractor _coverThemeExtractor;
  final AppLogger _logger;
  final DownloadController? _downloadController;
  final OfflineSyncController? _offlineSyncController;
  final PlaybackPreferencesController? _playbackPreferences;
  final LibraryRepository? _libraryRepository;
  final ListeningQueueController? _listeningQueueController;
  final HomeWidgetBridge _homeWidgetBridge;

  /// Optional persisted Up Next listening queue controller.
  ListeningQueueController? get listeningQueueController =>
      _listeningQueueController;
  final ShakeDetector _shakeDetector;
  final SmartRewindPolicy _smartRewindPolicy;
  final DateTime Function() _now;
  final String Function() _deviceIdGenerator;

  /// Interval between periodic progress syncs while playing.
  final Duration syncInterval;

  late final SleepTimerController _sleepTimer;
  StreamSubscription<AudioEngineState>? _engineSub;
  StreamSubscription<void>? _skipNextSub;
  StreamSubscription<void>? _skipPrevSub;
  StreamSubscription<String>? _playMediaIdSub;
  StreamSubscription<String>? _playSearchSub;
  StreamSubscription<void>? _shakeSub;
  StreamSubscription<List<Chapter>>? _chaptersSub;
  StreamSubscription<List<Bookmark>>? _bookmarksSub;
  StreamSubscription<List<PlaybackHistoryEntry>>? _historySub;
  Timer? _syncTimer;

  BookSummary? _activeBook;
  PodcastEpisodeSummary? _activeEpisode;
  String? _activeServerId;
  BookTimelineMapper _mapper = BookTimelineMapper(const <TrackSegment>[]);
  List<ChapterInfo> _chapters = const <ChapterInfo>[];
  List<BookmarkEntry> _bookmarks = const <BookmarkEntry>[];
  List<PlaybackHistoryEntry> _history = const <PlaybackHistoryEntry>[];
  AbsPlaybackSessionDto? _activeSession;
  String? _deviceId;
  bool _isStarting = false;
  bool _smartRewindEnabled = true;
  int? _lastSmartRewindSeconds;
  String? _errorMessage;
  double _lastKnownPositionSec = 0;
  double _localSessionStartSec = 0;
  int _localSessionStartedAtMs = 0;
  DateTime? _pausedAt;
  DateTime? _lastSyncAt;
  HomeWidgetSnapshot? _lastWidgetSnapshot;
  DateTime? _lastWidgetPushAt;
  static const Duration _widgetThrottleInterval = Duration(seconds: 30);
  ColorScheme? _dynamicLightScheme;
  ColorScheme? _dynamicDarkScheme;
  Map<String, String> _activeHeaders = const <String, String>{};
  int _playGeneration = 0;
  bool _internalPlayPauseInFlight = false;
  bool _wasEnginePlaying = false;
  AudioPlaybackStatus _lastEngineStatus = AudioPlaybackStatus.idle;
  bool _disposed = false;

  /// Active sleep timer controller.
  SleepTimerController get sleepTimer => _sleepTimer;

  /// Currently loaded audiobook or podcast show, or `null` when idle.
  BookSummary? get activeBook => _activeBook;

  /// Currently loaded podcast episode, or `null` when playing an audiobook.
  PodcastEpisodeSummary? get activeEpisode => _activeEpisode;

  /// Active podcast episode ID (`''` when playing an audiobook).
  String get activeEpisodeId => _activeEpisode?.id ?? '';

  /// Display title for the currently active item (episode title or book title).
  String get activeDisplayTitle =>
      _activeEpisode?.title ?? _activeBook?.title ?? '';

  /// Display subtitle for the currently active item (show title or authors).
  String get activeDisplaySubtitle => _activeEpisode != null
      ? (_activeBook?.title ?? '')
      : (_activeBook?.authorsDisplay ?? '');

  /// Whether an audiobook or podcast episode is active in the player.
  bool get hasActiveBook => _activeBook != null;

  /// Latest audio engine snapshot.
  AudioEngineState get engineState => _engine.currentState;

  /// Whether audio is actively playing.
  bool get isPlaying => _engine.currentState.playing;

  /// Whether playback initialization or buffering is in progress.
  bool get isBusy =>
      _isStarting ||
      _engine.currentState.status == AudioPlaybackStatus.loading ||
      _engine.currentState.status == AudioPlaybackStatus.buffering;

  /// Active delivery method (`directPlay`, `transcode`, etc.).
  AbsPlayMethod? get playMethod => _activeSession?.playMethod;

  /// Active playback session identifier.
  String? get activeSessionId => _activeSession?.sessionId;

  /// Ordered chapters for the active book.
  List<ChapterInfo> get chapters => _chapters;

  /// Saved bookmarks for the active book.
  List<BookmarkEntry> get bookmarks => _bookmarks;

  /// Timestamped jump history for the active book (newest-first).
  List<PlaybackHistoryEntry> get history => _history;

  /// Current book-level position in seconds.
  double get positionSec {
    if (_mapper.segments.isEmpty) {
      return _lastKnownPositionSec;
    }
    final state = _engine.currentState;
    if (state.status == AudioPlaybackStatus.idle ||
        state.status == AudioPlaybackStatus.loading) {
      return _lastKnownPositionSec;
    }
    final mapped = _mapper.toBookPosition(
      trackIndex: state.trackIndex,
      trackPosition: state.trackPosition,
    );
    return mapped;
  }

  /// Total book or active podcast episode duration in seconds.
  double get durationSec {
    final sessionDuration = _activeSession?.durationSec ?? 0;
    if (sessionDuration > 0) return sessionDuration;
    final episodeDuration = _activeEpisode?.durationSec ?? 0;
    if (episodeDuration > 0) return episodeDuration;
    final bookDuration = _activeBook?.durationSec ?? 0;
    if (bookDuration > 0) return bookDuration;
    return _mapper.totalDurationSec;
  }

  /// Normalized progress in `[0.0, 1.0]`.
  double get progressRatio {
    final total = durationSec;
    if (total <= 0) return 0;
    return (positionSec / total).clamp(0.0, 1.0);
  }

  /// Active chapter at [positionSec], or `null`.
  ChapterInfo? get currentChapter =>
      BookTimelineMapper.activeChapter(_chapters, positionSec);

  /// Active chapter index at [positionSec], or `-1`.
  int get currentChapterIndex =>
      BookTimelineMapper.activeChapterIndex(_chapters, positionSec);

  /// Active playback speed multiplier.
  double get speed => _engine.currentState.speed;

  /// Whether silence skipping is enabled.
  bool get skipSilence => _engine.currentState.skipSilence;

  /// Whether silence skipping is supported on the current platform.
  bool get supportsSkipSilence => _engine.capabilities.supportsSkipSilence;

  /// Active audio DSP configuration (volume boost, loudness normalization, EQ).
  AudioDspSettings get dspSettings =>
      _playbackPreferences?.audioDspSettings ??
      _engine.currentState.dspSettings;

  /// Whether output volume boost is supported on the current platform.
  bool get supportsVolumeBoost => _engine.capabilities.supportsVolumeBoost;

  /// Whether loudness normalization is supported on the current platform.
  bool get supportsLoudnessNormalization =>
      _engine.capabilities.supportsLoudnessNormalization;

  /// Whether multi-band equalization is supported on the current platform.
  bool get supportsEqualizer => _engine.capabilities.supportsEqualizer;

  /// Whether any audio DSP feature is supported on the current platform.
  bool get supportsAudioDsp => _engine.capabilities.supportsAudioDsp;

  /// Center frequencies in Hz for the active equalizer bands.
  List<int> get equalizerBandFrequenciesHz =>
      _engine.capabilities.equalizerBandFrequenciesHz;

  /// Whether smart rewind on resume is enabled.
  bool get smartRewindEnabled =>
      _playbackPreferences?.smartRewindEnabled ?? _smartRewindEnabled;

  /// Active smart rewind sensitivity preset.
  SmartRewindSensitivity get smartRewindSensitivity =>
      _playbackPreferences?.smartRewindSensitivity ??
      SmartRewindSensitivity.balanced;

  /// Configured skip-backward interval in seconds.
  int get skipBackwardSeconds =>
      _playbackPreferences?.skipBackwardSeconds ?? 15;

  /// Configured skip-forward interval in seconds.
  int get skipForwardSeconds => _playbackPreferences?.skipForwardSeconds ?? 30;

  /// Seconds rewound on the most recent resume, if smart rewind triggered.
  int? get lastSmartRewindSeconds => _lastSmartRewindSeconds;

  /// User-facing playback error, if any.
  String? get errorMessage =>
      _errorMessage ?? _engine.currentState.errorMessage;

  /// Cover-derived dynamic light [ColorScheme], if extracted.
  ColorScheme? get dynamicLightScheme => _dynamicLightScheme;

  /// Cover-derived dynamic dark [ColorScheme], if extracted.
  ColorScheme? get dynamicDarkScheme => _dynamicDarkScheme;

  /// Cover URL for [activeBook] against the connected server, if available.
  String? get activeCoverUrl {
    final book = _activeBook;
    final baseUrl = _authController.session?.baseUrl;
    if (book == null || baseUrl == null || !book.hasCover) return null;
    return AbsApiClient.buildCoverUrl(baseUrl: baseUrl, itemId: book.id);
  }

  /// Cached HTTP request headers for fetching authenticated cover artwork.
  Map<String, String> get activeCoverHeaders => _activeHeaders;

  /// Local file path for cover art when playing a standalone local audiobook.
  String? get activeLocalCoverPath => _activeBook?.localCoverPath;

  /// Active audio track URI (local `file://` or resolved ABS stream URL) for
  /// Cast handoff, or `null` when idle.
  Uri? get activeStreamUri {
    final session = _activeSession;
    if (session == null || session.audioTracks.isEmpty) return null;
    final idx = _engine.currentState.trackIndex.clamp(
      0,
      session.audioTracks.length - 1,
    );
    final raw = session.audioTracks[idx].contentUrl;
    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.hasScheme) return parsed;
    final baseUrl = _authController.session?.baseUrl;
    if (baseUrl == null) return null;
    return Uri.parse(AbsUrlBuilder.resolve(baseUrl, raw));
  }

  /// Start offset in seconds of the currently active track within the book.
  double get activeTrackStartOffsetSec {
    if (_mapper.segments.isEmpty) return 0;
    final idx = _engine.currentState.trackIndex.clamp(
      0,
      _mapper.segments.length - 1,
    );
    return _mapper.segments[idx].startOffsetSec;
  }

  /// Duration in seconds of the currently active track.
  double get activeTrackDurationSec {
    if (_mapper.segments.isEmpty) return durationSec;
    final idx = _engine.currentState.trackIndex.clamp(
      0,
      _mapper.segments.length - 1,
    );
    return _mapper.segments[idx].durationSec;
  }

  /// Eagerly warms up the underlying platform audio engine (`AudioService`)
  /// so cold-start Android Auto and voice controls can browse before playback.
  Future<void> warmUpEngine() async {
    try {
      await _engine.initialize();
    } on Object catch (err) {
      _logger.warning('Audio engine warm-up failed: $err', scope: 'player');
    }
  }

  /// Starts or resumes playback of podcast [episode] from [podcast].
  Future<void> playEpisode(
    BookSummary podcast,
    PodcastEpisodeSummary episode, {
    double? startPositionSec,
  }) {
    return playBook(
      podcast,
      chapters: episode.chapters,
      startPositionSec: startPositionSec ?? episode.progress?.positionSec,
      episode: episode,
    );
  }

  /// Starts or resumes playback of [book], preferring Direct Play with
  /// automatic HLS transcoding fallback if Direct Play cannot be decoded.
  Future<void> playBook(
    BookSummary book, {
    List<ChapterInfo> chapters = const <ChapterInfo>[],
    double? startPositionSec,
    PodcastEpisodeSummary? episode,
  }) async {
    final session = _authController.session;
    if (session == null) {
      _errorMessage = 'Sign in to a server to start playback.';
      unawaited(
        _engine.reportMediaError(
          'Sign in to Shelf Plus on your phone to start playback.',
          errorCode: MediaErrorCodes.authenticationExpired,
        ),
      );
      notifyListeners();
      return;
    }

    final generation = ++_playGeneration;
    _stopSyncTimer();
    await _closeActiveServerSession();
    await _sleepTimer.cancel();
    _internalPlayPauseInFlight = true;
    try {
      await _engine.stop();
    } finally {
      _internalPlayPauseInFlight = false;
    }
    if (_disposed || generation != _playGeneration) return;

    _isStarting = true;
    _errorMessage = null;
    _lastSmartRewindSeconds = null;
    _pausedAt = null;
    _activeBook = book;
    _activeEpisode = episode;
    _activeServerId = session.serverId;
    _mapper = BookTimelineMapper(const <TrackSegment>[]);
    if (chapters.isNotEmpty) {
      _chapters = chapters;
    } else {
      _chapters = const <ChapterInfo>[];
    }
    _lastKnownPositionSec = startPositionSec ?? book.progress?.positionSec ?? 0;
    _dynamicLightScheme = null;
    _dynamicDarkScheme = null;
    notifyListeners();

    await _bindItemStreams(session.serverId, book.id);
    if (_disposed || generation != _playGeneration) return;

    AbsPlaybackSessionDto? openedRemoteSession;
    var openedRemotePositionSec = _lastKnownPositionSec;

    try {
      final headers = await _credentialsStore.loadActiveRequestHeaders();
      if (_disposed || generation != _playGeneration) return;
      _activeHeaders = headers;
      final deviceId = _deviceId ??= _deviceIdGenerator();
      final coverUrl = book.hasCover
          ? AbsApiClient.buildCoverUrl(
              baseUrl: session.baseUrl,
              itemId: book.id,
            )
          : null;
      if (coverUrl != null) {
        unawaited(
          _extractDynamicSchemes(coverUrl, headers, expectedBookId: book.id),
        );
      }

      final localTracks = await _downloadController?.resolveLocalTracks(
        session.serverId,
        book.id,
        episodeId: episode?.id ?? '',
      );
      if (_disposed || generation != _playGeneration) return;
      if (localTracks != null && localTracks.isNotEmpty) {
        final orderedLocalTracks = List<DownloadedTrack>.from(localTracks)
          ..sort((a, b) {
            final offsetCmp = a.startOffsetSec.compareTo(b.startOffsetSec);
            return offsetCmp != 0
                ? offsetCmp
                : a.trackIndex.compareTo(b.trackIndex);
          });
        final totalLocalDur = orderedLocalTracks.fold<double>(
          0,
          (sum, t) => sum + t.durationSec,
        );
        final initialResumeSec =
            startPositionSec ?? book.progress?.positionSec ?? 0;
        final playbackSession = AbsPlaybackSessionDto(
          sessionId: 'local-${book.id}',
          libraryItemId: book.id,
          playMethod: AbsPlayMethod.local,
          startTimeSec: initialResumeSec,
          currentTimeSec: initialResumeSec,
          durationSec: totalLocalDur > 0 ? totalLocalDur : book.durationSec,
          audioTracks: <AbsAudioTrackDto>[
            for (var i = 0; i < orderedLocalTracks.length; i++)
              AbsAudioTrackDto(
                index: i,
                startOffsetSec: orderedLocalTracks[i].startOffsetSec,
                durationSec: orderedLocalTracks[i].durationSec,
                contentUrl: Uri.file(orderedLocalTracks[i].localPath)
                    .toString(),
                title: orderedLocalTracks[i].title,
              ),
          ],
        );
        final segments = <TrackSegment>[
          for (var i = 0; i < orderedLocalTracks.length; i++)
            TrackSegment(
              index: i,
              startOffsetSec: orderedLocalTracks[i].startOffsetSec,
              durationSec: orderedLocalTracks[i].durationSec,
            ),
        ];
        final mapper = BookTimelineMapper(segments);
        final target = mapper.toTrackPosition(initialResumeSec);
        final engineTracks = <AudioEngineTrack>[
          for (var i = 0; i < orderedLocalTracks.length; i++)
            AudioEngineTrack(
              id: 'local_${book.id}_$i',
              uri: Uri.file(orderedLocalTracks[i].localPath),
              startOffsetSec: orderedLocalTracks[i].startOffsetSec,
              durationSec: orderedLocalTracks[i].durationSec,
              title: orderedLocalTracks[i].title,
            ),
        ];

        await _engine.loadBook(
          metadata: AudioBookMetadata(
            itemId: book.id,
            title: episode?.title ?? book.title,
            author: episode != null ? book.title : book.authorsDisplay,
            durationSec: playbackSession.durationSec,
            coverUri: coverUrl != null ? Uri.parse(coverUrl) : null,
            coverHeaders: headers,
          ),
          tracks: engineTracks,
          initialTrackIndex: target.trackIndex,
          initialTrackPosition: target.trackPosition,
        );
        if (_disposed || generation != _playGeneration) return;
        _mapper = mapper;
        _activeSession = playbackSession;
        _lastKnownPositionSec = initialResumeSec;
        _localSessionStartSec = initialResumeSec;
        _localSessionStartedAtMs = _now().toUtc().millisecondsSinceEpoch;
        _lastSyncAt = _now();
        await _applyBookSpeed(session.serverId, book.id);
        await _engine.setDspSettings(dspSettings);
        if (_disposed || generation != _playGeneration) return;
        _internalPlayPauseInFlight = true;
        try {
          await _engine.play();
        } finally {
          _internalPlayPauseInFlight = false;
        }
        _startSyncTimer();
        await _recordHistory(
          serverId: session.serverId,
          itemId: book.id,
          positionSec: _lastKnownPositionSec,
          reason: 'play',
        );
        await _persistLocalProgress(
          serverId: session.serverId,
          itemId: book.id,
          positionSec: _lastKnownPositionSec,
        );
        return;
      }

      if (session.isLocal) {
        _errorMessage = 'Local audio files are missing for this book.';
        unawaited(_engine.reportMediaError(_errorMessage!));
        return;
      }

      var playbackSession = await _apiClient.startPlaybackSession(
        baseUrl: session.baseUrl,
        itemId: book.id,
        episodeId: episode?.id ?? '',
        deviceId: deviceId,
      );
      openedRemoteSession = playbackSession;

      final initialResumeSec =
          startPositionSec ??
          book.progress?.positionSec ??
          playbackSession.currentTimeSec;
      openedRemotePositionSec = initialResumeSec;

      if (_disposed || generation != _playGeneration) {
        await _safeCloseSession(
          baseUrl: session.baseUrl,
          playbackSession: playbackSession,
          currentTimeSec: initialResumeSec,
        );
        openedRemoteSession = null;
        return;
      }

      try {
        await _loadSessionIntoEngine(
          playbackSession: playbackSession,
          book: book,
          baseUrl: session.baseUrl,
          headers: headers,
          coverUrl: coverUrl,
          startPositionSec: initialResumeSec,
        );
      } on Object catch (directError, stackTrace) {
        if (playbackSession.isHls) rethrow;
        _logger.warning(
          'Direct play failed for ${book.id}; falling back to HLS',
          scope: 'player',
          error: directError,
          stackTrace: stackTrace,
        );
        await _safeCloseSession(
          baseUrl: session.baseUrl,
          playbackSession: playbackSession,
          currentTimeSec: initialResumeSec,
        );
        openedRemoteSession = null;
        if (_disposed || generation != _playGeneration) return;
        playbackSession = await _apiClient.startPlaybackSession(
          baseUrl: session.baseUrl,
          itemId: book.id,
          episodeId: episode?.id ?? '',
          deviceId: deviceId,
          forceDirectPlay: false,
          forceTranscode: true,
        );
        openedRemoteSession = playbackSession;
        if (_disposed || generation != _playGeneration) {
          await _safeCloseSession(
            baseUrl: session.baseUrl,
            playbackSession: playbackSession,
            currentTimeSec: initialResumeSec,
          );
          openedRemoteSession = null;
          return;
        }
        await _loadSessionIntoEngine(
          playbackSession: playbackSession,
          book: book,
          baseUrl: session.baseUrl,
          headers: headers,
          coverUrl: coverUrl,
          startPositionSec: initialResumeSec,
        );
      }

      if (_disposed || generation != _playGeneration) {
        await _safeCloseSession(
          baseUrl: session.baseUrl,
          playbackSession: playbackSession,
          currentTimeSec: initialResumeSec,
        );
        openedRemoteSession = null;
        return;
      }

      _activeSession = playbackSession;
      openedRemoteSession = null;
      _socketService.registerSelfSessionId(playbackSession.sessionId);
      _lastKnownPositionSec = initialResumeSec;
      _lastSyncAt = _now();
      await _applyBookSpeed(session.serverId, book.id);
      if (_disposed || generation != _playGeneration) return;
      _internalPlayPauseInFlight = true;
      try {
        await _engine.play();
      } finally {
        _internalPlayPauseInFlight = false;
      }
      _startSyncTimer();

      await _recordHistory(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: _lastKnownPositionSec,
        reason: 'play',
      );
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: _lastKnownPositionSec,
      );
    } on Object catch (err, stackTrace) {
      if (openedRemoteSession != null) {
        await _safeCloseSession(
          baseUrl: session.baseUrl,
          playbackSession: openedRemoteSession,
          currentTimeSec: openedRemotePositionSec,
        );
      }
      if (generation == _playGeneration) {
        _logger.warning(
          'Unable to start playback for ${book.id}',
          scope: 'player',
          error: err,
          stackTrace: stackTrace,
        );
        _errorMessage = err is AbsApiException && err.message != null
            ? err.message
            : 'Could not start audio playback.';
        unawaited(_engine.reportMediaError(_errorMessage!));
      }
    } finally {
      if (generation == _playGeneration) {
        _isStarting = false;
        if (!_disposed) {
          notifyListeners();
        }
      }
    }
  }

  Future<void> _loadSessionIntoEngine({
    required AbsPlaybackSessionDto playbackSession,
    required BookSummary book,
    required String baseUrl,
    required Map<String, String> headers,
    required String? coverUrl,
    required double startPositionSec,
  }) async {
    final normalizedBase = AbsUrlBuilder.normalizeBaseUrl(baseUrl);
    final orderedTracks =
        List<AbsAudioTrackDto>.from(playbackSession.audioTracks)..sort((a, b) {
          final offsetCmp = a.startOffsetSec.compareTo(b.startOffsetSec);
          return offsetCmp != 0 ? offsetCmp : a.index.compareTo(b.index);
        });
    final segments = <TrackSegment>[
      for (var i = 0; i < orderedTracks.length; i++)
        TrackSegment(
          index: i,
          startOffsetSec: orderedTracks[i].startOffsetSec,
          durationSec: orderedTracks[i].durationSec,
        ),
    ];
    final mapper = BookTimelineMapper(segments);
    final target = mapper.toTrackPosition(startPositionSec);

    final tracks = <AudioEngineTrack>[
      for (var i = 0; i < orderedTracks.length; i++)
        AudioEngineTrack(
          id: '${playbackSession.sessionId}_$i',
          uri: Uri.parse(
            AbsUrlBuilder.resolve(normalizedBase, orderedTracks[i].contentUrl),
          ),
          startOffsetSec: orderedTracks[i].startOffsetSec,
          durationSec: orderedTracks[i].durationSec,
          title: orderedTracks[i].title,
          headers: headers,
        ),
    ];

    await _engine.loadBook(
      metadata: AudioBookMetadata(
        itemId: book.id,
        title: activeDisplayTitle.isNotEmpty ? activeDisplayTitle : book.title,
        author: activeDisplaySubtitle.isNotEmpty
            ? activeDisplaySubtitle
            : book.authorsDisplay,
        durationSec: playbackSession.durationSec > 0
            ? playbackSession.durationSec
            : (_activeEpisode?.durationSec ?? book.durationSec),
        coverUri: coverUrl != null ? Uri.parse(coverUrl) : null,
        coverHeaders: headers,
      ),
      tracks: tracks,
      initialTrackIndex: target.trackIndex,
      initialTrackPosition: target.trackPosition,
    );
    await _engine.setDspSettings(dspSettings);
    _mapper = mapper;
  }

  /// Toggles play/pause, applying [SmartRewindPolicy] when resuming from pause.
  Future<void> togglePlayPause() async {
    if (!hasActiveBook) return;
    if (isPlaying) {
      await pause();
      return;
    }

    final pausedAt = _pausedAt;
    _pausedAt = null;
    final rewindEnabled = smartRewindEnabled;
    if (pausedAt != null && rewindEnabled) {
      final pauseDuration = _now().difference(pausedAt);
      final sensitivity = smartRewindSensitivity;
      final rewind = _smartRewindPolicy.rewindDurationForPause(
        pauseDuration,
        isEnabled: rewindEnabled,
        sensitivity: sensitivity,
      );
      if (rewind > Duration.zero) {
        final targetSec = _smartRewindPolicy.computeResumePositionSec(
          currentPositionSec: positionSec,
          pauseDuration: pauseDuration,
          isEnabled: rewindEnabled,
          sensitivity: sensitivity,
        );
        _lastSmartRewindSeconds = rewind.inSeconds;
        await seekToBookPosition(targetSec, historyReason: 'rewind');
      } else {
        _lastSmartRewindSeconds = null;
      }
    }

    _lastSyncAt = _now();
    _internalPlayPauseInFlight = true;
    try {
      await _engine.play();
    } finally {
      _internalPlayPauseInFlight = false;
    }
    _startSyncTimer();
    _syncHomeWidget(force: true);
    notifyListeners();
  }

  /// Resumes playback when extended during the sleep timer's grace window.
  Future<void> resumeFromSleepGrace() async {
    if (!hasActiveBook || isPlaying) return;
    _pausedAt = null;
    _lastSyncAt = _now();
    _internalPlayPauseInFlight = true;
    try {
      await _engine.play();
    } finally {
      _internalPlayPauseInFlight = false;
    }
    _startSyncTimer();
    _syncHomeWidget(force: true);
    notifyListeners();
  }

  /// Pauses playback, updates local progress, and syncs immediately to server.
  Future<void> pause() async {
    if (!hasActiveBook) return;
    final wasPlaying = isPlaying;
    _pausedAt ??= _now();
    _stopSyncTimer();
    _internalPlayPauseInFlight = true;
    try {
      await _engine.pause();
    } finally {
      _internalPlayPauseInFlight = false;
    }
    final pos = positionSec;
    _lastKnownPositionSec = pos;
    final session = _authController.session;
    final book = _activeBook;
    if (session != null && book != null) {
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: pos,
      );
      await _recordHistory(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: pos,
        reason: 'pause',
      );
      await syncProgressNow(wasPlaying: wasPlaying);
    }
    notifyListeners();
  }

  /// Seeks to [targetSec] within the unified book timeline.
  Future<void> seekToBookPosition(
    double targetSec, {
    String historyReason = 'seek',
  }) async {
    if (!hasActiveBook) return;
    final maxDur = durationSec;
    final clamped = maxDur > 0
        ? targetSec.clamp(0.0, maxDur)
        : (targetSec < 0 ? 0.0 : targetSec);
    final trackPos = _mapper.toTrackPosition(clamped);
    _lastKnownPositionSec = clamped;
    await _engine.seekToTrack(
      trackIndex: trackPos.trackIndex,
      position: trackPos.trackPosition,
    );
    _sleepTimer.onBookPositionChanged(
      positionSec: clamped,
      activeChapterEndSec: BookTimelineMapper.activeChapter(
        _chapters,
        clamped,
      )?.endSec,
    );
    final session = _authController.session;
    final book = _activeBook;
    if (session != null && book != null) {
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: clamped,
      );
      await _recordHistory(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: clamped,
        reason: historyReason,
      );
    }
    _syncHomeWidget(force: true);
    notifyListeners();
  }

  /// Rewinds by [amount] (defaults to [skipBackwardSeconds]).
  Future<void> rewind([Duration? amount]) => seekToBookPosition(
    positionSec -
        ((amount ?? Duration(seconds: skipBackwardSeconds)).inMilliseconds /
            1000.0),
  );

  /// Fast-forwards by [amount] (defaults to [skipForwardSeconds]).
  Future<void> forward([Duration? amount]) => seekToBookPosition(
    positionSec +
        ((amount ?? Duration(seconds: skipForwardSeconds)).inMilliseconds /
            1000.0),
  );

  /// Jumps to the previous chapter or restarts the active chapter if >3s in.
  Future<void> previousChapter() async {
    if (_chapters.isEmpty) {
      await seekToBookPosition(0, historyReason: 'chapter');
      return;
    }
    final pos = positionSec;
    final idx = BookTimelineMapper.activeChapterIndex(_chapters, pos);
    if (idx <= 0) {
      await seekToBookPosition(
        _chapters.first.startSec,
        historyReason: 'chapter',
      );
      return;
    }
    final current = _chapters[idx];
    if (pos - current.startSec > 3.0) {
      await seekToBookPosition(current.startSec, historyReason: 'chapter');
    } else {
      await seekToBookPosition(
        _chapters[idx - 1].startSec,
        historyReason: 'chapter',
      );
    }
  }

  /// Jumps to the start of the next chapter, if one exists.
  Future<void> nextChapter() async {
    if (_chapters.isEmpty) return;
    final idx = currentChapterIndex;
    final nextIdx = idx + 1;
    if (nextIdx >= 0 && nextIdx < _chapters.length) {
      await seekToBookPosition(
        _chapters[nextIdx].startSec,
        historyReason: 'chapter',
      );
    }
  }

  /// Jumps directly to [chapter].
  Future<void> jumpToChapter(ChapterInfo chapter) =>
      seekToBookPosition(chapter.startSec, historyReason: 'chapter');

  /// Sets playback speed clamped to `[0.5, 3.0]` in `0.05x` increments.
  Future<void> setSpeed(double nextSpeed) async {
    final stepped = ((nextSpeed.clamp(0.5, 3.0) * 20).round()) / 20.0;
    await _engine.setSpeed(stepped);
    final session = _authController.session;
    final book = _activeBook;
    if (session != null && book != null && _playbackPreferences != null) {
      unawaited(
        _playbackPreferences.saveBookSpeed(session.serverId, book.id, stepped),
      );
    }
    notifyListeners();
  }

  /// Enables or disables silence skipping on supported platforms.
  Future<void> setSkipSilence(bool enabled) async {
    if (!supportsSkipSilence) return;
    await _engine.setSkipSilence(enabled);
    notifyListeners();
  }

  /// Replaces the active audio DSP settings and persists them.
  Future<void> setAudioDspSettings(AudioDspSettings settings) async {
    if (!supportsAudioDsp) return;
    if (_playbackPreferences != null) {
      await _playbackPreferences.setAudioDspSettings(settings);
    }
    await _engine.setDspSettings(settings);
    notifyListeners();
  }

  /// Updates volume boost gain in decibels (`0.0`–`12.0`).
  Future<void> setVolumeBoostDb(double gainDb) =>
      setAudioDspSettings(dspSettings.copyWith(volumeBoostDb: gainDb));

  /// Enables or disables spoken-word loudness normalization.
  Future<void> setLoudnessNormalization(bool enabled) =>
      setAudioDspSettings(dspSettings.copyWith(loudnessNormalization: enabled));

  /// Enables or disables the multi-band equalizer.
  Future<void> setEqualizerEnabled(bool enabled) =>
      setAudioDspSettings(dspSettings.copyWith(equalizerEnabled: enabled));

  /// Applies an equalizer [preset] and its associated band curve.
  Future<void> setEqualizerPreset(EqualizerPreset preset) =>
      setAudioDspSettings(dspSettings.withPreset(preset));

  /// Updates a single equalizer band gain and switches preset to custom.
  Future<void> setEqualizerBandGain(int bandIndex, double gainDb) =>
      setAudioDspSettings(dspSettings.withBandGain(bandIndex, gainDb));

  /// Resets all audio DSP settings to neutral defaults.
  Future<void> resetAudioDspSettings() =>
      setAudioDspSettings(const AudioDspSettings());

  /// Enables or disables smart rewind on resume.
  void setSmartRewindEnabled(bool enabled) {
    if (smartRewindEnabled == enabled && _smartRewindEnabled == enabled) {
      return;
    }
    _smartRewindEnabled = enabled;
    if (!enabled) {
      _lastSmartRewindSeconds = null;
    }
    if (_playbackPreferences != null) {
      unawaited(_playbackPreferences.setSmartRewindEnabled(enabled));
    }
    notifyListeners();
  }

  /// Saves a bookmark at the current position with [title] and optional [note].
  Future<void> createBookmark({required String title, String? note}) async {
    final session = _authController.session;
    final book = _activeBook;
    if (session == null || book == null) return;
    final trimmedTitle = title.trim().isEmpty
        ? (currentChapter?.title ?? 'Bookmark')
        : title.trim();
    final trimmedNote = note?.trim();
    final timeSec = positionSec;
    final createdAtMs = _now().millisecondsSinceEpoch;

    final resolvedNote = trimmedNote == null || trimmedNote.isEmpty
        ? null
        : trimmedNote;
    final entry = BookmarkEntry(
      timeSec: timeSec,
      title: trimmedTitle,
      note: resolvedNote,
      createdAtMs: createdAtMs,
    );
    _bookmarks = <BookmarkEntry>[
      ..._bookmarks.where((b) => b.timeSec != timeSec),
      entry,
    ]..sort((a, b) => a.timeSec.compareTo(b.timeSec));
    notifyListeners();

    await _database.upsertBookmark(
      BookmarksCompanion.insert(
        serverId: session.serverId,
        libraryItemId: book.id,
        timeSec: timeSec,
        title: trimmedTitle,
        note: Value<String?>(resolvedNote),
        createdAtMs: Value<int>(createdAtMs),
      ),
    );

    try {
      await _apiClient.createBookmark(
        baseUrl: session.baseUrl,
        itemId: book.id,
        timeSec: timeSec,
        title: trimmedTitle,
      );
    } on Object catch (err, stackTrace) {
      _logger.warning(
        'Saved bookmark locally; queuing offline sync',
        scope: 'player',
        error: err,
        stackTrace: stackTrace,
      );
      await _offlineSyncController?.enqueueBookmarkCreate(
        itemId: book.id,
        timeSec: timeSec,
        title: trimmedTitle,
      );
    }
  }

  /// Deletes the bookmark at [timeSec].
  Future<void> deleteBookmark(double timeSec) async {
    final session = _authController.session;
    final book = _activeBook;
    if (session == null || book == null) return;

    _bookmarks = _bookmarks
        .where((b) => b.timeSec != timeSec)
        .toList(growable: false);
    notifyListeners();

    await _database.deleteBookmark(session.serverId, book.id, timeSec);
    try {
      await _apiClient.deleteBookmark(
        baseUrl: session.baseUrl,
        itemId: book.id,
        timeSec: timeSec,
      );
    } on Object catch (err, stackTrace) {
      _logger.warning(
        'Deleted bookmark locally; queuing offline sync',
        scope: 'player',
        error: err,
        stackTrace: stackTrace,
      );
      await _offlineSyncController?.enqueueBookmarkDelete(
        itemId: book.id,
        timeSec: timeSec,
      );
    }
  }

  /// Jumps playback directly to [bookmark].
  Future<void> jumpToBookmark(BookmarkEntry bookmark) =>
      seekToBookPosition(bookmark.timeSec, historyReason: 'bookmark');

  /// Jumps playback to a previously recorded [entry].
  Future<void> jumpToHistory(PlaybackHistoryEntry entry) =>
      seekToBookPosition(entry.positionSec);

  /// Persists the active book's current listening position immediately when the
  /// app moves into the background or becomes inactive.
  Future<void> persistProgressOnBackground() async {
    if (_disposed || !hasActiveBook) return;
    final session = _authController.session;
    final book = _activeBook;
    if (session == null || book == null) return;
    final pos = positionSec;
    _lastKnownPositionSec = pos;
    await _persistLocalProgress(
      serverId: session.serverId,
      itemId: book.id,
      positionSec: pos,
    );
    if (_activeSession != null && isPlaying) {
      await syncProgressNow();
    }
  }

  /// Syncs the active session's current position to the ABS server.
  Future<void> syncProgressNow({bool? wasPlaying}) async {
    final session = _authController.session;
    final playbackSession = _activeSession;
    final book = _activeBook;
    if (session == null || playbackSession == null || book == null) return;

    final now = _now();
    final last = _lastSyncAt ?? now;
    _lastSyncAt = now;
    final effectivelyPlaying = wasPlaying ?? isPlaying;
    final elapsedSec = effectivelyPlaying
        ? (now.difference(last).inMilliseconds / 1000.0)
        : 0.0;
    final pos = positionSec;
    final dur = durationSec;
    final finished = dur > 0 && pos >= dur - 1;

    if (playbackSession.playMethod == AbsPlayMethod.local) {
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: pos,
      );
      await _offlineSyncController?.enqueueLocalSession(
        itemId: book.id,
        episodeId: activeEpisodeId,
        startTimeSec: _localSessionStartSec,
        currentTimeSec: pos,
        durationSec: dur,
        timeListeningSec: elapsedSec < 0 ? 0 : elapsedSec,
        isFinished: finished,
        startedAtMs: _localSessionStartedAtMs > 0
            ? _localSessionStartedAtMs
            : null,
      );
      _localSessionStartSec = pos;
      _localSessionStartedAtMs = now.toUtc().millisecondsSinceEpoch;
      await _offlineSyncController?.flushPendingMutations();
      return;
    }

    try {
      await _apiClient.syncPlaybackSession(
        baseUrl: session.baseUrl,
        sessionId: playbackSession.sessionId,
        currentTimeSec: pos,
        timeListenedSec: elapsedSec < 0 ? 0 : elapsedSec,
        durationSec: dur,
      );
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: pos,
        markSynced: true,
      );
    } on Object catch (err, stackTrace) {
      _logger.warning(
        'Session sync failed; queuing offline progress',
        scope: 'player',
        error: err,
        stackTrace: stackTrace,
      );
      await _persistLocalProgress(
        serverId: session.serverId,
        itemId: book.id,
        positionSec: pos,
      );
      await _offlineSyncController?.enqueueProgressSync(
        itemId: book.id,
        episodeId: activeEpisodeId,
        currentTimeSec: pos,
        durationSec: dur,
        isFinished: finished,
      );
    }
  }

  /// Stops playback, closes the server session, and clears active book state.
  Future<void> stopAndClose() async {
    _playGeneration++;
    _stopSyncTimer();
    await _sleepTimer.cancel();
    if (_activeBook != null && _activeSession != null) {
      await syncProgressNow();
    }
    await _closeActiveServerSession();
    _internalPlayPauseInFlight = true;
    try {
      await _engine.stop();
    } finally {
      _internalPlayPauseInFlight = false;
    }
    await _cancelItemStreams();
    _activeBook = null;
    _activeEpisode = null;
    _activeServerId = null;
    _chapters = const <ChapterInfo>[];
    _bookmarks = const <BookmarkEntry>[];
    _history = const <PlaybackHistoryEntry>[];
    _mapper = BookTimelineMapper(const <TrackSegment>[]);
    _lastKnownPositionSec = 0;
    _pausedAt = null;
    _lastSmartRewindSeconds = null;
    _errorMessage = null;
    _syncHomeWidget(force: true);
    notifyListeners();
  }

  void _onEngineState(AudioEngineState state) {
    if (_disposed) return;
    final previousPlaying = _wasEnginePlaying;
    final previousStatus = _lastEngineStatus;
    _wasEnginePlaying = state.playing;
    _lastEngineStatus = state.status;

    if (_mapper.segments.isNotEmpty &&
        state.status != AudioPlaybackStatus.idle &&
        state.status != AudioPlaybackStatus.loading) {
      _lastKnownPositionSec = _mapper.toBookPosition(
        trackIndex: state.trackIndex,
        trackPosition: state.trackPosition,
      );
    }

    if (hasActiveBook &&
        state.status == AudioPlaybackStatus.completed &&
        previousStatus != AudioPlaybackStatus.completed) {
      _stopSyncTimer();
      final total = durationSec;
      if (total > 0) {
        _lastKnownPositionSec = total;
      }
      unawaited(_handlePlaybackCompleted());
    } else if (!_internalPlayPauseInFlight && !_isStarting && hasActiveBook) {
      if (previousPlaying &&
          !state.playing &&
          state.status != AudioPlaybackStatus.completed) {
        _pausedAt ??= _now();
        _stopSyncTimer();
        unawaited(_handleExternalPause());
      } else if (!previousPlaying && state.playing) {
        _lastSyncAt = _now();
        _startSyncTimer();
        if (_pausedAt != null && smartRewindEnabled) {
          unawaited(_applyExternalSmartRewind());
        } else {
          _pausedAt = null;
        }
      }
    }

    _sleepTimer.onBookPositionChanged(
      positionSec: positionSec,
      activeChapterEndSec: currentChapter?.endSec,
    );
    _syncHomeWidget();
    notifyListeners();
  }

  Future<void> _applyBookSpeed(String serverId, String itemId) async {
    if (_playbackPreferences == null) return;
    final targetSpeed = await _playbackPreferences.resolveSpeedForBook(
      serverId,
      itemId,
    );
    await _engine.setSpeed(targetSpeed);
  }

  Future<void> _handleExternalPause() async {
    if (_disposed || !hasActiveBook) return;
    final session = _authController.session;
    final book = _activeBook;
    if (session == null || book == null) return;
    final pos = positionSec;
    _lastKnownPositionSec = pos;
    await _persistLocalProgress(
      serverId: session.serverId,
      itemId: book.id,
      positionSec: pos,
    );
    await _recordHistory(
      serverId: session.serverId,
      itemId: book.id,
      positionSec: pos,
      reason: 'pause',
    );
    await syncProgressNow(wasPlaying: true);
  }

  Future<void> _applyExternalSmartRewind() async {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (_disposed ||
        pausedAt == null ||
        !hasActiveBook ||
        !smartRewindEnabled) {
      return;
    }
    final pauseDuration = _now().difference(pausedAt);
    final sensitivity = smartRewindSensitivity;
    final rewind = _smartRewindPolicy.rewindDurationForPause(
      pauseDuration,
      sensitivity: sensitivity,
    );
    if (rewind > Duration.zero) {
      final targetSec = _smartRewindPolicy.computeResumePositionSec(
        currentPositionSec: positionSec,
        pauseDuration: pauseDuration,
        sensitivity: sensitivity,
      );
      _lastSmartRewindSeconds = rewind.inSeconds;
      await seekToBookPosition(targetSec, historyReason: 'rewind');
    } else {
      _lastSmartRewindSeconds = null;
    }
  }

  /// Returns the next unfinished book in the active book's series when
  /// auto-play next in series is enabled, or `null` otherwise.
  Future<BookSummary?> peekNextInSeries() async {
    final session = _authController.session;
    final book = _activeBook;
    if (_disposed ||
        session == null ||
        book == null ||
        !(_playbackPreferences?.autoPlayNextInSeries ?? false) ||
        _libraryRepository == null) {
      return null;
    }
    final libraryBooks = await _libraryRepository
        .watchBooks(session.serverId, libraryId: book.libraryId)
        .first;
    return LibraryCatalogHelpers.findNextInSeries(book, libraryBooks);
  }

  Future<void> _handlePlaybackCompleted() async {
    if (_disposed || !hasActiveBook) return;
    final session = _authController.session;
    final book = _activeBook;
    if (session == null || book == null) return;
    final pos = durationSec > 0 ? durationSec : positionSec;
    _lastKnownPositionSec = pos;
    await _persistLocalProgress(
      serverId: session.serverId,
      itemId: book.id,
      positionSec: pos,
    );
    await syncProgressNow(wasPlaying: true);

    if (_disposed ||
        _sleepTimer.isFadeOrGraceActive ||
        _sleepTimer.endOfChapterMode) {
      return;
    }

    var nextItemId = await _listeningQueueController?.popNext();
    if (nextItemId == null) {
      final nextInSeries = await peekNextInSeries();
      nextItemId = nextInSeries?.id;
    }

    if (nextItemId != null && !_disposed) {
      _logger.info('Auto-playing next book: $nextItemId', scope: 'player');
      await playBookById(nextItemId);
    }
  }

  void _syncHomeWidget({bool force = false}) {
    if (_disposed) return;
    final book = _activeBook;
    if (book == null) {
      if (_lastWidgetSnapshot != null || force) {
        _lastWidgetSnapshot = null;
        _lastWidgetPushAt = null;
        unawaited(_homeWidgetBridge.clear());
      }
      return;
    }

    final total = durationSec;
    final pos = positionSec;
    final ratio = total > 0 ? (pos / total).clamp(0.0, 1.0) : 0.0;
    final remaining = total > 0 ? (total - pos).clamp(0, total).round() : 0;
    final now = _now();
    final snapshot = HomeWidgetSnapshot(
      itemId: book.id,
      title: activeDisplayTitle.isNotEmpty ? activeDisplayTitle : book.title,
      author: activeDisplaySubtitle.isNotEmpty
          ? activeDisplaySubtitle
          : book.authorsDisplay,
      chapterTitle: currentChapter?.title,
      progressRatio: ratio,
      remainingSec: remaining,
      isPlaying: isPlaying,
      updatedAtMs: now.toUtc().millisecondsSinceEpoch,
    );

    final prev = _lastWidgetSnapshot;
    final importantChange =
        prev == null ||
        prev.itemId != snapshot.itemId ||
        prev.isPlaying != snapshot.isPlaying ||
        prev.chapterTitle != snapshot.chapterTitle;
    final throttleExpired =
        _lastWidgetPushAt == null ||
        now.difference(_lastWidgetPushAt!) >= _widgetThrottleInterval;

    if (!force && !importantChange && !throttleExpired) return;
    if (!force && prev != null && prev.hasSameContent(snapshot)) return;

    _lastWidgetSnapshot = snapshot;
    _lastWidgetPushAt = now;
    unawaited(_homeWidgetBridge.updateSnapshot(snapshot));
  }

  Future<void> _bindItemStreams(String serverId, String itemId) async {
    await _cancelItemStreams();
    _chaptersSub = _database.watchChapters(serverId, itemId).listen((rows) {
      if (_disposed) return;
      if (rows.isNotEmpty) {
        _chapters = rows
            .map(
              (c) => ChapterInfo(
                index: c.chapterIndex,
                title: c.title,
                startSec: c.startSec,
                endSec: c.endSec,
              ),
            )
            .toList(growable: false);
        notifyListeners();
      }
    });
    _bookmarksSub = _database.watchBookmarks(serverId, itemId).listen((rows) {
      if (_disposed) return;
      _bookmarks = rows
          .map(
            (b) => BookmarkEntry(
              timeSec: b.timeSec,
              title: b.title,
              note: b.note,
              createdAtMs: b.createdAtMs,
            ),
          )
          .toList(growable: false);
      notifyListeners();
    });
    _historySub = _database.watchPlaybackHistory(serverId, itemId).listen((
      rows,
    ) {
      if (_disposed) return;
      _history = rows;
      notifyListeners();
    });
  }

  Future<void> _cancelItemStreams() async {
    await _chaptersSub?.cancel();
    await _bookmarksSub?.cancel();
    await _historySub?.cancel();
    _chaptersSub = null;
    _bookmarksSub = null;
    _historySub = null;
  }

  Future<void> _persistLocalProgress({
    required String serverId,
    required String itemId,
    required double positionSec,
    bool markSynced = false,
  }) async {
    await _database.updateLocalProgress(
      serverId: serverId,
      libraryItemId: itemId,
      episodeId: activeEpisodeId,
      positionSec: positionSec,
      durationSec: durationSec,
      updatedAtMs: _now().millisecondsSinceEpoch,
      markSynced: markSynced,
    );
    if (durationSec > 0 && positionSec >= durationSec - 1) {
      if (activeEpisodeId.isNotEmpty) {
        final showSettings = await _database.getPodcastSettings(
          serverId,
          itemId,
        );
        final shouldDelete =
            showSettings?.autoDeletePlayed ??
            (_playbackPreferences?.podcastAutoDeletePlayed ?? true);
        if (shouldDelete) {
          await _downloadController?.deleteEpisodeDownload(
            itemId,
            activeEpisodeId,
          );
        }
      } else {
        await _downloadController?.handleBookFinished(itemId);
      }
    }
  }

  Future<void> _recordHistory({
    required String serverId,
    required String itemId,
    required double positionSec,
    required String reason,
  }) {
    return _database.recordPlaybackHistory(
      serverId: serverId,
      libraryItemId: itemId,
      episodeId: activeEpisodeId,
      positionSec: positionSec,
      reason: reason,
      createdAtMs: _now().millisecondsSinceEpoch,
    );
  }

  Future<void> _closeActiveServerSession() async {
    final active = _activeSession;
    _activeSession = null;
    if (active == null) return;
    if (active.playMethod == AbsPlayMethod.local) return;
    _socketService.unregisterSelfSessionId(active.sessionId);
    final baseUrl = _authController.session?.baseUrl;
    if (baseUrl == null) return;
    await _safeCloseSession(
      baseUrl: baseUrl,
      playbackSession: active,
      currentTimeSec: _lastKnownPositionSec,
    );
  }

  Future<void> _safeCloseSession({
    required String baseUrl,
    required AbsPlaybackSessionDto playbackSession,
    required double currentTimeSec,
  }) async {
    final now = _now();
    final last = _lastSyncAt ?? now;
    final elapsedSec = isPlaying
        ? (now.difference(last).inMilliseconds / 1000.0)
        : 0.0;
    try {
      await _apiClient.closePlaybackSession(
        baseUrl: baseUrl,
        sessionId: playbackSession.sessionId,
        currentTimeSec: currentTimeSec,
        timeListenedSec: elapsedSec < 0 ? 0 : elapsedSec,
        durationSec: playbackSession.durationSec > 0
            ? playbackSession.durationSec
            : durationSec,
      );
    } on Object catch (err) {
      _logger.fine(
        'Ignoring closePlaybackSession error for '
        '${playbackSession.sessionId}: $err',
        scope: 'player',
      );
    }
  }

  Future<void> _extractDynamicSchemes(
    String coverUrl,
    Map<String, String> headers, {
    required String expectedBookId,
  }) async {
    final light = await _coverThemeExtractor.extractScheme(
      coverUrl: coverUrl,
      brightness: Brightness.light,
      headers: headers,
    );
    final dark = await _coverThemeExtractor.extractScheme(
      coverUrl: coverUrl,
      brightness: Brightness.dark,
      headers: headers,
    );
    if (_disposed || _activeBook?.id != expectedBookId) return;
    _dynamicLightScheme = light;
    _dynamicDarkScheme = dark;
    notifyListeners();
  }

  void _startSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(syncInterval, (_) {
      unawaited(syncProgressNow());
    });
  }

  void _stopSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  void _handlePreferencesChanged() {
    if (_disposed || _playbackPreferences == null) return;
    _smartRewindEnabled = _playbackPreferences.smartRewindEnabled;
    if (!_smartRewindEnabled) {
      _lastSmartRewindSeconds = null;
    }
    unawaited(_syncEngineSkipIntervals());
    notifyListeners();
  }

  Future<void> _syncEngineSkipIntervals() async {
    final prefs = _playbackPreferences;
    if (prefs == null) return;
    await _engine.setSkipIntervals(
      rewindInterval: Duration(seconds: prefs.skipBackwardSeconds),
      fastForwardInterval: Duration(seconds: prefs.skipForwardSeconds),
    );
    await _engine.setHeadsetSkipAction(prefs.headsetSkipAction);
    if (_engine.capabilities.supportsAudioDsp &&
        _engine.currentState.dspSettings != prefs.audioDspSettings) {
      await _engine.setDspSettings(prefs.audioDspSettings);
    }
  }

  /// Looks up the cached audiobook identified by [itemId] and starts playback.
  Future<void> playBookById(String itemId) async {
    final session = _authController.session;
    final repo = _libraryRepository;
    if (session == null) {
      await _engine.reportMediaError(
        'Sign in to Shelf Plus on your phone to start playback.',
        errorCode: MediaErrorCodes.authenticationExpired,
      );
      return;
    }
    if (repo == null || itemId.isEmpty) return;
    final detail = await repo.watchBookDetail(session.serverId, itemId).first;
    if (detail == null) {
      await _engine.reportMediaError('Audiobook could not be loaded.');
      return;
    }
    if (_disposed) return;
    await playBook(detail.book, chapters: detail.chapters);
  }

  /// Handles voice assistant or system `playFromSearch` requests.
  ///
  /// When [query] is empty, resumes the active book (if loaded) or starts the
  /// most recent in-progress audiobook.
  Future<void> playFromSearchQuery(String query) async {
    final session = _authController.session;
    final repo = _libraryRepository;
    if (session == null) {
      await _engine.reportMediaError(
        'Sign in to Shelf Plus on your phone to start playback.',
        errorCode: MediaErrorCodes.authenticationExpired,
      );
      return;
    }
    if (repo == null) return;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (_activeBook != null) {
        if (!isPlaying) {
          await togglePlayPause();
        }
        return;
      }
      var books = await repo.watchBooks(session.serverId).first;
      if (books.isEmpty && !session.isLocal) {
        try {
          await repo.syncAll(session);
        } on Object {
          // Offline or transient network errors fall through to empty check.
        }
        if (_disposed) return;
        books = await repo.watchBooks(session.serverId).first;
      }
      if (books.isEmpty) {
        await _engine.reportMediaError('No matching audiobooks found.');
        return;
      }
      if (_disposed) return;
      final inProgress =
          books
              .where(
                (b) =>
                    b.progress != null &&
                    b.progress!.isInProgress &&
                    !b.progress!.hideFromContinueListening,
              )
              .toList()
            ..sort(
              (a, b) =>
                  b.progress!.updatedAtMs.compareTo(a.progress!.updatedAtMs),
            );
      final target = inProgress.isNotEmpty ? inProgress.first : books.first;
      await playBookById(target.id);
      return;
    }

    var matches = await repo.searchBooks(
      serverId: session.serverId,
      query: trimmed,
    );
    if (matches.isEmpty && !session.isLocal) {
      final libs = await repo.watchLibraries(session.serverId).first;
      if (libs.isEmpty) {
        try {
          await repo.syncAll(session);
        } on Object {
          // Offline or transient network errors fall through to empty check.
        }
        if (_disposed) return;
        matches = await repo.searchBooks(
          serverId: session.serverId,
          query: trimmed,
        );
      }
    }
    if (matches.isEmpty) {
      await _engine.reportMediaError('No matching audiobooks found.');
      return;
    }
    if (_disposed) return;
    await playBookById(matches.first.id);
  }

  void _handleAuthChanged() {
    final currentSession = _authController.session;
    final switchedServer =
        _activeServerId != null &&
        currentSession != null &&
        currentSession.serverId != _activeServerId;
    if ((currentSession == null || switchedServer) && _activeBook != null) {
      unawaited(stopAndClose());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopSyncTimer();
    _playbackPreferences?.removeListener(_handlePreferencesChanged);
    _authController.removeListener(_handleAuthChanged);
    _sleepTimer
      ..removeListener(notifyListeners)
      ..dispose();
    unawaited(_engineSub?.cancel());
    unawaited(_skipNextSub?.cancel());
    unawaited(_skipPrevSub?.cancel());
    unawaited(_playMediaIdSub?.cancel());
    unawaited(_playSearchSub?.cancel());
    unawaited(_shakeSub?.cancel());
    unawaited(_cancelItemStreams());
    unawaited(_shakeDetector.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }
}
