import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/player/data/audio_dsp_api.g.dart';
import 'package:shelf_plus/features/player/data/ios_audio_dsp_bridge.dart';
import 'package:shelf_plus/features/player/data/shelf_audio_handler.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';
import 'package:shelf_plus/features/player/domain/book_timeline_mapper.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';

/// [AudioPlayerEngine] implementation backed by `just_audio`, `audio_service`,
/// and `audio_session`.
class JustAudioPlayerEngine implements AudioPlayerEngine {
  /// Creates a [JustAudioPlayerEngine].
  new({
    required this._logger,
    this.notificationChannelId = 'com.shcworks.shelfplus.channel.audio',
    this._browseCatalog,
    this._iosDspBridge,
    this._platformOverride,
    @visibleForTesting ShelfAudioHandler? handlerOverride,
  }) : _handler = handlerOverride;

  final AppLogger _logger;
  final MediaBrowseCatalog? _browseCatalog;
  IosAudioDspBridge? _iosDspBridge;
  final TargetPlatform? _platformOverride;

  TargetPlatform get _platform => _platformOverride ?? defaultTargetPlatform;

  /// Android notification channel identifier registered with `audio_service`.
  final String notificationChannelId;

  AudioPlayer? _player;
  AndroidLoudnessEnhancer? _loudnessEnhancer;
  AndroidEqualizer? _equalizer;
  ShelfAudioHandler? _handler;
  Future<void>? _initFuture;
  bool _disposed = false;
  bool _needsPlayerReset = false;
  bool _resumeAfterInterruption = false;
  bool _isDucking = false;
  double _preDuckVolume = 1;
  Duration _rewindInterval = const Duration(seconds: 15);
  Duration _fastForwardInterval = const Duration(seconds: 30);
  HeadsetSkipAction _headsetSkipAction = HeadsetSkipAction.skipChapter;
  AudioDspSettings _dspSettings = const AudioDspSettings();
  bool _skipSilenceEnabled = false;
  AudioBookMetadata? _loadedMetadata;
  List<AudioEngineTrack> _loadedTracks = const <AudioEngineTrack>[];
  bool _playerSourcesLoaded = false;
  bool _useIosDspEngine = false;
  bool _iosBridgeSubscribed = false;
  final List<StreamSubscription<Object?>> _iosBridgeSubscriptions =
      <StreamSubscription<Object?>>[];

  AudioEngineState _state = const AudioEngineState();
  final StreamController<AudioEngineState> _stateController =
      StreamController<AudioEngineState>.broadcast();
  final StreamController<void> _skipNextController =
      StreamController<void>.broadcast();
  final StreamController<void> _skipPreviousController =
      StreamController<void>.broadcast();
  final StreamController<String> _playMediaIdController =
      StreamController<String>.broadcast();
  final StreamController<String> _playSearchController =
      StreamController<String>.broadcast();
  final List<StreamSubscription<Object?>> _sessionAndHandlerSubscriptions =
      <StreamSubscription<Object?>>[];
  final List<StreamSubscription<Object?>> _playerSubscriptions =
      <StreamSubscription<Object?>>[];

  @override
  AudioEngineCapabilities get capabilities {
    final supported =
        _platform == TargetPlatform.android || _platform == TargetPlatform.iOS;
    return AudioEngineCapabilities(
      supportsSkipSilence: supported,
      supportsVolumeBoost: supported,
      supportsLoudnessNormalization: supported,
      supportsEqualizer: supported,
    );
  }

  @override
  AudioEngineState get currentState => _state;

  @override
  Stream<AudioEngineState> get stateStream => _stateController.stream;

  @override
  Stream<void> get onSkipNextRequest => _skipNextController.stream;

  @override
  Stream<void> get onSkipPreviousRequest => _skipPreviousController.stream;

  @override
  Stream<String> get onPlayMediaIdRequest => _playMediaIdController.stream;

  @override
  Stream<String> get onPlaySearchRequest => _playSearchController.stream;

  Future<void> _ensureInitialized() {
    if (_handler != null && _player != null) {
      return Future<void>.value();
    }
    return _initFuture ??= _initialize().catchError((
      Object err,
      StackTrace st,
    ) {
      _initFuture = null;
      Error.throwWithStackTrace(err, st);
    });
  }

  AudioPlayer _createAudioPlayer() {
    if (_platform == TargetPlatform.android) {
      final loudness = AndroidLoudnessEnhancer();
      final eq = AndroidEqualizer();
      _loudnessEnhancer = loudness;
      _equalizer = eq;
      return AudioPlayer(
        handleInterruptions: false,
        audioPipeline: AudioPipeline(
          androidAudioEffects: <AndroidAudioEffect>[loudness, eq],
        ),
      );
    }
    _loudnessEnhancer = null;
    _equalizer = null;
    return AudioPlayer(handleInterruptions: false);
  }

  IosAudioDspBridge? _ensureIosBridge() {
    if (_platform != TargetPlatform.iOS) return null;
    final bridge = _iosDspBridge ??= PigeonIosAudioDspBridge(logger: _logger);
    if (!_iosBridgeSubscribed) {
      _iosBridgeSubscribed = true;
      _iosBridgeSubscriptions.addAll(<StreamSubscription<Object?>>[
        bridge.snapshotStream.listen(_onIosSnapshot),
        bridge.trackCompletedStream.listen((_) {
          unawaited(_handleIosTrackCompleted());
        }),
      ]);
    }
    return bridge;
  }

  void _onIosSnapshot(IosAudioPlaybackSnapshot snapshot) {
    if (!_useIosDspEngine) return;
    final mapped = switch (snapshot.status) {
      IosAudioPlaybackStatus.idle => AudioPlaybackStatus.idle,
      IosAudioPlaybackStatus.loading => AudioPlaybackStatus.loading,
      IosAudioPlaybackStatus.buffering => AudioPlaybackStatus.buffering,
      IosAudioPlaybackStatus.ready => AudioPlaybackStatus.ready,
      IosAudioPlaybackStatus.completed => AudioPlaybackStatus.completed,
      IosAudioPlaybackStatus.error => AudioPlaybackStatus.error,
    };
    _emitState(
      _state.copyWith(
        status: mapped,
        playing: snapshot.playing,
        trackPosition: Duration(
          milliseconds: (snapshot.positionSec * 1000).round(),
        ),
        errorMessage: snapshot.errorMessage,
        clearError: snapshot.errorMessage == null,
      ),
    );
  }

  Future<void> _handleIosTrackCompleted() async {
    if (!_useIosDspEngine || _loadedTracks.isEmpty) return;
    final nextIndex = _state.trackIndex + 1;
    if (nextIndex >= _loadedTracks.length) {
      _emitState(
        _state.copyWith(status: AudioPlaybackStatus.completed, playing: false),
      );
      return;
    }
    final bridge = _ensureIosBridge();
    if (bridge == null) return;
    _emitState(
      _state.copyWith(trackIndex: nextIndex, trackPosition: Duration.zero),
    );
    await bridge.loadTrack(
      track: _loadedTracks[nextIndex],
      initialPosition: Duration.zero,
      speed: _state.speed,
      skipSilence: _skipSilenceEnabled,
      volume: _isDucking
          ? (_preDuckVolume * 0.3).clamp(0.0, 1.0)
          : _preDuckVolume,
      dspSettings: _dspSettings,
    );
    await bridge.play();
  }

  bool _canUseIosDsp(List<AudioEngineTrack> tracks) {
    if (_platform != TargetPlatform.iOS || tracks.isEmpty) return false;
    return tracks.every((t) => t.uri.scheme == 'file');
  }

  bool get _shouldUseIosDsp =>
      _canUseIosDsp(_loadedTracks) &&
      (_skipSilenceEnabled || _dspSettings.isActive);

  Future<void> _initialize() async {
    final player = _createAudioPlayer();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());

    late final ShelfAudioHandler handler;
    handler = await AudioService.init(
      builder: () => ShelfAudioHandler(
        player: player,
        rewindInterval: _rewindInterval,
        fastForwardInterval: _fastForwardInterval,
        headsetSkipAction: _headsetSkipAction,
        browseCatalog: _browseCatalog,
      ),
      config: AudioServiceConfig(
        androidNotificationChannelId: notificationChannelId,
        androidNotificationChannelName: 'Audiobook Playback',
        androidNotificationIcon: 'drawable/ic_notification',
        androidNotificationOngoing: true,
        androidBrowsableRootExtras: const <String, dynamic>{
          'android.media.browse.CONTENT_STYLE_SUPPORTED': true,
          'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT': 1,
          'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT': 1,
        },
        fastForwardInterval: _fastForwardInterval,
        rewindInterval: _rewindInterval,
      ),
    );

    _player = player;
    _handler = handler;

    _sessionAndHandlerSubscriptions.addAll(<StreamSubscription<Object?>>[
      session.becomingNoisyEventStream.listen((_) {
        unawaited(pause());
      }),
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (!_isDucking) {
                _preDuckVolume = _state.volume;
                _isDucking = true;
              }
              final ducked = (_preDuckVolume * 0.3).clamp(0.0, 1.0);
              if (_useIosDspEngine) {
                unawaited(_iosDspBridge?.setVolume(ducked));
              } else {
                unawaited(_player?.setVolume(ducked));
              }
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              _resumeAfterInterruption = _state.playing;
              unawaited(pause());
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _isDucking = false;
              if (_useIosDspEngine) {
                unawaited(_iosDspBridge?.setVolume(_preDuckVolume));
              } else {
                unawaited(_player?.setVolume(_preDuckVolume));
              }
            case AudioInterruptionType.pause:
              if (_resumeAfterInterruption) {
                _resumeAfterInterruption = false;
                unawaited(play());
              }
            case AudioInterruptionType.unknown:
              _resumeAfterInterruption = false;
          }
        }
      }),
      handler.onSkipNextRequest.listen((_) {
        if (!_skipNextController.isClosed) {
          _skipNextController.add(null);
        }
      }),
      handler.onSkipPreviousRequest.listen((_) {
        if (!_skipPreviousController.isClosed) {
          _skipPreviousController.add(null);
        }
      }),
      handler.onPlayMediaIdRequest.listen((itemId) {
        if (!_playMediaIdController.isClosed) {
          _playMediaIdController.add(itemId);
        }
      }),
      handler.onPlaySearchRequest.listen((query) {
        if (!_playSearchController.isClosed) {
          _playSearchController.add(query);
        }
      }),
    ]);

    _bindPlayerStreams(player);
  }

  void _bindPlayerStreams(AudioPlayer player) {
    _playerSubscriptions.addAll(<StreamSubscription<Object?>>[
      player.playerStateStream.listen((ps) {
        if (_useIosDspEngine) return;
        final mapped = switch (ps.processingState) {
          ProcessingState.idle => AudioPlaybackStatus.idle,
          ProcessingState.loading => AudioPlaybackStatus.loading,
          ProcessingState.buffering => AudioPlaybackStatus.buffering,
          ProcessingState.ready => AudioPlaybackStatus.ready,
          ProcessingState.completed => AudioPlaybackStatus.completed,
        };
        _emitState(
          _state.copyWith(
            status: mapped,
            playing: ps.playing,
            clearError: true,
          ),
        );
      }),
      player.positionStream.listen((pos) {
        if (_useIosDspEngine) return;
        _emitState(_state.copyWith(trackPosition: pos));
      }),
      player.bufferedPositionStream.listen((buf) {
        if (_useIosDspEngine) return;
        _emitState(_state.copyWith(bufferedPosition: buf));
      }),
      player.currentIndexStream.listen((idx) {
        if (_useIosDspEngine) return;
        if (idx != null) {
          _emitState(_state.copyWith(trackIndex: idx));
        }
      }),
      player.speedStream.listen((speed) {
        if (_useIosDspEngine) return;
        _emitState(_state.copyWith(speed: speed));
      }),
      player.skipSilenceEnabledStream.listen((enabled) {
        if (_useIosDspEngine) return;
        _emitState(_state.copyWith(skipSilence: enabled));
      }),
      player.volumeStream.listen((vol) {
        if (_useIosDspEngine || _isDucking) return;
        _emitState(_state.copyWith(volume: vol));
      }),
    ]);
  }

  Future<void> _resetPlayer() async {
    for (final sub in _playerSubscriptions) {
      await sub.cancel();
    }
    _playerSubscriptions.clear();
    final oldPlayer = _player;
    _player = null;
    if (oldPlayer != null) {
      try {
        await oldPlayer.dispose();
      } on Object catch (err) {
        _logger.fine(
          'Ignoring dispose error on wedged AudioPlayer: $err',
          scope: 'player',
        );
      }
    }
    final nextPlayer = _createAudioPlayer();
    _player = nextPlayer;
    await _handler?.replaceBackend(JustAudioShelfBackend(nextPlayer));
    _bindPlayerStreams(nextPlayer);
    await _applyAndroidDsp(_dspSettings);
  }

  @override
  Future<void> initialize() => _ensureInitialized();

  @override
  Future<void> reportMediaError(String message, {int? errorCode}) async {
    _handler?.reportError(
      message,
      errorCode: errorCode ?? MediaErrorCodes.appError,
    );
  }

  @override
  Future<void> loadBook({
    required AudioBookMetadata metadata,
    required List<AudioEngineTrack> tracks,
    required int initialTrackIndex,
    required Duration initialTrackPosition,
  }) async {
    if (tracks.isEmpty) {
      throw StateError('Cannot load an empty track list.');
    }
    _loadedMetadata = metadata;
    _loadedTracks = List<AudioEngineTrack>.unmodifiable(tracks);
    final safeIndex = initialTrackIndex.clamp(0, tracks.length - 1);
    final safePosition = initialTrackPosition.isNegative
        ? Duration.zero
        : initialTrackPosition;

    if (_shouldUseIosDsp) {
      final bridge = _ensureIosBridge();
      if (bridge != null) {
        if (_handler == null && _platformOverride == null) {
          await _ensureInitialized();
        }
        _useIosDspEngine = true;
        _playerSourcesLoaded = false;
        await _player?.stop();
        final handler = _handler;
        if (handler != null) {
          _updateHandlerMetadata(handler, metadata, tracks);
          await handler.replaceBackend(
            _IosDspShelfBackend(engine: this, bridge: bridge),
          );
        }
        _emitState(
          _state.copyWith(
            status: AudioPlaybackStatus.loading,
            trackIndex: safeIndex,
            trackPosition: safePosition,
            clearError: true,
          ),
        );
        await bridge.loadTrack(
          track: tracks[safeIndex],
          initialPosition: safePosition,
          speed: _state.speed,
          skipSilence: _skipSilenceEnabled,
          volume: _preDuckVolume,
          dspSettings: _dspSettings,
        );
        return;
      }
    }

    final wasUsingIosDsp = _useIosDspEngine;
    _useIosDspEngine = false;
    await _iosDspBridge?.stop();
    await _ensureInitialized();
    if (_needsPlayerReset) {
      _needsPlayerReset = false;
      await _resetPlayer();
    } else if (wasUsingIosDsp && _player != null) {
      await _handler?.replaceBackend(JustAudioShelfBackend(_player!));
    }
    final player = _player;
    final handler = _handler;
    if (player == null || handler == null) return;

    _updateHandlerMetadata(handler, metadata, tracks);

    final sources = _buildAudioSources(tracks);

    try {
      _emitState(
        _state.copyWith(
          status: AudioPlaybackStatus.loading,
          trackIndex: safeIndex,
          trackPosition: safePosition,
          clearError: true,
        ),
      );
      await player.setAudioSources(
        sources,
        initialIndex: safeIndex,
        initialPosition: safePosition,
      );
      _playerSourcesLoaded = true;
      await _applyAndroidDsp(_dspSettings);
    } catch (err, stackTrace) {
      _needsPlayerReset = true;
      _logger.warning(
        'Failed loading audio sources for ${metadata.itemId}',
        scope: 'player',
        error: err,
        stackTrace: stackTrace,
      );
      _emitState(
        _state.copyWith(
          status: AudioPlaybackStatus.error,
          errorMessage: err.toString(),
        ),
      );
      rethrow;
    }
  }

  void _updateHandlerMetadata(
    ShelfAudioHandler handler,
    AudioBookMetadata metadata,
    List<AudioEngineTrack> tracks,
  ) {
    handler
      ..setBookTimeline(
        BookTimelineMapper(<TrackSegment>[
          for (var i = 0; i < tracks.length; i++)
            TrackSegment(
              index: i,
              startOffsetSec: tracks[i].startOffsetSec,
              durationSec: tracks[i].durationSec,
            ),
        ]),
        totalDurationSec: metadata.durationSec,
      )
      ..setNowPlaying(
        MediaItem(
          id: metadata.itemId,
          title: metadata.title,
          artist: metadata.author.isEmpty ? null : metadata.author,
          duration: Duration(
            milliseconds: (metadata.durationSec * 1000).round(),
          ),
          artUri: metadata.coverUri,
          artHeaders: metadata.coverHeaders.isEmpty
              ? null
              : metadata.coverHeaders,
        ),
      );
  }

  List<AudioSource> _buildAudioSources(List<AudioEngineTrack> tracks) {
    return tracks
        .map(
          (t) => AudioSource.uri(
            t.uri,
            headers: t.headers.isEmpty ? null : t.headers,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> play() async {
    if (_useIosDspEngine) {
      await _iosDspBridge?.play();
      return;
    }
    final handler = _handler;
    if (handler == null) return;
    await handler.play();
  }

  @override
  Future<void> pause() async {
    if (_useIosDspEngine) {
      await _iosDspBridge?.pause();
      return;
    }
    final handler = _handler;
    if (handler == null) return;
    await handler.pause();
  }

  @override
  Future<void> stop() async {
    if (_useIosDspEngine) {
      _useIosDspEngine = false;
      _loadedTracks = const <AudioEngineTrack>[];
      _playerSourcesLoaded = false;
      await _iosDspBridge?.stop();
      _emitState(
        _state.copyWith(
          status: AudioPlaybackStatus.idle,
          playing: false,
          trackIndex: 0,
          trackPosition: Duration.zero,
          bufferedPosition: Duration.zero,
          clearError: true,
        ),
      );
      if (_player != null) {
        await _handler?.replaceBackend(JustAudioShelfBackend(_player!));
      }
      return;
    }
    final handler = _handler;
    if (handler == null) return;
    await handler.stop();
  }

  @override
  Future<void> seekToTrack({
    required int trackIndex,
    required Duration position,
  }) async {
    if (_useIosDspEngine) {
      final bridge = _ensureIosBridge();
      if (bridge == null || _loadedTracks.isEmpty) return;
      final clampedIndex = trackIndex.clamp(0, _loadedTracks.length - 1);
      if (clampedIndex != _state.trackIndex) {
        final wasPlaying = _state.playing;
        _emitState(
          _state.copyWith(trackIndex: clampedIndex, trackPosition: position),
        );
        await bridge.loadTrack(
          track: _loadedTracks[clampedIndex],
          initialPosition: position,
          speed: _state.speed,
          skipSilence: _skipSilenceEnabled,
          volume: _preDuckVolume,
          dspSettings: _dspSettings,
        );
        if (wasPlaying) {
          await bridge.play();
        }
      } else {
        await bridge.seek(position);
      }
      return;
    }
    final player = _player;
    if (player == null) return;
    await player.seek(position, index: trackIndex);
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (_useIosDspEngine) {
      await _iosDspBridge?.setSpeed(speed);
      _emitState(_state.copyWith(speed: speed));
      return;
    }
    final handler = _handler;
    if (handler == null) return;
    await handler.setSpeed(speed);
  }

  @override
  Future<void> setSkipSilence(bool enabled) async {
    if (!capabilities.supportsSkipSilence) return;
    _skipSilenceEnabled = enabled;
    if (_platform == TargetPlatform.iOS) {
      _emitState(_state.copyWith(skipSilence: enabled));
      await _reconcileIosBackend();
      if (_useIosDspEngine) {
        await _iosDspBridge?.setSkipSilence(enabled);
      }
      return;
    }
    final player = _player;
    if (player == null) return;
    await player.setSkipSilenceEnabled(enabled);
  }

  @override
  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    _preDuckVolume = clamped;
    if (_useIosDspEngine) {
      final effective = _isDucking ? (clamped * 0.3).clamp(0.0, 1.0) : clamped;
      _emitState(_state.copyWith(volume: clamped));
      await _iosDspBridge?.setVolume(effective);
      return;
    }
    final player = _player;
    if (player == null) return;
    if (_isDucking) {
      _emitState(_state.copyWith(volume: clamped));
      await player.setVolume((clamped * 0.3).clamp(0.0, 1.0));
      return;
    }
    await player.setVolume(clamped);
  }

  @override
  Future<void> setDspSettings(AudioDspSettings settings) async {
    _dspSettings = settings;
    _emitState(_state.copyWith(dspSettings: settings));
    if (_platform == TargetPlatform.android) {
      await _applyAndroidDsp(settings);
      return;
    }
    if (_platform == TargetPlatform.iOS) {
      await _reconcileIosBackend();
      if (_useIosDspEngine) {
        await _iosDspBridge?.setDspSettings(settings);
      }
    }
  }

  Future<void> _reconcileIosBackend() async {
    if (_platform != TargetPlatform.iOS || _loadedTracks.isEmpty) return;
    final wantIosDsp = _shouldUseIosDsp;
    if (wantIosDsp == _useIosDspEngine) return;

    final trackIndex = _state.trackIndex.clamp(0, _loadedTracks.length - 1);
    final position = _state.trackPosition;
    final wasPlaying = _state.playing;

    if (wantIosDsp) {
      final bridge = _ensureIosBridge();
      if (bridge == null) return;
      _useIosDspEngine = true;
      await _player?.pause();
      await _handler?.replaceBackend(
        _IosDspShelfBackend(engine: this, bridge: bridge),
      );
      await bridge.loadTrack(
        track: _loadedTracks[trackIndex],
        initialPosition: position,
        speed: _state.speed,
        skipSilence: _skipSilenceEnabled,
        volume: _preDuckVolume,
        dspSettings: _dspSettings,
      );
      if (wasPlaying) {
        await bridge.play();
      }
    } else {
      _useIosDspEngine = false;
      await _iosDspBridge?.stop();
      if (_player == null && _platformOverride == null) {
        await _ensureInitialized();
      }
      final player = _player;
      if (player != null) {
        await _handler?.replaceBackend(JustAudioShelfBackend(player));
        if (!_playerSourcesLoaded && _loadedTracks.isNotEmpty) {
          final handler = _handler;
          final metadata = _loadedMetadata;
          if (handler != null && metadata != null) {
            _updateHandlerMetadata(handler, metadata, _loadedTracks);
          }
          await player.setAudioSources(
            _buildAudioSources(_loadedTracks),
            initialIndex: trackIndex,
            initialPosition: position,
          );
          _playerSourcesLoaded = true;
        } else {
          await player.seek(position, index: trackIndex);
        }
        if (wasPlaying) {
          await _handler?.play();
        }
      }
    }
  }

  Future<void> _applyAndroidDsp(AudioDspSettings settings) async {
    final loudness = _loudnessEnhancer;
    if (loudness != null) {
      try {
        final enableBoost =
            settings.volumeBoostDb > 0 || settings.loudnessNormalization;
        await loudness.setEnabled(enableBoost);
        if (enableBoost) {
          final targetGain =
              (settings.volumeBoostDb +
                      (settings.loudnessNormalization ? 3.0 : 0.0))
                  .clamp(0.0, AudioDspSettings.maxVolumeBoostDb);
          await loudness.setTargetGain(targetGain);
        }
      } on Object catch (err) {
        _logger.warning(
          'Failed applying Android loudness enhancer: $err',
          scope: 'player',
        );
      }
    }

    final eq = _equalizer;
    if (eq != null) {
      try {
        await eq.setEnabled(settings.equalizerEnabled);
        if (settings.equalizerEnabled) {
          final params = await eq.parameters;
          final gains = AudioDspSettings.normalizeBandGains(
            settings.bandGainsDb,
          );
          const freqs = AudioDspSettings.defaultBandFrequenciesHz;
          for (final band in params.bands) {
            var nearestIdx = 0;
            var bestDist = (band.centerFrequency - freqs[0]).abs();
            for (var i = 1; i < freqs.length; i++) {
              final dist = (band.centerFrequency - freqs[i]).abs();
              if (dist < bestDist) {
                bestDist = dist;
                nearestIdx = i;
              }
            }
            final clampedGain = gains[nearestIdx].clamp(
              params.minDecibels,
              params.maxDecibels,
            );
            await band.setGain(clampedGain);
          }
        }
      } on Object catch (err) {
        _logger.warning(
          'Failed applying Android equalizer: $err',
          scope: 'player',
        );
      }
    }
  }

  @override
  Future<void> setSkipIntervals({
    required Duration rewindInterval,
    required Duration fastForwardInterval,
  }) async {
    _rewindInterval = rewindInterval;
    _fastForwardInterval = fastForwardInterval;
    _handler?.setSkipIntervals(
      rewindInterval: rewindInterval,
      fastForwardInterval: fastForwardInterval,
    );
  }

  @override
  Future<void> setHeadsetSkipAction(HeadsetSkipAction action) async {
    _headsetSkipAction = action;
    _handler?.headsetSkipAction = action;
  }

  void _emitState(AudioEngineState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _playerSubscriptions) {
      await sub.cancel();
    }
    _playerSubscriptions.clear();
    for (final sub in _sessionAndHandlerSubscriptions) {
      await sub.cancel();
    }
    _sessionAndHandlerSubscriptions.clear();
    for (final sub in _iosBridgeSubscriptions) {
      await sub.cancel();
    }
    _iosBridgeSubscriptions.clear();
    await _iosDspBridge?.dispose();
    await _handler?.dispose();
    await _player?.dispose();
    await _stateController.close();
    await _skipNextController.close();
    await _skipPreviousController.close();
    await _playMediaIdController.close();
    await _playSearchController.close();
  }
}

/// [ShelfAudioBackend] backed by [IosAudioDspBridge] so iOS Lock Screen,
/// Control Center, CarPlay, and headset controls stay synchronized when the
/// native `AVAudioEngine` DSP backend is active.
class _IosDspShelfBackend implements ShelfAudioBackend {
  const new({required this.engine, required this.bridge});

  final JustAudioPlayerEngine engine;
  final IosAudioDspBridge bridge;

  @override
  Stream<PlaybackEvent> get playbackEventStream => engine.stateStream.map(
    (state) => PlaybackEvent(
      processingState: _mapProcessingState(state.status),
      updatePosition: state.trackPosition,
      bufferedPosition: state.bufferedPosition,
      duration: _currentTrackDuration,
      currentIndex: state.trackIndex,
    ),
  );

  @override
  Stream<bool> get playingStream =>
      engine.stateStream.map((state) => state.playing).distinct();

  @override
  bool get playing => engine.currentState.playing;

  @override
  ProcessingState get processingState =>
      _mapProcessingState(engine.currentState.status);

  @override
  int? get currentIndex => engine.currentState.trackIndex;

  @override
  Duration get position => engine.currentState.trackPosition;

  @override
  Duration get bufferedPosition => engine.currentState.bufferedPosition;

  @override
  Duration? get duration => _currentTrackDuration;

  @override
  double get speed => engine.currentState.speed;

  Duration? get _currentTrackDuration {
    final index = engine.currentState.trackIndex;
    if (index < 0 || index >= engine._loadedTracks.length) return null;
    final sec = engine._loadedTracks[index].durationSec;
    if (sec <= 0) return null;
    return Duration(milliseconds: (sec * 1000).round());
  }

  @override
  Future<void> play() => bridge.play();

  @override
  Future<void> pause() => bridge.pause();

  @override
  Future<void> stop() => engine.stop();

  @override
  Future<void> seek(Duration position, {int? index}) => engine.seekToTrack(
    trackIndex: index ?? engine.currentState.trackIndex,
    position: position,
  );

  @override
  Future<void> setSpeed(double speed) => engine.setSpeed(speed);

  static ProcessingState _mapProcessingState(AudioPlaybackStatus status) {
    return switch (status) {
      AudioPlaybackStatus.idle ||
      AudioPlaybackStatus.error => ProcessingState.idle,
      AudioPlaybackStatus.loading => ProcessingState.loading,
      AudioPlaybackStatus.buffering => ProcessingState.buffering,
      AudioPlaybackStatus.ready => ProcessingState.ready,
      AudioPlaybackStatus.completed => ProcessingState.completed,
    };
  }
}
