import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/network/server_connection_controller.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';
import 'package:shelf_plus/core/widgets/server_connection_status_bar.dart';
import 'package:shelf_plus/features/player/presentation/mini_player_bar.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Root 4-tab application shell containing the persistent mini-player bar and
/// adaptive Material 3 navigation ([NavigationBar] on compact phones,
/// [NavigationRail] on medium/expanded/large screens).
class AppShellScaffold extends StatelessWidget {
  /// Creates an [AppShellScaffold].
  const new({
    required this.navigationShell,
    required this.playerController,
    required this.serverConnectionController,
    required this.onOpenPlayer,
    this.enableNetworkImages = true,
    super.key,
  });

  /// Stateful navigation shell managed by `go_router`.
  final StatefulNavigationShell navigationShell;

  /// Shared application player controller driving the persistent mini-player.
  final PlayerController playerController;

  /// Reactive controller driving the persistent server connection status bar.
  final ServerConnectionController serverConnectionController;

  /// Callback opening the full-screen player route.
  final VoidCallback onOpenPlayer;

  /// Whether network cover fetching is enabled.
  final bool enableNetworkImages;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final useRail = AdaptiveLayout.useNavigationRail(context);
    final extendedRail = AdaptiveLayout.useExtendedRail(context);

    void onDestinationSelected(int index) {
      navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    final contentColumn = Column(
      children: <Widget>[
        Expanded(child: navigationShell),
        ServerConnectionStatusBar(controller: serverConnectionController),
        MiniPlayerBar(
          playerController: playerController,
          onOpenPlayer: onOpenPlayer,
          enableNetworkImages: enableNetworkImages,
        ),
      ],
    );

    if (useRail) {
      final railBackground =
          Theme.of(context).navigationRailTheme.backgroundColor ??
          Theme.of(context).colorScheme.surface;
      return Scaffold(
        body: Row(
          children: <Widget>[
            ColoredBox(
              color: railBackground,
              child: SafeArea(
                right: false,
                child: NavigationRail(
                  key: const Key('app_navigation_rail'),
                  extended: extendedRail,
                  labelType: extendedRail
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: onDestinationSelected,
                  destinations: <NavigationRailDestination>[
                    NavigationRailDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home),
                      label: Text(l10n.navHome),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.library_books_outlined),
                      selectedIcon: const Icon(Icons.library_books),
                      label: Text(l10n.navLibrary),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.download_outlined),
                      selectedIcon: const Icon(Icons.download),
                      label: Text(l10n.navDownloads),
                    ),
                    NavigationRailDestination(
                      icon: const Icon(Icons.settings_outlined),
                      selectedIcon: const Icon(Icons.settings),
                      label: Text(l10n.navSettings),
                    ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(child: contentColumn),
          ],
        ),
      );
    }

    return Scaffold(
      body: contentColumn,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.library_books_outlined),
            selectedIcon: const Icon(Icons.library_books),
            label: l10n.navLibrary,
          ),
          NavigationDestination(
            icon: const Icon(Icons.download_outlined),
            selectedIcon: const Icon(Icons.download),
            label: l10n.navDownloads,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}
