import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:checks/checks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/player/data/audio_dsp_api.g.dart';
import 'package:shelf_plus/features/player/data/ios_audio_dsp_bridge.dart';
import 'package:shelf_plus/features/player/data/just_audio_player_engine.dart';
import 'package:shelf_plus/features/player/data/shelf_audio_handler.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';

class _FakeIosAudioDspBridge implements IosAudioDspBridge {
  final StreamController<IosAudioPlaybackSnapshot> _snapshots =
      StreamController<IosAudioPlaybackSnapshot>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();

  final List<String> calls = <String>[];
  AudioEngineTrack? lastLoadedTrack;
  Duration? lastInitialPosition;
  double? lastSpeed;
  double? lastVolume;
  bool? lastSkipSilence;
  AudioDspSettings? lastDspSettings;

  @override
  Stream<IosAudioPlaybackSnapshot> get snapshotStream => _snapshots.stream;

  @override
  Stream<void> get trackCompletedStream => _completed.stream;

  void emitSnapshot(IosAudioPlaybackSnapshot snapshot) {
    _snapshots.add(snapshot);
  }

  void emitTrackCompleted() {
    _completed.add(null);
  }

  @override
  Future<void> loadTrack({
    required AudioEngineTrack track,
    required Duration initialPosition,
    required double speed,
    required bool skipSilence,
    required double volume,
    required AudioDspSettings dspSettings,
  }) async {
    calls.add('load:${track.id}@${initialPosition.inSeconds}');
    lastLoadedTrack = track;
    lastInitialPosition = initialPosition;
    lastSpeed = speed;
    lastSkipSilence = skipSilence;
    lastVolume = volume;
    lastDspSettings = dspSettings;
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek:${position.inSeconds}');

  @override
  Future<void> setSpeed(double speed) async {
    lastSpeed = speed;
    calls.add('speed:$speed');
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
    calls.add('volume:$volume');
  }

  @override
  Future<void> setSkipSilence(bool enabled) async {
    lastSkipSilence = enabled;
    calls.add('skipSilence:$enabled');
  }

  @override
  Future<void> setDspSettings(AudioDspSettings settings) async {
    lastDspSettings = settings;
    calls.add('dsp:${settings.isActive}');
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    await _snapshots.close();
    await _completed.close();
  }
}

class _StubShelfBackend implements ShelfAudioBackend {
  final StreamController<PlaybackEvent> _events =
      StreamController<PlaybackEvent>.broadcast();
  final StreamController<bool> _playing = StreamController<bool>.broadcast();

  @override
  Stream<PlaybackEvent> get playbackEventStream => _events.stream;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  bool get playing => false;

  @override
  ProcessingState get processingState => ProcessingState.idle;

  @override
  int? get currentIndex => 0;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get bufferedPosition => Duration.zero;

  @override
  Duration? get duration => Duration.zero;

  @override
  double get speed => 1;

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position, {int? index}) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  Future<void> close() async {
    await _events.close();
    await _playing.close();
  }
}

void main() {
  final tracks = <AudioEngineTrack>[
    AudioEngineTrack(
      id: 't0',
      uri: Uri.file('/tmp/book_part1.m4b'),
      startOffsetSec: 0,
      durationSec: 600,
      title: 'Part 1',
    ),
    AudioEngineTrack(
      id: 't1',
      uri: Uri.file('/tmp/book_part2.m4b'),
      startOffsetSec: 600,
      durationSec: 600,
      title: 'Part 2',
    ),
  ];

  const metadata = AudioBookMetadata(
    itemId: 'book-1',
    title: 'Dune',
    author: 'Frank Herbert',
    durationSec: 1200,
  );

  group('JustAudioPlayerEngine iOS DSP backend & capabilities', () {
    test('reports platform capabilities accurately', () async {
      final logger = AppLogger(forwardToDeveloperLog: false);
      final ios = JustAudioPlayerEngine(
        logger: logger,
        platformOverride: TargetPlatform.iOS,
      );
      final android = JustAudioPlayerEngine(
        logger: logger,
        platformOverride: TargetPlatform.android,
      );
      final desktop = JustAudioPlayerEngine(
        logger: logger,
        platformOverride: TargetPlatform.macOS,
      );
      addTearDown(() async {
        await ios.dispose();
        await android.dispose();
        await desktop.dispose();
        logger.dispose();
      });

      check(ios.capabilities.supportsSkipSilence).isTrue;
      check(ios.capabilities.supportsEqualizer).isTrue;
      check(android.capabilities.supportsVolumeBoost).isTrue;
      check(desktop.capabilities.supportsSkipSilence).isFalse;
      check(desktop.capabilities.supportsEqualizer).isFalse;
    });

    test('throws StateError when loadBook receives empty tracks', () async {
      final logger = AppLogger(forwardToDeveloperLog: false);
      final engine = JustAudioPlayerEngine(
        logger: logger,
        platformOverride: TargetPlatform.iOS,
      );
      addTearDown(() async {
        await engine.dispose();
        logger.dispose();
      });

      await check(
        engine.loadBook(
          metadata: metadata,
          tracks: const <AudioEngineTrack>[],
          initialTrackIndex: 0,
          initialTrackPosition: Duration.zero,
        ),
      ).throws<StateError>();
    });

    test('routes iOS DSP playback, multi-track completion, snapshots, and '
        'OS ShelfAudioHandler controls through IosAudioDspBridge', () async {
      final logger = AppLogger(forwardToDeveloperLog: false);
      final bridge = _FakeIosAudioDspBridge();
      final stubBackend = _StubShelfBackend();
      final handler = ShelfAudioHandler(backend: stubBackend);
      final engine = JustAudioPlayerEngine(
        logger: logger,
        iosDspBridge: bridge,
        platformOverride: TargetPlatform.iOS,
        handlerOverride: handler,
      );
      addTearDown(() async {
        await engine.dispose();
        await stubBackend.close();
        logger.dispose();
      });

      // Enable skip silence so local file playback activates iOS DSP engine.
      await engine.setSkipSilence(true);
      await engine.loadBook(
        metadata: metadata,
        tracks: tracks,
        initialTrackIndex: 0,
        initialTrackPosition: const Duration(seconds: 30),
      );

      check(bridge.lastLoadedTrack?.id).equals('t0');
      check(bridge.lastInitialPosition).equals(const Duration(seconds: 30));

      // Direct engine controls delegate to bridge.
      await engine.play();
      await engine.setSpeed(1.5);
      await engine.setVolume(0.8);
      await engine.setDspSettings(
        const AudioDspSettings(volumeBoostDb: 6, loudnessNormalization: true),
      );
      await engine.seekToTrack(
        trackIndex: 0,
        position: const Duration(seconds: 45),
      );
      check(bridge.calls).contains('play');
      check(bridge.calls).contains('speed:1.5');
      check(bridge.calls).contains('volume:0.8');
      check(bridge.calls).contains('dsp:true');
      check(bridge.calls).contains('seek:45');

      // Snapshots map all native statuses into AudioEngineState and
      // ShelfAudioHandler.playbackState.
      for (final status in IosAudioPlaybackStatus.values) {
        bridge.emitSnapshot(
          IosAudioPlaybackSnapshot(
            status: status,
            playing: status == IosAudioPlaybackStatus.ready,
            positionSec: 50,
            durationSec: 600,
            errorMessage: status == IosAudioPlaybackStatus.error
                ? 'native err'
                : null,
          ),
        );
        await Future<void>.delayed(Duration.zero);
      }
      check(engine.currentState.status).equals(AudioPlaybackStatus.error);
      check(engine.currentState.errorMessage).equals('native err');

      // Ready + playing snapshot updates ShelfAudioHandler OS state.
      bridge.emitSnapshot(
        IosAudioPlaybackSnapshot(
          status: IosAudioPlaybackStatus.ready,
          playing: true,
          positionSec: 120,
          durationSec: 600,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      check(handler.playbackState.value.playing).isTrue;
      check(handler.playbackState.value.processingState)
          .equals(AudioProcessingState.ready);

      // OS media controls on ShelfAudioHandler route to IosAudioDspBridge.
      bridge.calls.clear();
      await handler.pause();
      await handler.play();
      await handler.setSpeed(1.25);
      await handler.seek(const Duration(seconds: 650));
      check(bridge.calls).contains('pause');
      check(bridge.calls).contains('play');
      check(bridge.calls).contains('speed:1.25');
      // Seeking to 650s crosses into track 1 (offset 600s -> 50s in t1).
      check(bridge.calls).contains('load:t1@50');

      // Track completion on final track marks engine completed.
      bridge.emitTrackCompleted();
      await Future<void>.delayed(Duration.zero);
      check(engine.currentState.status).equals(AudioPlaybackStatus.completed);
      check(engine.currentState.playing).isFalse;

      // Cross-track completion advances automatically from track 0 to 1.
      await engine.seekToTrack(
        trackIndex: 0,
        position: const Duration(seconds: 10),
      );
      bridge.calls.clear();
      bridge.emitTrackCompleted();
      await Future<void>.delayed(Duration.zero);
      check(engine.currentState.trackIndex).equals(1);
      check(bridge.calls).contains('load:t1@0');
      check(bridge.calls).contains('play');

      // Stop resets state cleanly.
      await engine.stop();
      check(engine.currentState.status).equals(AudioPlaybackStatus.idle);
      check(engine.currentState.playing).isFalse;
    });
  });
}
