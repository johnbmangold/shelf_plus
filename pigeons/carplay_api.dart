import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/features/integrations/data/carplay_api.g.dart',
    dartOptions: DartOptions(),
    swiftOut: 'ios/Runner/CarPlayApi.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'CarPlayPigeonError'),
  ),
)
/// Browsable folder or playable audiobook item surfaced in Apple CarPlay.
class CarPlayBrowseItem {
  /// Creates a [CarPlayBrowseItem].
  new({
    required this.id,
    required this.title,
    required this.playable,
    this.subtitle,
    this.durationSec,
  });

  /// Unique browse ID (`continue_listening`, `library:<id>`, `book:<id>`).
  String id;

  /// Primary display title.
  String title;

  /// Optional secondary display text (e.g., author name).
  String? subtitle;

  /// Whether tapping this item starts playback rather than opening a folder.
  bool playable;

  /// Optional audiobook duration in seconds.
  double? durationSec;
}

/// Flutter API invoked by native Apple CarPlay and Siri App Intents.
@FlutterApi()
abstract class CarPlayFlutterApi {
  /// Returns child browse items under [parentMediaId].
  @async
  List<CarPlayBrowseItem> getChildren(String parentMediaId);

  /// Starts playback of the audiobook identified by [mediaId].
  @async
  void playMediaId(String mediaId);

  /// Starts or resumes playback matching voice search [query].
  @async
  void playFromSearch(String query);

  /// Toggles play/pause on the active audiobook.
  @async
  void togglePlayPause();

  /// Jumps forward by the user's configured skip interval.
  @async
  void skipForward();

  /// Rewinds by the user's configured skip interval.
  @async
  void skipBackward();

  /// Cycles playback speed through common audiobook presets.
  @async
  void cyclePlaybackSpeed();
}
