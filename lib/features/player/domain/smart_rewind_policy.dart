import 'dart:math' as math;

/// Sensitivity presets controlling how aggressively smart rewind shifts
/// playback backward after a pause.
enum SmartRewindSensitivity {
  /// Shorter rewind intervals (3s–15s) starting after 60 seconds paused.
  gentle,

  /// Default balanced curve (5s–30s) starting after 30 seconds paused.
  balanced,

  /// Longer rewind intervals (10s–45s) starting after 15 seconds paused.
  aggressive,
}

/// Escalating smart-rewind policy applied when resuming after a pause.
class SmartRewindPolicy {
  /// Creates a [SmartRewindPolicy].
  const new();

  /// Computes the rewind duration for a given [pauseDuration] and
  /// [sensitivity].
  Duration rewindDurationForPause(
    Duration pauseDuration, {
    bool isEnabled = true,
    SmartRewindSensitivity sensitivity = SmartRewindSensitivity.balanced,
  }) {
    if (!isEnabled || pauseDuration.isNegative) {
      return Duration.zero;
    }
    final seconds = pauseDuration.inSeconds;
    switch (sensitivity) {
      case SmartRewindSensitivity.gentle:
        if (seconds < 60) return Duration.zero;
        if (seconds < const Duration(minutes: 5).inSeconds) {
          return const Duration(seconds: 3);
        }
        if (seconds < const Duration(hours: 1).inSeconds) {
          return const Duration(seconds: 6);
        }
        if (seconds < const Duration(hours: 8).inSeconds) {
          return const Duration(seconds: 10);
        }
        return const Duration(seconds: 15);
      case SmartRewindSensitivity.balanced:
        if (seconds < 30) return Duration.zero;
        if (seconds < const Duration(minutes: 5).inSeconds) {
          return const Duration(seconds: 5);
        }
        if (seconds < const Duration(hours: 1).inSeconds) {
          return const Duration(seconds: 12);
        }
        if (seconds < const Duration(hours: 8).inSeconds) {
          return const Duration(seconds: 20);
        }
        return const Duration(seconds: 30);
      case SmartRewindSensitivity.aggressive:
        if (seconds < 15) return Duration.zero;
        if (seconds < const Duration(minutes: 5).inSeconds) {
          return const Duration(seconds: 10);
        }
        if (seconds < const Duration(hours: 1).inSeconds) {
          return const Duration(seconds: 20);
        }
        if (seconds < const Duration(hours: 8).inSeconds) {
          return const Duration(seconds: 30);
        }
        return const Duration(seconds: 45);
    }
  }

  /// Computes the clamped resume position in seconds after applying rewind.
  double computeResumePositionSec({
    required double currentPositionSec,
    required Duration pauseDuration,
    bool isEnabled = true,
    SmartRewindSensitivity sensitivity = SmartRewindSensitivity.balanced,
  }) {
    final rewind = rewindDurationForPause(
      pauseDuration,
      isEnabled: isEnabled,
      sensitivity: sensitivity,
    );
    final shifted = currentPositionSec - (rewind.inMilliseconds / 1000.0);
    return math.max(0, shifted);
  }
}
