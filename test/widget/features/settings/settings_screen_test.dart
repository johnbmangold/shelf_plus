import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';
import 'package:shelf_plus/features/player/domain/smart_rewind_policy.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('SettingsScreen', () {
    testWidgets(
      'updates playback preferences, storage policies, and clears cache',
      (tester) async {
        final deps = createTestDependencies();
        await tester.pumpShelfApp(dependencies: deps);

        // Navigate to Settings tab.
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();

        check(find.text('Playback').evaluate().length).equals(1);
        check(find.text('Storage & Downloads').evaluate().length).equals(1);

        // Select 10s skip backward and 45s skip forward.
        await tester.ensureVisible(
          find.byKey(const Key('settings_skip_backward_10')),
        );
        await tester.tap(find.byKey(const Key('settings_skip_backward_10')));
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.skipBackwardSeconds).equals(10);
        check(deps.playerController.skipBackwardSeconds).equals(10);

        await tester.ensureVisible(
          find.byKey(const Key('settings_skip_forward_45')),
        );
        await tester.tap(find.byKey(const Key('settings_skip_forward_45')));
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.skipForwardSeconds).equals(45);
        check(deps.playerController.skipForwardSeconds).equals(45);

        // Select headset skip interval action.
        await tester.ensureVisible(
          find.byKey(const Key('settings_headset_skip_action')),
        );
        await tester.tap(find.text('Skip interval'));
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.headsetSkipAction)
            .equals(HeadsetSkipAction.skipInterval);

        // Toggle remember speed per book.
        await tester.ensureVisible(
          find.byKey(const Key('settings_remember_speed_switch')),
        );
        await tester.tap(
          find.byKey(const Key('settings_remember_speed_switch')),
        );
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.rememberSpeedPerBook).isFalse;

        // Change smart rewind sensitivity to Aggressive, then toggle off.
        await tester.ensureVisible(
          find.byKey(const Key('settings_smart_rewind_sensitivity')),
        );
        await tester.tap(find.text('Aggressive'));
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.smartRewindSensitivity)
            .equals(SmartRewindSensitivity.aggressive);

        await tester.ensureVisible(
          find.byKey(const Key('settings_smart_rewind_switch')),
        );
        await tester.tap(find.byKey(const Key('settings_smart_rewind_switch')));
        await tester.pumpAndSettle();
        check(deps.playbackPreferences.smartRewindEnabled).isFalse;
        check(
          find.byKey(const Key('settings_smart_rewind_sensitivity')).evaluate(),
        ).isEmpty;

        // Toggle Wi-Fi only & auto-delete finished downloads.
        await tester.ensureVisible(
          find.byKey(const Key('settings_wifi_only_switch')),
        );
        await tester.tap(find.byKey(const Key('settings_wifi_only_switch')));
        await tester.pumpAndSettle();
        check(deps.downloadController.wifiOnly).isFalse;

        await tester.ensureVisible(
          find.byKey(const Key('settings_auto_delete_switch')),
        );
        await tester.tap(find.byKey(const Key('settings_auto_delete_switch')));
        await tester.pumpAndSettle();
        check(deps.downloadController.autoDeleteFinished).isTrue;

        // Clear temporary & cover cache.
        await tester.ensureVisible(
          find.byKey(const Key('settings_clear_cache_button')),
        );
        await tester.tap(find.byKey(const Key('settings_clear_cache_button')));
        await tester.pumpAndSettle();
        check(find.text('Cache cleared').evaluate().length).equals(1);
        check(find.text('0 B cached on device').evaluate().length).equals(1);
      },
    );

    testWidgets('switches and removes saved servers from Settings', (
      tester,
    ) async {
      const s1 = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://home.example',
        displayName: 'Home ABS',
        userId: 'u1',
        username: 'alice',
        supportsRefreshTokens: true,
      );
      const s2 = ServerSession(
        serverId: 'srv-2',
        baseUrl: 'https://work.example',
        displayName: 'Work ABS',
        userId: 'u2',
        username: 'bob',
        supportsRefreshTokens: true,
      );
      final authRepo = FakeAuthRepository(
        activeSession: s1,
        savedSessions: <ServerSession>[s1, s2],
      );
      final deps = createTestDependencies(
        authRepository: authRepo,
        initialSession: s1,
      );
      await deps.authController.initialize();
      await tester.pumpShelfApp(dependencies: deps);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      check(find.byKey(const Key('settings_add_server_tile')).evaluate().length)
          .equals(1);
      check(
        find.byKey(const Key('settings_switch_server_srv-2')).evaluate().length,
      ).equals(1);

      // Switch to Work ABS.
      await tester.tap(find.byKey(const Key('settings_switch_server_srv-2')));
      await tester.pumpAndSettle();
      check(deps.authController.session?.serverId).equals('srv-2');
      check(find.text('Switched to Work ABS').evaluate().length).equals(1);

      // Remove Home ABS via confirmation dialog.
      await tester.tap(find.byKey(const Key('settings_remove_server_srv-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_remove_server_button')));
      await tester.pumpAndSettle();
      check(deps.authController.savedSessions.length).equals(1);
    });
  });
}
