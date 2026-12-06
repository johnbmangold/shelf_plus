import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';

void main() {
  group('AudioDspSettings', () {
    test('defaults are neutral and inactive', () {
      const settings = AudioDspSettings();
      check(settings.volumeBoostDb).equals(0);
      check(settings.loudnessNormalization).isFalse;
      check(settings.equalizerEnabled).isFalse;
      check(settings.equalizerPreset).equals(EqualizerPreset.flat);
      check(settings.bandGainsDb).deepEquals(const <double>[0, 0, 0, 0, 0]);
      check(settings.isActive).isFalse;
    });

    test('copyWith clamps volume boost and normalizes band gains', () {
      final settings = const AudioDspSettings().copyWith(
        volumeBoostDb: 25,
        loudnessNormalization: true,
        bandGainsDb: const <double>[-20, 15, double.nan],
      );
      check(settings.volumeBoostDb).equals(12);
      check(settings.loudnessNormalization).isTrue;
      check(settings.isActive).isTrue;
      check(settings.bandGainsDb).deepEquals(const <double>[-12, 12, 0, 0, 0]);
    });

    test('withPreset applies preset curve and preserves custom gains', () {
      final voice = const AudioDspSettings().withPreset(
        EqualizerPreset.voiceBoost,
      );
      check(voice.equalizerPreset).equals(EqualizerPreset.voiceBoost);
      check(voice.bandGainsDb).deepEquals(const <double>[-2, 1, 4, 3, 1]);

      final custom = voice.withPreset(EqualizerPreset.custom);
      check(custom.equalizerPreset).equals(EqualizerPreset.custom);
      check(custom.bandGainsDb).deepEquals(const <double>[-2, 1, 4, 3, 1]);

      for (final preset in EqualizerPreset.values) {
        check(AudioDspSettings.presetGains(preset).length).equals(5);
      }
    });

    test('withBandGain updates target band and switches preset to custom', () {
      final updated = const AudioDspSettings()
          .withPreset(EqualizerPreset.bassBoost)
          .withBandGain(2, 6.5);
      check(updated.equalizerPreset).equals(EqualizerPreset.custom);
      check(updated.bandGainsDb[2]).equals(6.5);

      // Out-of-range index returns unchanged.
      check(updated.withBandGain(-1, 3)).equals(updated);
      check(updated.withBandGain(9, 3)).equals(updated);
    });

    test(
      'toJson and fromJson round-trip cleanly and handle malformed input',
      () {
        const original = AudioDspSettings(
          volumeBoostDb: 4.5,
          loudnessNormalization: true,
          equalizerEnabled: true,
          equalizerPreset: EqualizerPreset.lateNight,
          bandGainsDb: <double>[-2, 2, 3, 1, -2],
        );
        final restored = AudioDspSettings.fromJson(original.toJson());
        check(restored).equals(original);
        check(restored.hashCode).equals(original.hashCode);

        final fallback = AudioDspSettings.fromJson(const <String, Object?>{
          'volumeBoostDb': 'bad',
          'loudnessNormalization': 123,
          'equalizerEnabled': null,
          'equalizerPreset': 'unknown_preset',
          'bandGainsDb': <Object?>['x', 99, -99],
        });
        check(fallback.volumeBoostDb).equals(0);
        check(fallback.loudnessNormalization).isFalse;
        check(fallback.equalizerEnabled).isFalse;
        check(fallback.equalizerPreset).equals(EqualizerPreset.flat);
        check(fallback.bandGainsDb)
            .deepEquals(const <double>[0, 12, -12, 0, 0]);
      },
    );
  });
}
