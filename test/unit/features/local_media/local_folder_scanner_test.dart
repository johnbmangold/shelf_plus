import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/local_media/data/local_folder_scanner.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/fake_download_transport.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';

void main() {
  test('LocalFolderScanner discovers .m4b and .mp3 folders, indexes FTS5, '
      'and prunes deleted files', () async {
    final tempDir = Directory.systemTemp.createTempSync('shelf_plus_scan_');
    final coversDir = Directory.systemTemp.createTempSync('shelf_plus_cov_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      if (coversDir.existsSync()) coversDir.deleteSync(recursive: true);
    });

    // Standalone .m4b file
    final m4bFile = File(
      '${tempDir.path}${Platform.pathSeparator}Standalone Book.m4b',
    )..writeAsBytesSync(const <int>[0, 0, 0, 8, 102, 116, 121, 112]);

    // Multi-track .mp3 folder with cover.jpg
    final mp3Dir = Directory(
      '${tempDir.path}${Platform.pathSeparator}Multi Track Book',
    )..createSync();
    File('${mp3Dir.path}${Platform.pathSeparator}01_part1.mp3')
        .writeAsBytesSync(List<int>.filled(32000, 0));
    File('${mp3Dir.path}${Platform.pathSeparator}02_part2.mp3')
        .writeAsBytesSync(List<int>.filled(32000, 0));
    final coverFile = File('${mp3Dir.path}${Platform.pathSeparator}cover.jpg')
      ..writeAsBytesSync(const <int>[0xFF, 0xD8, 0xFF]);

    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    await db.upsertLocalImportFolder(
      LocalImportFoldersCompanion.insert(
        id: 'folder-1',
        path: tempDir.path,
        displayName: 'Audiobooks',
      ),
    );

    final scanner = LocalFolderScanner(
      database: db,
      logger: AppLogger(),
      getCoversRoot: () async => coversDir,
    );

    final count = await scanner.scanAllFolders();
    check(count).equals(2);

    final items = await db
        .watchItemsWithProgress(ServerSession.localServerId)
        .first;
    check(items).length.equals(2);

    final multi = items.firstWhere((r) => r.item.title == 'Multi Track Book');
    check(multi.item.localCoverPath).equals(coverFile.path);
    final tracks = await db.getDownloadedTracks(
      ServerSession.localServerId,
      multi.item.id,
    );
    check(tracks).length.equals(2);

    // FTS5 search works on local books
    final search = await db.searchLibraryItemsFts(
      serverId: ServerSession.localServerId,
      query: 'Standalone',
    );
    check(search).length.equals(1);

    // Removing a file prunes it on rescan
    m4bFile.deleteSync();
    final countAfterDelete = await scanner.scanAllFolders();
    check(countAfterDelete).equals(1);
  });

  test(
    'DownloadController never deletes user-owned local files in Local Mode',
    () async {
      final userDir = Directory.systemTemp.createTempSync('shelf_plus_user_');
      final dlRoot = Directory.systemTemp.createTempSync('shelf_plus_dl_');
      addTearDown(() {
        if (userDir.existsSync()) userDir.deleteSync(recursive: true);
        if (dlRoot.existsSync()) dlRoot.deleteSync(recursive: true);
      });

      final userBook = File(
        '${userDir.path}${Platform.pathSeparator}MyBook.m4b',
      )..writeAsBytesSync(const <int>[0, 0, 0, 8, 102, 116, 121, 112]);

      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final logger = AppLogger();
      const localSession = ServerSession(
        serverId: ServerSession.localServerId,
        baseUrl: ServerSession.localBaseUrl,
        displayName: 'On This Device',
        userId: 'local',
        username: 'local',
        supportsRefreshTokens: false,
        isLocal: true,
      );
      final authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: localSession),
      );
      await authController.initialize();
      addTearDown(authController.dispose);

      final connectivity = FakeConnectivityService();
      addTearDown(connectivity.dispose);

      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => localSession.baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'none'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: logger,
      );
      final downloadController = DownloadController(
        apiClient: apiClient,
        database: db,
        authController: authController,
        connectivityService: connectivity,
        transport: FakeDownloadTransport(),
        logger: logger,
        getDownloadsRoot: () async => dlRoot,
      );
      addTearDown(downloadController.dispose);

      await db.upsertLocalImportFolder(
        LocalImportFoldersCompanion.insert(
          id: 'f1',
          path: userDir.path,
          displayName: 'User Books',
        ),
      );
      final scanner = LocalFolderScanner(
        database: db,
        logger: logger,
        getCoversRoot: () async => dlRoot,
      );
      await scanner.scanAllFolders();

      final items = await db
          .watchItemsWithProgress(ServerSession.localServerId)
          .first;
      final itemId = items.single.item.id;

      await downloadController.setAutoDeleteFinished(true);
      await downloadController.handleBookFinished(itemId);
      await downloadController.cancelAndDeleteDownload(itemId);

      // User's original file MUST remain untouched on disk.
      check(userBook.existsSync()).isTrue;
    },
  );

  test(
    'AuthRepositoryImpl supports activateLocalMode, reload, switch, and logout',
    () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final logger = AppLogger();
      final storage = InMemorySecureStorageService();
      final creds = AuthCredentialsStore(database: db, secureStorage: storage);
      final apiClient = AbsApiClient.create(
        loadBaseUrl: creds.loadActiveBaseUrl,
        loadTokens: creds.loadActiveTokens,
        saveTokens: creds.saveActiveTokens,
        loadCustomHeaders: creds.loadActiveCustomHeaders,
        onSessionExpired: () async {},
        logger: logger,
      );
      final repo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: creds,
        logger: logger,
      );

      final local = await repo.activateLocalMode();
      check(local.isLocal).isTrue;
      check(local.serverId).equals(ServerSession.localServerId);

      final reloaded = await repo.loadActiveSession();
      check(reloaded?.isLocal).equals(true);

      final saved = await repo.listSavedSessions();
      check(saved.any((s) => s.isLocal)).isTrue;

      final switched = await repo.switchServer(ServerSession.localServerId);
      check(switched?.isLocal).equals(true);

      await repo.logout();
      check(await repo.loadActiveSession()).isNull;
    },
  );
}
