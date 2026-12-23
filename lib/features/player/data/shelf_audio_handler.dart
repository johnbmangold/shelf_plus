import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';
import 'package:shelf_plus/features/player/domain/book_timeline_mapper.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';

/// Minimal audio player backend interface for [ShelfAudioHandler], allowing
/// deterministic unit testing without platform `AudioPlayer` channels.
abstract interface class ShelfAudioBackend {
  /// Broadcasts player state transitions and index updates.
  Stream<PlaybackEvent> get playbackEventStream;

  /// Broadcasts play/pause state transitions.
  Stream<bool> get playingStream;

  /// Whether audio is actively playing.
  bool get playing;

  /// Current `just_audio` processing state.
  ProcessingState get processingState;

  /// Active track index, if known.
  int? get currentIndex;

  /// Active playback position within the current track.
  Duration get position;

  /// Buffered position within the current track.
  Duration get bufferedPosition;

  /// Active track duration, if known.
  Duration? get duration;

  /// Current playback speed multiplier.
  double get speed;

  /// Starts playback.
  Future<void> play();

  /// Pauses playback.
  Future<void> pause();

  /// Stops playback.
  Future<void> stop();

  /// Seeks to [position], optionally switching to track [index].
  Future<void> seek(Duration position, {int? index});

  /// Updates playback [speed].
  Future<void> setSpeed(double speed);
}

/// Default [ShelfAudioBackend] delegating directly to a `just_audio`
/// [AudioPlayer].
class JustAudioShelfBackend implements ShelfAudioBackend {
  /// Creates a [JustAudioShelfBackend] wrapping `_player`.
  const new(this._player);

  final AudioPlayer _player;

  @override
  Stream<PlaybackEvent> get playbackEventStream => _player.playbackEventStream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  bool get playing => _player.playing;

  @override
  ProcessingState get processingState => _player.processingState;

  @override
  int? get currentIndex => _player.currentIndex;

  @override
  Duration get position => _player.position;

  @override
  Duration get bufferedPosition => _player.bufferedPosition;

  @override
  Duration? get duration => _player.duration;

  @override
  double get speed => _player.speed;

  @override
  Future<void> play() async {
    // `just_audio`'s `AudioPlayer.play()` Future does not complete until
    // playback pauses, stops, or finishes. Fire-and-forget so callers (such as
    // `PlayerController`) are not blocked for the entire listening session.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position, {int? index}) =>
      _player.seek(position, index: index);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
}

/// `audio_service` background handler bridging [ShelfAudioBackend] to Android
/// Media3 notifications and iOS Control Center / Now Playing controls.
class ShelfAudioHandler extends BaseAudioHandler with SeekHandler {
  /// Creates a [ShelfAudioHandler] wrapping either [backend] or [player].
  new({
    AudioPlayer? player,
    ShelfAudioBackend? backend,
    this.rewindInterval = const Duration(seconds: 15),
    this.fastForwardInterval = const Duration(seconds: 30),
    this.headsetSkipAction = HeadsetSkipAction.skipChapter,
    this._browseCatalog,
  }) : assert(
         backend != null || player != null,
         'Either backend or player must be supplied.',
       ),
       _backend = backend ?? JustAudioShelfBackend(player!) {
    _subscribeBackend();
  }

  ShelfAudioBackend _backend;
  final MediaBrowseCatalog? _browseCatalog;

  /// Interval jumped backward on notification/headset rewind.
  Duration rewindInterval;

  /// Interval jumped forward on notification/headset fast-forward.
  Duration fastForwardInterval;

  /// Action triggered when headset/OS controls invoke next/previous.
  HeadsetSkipAction headsetSkipAction;

  /// Updates [rewindInterval] and [fastForwardInterval] for subsequent
  /// notification/headset skip actions.
  void setSkipIntervals({
    required Duration rewindInterval,
    required Duration fastForwardInterval,
  }) {
    this.rewindInterval = rewindInterval;
    this.fastForwardInterval = fastForwardInterval;
  }

  final StreamController<void> _skipNextController =
      StreamController<void>.broadcast();
  final StreamController<void> _skipPreviousController =
      StreamController<void>.broadcast();
  final StreamController<String> _playMediaIdController =
      StreamController<String>.broadcast();
  final StreamController<String> _playSearchController =
      StreamController<String>.broadcast();
  StreamSubscription<PlaybackEvent>? _eventSub;
  StreamSubscription<bool>? _playingSub;
  int? _lastQueueIndex;
  BookTimelineMapper? _timelineMapper;
  double? _bookDurationSec;

  /// Configures the multi-track [mapper] and optional [totalDurationSec] so
  /// OS lock-screen/notification/CarPlay positions and seeks operate on the
  /// unified book timeline rather than a single track.
  void setBookTimeline(BookTimelineMapper mapper, {double? totalDurationSec}) {
    _timelineMapper = mapper;
    _bookDurationSec = totalDurationSec;
    _broadcastCurrentState();
  }

  /// Stream emitted when system media controls invoke skip-to-next.
  Stream<void> get onSkipNextRequest => _skipNextController.stream;

  /// Stream emitted when system media controls invoke skip-to-previous.
  Stream<void> get onSkipPreviousRequest => _skipPreviousController.stream;

  /// Stream emitted when Android Auto/CarPlay requests playing a book by ID.
  Stream<String> get onPlayMediaIdRequest => _playMediaIdController.stream;

  /// Stream emitted when voice/system controls invoke `playFromSearch`.
  Stream<String> get onPlaySearchRequest => _playSearchController.stream;

  /// Replaces the underlying [ShelfAudioBackend] and re-subscribes to its
  /// playback event and playing streams.
  Future<void> replaceBackend(ShelfAudioBackend backend) async {
    await _eventSub?.cancel();
    await _playingSub?.cancel();
    _backend = backend;
    _subscribeBackend();
    _broadcastCurrentState();
  }

  void _subscribeBackend() {
    _eventSub = _backend.playbackEventStream.listen(_broadcastState);
    _playingSub = _backend.playingStream.listen((_) {
      _broadcastCurrentState();
    });
  }

  /// Updates the active OS media notification metadata.
  void setNowPlaying(MediaItem item) {
    mediaItem.add(item);
  }

  /// Broadcasts an OS media session error (e.g. Android Auto sign-in required
  /// or playback load failure).
  void reportError(String message, {int errorCode = MediaErrorCodes.appError}) {
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.error,
        playing: false,
        errorCode: errorCode,
        errorMessage: message,
      ),
    );
  }

  Future<bool> _ensureAuthenticatedForMedia(String message) async {
    final catalog = _browseCatalog;
    if (catalog == null) return true;
    if (await catalog.hasActiveServer()) {
      if (playbackState.value.processingState == AudioProcessingState.error &&
          playbackState.value.errorCode ==
              MediaErrorCodes.authenticationExpired) {
        _broadcastCurrentState();
      }
      return true;
    }
    reportError(message, errorCode: MediaErrorCodes.authenticationExpired);
    return false;
  }

  @override
  Future<void> play() async {
    if (_browseCatalog != null &&
        _backend.processingState == ProcessingState.idle &&
        mediaItem.value == null) {
      final authenticated = await _ensureAuthenticatedForMedia(
        'Sign in to Shelf Plus on your phone to play audiobooks.',
      );
      if (!authenticated) return;
      if (!_playSearchController.isClosed) {
        _playSearchController.add('');
      }
      return;
    }
    await _backend.play();
  }

  @override
  Future<void> pause() => _backend.pause();

  @override
  Future<void> stop() async {
    await _backend.stop();
    await super.stop();
  }

  Duration _toBookDuration(Duration trackPosition, {int? queueIndex}) {
    final mapper = _timelineMapper;
    if (mapper == null || mapper.segments.isEmpty) {
      return trackPosition;
    }
    final idx = queueIndex ?? _backend.currentIndex ?? _lastQueueIndex ?? 0;
    final bookSec = mapper.toBookPosition(
      trackIndex: idx,
      trackPosition: trackPosition,
    );
    return Duration(milliseconds: (bookSec * 1000).round());
  }

  Duration? _totalBookDuration() {
    final bookDur = _bookDurationSec;
    if (bookDur != null && bookDur > 0) {
      return Duration(milliseconds: (bookDur * 1000).round());
    }
    final mapper = _timelineMapper;
    if (mapper != null && mapper.totalDurationSec > 0) {
      return Duration(milliseconds: (mapper.totalDurationSec * 1000).round());
    }
    return _backend.duration;
  }

  @override
  Future<void> seek(Duration position) async {
    final clamped = position.isNegative ? Duration.zero : position;
    final mapper = _timelineMapper;
    if (mapper != null && mapper.segments.isNotEmpty) {
      final target = mapper.toTrackPosition(clamped.inMilliseconds / 1000.0);
      await _backend.seek(target.trackPosition, index: target.trackIndex);
      return;
    }
    await _backend.seek(clamped);
  }

  @override
  Future<void> setSpeed(double speed) => _backend.setSpeed(speed);

  @override
  Future<void> rewind() async {
    final target = _toBookDuration(_backend.position) - rewindInterval;
    await seek(target.isNegative ? Duration.zero : target);
  }

  @override
  Future<void> fastForward() async {
    final duration = _totalBookDuration();
    var target = _toBookDuration(_backend.position) + fastForwardInterval;
    if (duration != null && target > duration) {
      target = duration;
    }
    await seek(target);
  }

  @override
  Future<void> skipToNext() async {
    if (headsetSkipAction == HeadsetSkipAction.skipInterval) {
      await fastForward();
      return;
    }
    if (!_skipNextController.isClosed) {
      _skipNextController.add(null);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (headsetSkipAction == HeadsetSkipAction.skipInterval) {
      await rewind();
      return;
    }
    if (!_skipPreviousController.isClosed) {
      _skipPreviousController.add(null);
    }
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.media:
        if (_backend.playing) {
          await pause();
        } else {
          await play();
        }
      case MediaButton.next:
        await skipToNext();
      case MediaButton.previous:
        await skipToPrevious();
    }
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    final catalog = _browseCatalog;
    if (catalog == null) return const <MediaItem>[];
    final authenticated = await _ensureAuthenticatedForMedia(
      'Sign in to Shelf Plus on your phone to browse audiobooks.',
    );
    if (!authenticated) return const <MediaItem>[];
    final entries = await catalog.getChildren(parentMediaId);
    return entries.map(_toMediaItem).toList(growable: false);
  }

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async {
    final catalog = _browseCatalog;
    if (catalog == null) return null;
    final entry = await catalog.getItem(mediaId);
    return entry == null ? null : _toMediaItem(entry);
  }

  @override
  Future<List<MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final catalog = _browseCatalog;
    if (catalog == null) return const <MediaItem>[];
    final authenticated = await _ensureAuthenticatedForMedia(
      'Sign in to Shelf Plus on your phone to search audiobooks.',
    );
    if (!authenticated) return const <MediaItem>[];
    final entries = await catalog.search(query);
    return entries.map(_toMediaItem).toList(growable: false);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    final authenticated = await _ensureAuthenticatedForMedia(
      'Sign in to Shelf Plus on your phone to play audiobooks.',
    );
    if (!authenticated) return;
    final itemId = MediaBrowseIds.parseBookId(mediaId) ?? mediaId;
    if (itemId.isNotEmpty && !_playMediaIdController.isClosed) {
      _playMediaIdController.add(itemId);
    }
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final authenticated = await _ensureAuthenticatedForMedia(
      'Sign in to Shelf Plus on your phone to play audiobooks.',
    );
    if (!authenticated) return;
    if (!_playSearchController.isClosed) {
      _playSearchController.add(query.trim());
    }
  }

  MediaItem _toMediaItem(MediaBrowseEntry entry) {
    return MediaItem(
      id: entry.id,
      title: entry.title,
      artist: entry.subtitle,
      playable: entry.playable,
      duration: entry.durationSec != null
          ? Duration(milliseconds: (entry.durationSec! * 1000).round())
          : null,
      artUri: entry.artUri,
      artHeaders: entry.artHeaders.isEmpty ? null : entry.artHeaders,
      extras: entry.extras.isEmpty ? null : entry.extras,
    );
  }

  void _broadcastState(PlaybackEvent event) {
    _lastQueueIndex = event.currentIndex;
    _broadcastCurrentState(queueIndex: event.currentIndex);
  }

  void _broadcastCurrentState({int? queueIndex}) {
    final current = playbackState.value;
    final isPlaying = _backend.playing;
    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          MediaControl.rewind,
          if (isPlaying) MediaControl.pause else MediaControl.play,
          MediaControl.fastForward,
          MediaControl.skipToNext,
        ],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.setSpeed,
        },
        androidCompactActionIndices: const <int>[1, 2, 3],
        processingState: switch (_backend.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: isPlaying,
        updatePosition: _toBookDuration(
          _backend.position,
          queueIndex: queueIndex,
        ),
        bufferedPosition: _toBookDuration(
          _backend.bufferedPosition,
          queueIndex: queueIndex,
        ),
        speed: _backend.speed,
        repeatMode: current.repeatMode,
        shuffleMode: current.shuffleMode,
        captioningEnabled: current.captioningEnabled,
        queueIndex: queueIndex ?? _lastQueueIndex,
      ),
    );
  }

  /// Cancels playback listeners and closes skip-action streams.
  Future<void> dispose() async {
    await _eventSub?.cancel();
    await _playingSub?.cancel();
    await _skipNextController.close();
    await _skipPreviousController.close();
    await _playMediaIdController.close();
    await _playSearchController.close();
  }
}
