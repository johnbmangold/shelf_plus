import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/features/integrations/data/home_widget_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut: 'android/app/src/main/kotlin/com/shcworks/shelfplus/widget/HomeWidgetApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.shcworks.shelfplus.widget'),
    swiftOut: 'ios/Runner/HomeWidgetApi.g.swift',
    swiftOptions: SwiftOptions(),
  ),
)
/// Typed payload sent from Flutter to native Android/iOS home screen widgets.
class HomeWidgetPayload {
  /// Creates a [HomeWidgetPayload].
  new({
    required this.progressRatio,
    required this.remainingSec,
    required this.isPlaying,
    required this.updatedAtMs,
    this.itemId,
    this.title,
    this.author,
    this.chapterTitle,
    this.coverPath,
  });

  /// Active audiobook library item identifier.
  String? itemId;

  /// Active audiobook title.
  String? title;

  /// Active audiobook author display string.
  String? author;

  /// Active chapter title, if available.
  String? chapterTitle;

  /// Normalized completion fraction in `[0.0, 1.0]`.
  double progressRatio;

  /// Remaining listening time in seconds.
  int remainingSec;

  /// Whether playback is currently active.
  bool isPlaying;

  /// Optional local file path for cached cover artwork.
  String? coverPath;

  /// UTC epoch milliseconds when this snapshot was produced.
  int updatedAtMs;
}

/// Host API implemented natively on Android and iOS to update home widgets.
@HostApi()
abstract class HomeWidgetHostApi {
  /// Persists [payload] and refreshes all active home/lock screen widgets.
  void updateWidget(HomeWidgetPayload payload);

  /// Clears stored widget state and resets widgets to their idle state.
  void clearWidget();
}
