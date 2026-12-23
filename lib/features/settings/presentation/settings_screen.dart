import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/app/flavor_config.dart';
import 'package:shelf_plus/core/network/server_connection_controller.dart';
import 'package:shelf_plus/core/theme/app_theme_mode.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/core/theme/theme_controller.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/local_media/presentation/local_library_controller.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';
import 'package:shelf_plus/features/player/domain/smart_rewind_policy.dart';
import 'package:shelf_plus/features/player/presentation/audio_dsp_sheet.dart';
import 'package:shelf_plus/features/settings/domain/cache_storage_service.dart';
import 'package:shelf_plus/features/settings/presentation/playback_preferences_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Settings tab for server account, appearance, playback preferences,
/// storage & downloads, diagnostics, and flavor info.
class SettingsScreen extends StatefulWidget {
  /// Creates a [SettingsScreen].
  const new({
    required this.themeController,
    required this.flavorConfig,
    required this.authController,
    required this.diagnosticsRoute,
    this.addServerRoute,
    this.playbackPreferences,
    this.downloadController,
    this.localLibraryController,
    this.cacheStorageService,
    this.serverConnectionController,
    this.supportsAudioDsp,
    super.key,
  });

  /// Controller managing the active [AppThemeMode].
  final ThemeController themeController;

  /// Active build flavor configuration.
  final FlavorConfig flavorConfig;

  /// Active authentication controller.
  final AuthController authController;

  /// Route path opened when tapping Diagnostics.
  final String diagnosticsRoute;

  /// Optional route path opened when tapping "Add server or account".
  final String? addServerRoute;

  /// Persisted playback preferences controller.
  final PlaybackPreferencesController? playbackPreferences;

  /// Download controller for storage usage & transfer policy toggles.
  final DownloadController? downloadController;

  /// Optional controller for managing standalone local device folders.
  final LocalLibraryController? localLibraryController;

  /// Cache storage service for computing and clearing temporary/cover cache.
  final CacheStorageService? cacheStorageService;

  /// Optional controller exposing live server connection status.
  final ServerConnectionController? serverConnectionController;

  /// Whether the platform supports audio DSP (defaults to Android/iOS).
  final bool? supportsAudioDsp;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _cacheBytes;
  bool _clearingCache = false;

  @override
  void initState() {
    super.initState();
    final prefs = widget.playbackPreferences;
    if (prefs != null) {
      unawaited(prefs.load());
    }
    unawaited(_refreshCacheBytes());
  }

  Future<void> _refreshCacheBytes() async {
    final service = widget.cacheStorageService;
    if (service == null) return;
    final bytes = await service.computeCacheBytes();
    if (!mounted) return;
    setState(() {
      _cacheBytes = bytes;
    });
  }

  Future<void> _clearCache() async {
    final service = widget.cacheStorageService;
    if (service == null || _clearingCache) return;
    setState(() {
      _clearingCache = true;
    });
    try {
      await service.clearCache();
      await _refreshCacheBytes();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.settingsCacheCleared)));
    } on Object catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) {
        setState(() {
          _clearingCache = false;
        });
      }
    }
  }

  Future<void> _switchServer(BuildContext context, ServerSession target) async {
    final switched = await widget.authController.switchServer(target.serverId);
    if (!switched || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.settingsSwitchedServer(target.displayName)),
        ),
      );
  }

  Future<void> _confirmRemoveServer(
    BuildContext context,
    ServerSession target,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsRemoveServerTitle),
        content: Text(
          l10n.settingsRemoveServerBody(target.displayName, target.username),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.settingsCancel),
          ),
          FilledButton(
            key: const Key('confirm_remove_server_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsRemoveServerAction),
          ),
        ],
      ),
    );
    if ((confirmed ?? false) && mounted) {
      await widget.authController.removeServer(target.serverId);
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.settingsSignOutTitle),
        content: Text(l10n.settingsSignOutBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.settingsCancel),
          ),
          FilledButton(
            key: const Key('confirm_sign_out_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.settingsSignOut),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await widget.authController.signOut();
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: AdaptiveCenteredBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ServerSection(
                authController: widget.authController,
                serverConnectionController: widget.serverConnectionController,
                addServerRoute: widget.addServerRoute,
                onSignOutTap: () => unawaited(_confirmSignOut(context)),
                onRemoveServerTap: (target) =>
                    unawaited(_confirmRemoveServer(context, target)),
                onSwitchServerTap: (target) =>
                    unawaited(_switchServer(context, target)),
              ),
              Text(l10n.settingsAppearance, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ListenableBuilder(
                    listenable: widget.themeController,
                    builder: (context, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.settingsThemeLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tokens.subtleMetaText,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<AppThemeMode>(
                              showSelectedIcon: false,
                              segments: <ButtonSegment<AppThemeMode>>[
                                ButtonSegment<AppThemeMode>(
                                  value: AppThemeMode.system,
                                  label: Text(l10n.themeSystem),
                                ),
                                ButtonSegment<AppThemeMode>(
                                  value: AppThemeMode.light,
                                  label: Text(l10n.themeLight),
                                ),
                                ButtonSegment<AppThemeMode>(
                                  value: AppThemeMode.dark,
                                  label: Text(l10n.themeDark),
                                ),
                                ButtonSegment<AppThemeMode>(
                                  value: AppThemeMode.amoled,
                                  label: Text(l10n.themeAmoled),
                                ),
                              ],
                              selected: <AppThemeMode>{
                                widget.themeController.mode,
                              },
                              onSelectionChanged: (selected) {
                                widget.themeController.setMode(selected.first);
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (widget.playbackPreferences != null) ...<Widget>[
                const SizedBox(height: 24),
                _PlaybackSection(
                  preferences: widget.playbackPreferences!,
                  supportsAudioDsp:
                      widget.supportsAudioDsp ??
                      (defaultTargetPlatform == TargetPlatform.android ||
                          defaultTargetPlatform == TargetPlatform.iOS),
                ),
              ],
              if (widget.downloadController != null ||
                  widget.cacheStorageService != null) ...<Widget>[
                const SizedBox(height: 24),
                _StorageSection(
                  downloadController: widget.downloadController,
                  playbackPreferences: widget.playbackPreferences,
                  localLibraryController: widget.localLibraryController,
                  authController: widget.authController,
                  cacheStorageService: widget.cacheStorageService,
                  cacheBytes: _cacheBytes,
                  clearingCache: _clearingCache,
                  onClearCache: _clearCache,
                  formatBytes: _formatBytes,
                ),
              ],
              const SizedBox(height: 24),
              Text(
                l10n.settingsEnvironment,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: <Widget>[
                    ListTile(
                      key: const Key('settings_diagnostics_tile'),
                      leading: const Icon(Icons.article_outlined),
                      title: Text(l10n.settingsDiagnosticsTitle),
                      subtitle: Text(l10n.settingsDiagnosticsSubtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          unawaited(context.push(widget.diagnosticsRoute)),
                    ),
                    const Divider(),
                    ListTile(
                      title: Text(l10n.settingsFlavorLabel),
                      trailing: Text(
                        widget.flavorConfig.flavor.name.toUpperCase(),
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      title: Text(l10n.settingsBundleIdLabel),
                      subtitle: Text(widget.flavorConfig.applicationId),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerSection extends StatelessWidget {
  const new({
    required this.authController,
    required this.onSignOutTap,
    required this.onRemoveServerTap,
    required this.onSwitchServerTap,
    this.serverConnectionController,
    this.addServerRoute,
  });

  final AuthController authController;
  final ServerConnectionController? serverConnectionController;
  final String? addServerRoute;
  final VoidCallback onSignOutTap;
  final void Function(ServerSession target) onRemoveServerTap;
  final void Function(ServerSession target) onSwitchServerTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final connection = serverConnectionController;
    final listenable = connection != null
        ? Listenable.merge(<Listenable>[authController, connection])
        : authController;
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final session = authController.session;
        if (session == null) return const SizedBox.shrink();
        final version = session.serverVersion;
        final subtitleParts = <String>[
          session.username,
          session.baseUrl,
          if (version != null && version.isNotEmpty)
            l10n.settingsVersionPrefix(version),
        ];
        final otherSessions = authController.savedSessions
            .where((s) => s.serverId != session.serverId)
            .toList(growable: false);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.settingsServerSection,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.dns_outlined),
                    title: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            session.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (connection != null) ...<Widget>[
                          const SizedBox(width: 8),
                          _ServerConnectionStatusInline(controller: connection),
                        ],
                      ],
                    ),
                    subtitle: Text(subtitleParts.join(' • ')),
                    trailing: otherSessions.isNotEmpty
                        ? Chip(label: Text(l10n.settingsActiveBadge))
                        : null,
                  ),
                  for (final saved in otherSessions) ...<Widget>[
                    const Divider(),
                    ListTile(
                      key: Key('settings_switch_server_${saved.serverId}'),
                      leading: const Icon(Icons.swap_horiz_rounded),
                      title: Text(saved.displayName),
                      subtitle: Text('${saved.username} • ${saved.baseUrl}'),
                      onTap: () => onSwitchServerTap(saved),
                      trailing: IconButton(
                        key: Key('settings_remove_server_${saved.serverId}'),
                        tooltip: l10n.settingsRemoveServerAction,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => onRemoveServerTap(saved),
                      ),
                    ),
                  ],
                  if (addServerRoute != null) ...<Widget>[
                    const Divider(),
                    ListTile(
                      key: const Key('settings_add_server_tile'),
                      leading: const Icon(Icons.add_circle_outline),
                      title: Text(l10n.settingsAddServer),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => unawaited(context.push(addServerRoute!)),
                    ),
                  ],
                  const Divider(),
                  ListTile(
                    key: const Key('settings_sign_out_tile'),
                    leading: Icon(Icons.logout, color: theme.colorScheme.error),
                    title: Text(
                      l10n.settingsSignOut,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    onTap: onSignOutTap,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

class _ServerConnectionStatusInline extends StatelessWidget {
  const new({required this.controller});

  final ServerConnectionController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color dotColor;
    final String label;
    switch (controller.status) {
      case ServerConnectionStatus.connected:
        dotColor = isDark ? const Color(0xFF66BB6A) : const Color(0xFF2E7D32);
        label = l10n.serverStatusConnected;
      case ServerConnectionStatus.connecting:
        dotColor = theme.colorScheme.secondary;
        label = l10n.serverStatusConnecting;
      case ServerConnectionStatus.disconnected:
        dotColor = theme.colorScheme.error;
        label = controller.isDeviceOffline
            ? l10n.serverStatusOffline
            : l10n.serverStatusDisconnected;
    }

    return Row(
      key: const Key('settings_server_connection_status'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaybackSection extends StatelessWidget {
  const new({required this.preferences, required this.supportsAudioDsp});

  final PlaybackPreferencesController preferences;
  final bool supportsAudioDsp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) {
        final speedLabel =
            '${preferences.defaultPlaybackSpeed.toStringAsFixed(2)}x';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.settingsPlaybackSection,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.settingsSkipBackward,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          key: const Key('settings_skip_backward_selector'),
                          spacing: 8,
                          runSpacing: 8,
                          children: PlaybackPreferencesController
                              .skipIntervalOptions
                              .map(
                                (sec) => ChoiceChip(
                                  key: Key('settings_skip_backward_$sec'),
                                  label: Text(l10n.settingsSecondsShort(sec)),
                                  selected:
                                      preferences.skipBackwardSeconds == sec,
                                  onSelected: (_) {
                                    unawaited(
                                      preferences.setSkipBackwardSeconds(sec),
                                    );
                                  },
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.settingsSkipForward,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          key: const Key('settings_skip_forward_selector'),
                          spacing: 8,
                          runSpacing: 8,
                          children: PlaybackPreferencesController
                              .skipIntervalOptions
                              .map(
                                (sec) => ChoiceChip(
                                  key: Key('settings_skip_forward_$sec'),
                                  label: Text(l10n.settingsSecondsShort(sec)),
                                  selected:
                                      preferences.skipForwardSeconds == sec,
                                  onSelected: (_) {
                                    unawaited(
                                      preferences.setSkipForwardSeconds(sec),
                                    );
                                  },
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.settingsHeadsetSkipAction,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<HeadsetSkipAction>(
                            key: const Key('settings_headset_skip_action'),
                            showSelectedIcon: false,
                            segments: <ButtonSegment<HeadsetSkipAction>>[
                              ButtonSegment<HeadsetSkipAction>(
                                value: HeadsetSkipAction.skipChapter,
                                label: Text(
                                  l10n.settingsHeadsetSkipActionChapter,
                                ),
                              ),
                              ButtonSegment<HeadsetSkipAction>(
                                value: HeadsetSkipAction.skipInterval,
                                label: Text(
                                  l10n.settingsHeadsetSkipActionInterval,
                                ),
                              ),
                            ],
                            selected: <HeadsetSkipAction>{
                              preferences.headsetSkipAction,
                            },
                            onSelectionChanged: (selected) {
                              unawaited(
                                preferences.setHeadsetSkipAction(
                                  selected.first,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              l10n.settingsDefaultSpeed,
                              style: theme.textTheme.bodyLarge,
                            ),
                            Text(
                              speedLabel,
                              key: const Key('settings_default_speed_value'),
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                        Slider(
                          key: const Key('settings_default_speed_slider'),
                          value: preferences.defaultPlaybackSpeed,
                          min: 0.5,
                          max: 3,
                          divisions: 50,
                          onChanged: (value) {
                            unawaited(
                              preferences.setDefaultPlaybackSpeed(value),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (supportsAudioDsp) ...<Widget>[
                    const Divider(),
                    ListTile(
                      key: const Key('settings_audio_dsp_tile'),
                      leading: const Icon(Icons.graphic_eq_rounded),
                      title: Text(l10n.settingsAudioDspTitle),
                      subtitle: Text(
                        preferences.audioDspSettings.isActive
                            ? l10n.settingsAudioDspActiveSummary(
                                preferences.audioDspSettings.volumeBoostDb
                                    .toStringAsFixed(1),
                                localizedEqualizerPresetLabel(
                                  l10n,
                                  preferences.audioDspSettings.equalizerPreset,
                                ),
                              )
                            : l10n.settingsAudioDspOff,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => AudioDspSheet(
                          listenable: preferences,
                          readSettings: () => preferences.audioDspSettings,
                          onVolumeBoostChanged: (db) =>
                              unawaited(preferences.setVolumeBoostDb(db)),
                          onLoudnessNormalizationChanged: (enabled) =>
                              unawaited(
                                preferences.setLoudnessNormalization(enabled),
                              ),
                          onEqualizerEnabledChanged: (enabled) => unawaited(
                            preferences.setEqualizerEnabled(enabled),
                          ),
                          onPresetSelected: (preset) =>
                              unawaited(preferences.setEqualizerPreset(preset)),
                          onBandGainChanged: (index, gainDb) => unawaited(
                            preferences.setEqualizerBandGain(index, gainDb),
                          ),
                          onReset: () =>
                              unawaited(preferences.resetAudioDspSettings()),
                        ),
                      ),
                    ),
                  ],
                  const Divider(),
                  SwitchListTile(
                    key: const Key('settings_remember_speed_switch'),
                    title: Text(l10n.settingsRememberSpeedPerBook),
                    subtitle: Text(l10n.settingsRememberSpeedPerBookSubtitle),
                    value: preferences.rememberSpeedPerBook,
                    onChanged: (value) {
                      unawaited(preferences.setRememberSpeedPerBook(value));
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    key: const Key('settings_smart_rewind_switch'),
                    title: Text(l10n.settingsSmartRewind),
                    subtitle: Text(l10n.settingsSmartRewindSubtitle),
                    value: preferences.smartRewindEnabled,
                    onChanged: (value) {
                      unawaited(preferences.setSmartRewindEnabled(value));
                    },
                  ),
                  if (preferences.smartRewindEnabled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.settingsSmartRewindSensitivity,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tokens.subtleMetaText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<SmartRewindSensitivity>(
                              key: const Key(
                                'settings_smart_rewind_sensitivity',
                              ),
                              showSelectedIcon: false,
                              segments: <ButtonSegment<SmartRewindSensitivity>>[
                                ButtonSegment<SmartRewindSensitivity>(
                                  value: SmartRewindSensitivity.gentle,
                                  label: Text(l10n.settingsSensitivityGentle),
                                ),
                                ButtonSegment<SmartRewindSensitivity>(
                                  value: SmartRewindSensitivity.balanced,
                                  label: Text(l10n.settingsSensitivityBalanced),
                                ),
                                ButtonSegment<SmartRewindSensitivity>(
                                  value: SmartRewindSensitivity.aggressive,
                                  label: Text(
                                    l10n.settingsSensitivityAggressive,
                                  ),
                                ),
                              ],
                              selected: <SmartRewindSensitivity>{
                                preferences.smartRewindSensitivity,
                              },
                              onSelectionChanged: (selected) {
                                unawaited(
                                  preferences.setSmartRewindSensitivity(
                                    selected.first,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 1),
                  SwitchListTile(
                    key: const Key('settings_auto_play_next_in_series_switch'),
                    title: Text(l10n.settingsAutoPlayNextInSeries),
                    subtitle: Text(l10n.settingsAutoPlayNextInSeriesSubtitle),
                    value: preferences.autoPlayNextInSeries,
                    onChanged: (value) {
                      unawaited(preferences.setAutoPlayNextInSeries(value));
                    },
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StorageSection extends StatelessWidget {
  const new({
    required this.downloadController,
    required this.cacheStorageService,
    required this.cacheBytes,
    required this.clearingCache,
    required this.onClearCache,
    required this.formatBytes,
    this.playbackPreferences,
    this.localLibraryController,
    this.authController,
  });

  final DownloadController? downloadController;
  final PlaybackPreferencesController? playbackPreferences;
  final LocalLibraryController? localLibraryController;
  final AuthController? authController;
  final CacheStorageService? cacheStorageService;
  final int? cacheBytes;
  final bool clearingCache;
  final VoidCallback onClearCache;
  final String Function(int bytes) formatBytes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (playbackPreferences != null) ...<Widget>[
          Text(
            l10n.settingsPodcastsSection,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: playbackPreferences!,
            builder: (context, _) {
              final prefs = playbackPreferences!;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.settingsPodcastAutoDownload,
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final count
                              in PlaybackPreferencesController
                                  .podcastAutoDownloadOptions)
                            ChoiceChip(
                              label: Text(
                                count == 0
                                    ? l10n.settingsPodcastAutoDownloadOff
                                    : l10n.settingsPodcastAutoDownloadCount(
                                        count,
                                      ),
                              ),
                              selected: prefs.podcastAutoDownloadCount == count,
                              onSelected: (_) => unawaited(
                                prefs.setPodcastAutoDownloadCount(count),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.settingsPodcastAutoDeletePlayed),
                        subtitle: Text(
                          l10n.settingsPodcastAutoDeletePlayedSubtitle,
                        ),
                        value: prefs.podcastAutoDeletePlayed,
                        onChanged: (value) =>
                            unawaited(prefs.setPodcastAutoDeletePlayed(value)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
        ],
        if (localLibraryController != null) ...<Widget>[
          Text(l10n.localModeSectionTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: localLibraryController!,
            builder: (context, _) {
              final ctrl = localLibraryController!;
              final isLocal = authController?.session?.isLocal ?? false;
              return Card(
                child: Column(
                  children: <Widget>[
                    if (!isLocal && authController != null)
                      ListTile(
                        leading: const Icon(Icons.smartphone_rounded),
                        title: Text(l10n.localModeSwitchToLocal),
                        onTap: () => unawaited(
                          authController!.activateLocalMode(
                            displayName: l10n.localModeProfileName,
                          ),
                        ),
                      ),
                    if (ctrl.folders.isEmpty)
                      ListTile(title: Text(l10n.localModeNoFolders))
                    else
                      for (final folder in ctrl.folders)
                        ListTile(
                          leading: const Icon(Icons.folder_rounded),
                          title: Text(folder.displayName),
                          subtitle: Text(
                            folder.path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: l10n.downloadsDelete,
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () =>
                                unawaited(ctrl.removeFolder(folder.id)),
                          ),
                        ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: ctrl.isScanning
                                ? null
                                : () => unawaited(ctrl.pickAndImportFolder()),
                            icon: const Icon(Icons.create_new_folder_outlined),
                            label: Text(l10n.localModeImportFolder),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: ctrl.isScanning
                                ? null
                                : () => unawaited(ctrl.rescanAll()),
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(l10n.localModeRescan),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
        ],
        Text(l10n.settingsStorageSection, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: <Widget>[
              if (downloadController != null)
                ListenableBuilder(
                  listenable: downloadController!,
                  builder: (context, _) {
                    return Column(
                      children: <Widget>[
                        SwitchListTile(
                          key: const Key('settings_wifi_only_switch'),
                          title: Text(l10n.downloadsWifiOnlyTitle),
                          subtitle: Text(l10n.downloadsWifiOnlySubtitle),
                          value: downloadController!.wifiOnly,
                          onChanged: (value) {
                            unawaited(downloadController!.setWifiOnly(value));
                          },
                        ),
                        const Divider(),
                        SwitchListTile(
                          key: const Key('settings_auto_delete_switch'),
                          title: Text(l10n.downloadsAutoDeleteTitle),
                          subtitle: Text(l10n.downloadsAutoDeleteSubtitle),
                          value: downloadController!.autoDeleteFinished,
                          onChanged: (value) {
                            unawaited(
                              downloadController!.setAutoDeleteFinished(value),
                            );
                          },
                        ),
                        const Divider(),
                        ListTile(
                          key: const Key('settings_downloads_storage_tile'),
                          leading: const Icon(Icons.folder_outlined),
                          title: Text(l10n.settingsDownloadsStorageTitle),
                          trailing: Text(
                            formatBytes(downloadController!.totalBytesUsed),
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        if (cacheStorageService != null) const Divider(),
                      ],
                    );
                  },
                ),
              if (cacheStorageService != null)
                ListTile(
                  key: const Key('settings_clear_cache_tile'),
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(l10n.settingsClearCacheTitle),
                  subtitle: Text(
                    cacheBytes == null
                        ? l10n.settingsClearCacheSubtitle('…')
                        : l10n.settingsClearCacheSubtitle(
                            formatBytes(cacheBytes!),
                          ),
                  ),
                  trailing: TextButton(
                    key: const Key('settings_clear_cache_button'),
                    onPressed: clearingCache ? null : onClearCache,
                    child: Text(l10n.settingsClearCacheAction),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
