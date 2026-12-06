import 'package:flutter/foundation.dart';

/// Built-in equalizer tone presets tuned for spoken-word audiobooks and
/// podcasts, plus [custom] for user-edited band curves.
enum EqualizerPreset {
  /// Neutral 0 dB curve across all bands.
  flat,

  /// Emphasizes vocal clarity (mid-range presence) while taming low rumble.
  voiceBoost,

  /// Adds low-end warmth.
  bassBoost,

  /// Enhances upper harmonics and crispness.
  trebleBoost,

  /// Gentle vocal presence with reduced lows and highs for low-volume
  /// listening.
  lateNight,

  /// User-customized per-band gain curve.
  custom,
}

/// Immutable audio DSP configuration shared across Android (`AudioPipeline`)
/// and iOS (`AVAudioEngine`).
@immutable
class AudioDspSettings {
  /// Creates an [AudioDspSettings].
  const new({
    this.volumeBoostDb = 0.0,
    this.loudnessNormalization = false,
    this.equalizerEnabled = false,
    this.equalizerPreset = EqualizerPreset.flat,
    this.bandGainsDb = const <double>[0, 0, 0, 0, 0],
  });

  /// Restores an [AudioDspSettings] from a serialized JSON map, defensively
  /// clamping values and falling back to safe defaults on malformed entries.
  factory fromJson(Map<String, Object?> json) {
    final rawBoost = json['volumeBoostDb'];
    final boost = rawBoost is num
        ? rawBoost.toDouble().clamp(minVolumeBoostDb, maxVolumeBoostDb)
        : 0.0;

    final rawNorm = json['loudnessNormalization'];
    final norm = rawNorm is bool && rawNorm;

    final rawEqEnabled = json['equalizerEnabled'];
    final eqEnabled = rawEqEnabled is bool && rawEqEnabled;

    final rawPreset = json['equalizerPreset'];
    final preset = rawPreset is String
        ? EqualizerPreset.values.firstWhere(
            (p) => p.name == rawPreset,
            orElse: () => EqualizerPreset.flat,
          )
        : EqualizerPreset.flat;

    final rawBands = json['bandGainsDb'];
    final gains = rawBands is List<Object?>
        ? normalizeBandGains(
            rawBands
                .map((e) => e is num ? e.toDouble() : 0.0)
                .toList(growable: false),
          )
        : presetGains(preset);

    return AudioDspSettings(
      volumeBoostDb: boost,
      loudnessNormalization: norm,
      equalizerEnabled: eqEnabled,
      equalizerPreset: preset,
      bandGainsDb: gains,
    );
  }

  /// Standard 5-band equalizer center frequencies in Hertz.
  static const List<int> defaultBandFrequenciesHz = <int>[
    60,
    230,
    910,
    3600,
    14000,
  ];

  /// Minimum volume boost gain in decibels.
  static const double minVolumeBoostDb = 0;

  /// Maximum volume boost gain in decibels.
  static const double maxVolumeBoostDb = 12;

  /// Minimum per-band equalizer gain in decibels.
  static const double minBandGainDb = -12;

  /// Maximum per-band equalizer gain in decibels.
  static const double maxBandGainDb = 12;

  /// Additional output gain boost in decibels (`0.0`–`12.0`).
  final double volumeBoostDb;

  /// Whether spoken-word loudness normalization / dynamics leveling is active.
  final bool loudnessNormalization;

  /// Whether the 5-band equalizer is enabled.
  final bool equalizerEnabled;

  /// Active equalizer preset.
  final EqualizerPreset equalizerPreset;

  /// Per-band gain values in decibels (`-12.0`–`+12.0`) corresponding to
  /// [defaultBandFrequenciesHz].
  final List<double> bandGainsDb;

  /// Returns `true` when any DSP stage is actively altering audio output.
  bool get isActive =>
      volumeBoostDb > 0 || loudnessNormalization || equalizerEnabled;

  /// Returns the default 5-band gain curve in decibels for [preset].
  static List<double> presetGains(EqualizerPreset preset) {
    return switch (preset) {
      EqualizerPreset.flat => const <double>[0, 0, 0, 0, 0],
      EqualizerPreset.voiceBoost => const <double>[-2, 1, 4, 3, 1],
      EqualizerPreset.bassBoost => const <double>[4, 2, 0, -1, -1],
      EqualizerPreset.trebleBoost => const <double>[-1, 0, 1, 3, 4],
      EqualizerPreset.lateNight => const <double>[-2, 2, 3, 1, -2],
      EqualizerPreset.custom => const <double>[0, 0, 0, 0, 0],
    };
  }

  /// Normalizes [gains] to exactly 5 entries clamped within
  /// `[minBandGainDb, maxBandGainDb]`.
  static List<double> normalizeBandGains(List<double> gains) {
    final result = List<double>.filled(defaultBandFrequenciesHz.length, 0);
    for (var i = 0; i < result.length && i < gains.length; i++) {
      final value = gains[i];
      if (value.isFinite) {
        result[i] = value.clamp(minBandGainDb, maxBandGainDb);
      }
    }
    return List<double>.unmodifiable(result);
  }

  /// Returns a copy with overridden and clamped fields.
  AudioDspSettings copyWith({
    double? volumeBoostDb,
    bool? loudnessNormalization,
    bool? equalizerEnabled,
    EqualizerPreset? equalizerPreset,
    List<double>? bandGainsDb,
  }) {
    final nextBoost = (volumeBoostDb ?? this.volumeBoostDb).clamp(
      minVolumeBoostDb,
      maxVolumeBoostDb,
    );
    final nextBands = bandGainsDb != null
        ? normalizeBandGains(bandGainsDb)
        : this.bandGainsDb;
    return AudioDspSettings(
      volumeBoostDb: nextBoost,
      loudnessNormalization:
          loudnessNormalization ?? this.loudnessNormalization,
      equalizerEnabled: equalizerEnabled ?? this.equalizerEnabled,
      equalizerPreset: equalizerPreset ?? this.equalizerPreset,
      bandGainsDb: nextBands,
    );
  }

  /// Returns a copy applying [preset] and its associated band curve (preserving
  /// the current [bandGainsDb] when selecting [EqualizerPreset.custom]).
  AudioDspSettings withPreset(EqualizerPreset preset) {
    return copyWith(
      equalizerPreset: preset,
      bandGainsDb: preset == EqualizerPreset.custom
          ? bandGainsDb
          : presetGains(preset),
    );
  }

  /// Returns a copy updating band [index] to [gainDb] and switching
  /// [equalizerPreset] to [EqualizerPreset.custom].
  AudioDspSettings withBandGain(int index, double gainDb) {
    if (index < 0 || index >= defaultBandFrequenciesHz.length) {
      return this;
    }
    final next = List<double>.from(normalizeBandGains(bandGainsDb));
    next[index] = gainDb.clamp(minBandGainDb, maxBandGainDb);
    return copyWith(equalizerPreset: EqualizerPreset.custom, bandGainsDb: next);
  }

  /// Serializes this configuration to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
    'volumeBoostDb': volumeBoostDb,
    'loudnessNormalization': loudnessNormalization,
    'equalizerEnabled': equalizerEnabled,
    'equalizerPreset': equalizerPreset.name,
    'bandGainsDb': normalizeBandGains(bandGainsDb),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AudioDspSettings) return false;
    return volumeBoostDb == other.volumeBoostDb &&
        loudnessNormalization == other.loudnessNormalization &&
        equalizerEnabled == other.equalizerEnabled &&
        equalizerPreset == other.equalizerPreset &&
        listEquals(
          normalizeBandGains(bandGainsDb),
          normalizeBandGains(other.bandGainsDb),
        );
  }

  @override
  int get hashCode => Object.hash(
    volumeBoostDb,
    loudnessNormalization,
    equalizerEnabled,
    equalizerPreset,
    Object.hashAll(normalizeBandGains(bandGainsDb)),
  );
}
