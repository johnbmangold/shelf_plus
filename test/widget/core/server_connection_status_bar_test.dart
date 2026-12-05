import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/widgets/server_connection_status_bar.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../fakes/fake_abs_socket_service.dart';
import '../../fakes/fake_connectivity_service.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('ServerConnectionStatusBar', () {
    testWidgets(
      'renders connected, connecting, disconnected, and offline states',
      (tester) async {
        final socket = FakeAbsSocketService();
        final connectivity = FakeConnectivityService();
        final deps = createTestDependencies(
          socketService: socket,
          connectivityService: connectivity,
        );
        addTearDown(() async {
          deps.dispose();
          await Future<void>.delayed(Duration.zero);
        });

        await tester.pumpLocalizedWidget(
          Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ServerConnectionStatusBar(
                controller: deps.serverConnectionController,
              ),
            ),
          ),
        );

        // Initial state: disconnected.
        check(find.text('Disconnected from server').evaluate().length)
            .equals(1);
        check(
          find.byKey(const Key('server_connection_retry_button')).evaluate(),
        ).isNotEmpty;

        // Device offline.
        connectivity.setStatus(NetworkConnectionType.offline);
        await tester.pumpAndSettle();
        check(find.text('Offline — disconnected from server').evaluate().length)
            .equals(1);

        // Back online, connecting.
        connectivity.setStatus(NetworkConnectionType.wifi);
        socket.setConnectionState(SocketConnectionState.connecting);
        await tester.pump();
        await tester.pump();
        check(find.text('Connecting to server…').evaluate().length).equals(1);
        check(
          find.byKey(const Key('server_connection_retry_button')).evaluate(),
        ).isEmpty;

        // Connected.
        socket.setConnectionState(SocketConnectionState.connected);
        await tester.pumpAndSettle();
        check(find.text('Connected to books.example.com').evaluate().length)
            .equals(1);
        check(
          find.byKey(const Key('server_connection_retry_button')).evaluate(),
        ).isEmpty;
      },
    );

    testWidgets('Retry button triggers reconnect and updates status bar', (
      tester,
    ) async {
      final socket = FakeAbsSocketService();
      final deps = createTestDependencies(socketService: socket);
      await deps.database.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: testAuthenticatedSession.serverId,
          baseUrl: testAuthenticatedSession.baseUrl,
          displayName: testAuthenticatedSession.displayName,
          userId: testAuthenticatedSession.userId,
          username: testAuthenticatedSession.username,
          lastConnectedAt: DateTime.utc(2026),
        ),
      );
      await deps.credentialsStore.saveActiveTokens(
        const AuthTokens(accessToken: 'retry-token'),
      );

      await tester.pumpShelfApp(dependencies: deps);

      // Initially connected after ShelfPlusApp._syncSocketLifecycle() ran.
      check(find.text('Connected to books.example.com').evaluate().length)
          .equals(1);

      // Simulate server disconnect.
      socket.setConnectionState(SocketConnectionState.disconnected);
      await tester.pumpAndSettle();
      check(find.text('Disconnected from server').evaluate().length).equals(1);

      // Tap Retry button.
      await tester.tap(find.byKey(const Key('server_connection_retry_button')));
      await tester.pumpAndSettle();

      check(find.text('Connected to books.example.com').evaluate().length)
          .equals(1);

      // Also visible on Settings tab.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      check(
        find.byKey(const Key('settings_server_connection_status')).evaluate(),
      ).isNotEmpty;
      check(find.text('Connected').evaluate().length).equals(1);
    });

    testWidgets(
      'meets tap target, contrast, and 200% text scaling guidelines across '
      'all themes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final socket = FakeAbsSocketService();
        final deps = createTestDependencies(socketService: socket);
        addTearDown(() async {
          deps.dispose();
          await Future<void>.delayed(Duration.zero);
        });

        final themes = <ThemeData>[
          AppTheme.light(useGoogleFonts: false),
          AppTheme.dark(useGoogleFonts: false),
          AppTheme.amoled(useGoogleFonts: false),
        ];

        for (final theme in themes) {
          socket.setConnectionState(SocketConnectionState.disconnected);
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                textScaler: TextScaler.linear(2),
              ),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: theme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.bottomCenter,
                    child: ServerConnectionStatusBar(
                      controller: deps.serverConnectionController,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));

          socket.setConnectionState(SocketConnectionState.connected);
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        }
      },
    );
  });
}
