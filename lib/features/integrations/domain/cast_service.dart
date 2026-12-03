/// Connection lifecycle state of a remote Cast session.
enum CastStatus {
  /// No Cast receiver is connected.
  disconnected,

  /// Negotiating a connection to a Cast receiver.
  connecting,

  /// Actively connected to a Cast receiver.
  connected,
}

/// Immutable state snapshot of the active Cast session.
class CastState {
  /// Creates a [CastState].
  const new({
    this.status = CastStatus.disconnected,
    this.deviceName,
    this.positionSec = 0,
    this.isPlaying = false,
    this.errorMessage,
  });

  /// Current connection status.
  final CastStatus status;

  /// Friendly name of the connected Cast device, if any.
  final String? deviceName;

  /// Latest reported remote playback position in seconds.
  final double positionSec;

  /// Whether the remote Cast receiver is actively playing.
  final bool isPlaying;

  /// Optional non-fatal error description.
  final String? errorMessage;

  /// Whether a Cast receiver is currently connected.
  bool get isConnected => status == CastStatus.connected;

  /// Whether a Cast connection is in progress.
  bool get isConnecting => status == CastStatus.connecting;

  /// Returns a copy with overridden fields.
  CastState copyWith({
    CastStatus? status,
    String? deviceName,
    bool clearDeviceName = false,
    double? positionSec,
    bool? isPlaying,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CastState(
      status: status ?? this.status,
      deviceName: clearDeviceName ? null : (deviceName ?? this.deviceName),
      positionSec: positionSec ?? this.positionSec,
      isPlaying: isPlaying ?? this.isPlaying,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Media metadata and stream descriptor sent to a Cast receiver.
class CastMediaDescriptor {
  /// Creates a [CastMediaDescriptor].
  const new({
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
  final String itemId;

  /// Audiobook title.
  final String title;

  /// Audiobook author display string.
  final String author;

  /// Direct or LAN-proxied stream URL reachable by the Cast receiver.
  final String streamUrl;

  /// Optional cover artwork URL.
  final String? coverUrl;

  /// MIME type of [streamUrl].
  final String contentType;

  /// Initial playback position in seconds.
  final double positionSec;

  /// Total duration in seconds.
  final double durationSec;

  /// Playback speed multiplier.
  final double playbackRate;
}

/// Platform-agnostic interface for Google Cast session management.
abstract interface class CastService {
  /// Latest known Cast state snapshot.
  CastState get currentState;

  /// Broadcast stream of Cast state updates.
  Stream<CastState> get stateStream;

  /// Opens the native Cast device picker.
  Future<void> showDevicePicker();

  /// Loads [descriptor] onto the connected Cast receiver.
  Future<void> loadMedia(CastMediaDescriptor descriptor);

  /// Resumes remote Cast playback.
  Future<void> play();

  /// Pauses remote Cast playback.
  Future<void> pause();

  /// Seeks remote Cast playback to [positionSec].
  Future<void> seek(double positionSec);

  /// Sets remote Cast playback speed.
  Future<void> setSpeed(double speed);

  /// Disconnects from the active Cast receiver.
  Future<void> disconnect();

  /// Releases Cast service resources.
  Future<void> dispose();
}

/// No-op [CastService] used in unit/widget tests and unsupported platforms.
class NoOpCastService implements CastService {
  /// Creates a [NoOpCastService].
  const new();

  @override
  CastState get currentState => const CastState();

  @override
  Stream<CastState> get stateStream => const Stream<CastState>.empty();

  @override
  Future<void> showDevicePicker() => Future<void>.value();

  @override
  Future<void> loadMedia(CastMediaDescriptor descriptor) =>
      Future<void>.value();

  @override
  Future<void> play() => Future<void>.value();

  @override
  Future<void> pause() => Future<void>.value();

  @override
  Future<void> seek(double positionSec) => Future<void>.value();

  @override
  Future<void> setSpeed(double speed) => Future<void>.value();

  @override
  Future<void> disconnect() => Future<void>.value();

  @override
  Future<void> dispose() => Future<void>.value();
}
