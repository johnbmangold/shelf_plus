import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/features/player/data/audio_dsp_api.g.dart',
    dartOptions: DartOptions(),
    swiftOut: 'ios/Runner/AudioDspApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'AudioDspPigeonError'),
  ),
)
/// Lifecycle state of the native iOS `AVAudioEngine` playback backend.
enum IosAudioPlaybackStatus {
  /// No track is loaded.
  idle,

  /// Downloading or opening audio track.
  loading,

  /// Temporarily waiting for audio buffers.
  buffering,

  /// Track is loaded and ready to play or paused.
  ready,

  /// Playback reached the end of the active track.
  completed,

  /// Engine encountered a fatal load or playback error.
  error,
}

/// DSP parameters pushed to the native iOS `AVAudioEngine` graph.
class IosAudioDspConfig {
  /// Creates an [IosAudioDspConfig].
  new({
    required this.volumeBoostDb,
    required this.loudnessNormalization,
    required this.equalizerEnabled,
    required this.bandGainsDb,
  });

  /// Output volume boost in decibels (`0.0`–`12.0`).
  double volumeBoostDb;

  /// Whether spoken-word loudness normalization is enabled.
  bool loudnessNormalization;

  /// Whether the 5-band parametric equalizer is enabled.
  bool equalizerEnabled;

  /// Per-band gains in decibels (`-12.0`–`+12.0`) for
  /// `[60, 230, 910, 3600, 14000]` Hz.
  List<double> bandGainsDb;
}

/// Track load request sent to the native iOS `AVAudioEngine` backend.
class IosAudioTrackRequest {
  /// Creates an [IosAudioTrackRequest].
  new({
    required this.uri,
    required this.headers,
    required this.initialPositionSec,
    required this.speed,
    required this.skipSilence,
    required this.volume,
    required this.dspConfig,
  });

  /// Local `file://` or direct HTTP/HTTPS audio URI.
  String uri;

  /// Optional HTTP headers for protected remote streams.
  Map<String, String> headers;

  /// Initial seek offset in seconds.
  double initialPositionSec;

  /// Initial playback speed multiplier (`0.5`–`3.0`).
  double speed;

  /// Whether silence skipping is initially enabled.
  bool skipSilence;

  /// Initial output volume (`0.0`–`1.0`).
  double volume;

  /// Initial DSP configuration.
  IosAudioDspConfig dspConfig;
}

/// Periodic playback snapshot pushed from iOS `AVAudioEngine` to Flutter.
class IosAudioPlaybackSnapshot {
  /// Creates an [IosAudioPlaybackSnapshot].
  new({
    required this.status,
    required this.playing,
    required this.positionSec,
    required this.durationSec,
    this.errorMessage,
  });

  /// Current lifecycle status.
  IosAudioPlaybackStatus status;

  /// Whether audio is actively playing.
  bool playing;

  /// Current position within the active track in seconds.
  double positionSec;

  /// Total duration of the active track in seconds.
  double durationSec;

  /// Error description when [status] is [IosAudioPlaybackStatus.error].
  String? errorMessage;
}

/// Host API implemented natively on iOS with `AVAudioEngine`.
@HostApi()
abstract class IosAudioEngineHostApi {
  /// Loads and prepares [request] for playback.
  @async
  void loadTrack(IosAudioTrackRequest request);

  /// Starts or resumes playback.
  void play();

  /// Pauses playback.
  void pause();

  /// Stops playback and releases the active track.
  void stop();

  /// Seeks to [positionSec] within the active track.
  void seek(double positionSec);

  /// Updates the base playback speed multiplier (`0.5`–`3.0`).
  void setSpeed(double speed);

  /// Updates the output volume (`0.0`–`1.0`).
  void setVolume(double volume);

  /// Toggles silence-detection acceleration.
  void setSkipSilence(bool enabled);

  /// Updates volume boost, loudness normalization, and 5-band EQ parameters.
  void setDspConfig(IosAudioDspConfig config);
}

/// Flutter API invoked by iOS `AVAudioEngine` on state updates and completion.
@FlutterApi()
abstract class IosAudioEngineFlutterApi {
  /// Pushes an updated playback state [snapshot] to Flutter.
  void onPlaybackStateChanged(IosAudioPlaybackSnapshot snapshot);

  /// Notifies Flutter that the active track reached its natural end.
  void onTrackCompleted();
}
