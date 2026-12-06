import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/features/player/domain/audio_dsp_settings.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Returns the localized display label for an [EqualizerPreset].
String localizedEqualizerPresetLabel(
  AppLocalizations l10n,
  EqualizerPreset preset,
) {
  return switch (preset) {
    EqualizerPreset.flat => l10n.playerEqPresetFlat,
    EqualizerPreset.voiceBoost => l10n.playerEqPresetVoiceBoost,
    EqualizerPreset.bassBoost => l10n.playerEqPresetBassBoost,
    EqualizerPreset.trebleBoost => l10n.playerEqPresetTrebleBoost,
    EqualizerPreset.lateNight => l10n.playerEqPresetLateNight,
    EqualizerPreset.custom => l10n.playerEqPresetCustom,
  };
}

/// Formats an equalizer center frequency in Hz (e.g. `60 Hz`, `3.6 kHz`).
String formatEqualizerFrequency(int hz) {
  if (hz >= 1000) {
    final khz = hz / 1000.0;
    final formatted = khz == khz.roundToDouble()
        ? khz.toInt().toString()
        : khz.toStringAsFixed(1);
    return '$formatted kHz';
  }
  return '$hz Hz';
}

/// Modal bottom sheet for configuring Volume Boost, Loudness Normalization,
/// and the 5-band Equalizer (presets + per-band sliders).
class AudioDspSheet extends StatelessWidget {
  /// Creates an [AudioDspSheet].
  const new({
    required this.listenable,
    required this.readSettings,
    required this.onVolumeBoostChanged,
    required this.onLoudnessNormalizationChanged,
    required this.onEqualizerEnabledChanged,
    required this.onPresetSelected,
    required this.onBandGainChanged,
    required this.onReset,
    this.supportsVolumeBoost = true,
    this.supportsLoudnessNormalization = true,
    this.supportsEqualizer = true,
    this.bandFrequenciesHz = AudioDspSettings.defaultBandFrequenciesHz,
    super.key,
  });

  /// Reactive listenable triggering rebuilds when DSP settings change.
  final Listenable listenable;

  /// Reads the latest [AudioDspSettings] snapshot.
  final AudioDspSettings Function() readSettings;

  /// Invoked when the volume boost slider changes (`0.0`–`12.0` dB).
  final ValueChanged<double> onVolumeBoostChanged;

  /// Invoked when loudness normalization is toggled.
  final ValueChanged<bool> onLoudnessNormalizationChanged;

  /// Invoked when the 5-band equalizer master switch is toggled.
  final ValueChanged<bool> onEqualizerEnabledChanged;

  /// Invoked when an equalizer preset chip is selected.
  final ValueChanged<EqualizerPreset> onPresetSelected;

  /// Invoked when a single equalizer band slider changes (`-12.0`–`+12.0` dB).
  final void Function(int bandIndex, double gainDb) onBandGainChanged;

  /// Invoked when the user taps Reset.
  final VoidCallback onReset;

  /// Whether volume boost controls should be displayed.
  final bool supportsVolumeBoost;

  /// Whether loudness normalization toggle should be displayed.
  final bool supportsLoudnessNormalization;

  /// Whether equalizer controls should be displayed.
  final bool supportsEqualizer;

  /// Center frequencies in Hz for each equalizer band.
  final List<int> bandFrequenciesHz;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final tokens = context.shelfTokens;
        final settings = readSettings();
        final gains = AudioDspSettings.normalizeBandGains(settings.bandGainsDb);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.playerAudioDspTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      key: const Key('dsp_reset_button'),
                      onPressed: settings.isActive ? onReset : null,
                      child: Text(l10n.playerAudioDspReset),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (supportsVolumeBoost) ...<Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        l10n.playerVolumeBoostLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        l10n.playerVolumeBoostValue(
                          settings.volumeBoostDb.toStringAsFixed(1),
                        ),
                        key: const Key('dsp_volume_boost_value'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    key: const Key('dsp_volume_boost_slider'),
                    max: AudioDspSettings.maxVolumeBoostDb,
                    divisions: 24,
                    value: settings.volumeBoostDb.clamp(
                      AudioDspSettings.minVolumeBoostDb,
                      AudioDspSettings.maxVolumeBoostDb,
                    ),
                    label: l10n.playerVolumeBoostValue(
                      settings.volumeBoostDb.toStringAsFixed(1),
                    ),
                    onChanged: onVolumeBoostChanged,
                  ),
                ],
                if (supportsLoudnessNormalization)
                  SwitchListTile(
                    key: const Key('dsp_loudness_norm_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.playerLoudnessNormLabel),
                    subtitle: Text(
                      l10n.playerLoudnessNormSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tokens.subtleMetaText,
                      ),
                    ),
                    value: settings.loudnessNormalization,
                    onChanged: onLoudnessNormalizationChanged,
                  ),
                if (supportsEqualizer) ...<Widget>[
                  const Divider(height: 24),
                  SwitchListTile(
                    key: const Key('dsp_equalizer_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.playerEqualizerLabel),
                    value: settings.equalizerEnabled,
                    onChanged: onEqualizerEnabledChanged,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.playerEqualizerPresetLabel,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final preset in EqualizerPreset.values)
                        ChoiceChip(
                          key: Key('dsp_preset_${preset.name}'),
                          label: Text(
                            localizedEqualizerPresetLabel(l10n, preset),
                          ),
                          selected: settings.equalizerPreset == preset,
                          onSelected: settings.equalizerEnabled
                              ? (_) => onPresetSelected(preset)
                              : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < gains.length; i++)
                    _BandSliderRow(
                      bandIndex: i,
                      frequencyHz: i < bandFrequenciesHz.length
                          ? bandFrequenciesHz[i]
                          : AudioDspSettings.defaultBandFrequenciesHz[i],
                      gainDb: gains[i],
                      enabled: settings.equalizerEnabled,
                      onChanged: (value) => onBandGainChanged(i, value),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BandSliderRow extends StatelessWidget {
  const new({
    required this.bandIndex,
    required this.frequencyHz,
    required this.gainDb,
    required this.enabled,
    required this.onChanged,
  });

  final int bandIndex;
  final int frequencyHz;
  final double gainDb;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sign = gainDb > 0 ? '+' : '';
    final gainText = '$sign${gainDb.toStringAsFixed(1)} dB';
    return Row(
      children: <Widget>[
        SizedBox(
          width: 60,
          child: Text(
            formatEqualizerFrequency(frequencyHz),
            style: theme.textTheme.labelMedium,
          ),
        ),
        Expanded(
          child: Slider(
            key: Key('dsp_band_slider_$bandIndex'),
            min: AudioDspSettings.minBandGainDb,
            max: AudioDspSettings.maxBandGainDb,
            divisions: 48,
            value: gainDb.clamp(
              AudioDspSettings.minBandGainDb,
              AudioDspSettings.maxBandGainDb,
            ),
            label: gainText,
            onChanged: enabled ? onChanged : null,
          ),
        ),
        SizedBox(
          width: 60,
          child: Text(
            gainText,
            textAlign: TextAlign.end,
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}
