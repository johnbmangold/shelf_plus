import 'dart:async';

import 'package:checks/checks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/player/data/audio_dsp_api.g.dart';
import 'package:shelf_plus/features/player/data/ios_audio_dsp_bridge.dart';
import 'package:shelf_plus/features/player/data/just_audio_player_engine.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';

class _FakeIosAudioDspBridge implements IosAudioDspBridge {
  final StreamController<IosAudioPlaybackSnapshot> snapshotController =
      StreamController<IosAudioPlaybackSnapshot>.broadcast();
  final StreamController<void> completedController =
      StreamController<void>.broadcast();

  final List<AudioEngineTrack> loadedTracks = <AudioEngineTrack>[];
  final List<AudioDspSettings> appliedDsp = <AudioDspSettings>[];
  final List<bool> skipSilenceHistory = <bool>[];
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  double? lastSpeed;
  double? lastVolume;
  Duration? lastSeek;

  @override
  Stream<IosAudioPlaybackSnapshot> get snapshotStream =>
      snapshotController.stream;

  @override
  Stream<void> get trackCompletedStream => completedController.stream;

  @override
  Future<void> loadTrack({
    required AudioEngineTrack track,
    required Duration initialPosition,
    required double speed,
    required bool skipSilence,
    required double volume,
    required AudioDspSettings dspSettings,
  }) async {
    loadedTracks.add(track);
    skipSilenceHistory.add(skipSilence);
    appliedDsp.add(dspSettings);
    snapshotController.add(
      IosAudioPlaybackSnapshot(
        status: IosAudioPlaybackStatus.ready,
        playing: false,
        positionSec: initialPosition.inMilliseconds / 1000.0,
        durationSec: track.durationSec,
      ),
    );
  }

  @override
  Future<void> play() async {
    playCalls++;
    snapshotController.add(
      IosAudioPlaybackSnapshot(
        status: IosAudioPlaybackStatus.ready,
        playing: true,
        positionSec: 1,
        durationSec: 100,
      ),
    );
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> seek(Duration position) async {
    lastSeek = position;
  }

  @override
  Future<void> setSpeed(double speed) async {
    lastSpeed = speed;
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> setSkipSilence(bool enabled) async {
    skipSilenceHistory.add(enabled);
  }

  @override
  Future<void> setDspSettings(AudioDspSettings settings) async {
    appliedDsp.add(settings);
  }

  @override
  Future<void> dispose() async {
    await snapshotController.close();
    await completedController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JustAudioPlayerEngine iOS AVAudioEngine routing', () {
    test('exposes full DSP and skip silence capabilities on iOS', () async {
      final engine = JustAudioPlayerEngine(
        logger: AppLogger(),
        iosDspBridge: _FakeIosAudioDspBridge(),
        platformOverride: TargetPlatform.iOS,
      );
      addTearDown(engine.dispose);

      check(engine.capabilities.supportsSkipSilence).isTrue;
      check(engine.capabilities.supportsVolumeBoost).isTrue;
      check(engine.capabilities.supportsLoudnessNormalization).isTrue;
      check(engine.capabilities.supportsEqualizer).isTrue;
      check(engine.capabilities.supportsAudioDsp).isTrue;
    });

    test('routes local tracks through IosAudioDspBridge when DSP or skip '
        'silence active', () async {
      final bridge = _FakeIosAudioDspBridge();
      final engine = JustAudioPlayerEngine(
        logger: AppLogger(),
        iosDspBridge: bridge,
        platformOverride: TargetPlatform.iOS,
      );
      addTearDown(engine.dispose);

      await engine.setSkipSilence(true);
      await engine.setDspSettings(
        const AudioDspSettings(volumeBoostDb: 3, equalizerEnabled: true),
      );

      final tracks = <AudioEngineTrack>[
        AudioEngineTrack(
          id: 't1',
          uri: Uri.file('/tmp/part1.m4b'),
          startOffsetSec: 0,
          durationSec: 120,
        ),
        AudioEngineTrack(
          id: 't2',
          uri: Uri.file('/tmp/part2.m4b'),
          startOffsetSec: 120,
          durationSec: 120,
        ),
      ];

      await engine.loadBook(
        metadata: const AudioBookMetadata(
          itemId: 'b1',
          title: 'Book One',
          author: 'Author',
          durationSec: 240,
        ),
        tracks: tracks,
        initialTrackIndex: 0,
        initialTrackPosition: const Duration(seconds: 15),
      );

      check(bridge.loadedTracks.length).equals(1);
      check(bridge.loadedTracks.first.id).equals('t1');

      await engine.play();
      await engine.setSpeed(1.5);
      await engine.setVolume(0.8);
      await engine.seekToTrack(
        trackIndex: 0,
        position: const Duration(seconds: 30),
      );

      check(bridge.playCalls).equals(1);
      check(bridge.lastSpeed).equals(1.5);
      check(bridge.lastVolume).equals(0.8);
      check(bridge.lastSeek).equals(const Duration(seconds: 30));

      // Natural completion advances to track 2.
      bridge.completedController.add(null);
      await Future<void>.delayed(Duration.zero);
      check(bridge.loadedTracks.length).equals(2);
      check(bridge.loadedTracks.last.id).equals('t2');

      await engine.pause();
      check(bridge.pauseCalls).equals(1);

      await engine.seekToTrack(
        trackIndex: 0,
        position: const Duration(seconds: 5),
      );
      check(bridge.loadedTracks.length).equals(3);

      await engine.stop();
      check(bridge.stopCalls).equals(1);
      // Preserves skipSilence and dspSettings across stop().
      check(engine.currentState.skipSilence).isTrue;
      check(engine.currentState.dspSettings.equalizerEnabled).isTrue;
    });

    test('reconciles iOS backend when toggling DSP off and back on', () async {
      final bridge = _FakeIosAudioDspBridge();
      final engine = JustAudioPlayerEngine(
        logger: AppLogger(),
        iosDspBridge: bridge,
        platformOverride: TargetPlatform.iOS,
      );
      addTearDown(engine.dispose);

      await engine.setSkipSilence(true);
      await engine.loadBook(
        metadata: const AudioBookMetadata(
          itemId: 'b1',
          title: 'Book One',
          author: 'Author',
          durationSec: 120,
        ),
        tracks: <AudioEngineTrack>[
          AudioEngineTrack(
            id: 't1',
            uri: Uri.file('/tmp/part1.m4b'),
            startOffsetSec: 0,
            durationSec: 120,
          ),
        ],
        initialTrackIndex: 0,
        initialTrackPosition: const Duration(seconds: 10),
      );
      check(bridge.loadedTracks.length).equals(1);

      // Disabling skip silence with no active DSP stops the iOS DSP bridge.
      await engine.setSkipSilence(false);
      check(bridge.stopCalls).equals(1);

      // Re-enabling DSP hands back to the iOS DSP bridge.
      await engine.setDspSettings(const AudioDspSettings(volumeBoostDb: 3));
      check(bridge.loadedTracks.length).equals(2);
    });

    test(
      'PigeonIosAudioDspBridge forwards host calls and flutter callbacks',
      () async {
        final host = _FakeIosAudioEngineHostApi();
        final bridge = PigeonIosAudioDspBridge(
          logger: AppLogger(),
          hostApi: host,
        );
        addTearDown(bridge.dispose);

        final snapshots = <IosAudioPlaybackSnapshot>[];
        var completedCount = 0;
        final sub1 = bridge.snapshotStream.listen(snapshots.add);
        final sub2 = bridge.trackCompletedStream.listen(
          (_) => completedCount++,
        );
        addTearDown(sub1.cancel);
        addTearDown(sub2.cancel);

        await bridge.loadTrack(
          track: AudioEngineTrack(
            id: 't1',
            uri: Uri.file('/tmp/book.m4b'),
            startOffsetSec: 0,
            durationSec: 60,
          ),
          initialPosition: const Duration(seconds: 10),
          speed: 1.25,
          skipSilence: true,
          volume: 0.9,
          dspSettings: const AudioDspSettings(
            volumeBoostDb: 2,
            loudnessNormalization: true,
            equalizerEnabled: true,
          ),
        );
        await bridge.play();
        await bridge.pause();
        await bridge.seek(const Duration(seconds: 20));
        await bridge.setSpeed(1.5);
        await bridge.setVolume(0.7);
        await bridge.setSkipSilence(false);
        await bridge.setDspSettings(const AudioDspSettings(volumeBoostDb: 4));
        await bridge.stop();

        bridge
          ..onPlaybackStateChanged(
            IosAudioPlaybackSnapshot(
              status: IosAudioPlaybackStatus.ready,
              playing: true,
              positionSec: 12,
              durationSec: 60,
            ),
          )
          ..onTrackCompleted();
        await Future<void>.delayed(Duration.zero);

        check(host.loadCount).equals(1);
        check(host.playCount).equals(1);
        check(host.pauseCount).equals(1);
        check(host.stopCount).equals(1);
        check(host.lastSeekSec).equals(20);
        check(host.lastSpeed).equals(1.5);
        check(host.lastVolume).equals(0.7);
        check(host.lastSkipSilence).equals(false);
        check(host.dspCalls).equals(1);
        check(snapshots.length).equals(1);
        check(completedCount).equals(1);
      },
    );
  });
}

class _FakeIosAudioEngineHostApi extends IosAudioEngineHostApi {
  int loadCount = 0;
  int playCount = 0;
  int pauseCount = 0;
  int stopCount = 0;
  int dspCalls = 0;
  double? lastSeekSec;
  double? lastSpeed;
  double? lastVolume;
  bool? lastSkipSilence;

  @override
  Future<void> loadTrack(IosAudioTrackRequest request) async {
    loadCount++;
  }

  @override
  Future<void> play() async {
    playCount++;
  }

  @override
  Future<void> pause() async {
    pauseCount++;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> seek(double positionSec) async {
    lastSeekSec = positionSec;
  }

  @override
  Future<void> setSpeed(double speed) async {
    lastSpeed = speed;
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> setSkipSilence(bool enabled) async {
    lastSkipSilence = enabled;
  }

  @override
  Future<void> setDspConfig(IosAudioDspConfig config) async {
    dspCalls++;
  }
}
