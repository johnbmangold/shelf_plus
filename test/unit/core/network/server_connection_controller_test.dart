import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/core/network/server_connection_controller.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';

import '../../../fakes/fake_abs_socket_service.dart';
import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/in_memory_secure_storage_service.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('ServerConnectionController', () {
    late AppDatabase db;
    late InMemorySecureStorageService secureStorage;
    late AuthCredentialsStore credentialsStore;
    late FakeAbsSocketService socketService;
    late FakeConnectivityService connectivityService;
    late FakeAuthRepository authRepository;
    late AuthController authController;
    late ServerConnectionController controller;

    setUp(() {
      db = AppDatabase.inMemory();
      secureStorage = InMemorySecureStorageService();
      credentialsStore = AuthCredentialsStore(
        database: db,
        secureStorage: secureStorage,
      );
      socketService = FakeAbsSocketService();
      connectivityService = FakeConnectivityService();
      authRepository = FakeAuthRepository(
        activeSession: testAuthenticatedSession,
      );
      authController = AuthController(
        authRepository: authRepository,
        initialStatus: AuthStatus.authenticated,
        initialSession: testAuthenticatedSession,
      );
      controller = ServerConnectionController(
        socketService: socketService,
        connectivityService: connectivityService,
        authController: authController,
        credentialsStore: credentialsStore,
      );
    });

    tearDown(() async {
      controller.dispose();
      await connectivityService.dispose();
      socketService.dispose();
      authController.dispose();
      await db.close();
    });

    test(
      'maps socket connected, connecting, and disconnected states',
      () async {
        check(controller.status).equals(ServerConnectionStatus.disconnected);
        check(controller.isDisconnected).isTrue;
        check(controller.serverDisplayName).equals('books.example.com');

        var notifications = 0;
        controller.addListener(() => notifications++);

        socketService.setConnectionState(SocketConnectionState.connecting);
        await Future<void>.delayed(Duration.zero);
        check(controller.status).equals(ServerConnectionStatus.connecting);
        check(controller.isConnecting).isTrue;
        check(notifications).equals(1);

        socketService.setConnectionState(SocketConnectionState.connected);
        await Future<void>.delayed(Duration.zero);
        check(controller.status).equals(ServerConnectionStatus.connected);
        check(controller.isConnected).isTrue;
        check(notifications).equals(2);

        socketService.setConnectionState(SocketConnectionState.disconnected);
        await Future<void>.delayed(Duration.zero);
        check(controller.status).equals(ServerConnectionStatus.disconnected);
        check(notifications).equals(3);
      },
    );

    test(
      'overrides to disconnected when device goes offline and restores online',
      () async {
        socketService.setConnectionState(SocketConnectionState.connected);
        await Future<void>.delayed(Duration.zero);
        check(controller.isConnected).isTrue;
        check(controller.isDeviceOffline).isFalse;

        connectivityService.setStatus(NetworkConnectionType.offline);
        await Future<void>.delayed(Duration.zero);
        check(controller.isDisconnected).isTrue;
        check(controller.isDeviceOffline).isTrue;

        connectivityService.setStatus(NetworkConnectionType.wifi);
        await Future<void>.delayed(Duration.zero);
        check(controller.isConnected).isTrue;
        check(controller.isDeviceOffline).isFalse;
      },
    );

    test('reports disconnected when signed out', () async {
      socketService.setConnectionState(SocketConnectionState.connected);
      await Future<void>.delayed(Duration.zero);
      check(controller.isConnected).isTrue;

      await authController.signOut();
      check(controller.isDisconnected).isTrue;
      check(controller.serverDisplayName).isNull;
    });

    test('reconnect() checks connectivity and reconnects socket', () async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: testAuthenticatedSession.serverId,
          baseUrl: testAuthenticatedSession.baseUrl,
          displayName: testAuthenticatedSession.displayName,
          userId: testAuthenticatedSession.userId,
          username: testAuthenticatedSession.username,
          lastConnectedAt: DateTime.utc(2026),
        ),
      );
      await credentialsStore.saveActiveTokens(
        const AuthTokens(accessToken: 'tok-123'),
      );

      await controller.reconnect();
      check(socketService.disconnectCalls).equals(1);
      check(socketService.connectCalls).equals(1);
      check(controller.isConnected).isTrue;
    });
  });
}
