import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/features/player/presentation/audio_dsp_sheet.dart';
import 'package:shelf_plus/features/player/presentation/full_player_screen.dart';
import 'package:shelf_plus/features/settings/presentation/settings_screen.dart';

import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('AudioDspSheet & FullPlayerScreen DSP integration', () {
    testWidgets('updates volume boost, normalization, EQ presets, and resets', (
      tester,
    ) async {
      final notifier = ValueNotifier<AudioDspSettings>(
        const AudioDspSettings(),
      );
      addTearDown(notifier.dispose);

      await tester.pumpLocalizedWidget(
        Scaffold(
          body: AudioDspSheet(
            listenable: notifier,
            readSettings: () => notifier.value,
            onVolumeBoostChanged: (db) =>
                notifier.value = notifier.value.copyWith(volumeBoostDb: db),
            onLoudnessNormalizationChanged: (enabled) => notifier.value =
                notifier.value.copyWith(loudnessNormalization: enabled),
            onEqualizerEnabledChanged: (enabled) => notifier.value = notifier
                .value
                .copyWith(equalizerEnabled: enabled),
            onPresetSelected: (preset) =>
                notifier.value = notifier.value.withPreset(preset),
            onBandGainChanged: (index, gainDb) =>
                notifier.value = notifier.value.withBandGain(index, gainDb),
            onReset: () => notifier.value = const AudioDspSettings(),
          ),
        ),
      );

      // Toggle loudness normalization.
      await tester.tap(find.byKey(const Key('dsp_loudness_norm_switch')));
      await tester.pumpAndSettle();
      check(notifier.value.loudnessNormalization).isTrue;

      // Enable equalizer and select Voice boost preset.
      await tester.tap(find.byKey(const Key('dsp_equalizer_switch')));
      await tester.pumpAndSettle();
      check(notifier.value.equalizerEnabled).isTrue;

      await tester.tap(find.byKey(const Key('dsp_preset_voiceBoost')));
      await tester.pumpAndSettle();
      check(notifier.value.equalizerPreset).equals(EqualizerPreset.voiceBoost);

      // Drag volume boost slider and an EQ band slider.
      await tester.drag(
        find.byKey(const Key('dsp_volume_boost_slider')),
        const Offset(100, 0),
      );
      await tester.pumpAndSettle();
      check(notifier.value.volumeBoostDb).isGreaterThan(0);

      await tester.drag(
        find.byKey(const Key('dsp_band_slider_0')),
        const Offset(80, 0),
      );
      await tester.pumpAndSettle();
      check(notifier.value.equalizerPreset).equals(EqualizerPreset.custom);

      // Reset clears all active DSP settings.
      await tester.tap(find.byKey(const Key('dsp_reset_button')));
      await tester.pumpAndSettle();
      check(notifier.value).equals(const AudioDspSettings());
    });

    testWidgets(
      'opens AudioDspSheet from FullPlayerScreen AppBar when supported',
      (tester) async {
        final engine = FakeAudioPlayerEngine(
          supportsVolumeBoost: true,
          supportsLoudnessNormalization: true,
          supportsEqualizer: true,
        );
        final deps = createTestDependencies(audioPlayerEngine: engine);
        addTearDown(deps.dispose);

        await tester.runAsync(() async {
          await deps.playerController.playBook(AbsLibraryFixtures.bookOne);
        });

        await tester.pumpLocalizedWidget(
          FullPlayerScreen(
            playerController: deps.playerController,
            themeController: deps.themeController,
            enableNetworkImages: false,
          ),
        );

        final dspButton = find.byKey(const Key('player_audio_dsp_button'));
        check(dspButton.evaluate()).isNotEmpty;

        await tester.tap(dspButton);
        await tester.pumpAndSettle();

        check(find.byType(AudioDspSheet).evaluate()).isNotEmpty;
        Navigator.of(tester.element(find.byType(AudioDspSheet))).pop();
        await tester.pumpAndSettle();

        // Also opens AudioDspSheet cleanly from the Speed sheet.
        await tester.tap(find.byKey(const Key('player_speed_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('player_speed_sheet_dsp_tile')));
        await tester.pumpAndSettle();
        check(find.byType(AudioDspSheet).evaluate()).isNotEmpty;
      },
    );

    testWidgets('opens AudioDspSheet from SettingsScreen playback section', (
      tester,
    ) async {
      final deps = createTestDependencies();
      addTearDown(deps.dispose);

      await tester.pumpLocalizedWidget(
        SettingsScreen(
          themeController: deps.themeController,
          flavorConfig: deps.flavorConfig,
          authController: deps.authController,
          diagnosticsRoute: '/settings/diagnostics',
          playbackPreferences: deps.playbackPreferences,
        ),
      );

      final tile = find.byKey(const Key('settings_audio_dsp_tile'));
      await tester.scrollUntilVisible(tile, 200);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      check(find.byType(AudioDspSheet).evaluate()).isNotEmpty;
      await tester.tap(find.byKey(const Key('dsp_loudness_norm_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dsp_equalizer_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dsp_preset_voiceBoost')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dsp_reset_button')));
      await tester.pumpAndSettle();
      check(deps.playbackPreferences.audioDspSettings)
          .equals(const AudioDspSettings());
    });
  });
}
