import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';

void main() {
  group('Multi-Server AppDatabase & AuthRepositoryImpl', () {
    late AppDatabase db;
    late AuthCredentialsStore credentialsStore;
    late AuthRepositoryImpl repo;

    setUp(() {
      db = AppDatabase.inMemory();
      credentialsStore = AuthCredentialsStore(
        database: db,
        secureStorage: InMemorySecureStorageService(),
      );
      final logger = AppLogger(level: Level.FINE, forwardToDeveloperLog: false);
      final apiClient = AbsApiClient.create(
        loadBaseUrl: credentialsStore.loadActiveBaseUrl,
        loadTokens: credentialsStore.loadActiveTokens,
        saveTokens: credentialsStore.saveActiveTokens,
        loadCustomHeaders: credentialsStore.loadActiveCustomHeaders,
        onSessionExpired: () async {},
        logger: logger,
      );
      repo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: credentialsStore,
        logger: logger,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('supports multiple accounts on the same URL and switching', () async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-1',
          baseUrl: 'https://abs.example',
          displayName: 'abs.example',
          username: 'alice',
          userId: 'u-alice',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: DateTime.utc(2026, 6),
        ),
      );
      await credentialsStore.saveTokensForServer(
        'srv-1',
        const AuthTokens(accessToken: 'tok-alice', refreshToken: 'ref-alice'),
      );

      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 'srv-2',
          baseUrl: 'https://abs.example',
          displayName: 'abs.example',
          username: 'bob',
          userId: 'u-bob',
          supportsRefreshTokens: const Value<bool>(true),
          isActive: const Value<bool>(true),
          lastConnectedAt: DateTime.utc(2026, 6, 2),
        ),
      );
      await credentialsStore.saveTokensForServer(
        'srv-2',
        const AuthTokens(accessToken: 'tok-bob', refreshToken: 'ref-bob'),
      );

      final all = await db.getAllServers();
      check(all.length).equals(2);
      check(all.first.id).equals('srv-2');

      final foundAlice = await db.findServerByUrlAndUser(
        'https://abs.example',
        'u-alice',
      );
      check(foundAlice?.id).equals('srv-1');

      final saved = await repo.listSavedSessions();
      check(saved.length).equals(2);
      check(saved.first.username).equals('bob');

      final switched = await repo.switchServer('srv-1');
      check(switched?.username).equals('alice');
      check((await db.getActiveServer())?.id).equals('srv-1');

      await repo.removeServer('srv-2');
      check((await repo.listSavedSessions()).length).equals(1);
      check(await credentialsStore.loadTokensForServer('srv-2')).isNull;
    });
  });

  group('AuthController multi-server', () {
    test(
      'switches servers and falls back when removing active server',
      () async {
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
        final fakeRepo = FakeAuthRepository(
          activeSession: s1,
          savedSessions: <ServerSession>[s1, s2],
        );
        final controller = AuthController(authRepository: fakeRepo);
        addTearDown(controller.dispose);

        await controller.initialize();
        check(controller.session?.serverId).equals('srv-1');
        check(controller.savedSessions.length).equals(2);

        check(await controller.switchServer('srv-2')).isTrue;
        check(controller.session?.serverId).equals('srv-2');

        // Removing active server falls back to remaining saved server.
        await controller.removeServer('srv-2');
        check(controller.isAuthenticated).isTrue;
        check(controller.session?.serverId).equals('srv-1');
        check(controller.savedSessions.length).equals(1);

        // Removing last server transitions to unauthenticated.
        await controller.removeServer('srv-1');
        check(controller.isAuthenticated).isFalse;
        check(controller.session).isNull;
      },
    );
  });
}
