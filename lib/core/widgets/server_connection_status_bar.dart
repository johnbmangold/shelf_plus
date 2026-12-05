import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/network/server_connection_controller.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Persistent compact banner displaying live Audiobookshelf server connection
/// status (connected, connecting, or disconnected/offline) with a retry action
/// when disconnected.
class ServerConnectionStatusBar extends StatelessWidget {
  /// Creates a [ServerConnectionStatusBar].
  const new({required this.controller, super.key});

  /// Reactive controller supplying the current server connection state.
  final ServerConnectionController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.shelfTokens;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final status = controller.status;
        final isDark = theme.brightness == Brightness.dark;

        final Color backgroundColor;
        final Color foregroundColor;
        final Widget leading;
        final String label;
        final bool showRetry;

        switch (status) {
          case ServerConnectionStatus.connected:
            backgroundColor = scheme.surfaceContainerLow;
            foregroundColor = scheme.onSurface;
            final dotColor = isDark
                ? const Color(0xFF66BB6A)
                : const Color(0xFF2E7D32);
            leading = Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            );
            final serverName = controller.serverDisplayName;
            label = serverName != null && serverName.isNotEmpty
                ? l10n.serverStatusConnectedTo(serverName)
                : l10n.serverStatusConnected;
            showRetry = false;
          case ServerConnectionStatus.connecting:
            backgroundColor = scheme.secondaryContainer;
            foregroundColor = scheme.onSecondaryContainer;
            leading = SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foregroundColor,
              ),
            );
            label = l10n.serverStatusConnecting;
            showRetry = false;
          case ServerConnectionStatus.disconnected:
            backgroundColor = scheme.errorContainer;
            foregroundColor = scheme.onErrorContainer;
            leading = Icon(
              Icons.cloud_off_outlined,
              size: 16,
              color: foregroundColor,
            );
            label = controller.isDeviceOffline
                ? l10n.serverStatusOffline
                : l10n.serverStatusDisconnected;
            showRetry = true;
        }

        return Semantics(
          liveRegion: true,
          child: DecoratedBox(
            key: const Key('server_connection_status_bar'),
            decoration: BoxDecoration(
              color: backgroundColor,
              border: Border(top: BorderSide(color: tokens.hairlineBorder)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: showRetry ? 0 : 6,
              ),
              child: Row(
                children: <Widget>[
                  leading,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: foregroundColor,
                      ),
                    ),
                  ),
                  if (showRetry)
                    TextButton(
                      key: const Key('server_connection_retry_button'),
                      style: TextButton.styleFrom(
                        foregroundColor: foregroundColor,
                      ),
                      onPressed: () => unawaited(controller.reconnect()),
                      child: Text(l10n.serverStatusRetry),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
