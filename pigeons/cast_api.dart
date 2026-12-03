import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/features/integrations/data/cast_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/shcworks/shelfplus/cast/CastApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.shcworks.shelfplus.cast'),
    swiftOut: 'ios/Runner/CastApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'CastPigeonError'),
  ),
)
/// Connection lifecycle state of an active Cast session.
enum CastConnectionStatus {
  /// No Cast receiver is connected.
  disconnected,

  /// Negotiating a connection to a Cast receiver.
  connecting,

  /// Actively connected to a Cast receiver.
  connected,
}

/// Media payload sent to a Cast receiver.
class CastMediaRequest {
  /// Creates a [CastMediaRequest].
  new({
    required this.itemId,
    required this.title,
    required this.author,
    required this.streamUrl,
    required this.contentType,
    required this.positionSec,
    required this.durationSec,
    required this.playbackRate,
    this.coverUrl,
  });

  /// Audiobook library item identifier.
  String itemId;

  /// Audiobook display title.
  String title;

  /// Audiobook author display string.
  String author;

  /// Direct or LAN-proxied audio stream URL reachable by the Cast receiver.
  String streamUrl;

  /// Optional cover artwork URL.
  String? coverUrl;

  /// MIME type of [streamUrl] (e.g., `audio/mpeg`, `audio/mp4`).
  String contentType;

  /// Initial playback position in seconds.
  double positionSec;

  /// Total duration in seconds.
  double durationSec;

  /// Playback speed multiplier (`0.5`–`3.0`).
  double playbackRate;
}

/// Snapshot of the native Cast session pushed to Flutter.
class CastSessionSnapshot {
  /// Creates a [CastSessionSnapshot].
  new({
    required this.status,
    required this.positionSec,
    required this.isPlaying,
    this.deviceName,
  });

  /// Current Cast connection status.
  CastConnectionStatus status;

  /// Friendly name of the connected Cast device, if any.
  String? deviceName;

  /// Current remote playback position in seconds.
  double positionSec;

  /// Whether the remote Cast receiver is actively playing.
  bool isPlaying;
}

/// Host API implemented natively to control Google Cast sessions.
@HostApi()
abstract class CastHostApi {
  /// Opens the native Cast device chooser/controller dialog.
  void showDevicePicker();

  /// Loads [request] on the connected Cast receiver.
  void loadMedia(CastMediaRequest request);

  /// Resumes remote Cast playback.
  void play();

  /// Pauses remote Cast playback.
  void pause();

  /// Seeks remote Cast playback to [positionSec].
  void seek(double positionSec);

  /// Updates remote Cast playback speed.
  void setSpeed(double speed);

  /// Ends the active Cast session.
  void disconnect();

  /// Returns the latest native Cast session snapshot.
  CastSessionSnapshot getSessionState();
}

/// Flutter API invoked by native hosts whenever Cast session state changes.
@FlutterApi()
abstract class CastFlutterApi {
  /// Notifies Flutter of an updated [snapshot].
  void onSessionStateChanged(CastSessionSnapshot snapshot);
}
