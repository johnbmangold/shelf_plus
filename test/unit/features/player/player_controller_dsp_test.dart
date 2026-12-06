import 'package:checks/checks.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';

import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('Audio DSP persistence & PlayerController wiring', () {
    test(
      'PlaybackPreferencesController persists and reloads DSP settings',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final prefs = PlaybackPreferencesController(database: db);
        await prefs.load();
        check(prefs.audioDspSettings).equals(const AudioDspSettings());

        await prefs.setVolumeBoostDb(5.5);
        await prefs.setLoudnessNormalization(true);
        await prefs.setEqualizerEnabled(true);
        await prefs.setEqualizerPreset(EqualizerPreset.voiceBoost);
        await prefs.setEqualizerBandGain(0, -3.5);

        final reloaded = PlaybackPreferencesController(database: db);
        await reloaded.load();
        check(reloaded.audioDspSettings.volumeBoostDb).equals(5.5);
        check(reloaded.audioDspSettings.loudnessNormalization).isTrue;
        check(reloaded.audioDspSettings.equalizerEnabled).isTrue;
        check(reloaded.audioDspSettings.equalizerPreset)
            .equals(EqualizerPreset.custom);
        check(reloaded.audioDspSettings.bandGainsDb[0]).equals(-3.5);

        await reloaded.resetAudioDspSettings();
        check(reloaded.audioDspSettings).equals(const AudioDspSettings());
        prefs.dispose();
        reloaded.dispose();
      },
    );

    test(
      'PlayerController exposes capabilities and forwards DSP updates',
      () async {
        final engine = FakeAudioPlayerEngine(
          supportsVolumeBoost: true,
          supportsLoudnessNormalization: true,
          supportsEqualizer: true,
        );
        final deps = createTestDependencies(audioPlayerEngine: engine);
        addTearDown(deps.dispose);

        final player = deps.playerController;
        check(player.supportsAudioDsp).isTrue;
        check(player.supportsVolumeBoost).isTrue;
        check(player.supportsLoudnessNormalization).isTrue;
        check(player.supportsEqualizer).isTrue;

        await player.setVolumeBoostDb(4);
        await player.setLoudnessNormalization(true);
        await player.setEqualizerEnabled(true);
        await player.setEqualizerPreset(EqualizerPreset.trebleBoost);
        await player.setEqualizerBandGain(4, 5);

        check(engine.dspSettingsHistory).isNotEmpty;
        final last = engine.dspSettingsHistory.last;
        check(last.volumeBoostDb).equals(4);
        check(last.loudnessNormalization).isTrue;
        check(last.equalizerEnabled).isTrue;
        check(last.equalizerPreset).equals(EqualizerPreset.custom);
        check(last.bandGainsDb[4]).equals(5);

        // Re-applies persisted DSP on book load.
        final countBeforePlay = engine.dspSettingsHistory.length;
        await player.playBook(AbsLibraryFixtures.bookOne);
        check(engine.dspSettingsHistory.length).isGreaterThan(countBeforePlay);
        check(engine.dspSettingsHistory.last).equals(last);

        await player.resetAudioDspSettings();
        check(player.dspSettings).equals(const AudioDspSettings());
      },
    );
  });
}
