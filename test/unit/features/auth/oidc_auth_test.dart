import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/domain/oidc_auth_launcher.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/auth/presentation/server_setup_view_model.dart';

import '../../../fakes/in_memory_secure_storage_service.dart';

class _FakeOidcLauncher implements OidcAuthLauncher {
  new(this._handler);

  final Future<Uri> Function(Uri authUrl, String scheme) _handler;

  @override
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackUrlScheme,
  }) => _handler(authorizationUrl, callbackUrlScheme);
}

void main() {
  group('OIDC / SSO PKCE flow', () {
    late HttpServer server;
    late String baseUrl;
    late AppDatabase db;
    late AuthCredentialsStore store;
    late AbsApiClient apiClient;
    String? lastCookieHeader;
    String? lastCodeVerifier;

    setUp(() async {
      lastCookieHeader = null;
      lastCodeVerifier = null;
      db = AppDatabase.inMemory();
      store = AuthCredentialsStore(
        database: db,
        secureStorage: InMemorySecureStorageService(),
      );
      apiClient = AbsApiClient.create(
        loadBaseUrl: store.loadActiveBaseUrl,
        loadTokens: store.loadActiveTokens,
        saveTokens: store.saveActiveTokens,
        loadCustomHeaders: store.loadActiveCustomHeaders,
        onSessionExpired: () async {},
        logger: AppLogger(),
      );

      server = await shelf_io.serve(
        (request) {
          final path = '/${request.url.path}';
          if (path == '/ping') {
            return Response.ok(
              jsonEncode(<String, Object?>{'success': true}),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (path == '/status') {
            return Response.ok(
              jsonEncode(<String, Object?>{
                'isInit': true,
                'serverVersion': '2.26.0',
                'authMethods': <String>['local', 'openid'],
                'authFormData': <String, Object?>{
                  'authOpenIDButtonText': 'Login with Authentik',
                  'authOpenIDAutoLaunch': true,
                },
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (path == '/auth/openid') {
            final state = request.url.queryParameters['state'] ?? '';
            return Response.found(
              'https://idp.example.com/authorize?state=$state',
              headers: <String, String>{
                HttpHeaders.setCookieHeader:
                    'abs_oidc=session-123; Path=/; HttpOnly',
              },
            );
          }
          if (path == '/auth/openid/callback') {
            lastCookieHeader = request.headers[HttpHeaders.cookieHeader];
            lastCodeVerifier = request.url.queryParameters['code_verifier'];
            return Response.ok(
              jsonEncode(<String, Object?>{
                'user': <String, Object?>{
                  'id': 'oidc-u1',
                  'username': 'sso_user',
                  'type': 'user',
                  'accessToken': 'oidc_access_1',
                  'refreshToken': 'oidc_refresh_1',
                },
                'userDefaultLibraryId': 'lib-1',
                'serverSettings': <String, Object?>{'version': '2.26.0'},
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          return Response.notFound('not found');
        },
        InternetAddress.loopbackIPv4,
        0,
      );
      baseUrl = 'http://127.0.0.1:${server.port}';
    });

    tearDown(() async {
      await server.close(force: true);
      await db.close();
    });

    test('probes OIDC metadata and completes PKCE login with cookie', () async {
      final probe = await apiClient.probeServer(baseUrl: baseUrl);
      check(probe.supportsOidc).equals(true);
      check(probe.oidcButtonText).equals('Login with Authentik');
      check(probe.oidcAutoLaunch).equals(true);

      final repo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: store,
        logger: AppLogger(),
        oidcLauncher: _FakeOidcLauncher((authUrl, scheme) async {
          check(scheme).equals('shelfplus');
          final state = authUrl.queryParameters['state']!;
          return Uri.parse('shelfplus://oauth?code=auth-code-99&state=$state');
        }),
      );

      final session = await repo.loginWithOidc(serverUrl: baseUrl);
      check(session.username).equals('sso_user');
      check(session.supportsRefreshTokens).equals(true);
      check(lastCookieHeader).equals('abs_oidc=session-123');
      check(lastCodeVerifier).isNotNull();
    });

    test('rejects state mismatch, missing code, and IdP error', () async {
      final mismatchRepo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: store,
        logger: AppLogger(),
        oidcLauncher: _FakeOidcLauncher(
          (authUrl, _) async =>
              Uri.parse('shelfplus://oauth?code=abc&state=wrong-state'),
        ),
      );
      await check(mismatchRepo.loginWithOidc(serverUrl: baseUrl))
          .throws<AbsApiException>();

      final errorRepo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: store,
        logger: AppLogger(),
        oidcLauncher: _FakeOidcLauncher(
          (authUrl, _) async => Uri.parse(
            'shelfplus://oauth?error=access_denied&error_description=Denied',
          ),
        ),
      );
      await check(errorRepo.loginWithOidc(serverUrl: baseUrl))
          .throws<AbsApiException>();

      final noCodeRepo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: store,
        logger: AppLogger(),
        oidcLauncher: _FakeOidcLauncher((authUrl, _) async {
          final state = authUrl.queryParameters['state']!;
          return Uri.parse('shelfplus://oauth?state=$state');
        }),
      );
      await check(noCodeRepo.loginWithOidc(serverUrl: baseUrl))
          .throws<AbsApiException>();
    });

    test('ServerSetupViewModel ignores PlatformException CANCELED', () async {
      final repo = AuthRepositoryImpl(
        apiClient: apiClient,
        database: db,
        credentialsStore: store,
        logger: AppLogger(),
        oidcLauncher: _FakeOidcLauncher(
          (authUrl, _) async =>
              throw PlatformException(code: 'CANCELED', message: 'User closed'),
        ),
      );
      final authController = AuthController(authRepository: repo);
      final vm = ServerSetupViewModel(
        authRepository: repo,
        authController: authController,
      )..updateServerUrl(baseUrl);

      final ok = await vm.signInWithOidc();
      check(ok).equals(false);
      check(vm.error).equals(null);

      vm.dispose();
      authController.dispose();
    });
  });
}
