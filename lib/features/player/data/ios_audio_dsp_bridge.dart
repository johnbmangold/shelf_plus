import 'dart:async';

import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/player/data/audio_dsp_api.g.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';

/// Platform bridge abstracting the native iOS `AVAudioEngine` DSP & skip
/// silence backend for testability.
abstract interface class IosAudioDspBridge {
  /// Broadcasts playback status/position snapshots from native iOS.
  Stream<IosAudioPlaybackSnapshot> get snapshotStream;

  /// Emits whenever the active track naturally reaches its end.
  Stream<void> get trackCompletedStream;

  /// Loads [track] at [initialPosition] with initial playback/DSP settings.
  Future<void> loadTrack({
    required AudioEngineTrack track,
    required Duration initialPosition,
    required double speed,
    required bool skipSilence,
    required double volume,
    required AudioDspSettings dspSettings,
  });

  /// Starts or resumes native iOS playback.
  Future<void> play();

  /// Pauses native iOS playback.
  Future<void> pause();

  /// Stops native iOS playback and releases the active track.
  Future<void> stop();

  /// Seeks within the active track to [position].
  Future<void> seek(Duration position);

  /// Updates base playback speed (`0.5`–`3.0`).
  Future<void> setSpeed(double speed);

  /// Updates output volume (`0.0`–`1.0`).
  Future<void> setVolume(double volume);

  /// Toggles RMS silence-detection acceleration.
  Future<void> setSkipSilence(bool enabled);

  /// Updates volume boost, loudness normalization, and 5-band EQ parameters.
  Future<void> setDspSettings(AudioDspSettings settings);

  /// Releases bridge stream resources.
  Future<void> dispose();
}

/// Default [IosAudioDspBridge] backed by Pigeon (`IosAudioEngineHostApi` /
/// `IosAudioEngineFlutterApi`).
class PigeonIosAudioDspBridge
    implements IosAudioDspBridge, IosAudioEngineFlutterApi {
  /// Creates a [PigeonIosAudioDspBridge] and registers the Flutter callback
  /// API.
  new({required this._logger, IosAudioEngineHostApi? hostApi})
    : _hostApi = hostApi ?? IosAudioEngineHostApi() {
    IosAudioEngineFlutterApi.setUp(this);
  }

  final AppLogger _logger;
  final IosAudioEngineHostApi _hostApi;

  final StreamController<IosAudioPlaybackSnapshot> _snapshotController =
      StreamController<IosAudioPlaybackSnapshot>.broadcast();
  final StreamController<void> _completedController =
      StreamController<void>.broadcast();
  bool _disposed = false;

  @override
  Stream<IosAudioPlaybackSnapshot> get snapshotStream =>
      _snapshotController.stream;

  @override
  Stream<void> get trackCompletedStream => _completedController.stream;

  @override
  void onPlaybackStateChanged(IosAudioPlaybackSnapshot snapshot) {
    if (!_disposed && !_snapshotController.isClosed) {
      _snapshotController.add(snapshot);
    }
  }

  @override
  void onTrackCompleted() {
    if (!_disposed && !_completedController.isClosed) {
      _completedController.add(null);
    }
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
    await _hostApi.loadTrack(
      IosAudioTrackRequest(
        uri: track.uri.toString(),
        headers: track.headers,
        initialPositionSec: initialPosition.inMilliseconds / 1000.0,
        speed: speed,
        skipSilence: skipSilence,
        volume: volume,
        dspConfig: _toConfig(dspSettings),
      ),
    );
  }

  @override
  Future<void> play() => _hostApi.play();

  @override
  Future<void> pause() => _hostApi.pause();

  @override
  Future<void> stop() => _hostApi.stop();

  @override
  Future<void> seek(Duration position) =>
      _hostApi.seek(position.inMilliseconds / 1000.0);

  @override
  Future<void> setSpeed(double speed) => _hostApi.setSpeed(speed);

  @override
  Future<void> setVolume(double volume) => _hostApi.setVolume(volume);

  @override
  Future<void> setSkipSilence(bool enabled) => _hostApi.setSkipSilence(enabled);

  @override
  Future<void> setDspSettings(AudioDspSettings settings) async {
    try {
      await _hostApi.setDspConfig(_toConfig(settings));
    } on Object catch (err) {
      _logger.warning('Failed updating iOS DSP config: $err', scope: 'player');
    }
  }

  static IosAudioDspConfig _toConfig(AudioDspSettings settings) {
    return IosAudioDspConfig(
      volumeBoostDb: settings.volumeBoostDb,
      loudnessNormalization: settings.loudnessNormalization,
      equalizerEnabled: settings.equalizerEnabled,
      bandGainsDb: AudioDspSettings.normalizeBandGains(settings.bandGainsDb),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    IosAudioEngineFlutterApi.setUp(null);
    await _snapshotController.close();
    await _completedController.close();
  }
}
