/// Action performed when a Bluetooth headset or OS media control triggers
/// next/previous track buttons.
enum HeadsetSkipAction {
  /// Skips to the next or previous audiobook chapter.
  skipChapter,

  /// Jumps forward or backward by the configured skip interval.
  skipInterval,
}
