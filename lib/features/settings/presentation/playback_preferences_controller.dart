import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';
import 'package:shelf_plus/features/player/domain/smart_rewind_policy.dart';

/// Persists and exposes user playback preferences backed by [AppDatabase]
/// (`AppPreferences` table).
class PlaybackPreferencesController extends ChangeNotifier {
  /// Creates a [PlaybackPreferencesController].
  new({required this._database});

  /// Supported skip interval options in seconds.
  static const List<int> skipIntervalOptions = <int>[10, 15, 30, 45, 60];

  /// Supported global podcast auto-download latest episode counts (`0` = off).
  static const List<int> podcastAutoDownloadOptions = <int>[0, 1, 3, 5];

  static const String _keySkipBackward = 'playback_skip_backward_sec';
  static const String _keySkipForward = 'playback_skip_forward_sec';
  static const String _keySmartRewindEnabled = 'playback_smart_rewind_enabled';
  static const String _keySmartRewindSensitivity =
      'playback_smart_rewind_sensitivity';
  static const String _keyDefaultSpeed = 'playback_default_speed';
  static const String _keyRememberBookSpeed =
      'playback_remember_speed_per_book';
  static const String _keyHeadsetSkipAction = 'playback_headset_skip_action';
  static const String _keyAutoPlayNextInSeries =
      'playback_auto_play_next_in_series';
  static const String _keyPodcastAutoDownloadCount =
      'podcast_auto_download_count';
  static const String _keyPodcastAutoDeletePlayed =
      'podcast_auto_delete_played';
  static const String _keyAudioDspSettings = 'playback_audio_dsp_settings';

  final AppDatabase _database;

  Future<void>? _loadFuture;
  bool _disposed = false;

  int _skipBackwardSeconds = 15;
  int _skipForwardSeconds = 30;
  bool _smartRewindEnabled = true;
  SmartRewindSensitivity _smartRewindSensitivity =
      SmartRewindSensitivity.balanced;
  double _defaultPlaybackSpeed = 1;
  bool _rememberSpeedPerBook = true;
  HeadsetSkipAction _headsetSkipAction = HeadsetSkipAction.skipChapter;
  bool _autoPlayNextInSeries = false;
  int _podcastAutoDownloadCount = 0;
  bool _podcastAutoDeletePlayed = true;
  AudioDspSettings _audioDspSettings = const AudioDspSettings();

  /// Seconds rewound when tapping skip-backward or media notification rewind.
  int get skipBackwardSeconds => _skipBackwardSeconds;

  /// Seconds jumped forward when tapping skip-forward or media fast-forward.
  int get skipForwardSeconds => _skipForwardSeconds;

  /// Whether automatic smart rewind on resume is enabled.
  bool get smartRewindEnabled => _smartRewindEnabled;

  /// Active smart rewind sensitivity curve.
  SmartRewindSensitivity get smartRewindSensitivity => _smartRewindSensitivity;

  /// Global default playback speed multiplier (`0.5`–`3.0`).
  double get defaultPlaybackSpeed => _defaultPlaybackSpeed;

  /// Whether per-book playback speed overrides are remembered.
  bool get rememberSpeedPerBook => _rememberSpeedPerBook;

  /// Action triggered by Bluetooth headset next/previous buttons.
  HeadsetSkipAction get headsetSkipAction => _headsetSkipAction;

  /// Whether playback automatically advances to the next unfinished book in the
  /// same series when a book finishes and the Up Next queue is empty.
  bool get autoPlayNextInSeries => _autoPlayNextInSeries;

  /// Number of latest unplayed podcast episodes to auto-download (`0` = off).
  int get podcastAutoDownloadCount => _podcastAutoDownloadCount;

  /// Whether downloaded podcast episodes are deleted automatically once played.
  bool get podcastAutoDeletePlayed => _podcastAutoDeletePlayed;

  /// Persisted audio DSP settings (volume boost, loudness normalization, EQ).
  AudioDspSettings get audioDspSettings => _audioDspSettings;

  /// Loads persisted preferences from [AppDatabase] once.
  Future<void> load() =>
      _loadFuture ??= _performLoad().catchError((Object err, StackTrace st) {
        _loadFuture = null;
        Error.throwWithStackTrace(err, st);
      });

  Future<void> _performLoad() async {
    if (_disposed) return;
    final backRaw = await _database.getPreference(_keySkipBackward);
    final fwdRaw = await _database.getPreference(_keySkipForward);
    final rewindRaw = await _database.getPreference(_keySmartRewindEnabled);
    final sensRaw = await _database.getPreference(_keySmartRewindSensitivity);
    final speedRaw = await _database.getPreference(_keyDefaultSpeed);
    final perBookRaw = await _database.getPreference(_keyRememberBookSpeed);
    final headsetRaw = await _database.getPreference(_keyHeadsetSkipAction);
    final autoPlayRaw = await _database.getPreference(_keyAutoPlayNextInSeries);
    final podAutoDlRaw = await _database.getPreference(
      _keyPodcastAutoDownloadCount,
    );
    final podAutoDelRaw = await _database.getPreference(
      _keyPodcastAutoDeletePlayed,
    );
    final dspRaw = await _database.getPreference(_keyAudioDspSettings);

    if (_disposed) return;

    final parsedBack = backRaw == null ? null : int.tryParse(backRaw);
    if (parsedBack != null && skipIntervalOptions.contains(parsedBack)) {
      _skipBackwardSeconds = parsedBack;
    }

    final parsedFwd = fwdRaw == null ? null : int.tryParse(fwdRaw);
    if (parsedFwd != null && skipIntervalOptions.contains(parsedFwd)) {
      _skipForwardSeconds = parsedFwd;
    }

    if (rewindRaw != null) {
      _smartRewindEnabled = rewindRaw != 'false';
    }

    if (sensRaw != null) {
      _smartRewindSensitivity = SmartRewindSensitivity.values.firstWhere(
        (s) => s.name == sensRaw,
        orElse: () => SmartRewindSensitivity.balanced,
      );
    }

    final parsedSpeed = speedRaw == null ? null : double.tryParse(speedRaw);
    if (parsedSpeed != null) {
      _defaultPlaybackSpeed = _normalizeSpeed(parsedSpeed);
    }

    if (perBookRaw != null) {
      _rememberSpeedPerBook = perBookRaw != 'false';
    }

    if (headsetRaw != null) {
      _headsetSkipAction = HeadsetSkipAction.values.firstWhere(
        (action) => action.name == headsetRaw,
        orElse: () => HeadsetSkipAction.skipChapter,
      );
    }

    if (autoPlayRaw != null) {
      _autoPlayNextInSeries = autoPlayRaw == 'true';
    }

    final parsedPodAutoDl = podAutoDlRaw == null
        ? null
        : int.tryParse(podAutoDlRaw);
    if (parsedPodAutoDl != null &&
        podcastAutoDownloadOptions.contains(parsedPodAutoDl)) {
      _podcastAutoDownloadCount = parsedPodAutoDl;
    }

    if (podAutoDelRaw != null) {
      _podcastAutoDeletePlayed = podAutoDelRaw != 'false';
    }

    if (dspRaw != null && dspRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(dspRaw);
        if (decoded is Map<String, Object?>) {
          _audioDspSettings = AudioDspSettings.fromJson(decoded);
        } else if (decoded is Map<dynamic, dynamic>) {
          _audioDspSettings = AudioDspSettings.fromJson(
            decoded.map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      } on Object {
        _audioDspSettings = const AudioDspSettings();
      }
    }

    notifyListeners();
  }

  /// Updates [skipBackwardSeconds] and persists it.
  Future<void> setSkipBackwardSeconds(int seconds) async {
    if (_disposed ||
        !skipIntervalOptions.contains(seconds) ||
        _skipBackwardSeconds == seconds) {
      return;
    }
    _skipBackwardSeconds = seconds;
    notifyListeners();
    await _database.setPreference(_keySkipBackward, seconds.toString());
  }

  /// Updates [skipForwardSeconds] and persists it.
  Future<void> setSkipForwardSeconds(int seconds) async {
    if (_disposed ||
        !skipIntervalOptions.contains(seconds) ||
        _skipForwardSeconds == seconds) {
      return;
    }
    _skipForwardSeconds = seconds;
    notifyListeners();
    await _database.setPreference(_keySkipForward, seconds.toString());
  }

  /// Updates [smartRewindEnabled] and persists it.
  Future<void> setSmartRewindEnabled(bool enabled) async {
    if (_disposed || _smartRewindEnabled == enabled) return;
    _smartRewindEnabled = enabled;
    notifyListeners();
    await _database.setPreference(_keySmartRewindEnabled, enabled.toString());
  }

  /// Updates [smartRewindSensitivity] and persists it.
  Future<void> setSmartRewindSensitivity(
    SmartRewindSensitivity sensitivity,
  ) async {
    if (_disposed || _smartRewindSensitivity == sensitivity) return;
    _smartRewindSensitivity = sensitivity;
    notifyListeners();
    await _database.setPreference(_keySmartRewindSensitivity, sensitivity.name);
  }

  /// Updates [defaultPlaybackSpeed] (clamped to `0.5`–`3.0` in `0.05` steps).
  Future<void> setDefaultPlaybackSpeed(double speed) async {
    if (_disposed) return;
    final normalized = _normalizeSpeed(speed);
    if (_defaultPlaybackSpeed == normalized) return;
    _defaultPlaybackSpeed = normalized;
    notifyListeners();
    await _database.setPreference(_keyDefaultSpeed, normalized.toString());
  }

  /// Updates [rememberSpeedPerBook] and persists it.
  Future<void> setRememberSpeedPerBook(bool remember) async {
    if (_disposed || _rememberSpeedPerBook == remember) return;
    _rememberSpeedPerBook = remember;
    notifyListeners();
    await _database.setPreference(_keyRememberBookSpeed, remember.toString());
  }

  /// Updates [headsetSkipAction] and persists it.
  Future<void> setHeadsetSkipAction(HeadsetSkipAction action) async {
    if (_disposed || _headsetSkipAction == action) return;
    _headsetSkipAction = action;
    notifyListeners();
    await _database.setPreference(_keyHeadsetSkipAction, action.name);
  }

  /// Updates [autoPlayNextInSeries] and persists it.
  Future<void> setAutoPlayNextInSeries(bool enabled) async {
    if (_disposed || _autoPlayNextInSeries == enabled) return;
    _autoPlayNextInSeries = enabled;
    notifyListeners();
    await _database.setPreference(_keyAutoPlayNextInSeries, enabled.toString());
  }

  /// Updates [podcastAutoDownloadCount] and persists it.
  Future<void> setPodcastAutoDownloadCount(int count) async {
    if (_disposed ||
        !podcastAutoDownloadOptions.contains(count) ||
        _podcastAutoDownloadCount == count) {
      return;
    }
    _podcastAutoDownloadCount = count;
    notifyListeners();
    await _database.setPreference(
      _keyPodcastAutoDownloadCount,
      count.toString(),
    );
  }

  /// Updates [podcastAutoDeletePlayed] and persists it.
  Future<void> setPodcastAutoDeletePlayed(bool enabled) async {
    if (_disposed || _podcastAutoDeletePlayed == enabled) return;
    _podcastAutoDeletePlayed = enabled;
    notifyListeners();
    await _database.setPreference(
      _keyPodcastAutoDeletePlayed,
      enabled.toString(),
    );
  }

  /// Replaces [audioDspSettings] and persists it as JSON.
  Future<void> setAudioDspSettings(AudioDspSettings settings) async {
    if (_disposed || _audioDspSettings == settings) return;
    _audioDspSettings = settings;
    notifyListeners();
    await _database.setPreference(
      _keyAudioDspSettings,
      jsonEncode(settings.toJson()),
    );
  }

  /// Updates volume boost gain in decibels (`0.0`–`12.0`).
  Future<void> setVolumeBoostDb(double gainDb) =>
      setAudioDspSettings(_audioDspSettings.copyWith(volumeBoostDb: gainDb));

  /// Updates loudness normalization enabled state.
  Future<void> setLoudnessNormalization(bool enabled) => setAudioDspSettings(
    _audioDspSettings.copyWith(loudnessNormalization: enabled),
  );

  /// Updates equalizer enabled state.
  Future<void> setEqualizerEnabled(bool enabled) => setAudioDspSettings(
    _audioDspSettings.copyWith(equalizerEnabled: enabled),
  );

  /// Selects an equalizer [preset] and updates band gains accordingly.
  Future<void> setEqualizerPreset(EqualizerPreset preset) =>
      setAudioDspSettings(_audioDspSettings.withPreset(preset));

  /// Updates a single equalizer band gain and switches preset to custom.
  Future<void> setEqualizerBandGain(int bandIndex, double gainDb) =>
      setAudioDspSettings(_audioDspSettings.withBandGain(bandIndex, gainDb));

  /// Resets all audio DSP settings to defaults.
  Future<void> resetAudioDspSettings() =>
      setAudioDspSettings(const AudioDspSettings());

  /// Resolves the playback speed to apply when starting [itemId] on
  /// [serverId], returning the saved per-book speed if enabled or
  /// [defaultPlaybackSpeed] otherwise.
  Future<double> resolveSpeedForBook(String serverId, String itemId) async {
    await load();
    if (!_rememberSpeedPerBook) {
      return _defaultPlaybackSpeed;
    }
    final raw = await _database.getPreference(_bookSpeedKey(serverId, itemId));
    final parsed = raw == null ? null : double.tryParse(raw);
    if (parsed == null) return _defaultPlaybackSpeed;
    return _normalizeSpeed(parsed);
  }

  /// Persists the playback [speed] for [itemId] on [serverId] when
  /// [rememberSpeedPerBook] is enabled.
  Future<void> saveBookSpeed(
    String serverId,
    String itemId,
    double speed,
  ) async {
    await load();
    if (!_rememberSpeedPerBook) return;
    final normalized = _normalizeSpeed(speed);
    await _database.setPreference(
      _bookSpeedKey(serverId, itemId),
      normalized.toString(),
    );
  }

  static String _bookSpeedKey(String serverId, String itemId) =>
      'playback_book_speed_${serverId}_$itemId';

  static double _normalizeSpeed(double value) =>
      ((value.clamp(0.5, 3.0) * 20).round()) / 20.0;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
