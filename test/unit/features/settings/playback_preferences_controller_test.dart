import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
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

      await controller.setSkipBackwardSeconds(10);
      await controller.setSkipForwardSeconds(45);
      await controller.setSmartRewindEnabled(false);
      await controller.setSmartRewindSensitivity(
        SmartRewindSensitivity.aggressive,
      );
      await controller.setDefaultPlaybackSpeed(1.37); // rounds to 1.35
      await controller.setRememberSpeedPerBook(false);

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
  });
}
