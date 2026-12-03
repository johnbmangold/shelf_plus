import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/integrations/presentation/cast_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Audio output route button rendered in the full player: native
/// `AVRoutePickerView` on iOS and a Google Cast device picker button on
/// Android.
class OutputRouteButton extends StatelessWidget {
  /// Creates an [OutputRouteButton].
  const new({required this.castController, super.key});

  /// Shared Cast controller.
  final CastController castController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return Semantics(
        button: true,
        label: l10n.playerAirPlayTooltip,
        child: const SizedBox(
          key: Key('player_airplay_button'),
          width: 40,
          height: 40,
          child: UiKitView(
            viewType: 'com.shcworks.shelfplus/airplay_route_picker',
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: castController,
      builder: (context, _) {
        final connected = castController.isConnected;
        return IconButton(
          key: const Key('player_cast_button'),
          tooltip: l10n.playerCastTooltip,
          onPressed: () => unawaited(castController.showDevicePicker()),
          icon: Icon(
            connected ? Icons.cast_connected_rounded : Icons.cast_rounded,
            color: connected ? Theme.of(context).colorScheme.primary : null,
          ),
        );
      },
    );
  }
}
