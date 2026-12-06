import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/auth/presentation/login_screen.dart';
import 'package:shelf_plus/features/local_media/data/local_folder_scanner.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';
import 'package:shelf_plus/features/local_media/presentation/local_library_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_auth_repository.dart';

class _FakeDirectoryPicker implements LocalDirectoryPicker {
  new(this.path);
  final String? path;

  @override
  Future<String?> pickDirectory() async => path;
}

void main() {
  testWidgets(
    'LoginScreen local mode button activates standalone local session',
    (tester) async {
      final authRepo = FakeAuthRepository();
      final authController = AuthController(authRepository: authRepo);
      await authController.initialize();
      addTearDown(authController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LoginScreen(
            authRepository: authRepo,
            authController: authController,
            diagnosticsRoute: '/diagnostics',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final localBtn = find.byKey(const Key('login_local_mode_button'));
      await tester.ensureVisible(localBtn);
      await tester.pumpAndSettle();
      await tester.tap(localBtn);
      await tester.pumpAndSettle();

      check(authController.isAuthenticated).isTrue;
      check(authController.session?.isLocal).equals(true);
    },
  );

  test(
    'LocalLibraryController imports folder via picker and rescans',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('shelf_plus_ctrl_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final logger = AppLogger();
      final ctrl = LocalLibraryController(
        database: db,
        scanner: LocalFolderScanner(database: db, logger: logger),
        logger: logger,
        directoryPicker: _FakeDirectoryPicker(tempDir.path),
      );
      addTearDown(ctrl.dispose);

      final imported = await ctrl.pickAndImportFolder();
      check(imported).isTrue;
      final folders = await db.getLocalImportFolders();
      check(folders).length.equals(1);
      check(folders.first.path).equals(tempDir.path);
    },
  );
}
