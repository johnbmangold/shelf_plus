import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/theme/app_theme_mode.dart';
import 'package:shelf_plus/core/theme/theme_controller.dart';

void main() {
  group('ThemeController', () {
    test('persists and restores AppThemeMode across restarts', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final controller = ThemeController(database: db);
      addTearDown(controller.dispose);
      check(controller.mode).equals(AppThemeMode.system);

      controller.setMode(AppThemeMode.amoled);
      check(controller.mode).equals(AppThemeMode.amoled);
      check(controller.isAmoled).isTrue;

      await Future<void>.delayed(const Duration(milliseconds: 20));

      final reloaded = ThemeController(database: db);
      addTearDown(reloaded.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      check(reloaded.mode).equals(AppThemeMode.amoled);
    });
  });
}
