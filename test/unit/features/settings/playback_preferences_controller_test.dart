import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';
import 'package:shelf_plus/features/player/domain/smart_rewind_policy.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';

void main() {
  group('PlaybackPreferencesController', () {
    late AppDatabase db;
    late PlaybackPreferencesController controller;

    setUp(() {
      db = AppDatabase.inMemory();
      controller = PlaybackPreferencesController(database: db);
    });

    tearDown(() async {
      controller.dispose();
      await db.close();
    });

    test('persists skip intervals, smart rewind, and speed settings', () async {
      await controller.load();
      check(controller.skipBackwardSeconds).equals(15);
      check(controller.skipForwardSeconds).equals(30);
      check(controller.smartRewindEnabled).isTrue;
      check(controller.smartRewindSensitivity)
          .equals(SmartRewindSensitivity.balanced);
      check(controller.defaultPlaybackSpeed).equals(1);
      check(controller.rememberSpeedPerBook).isTrue;
      check(controller.headsetSkipAction).equals(HeadsetSkipAction.skipChapter);

      await controller.setSkipBackwardSeconds(10);
      await controller.setSkipForwardSeconds(45);
      await controller.setSmartRewindEnabled(false);
      await controller.setSmartRewindSensitivity(
        SmartRewindSensitivity.aggressive,
      );
      await controller.setDefaultPlaybackSpeed(1.37); // rounds to 1.35
      await controller.setRememberSpeedPerBook(false);
      await controller.setHeadsetSkipAction(HeadsetSkipAction.skipInterval);

      final reloaded = PlaybackPreferencesController(database: db);
      addTearDown(reloaded.dispose);
      await reloaded.load();

      check(reloaded.skipBackwardSeconds).equals(10);
      check(reloaded.skipForwardSeconds).equals(45);
      check(reloaded.smartRewindEnabled).isFalse;
      check(reloaded.smartRewindSensitivity)
          .equals(SmartRewindSensitivity.aggressive);
      check(reloaded.defaultPlaybackSpeed).equals(1.35);
      check(reloaded.rememberSpeedPerBook).isFalse;
      check(reloaded.headsetSkipAction).equals(HeadsetSkipAction.skipInterval);
    });

    test(
      'resolves and saves per-book speed or falls back to default',
      () async {
        await controller.setDefaultPlaybackSpeed(1.25);
        check(await controller.resolveSpeedForBook('srv-1', 'book-1'))
            .equals(1.25);

        await controller.saveBookSpeed('srv-1', 'book-1', 1.75);
        check(await controller.resolveSpeedForBook('srv-1', 'book-1'))
            .equals(1.75);

        // Disabling per-book memory falls back to global default.
        await controller.setRememberSpeedPerBook(false);
        check(await controller.resolveSpeedForBook('srv-1', 'book-1'))
            .equals(1.25);
      },
    );

    test(
      'persists auto-play, podcast policies, and audio DSP settings',
      () async {
        await controller.load();
        check(controller.autoPlayNextInSeries).isFalse;
        check(controller.podcastAutoDownloadCount).equals(0);
        check(controller.podcastAutoDeletePlayed).isTrue;

        // Invalid values are ignored.
        await controller.setSkipBackwardSeconds(999);
        await controller.setSkipForwardSeconds(999);
        await controller.setPodcastAutoDownloadCount(999);
        check(controller.skipBackwardSeconds).equals(15);
        check(controller.skipForwardSeconds).equals(30);
        check(controller.podcastAutoDownloadCount).equals(0);

        await controller.setAutoPlayNextInSeries(true);
        await controller.setPodcastAutoDownloadCount(3);
        await controller.setPodcastAutoDeletePlayed(false);
        await controller.setVolumeBoostDb(6);
        await controller.setLoudnessNormalization(true);
        await controller.setEqualizerEnabled(true);
        await controller.setEqualizerPreset(EqualizerPreset.voiceBoost);
        await controller.setEqualizerBandGain(2, 4.5);

        final reloaded = PlaybackPreferencesController(database: db);
        addTearDown(reloaded.dispose);
        await reloaded.load();

        check(reloaded.autoPlayNextInSeries).isTrue;
        check(reloaded.podcastAutoDownloadCount).equals(3);
        check(reloaded.podcastAutoDeletePlayed).isFalse;
        check(reloaded.audioDspSettings.volumeBoostDb).equals(6);
        check(reloaded.audioDspSettings.loudnessNormalization).isTrue;
        check(reloaded.audioDspSettings.equalizerEnabled).isTrue;
        check(reloaded.audioDspSettings.equalizerPreset)
            .equals(EqualizerPreset.custom);
        check(reloaded.audioDspSettings.bandGainsDb[2]).equals(4.5);

        await reloaded.resetAudioDspSettings();
        check(reloaded.audioDspSettings).equals(const AudioDspSettings());

        // Malformed persisted DSP JSON falls back to defaults.
        await db.setPreference(
          'playback_audio_dsp_settings',
          'not-valid-json{{{',
        );
        final fallback = PlaybackPreferencesController(database: db);
        addTearDown(fallback.dispose);
        await fallback.load();
        check(fallback.audioDspSettings).equals(const AudioDspSettings());
      },
    );
  });
}
