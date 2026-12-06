import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/core/network/abs_url_builder.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/storage/secure_storage_service.dart';
import 'package:shelf_plus/features/auth/data/web_auth_oidc_launcher.dart';
import 'package:shelf_plus/features/auth/domain/auth_repository.dart';
import 'package:shelf_plus/features/auth/domain/oidc_auth_launcher.dart';
import 'package:shelf_plus/features/auth/domain/oidc_pkce.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:uuid/uuid.dart';

/// Persists server metadata in Drift and tokens/custom headers in
/// [SecureStorageService].
class AuthCredentialsStore {
  /// Creates an [AuthCredentialsStore].
  const new({required this._database, required this._secureStorage});

  final AppDatabase _database;
  final SecureStorageService _secureStorage;

  static String _accessTokenKey(String serverId) =>
      'server_${serverId}_access_token';
  static String _refreshTokenKey(String serverId) =>
      'server_${serverId}_refresh_token';
  static String _customHeadersKey(String serverId) =>
      'server_${serverId}_custom_headers';

  /// Returns the normalized base URL of the active server, if any.
  Future<String?> loadActiveBaseUrl() async {
    final active = await _database.getActiveServer();
    return active?.baseUrl;
  }

  /// Loads stored [AuthTokens] for the active server, or `null`.
  Future<AuthTokens?> loadActiveTokens() async {
    final active = await _database.getActiveServer();
    if (active == null) return null;
    return await loadTokensForServer(active.id);
  }

  /// Loads stored [AuthTokens] for [serverId], or `null`.
  Future<AuthTokens?> loadTokensForServer(String serverId) async {
    final accessToken = await _secureStorage.read(_accessTokenKey(serverId));
    if (accessToken == null || accessToken.isEmpty) return null;
    final refreshToken = await _secureStorage.read(_refreshTokenKey(serverId));
    return AuthTokens(accessToken: accessToken, refreshToken: refreshToken);
  }

  /// Saves refreshed [tokens] for the currently active server.
  Future<void> saveActiveTokens(AuthTokens tokens) async {
    final active = await _database.getActiveServer();
    if (active == null) return;
    await saveTokensForServer(active.id, tokens);
  }

  /// Saves [tokens] for [serverId].
  Future<void> saveTokensForServer(String serverId, AuthTokens tokens) async {
    await _secureStorage.write(_accessTokenKey(serverId), tokens.accessToken);
    if (tokens.refreshToken != null && tokens.refreshToken!.isNotEmpty) {
      await _secureStorage.write(
        _refreshTokenKey(serverId),
        tokens.refreshToken!,
      );
    } else {
      await _secureStorage.delete(_refreshTokenKey(serverId));
    }
  }

  /// Loads encrypted custom HTTP headers for the active server.
  Future<Map<String, String>> loadActiveCustomHeaders() async {
    final active = await _database.getActiveServer();
    if (active == null) return const <String, String>{};
    return await loadCustomHeadersForServer(active.id);
  }

  /// Loads encrypted custom HTTP headers for [serverId].
  Future<Map<String, String>> loadCustomHeadersForServer(
    String serverId,
  ) async {
    final raw = await _secureStorage.read(_customHeadersKey(serverId));
    if (raw == null || raw.isEmpty) return const <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const <String, String>{};
      return decoded.map(
        (key, value) => MapEntry<String, String>(key, value.toString()),
      );
    } on FormatException {
      return const <String, String>{};
    }
  }

  /// Saves encrypted [headers] for [serverId].
  Future<void> saveCustomHeadersForServer(
    String serverId,
    Map<String, String> headers,
  ) async {
    if (headers.isEmpty) {
      await _secureStorage.delete(_customHeadersKey(serverId));
      return;
    }
    await _secureStorage.write(
      _customHeadersKey(serverId),
      jsonEncode(headers),
    );
  }

  /// Loads combined `Authorization` + custom headers for authenticated media
  /// requests (such as cover art fetches).
  Future<Map<String, String>> loadActiveRequestHeaders() async {
    final active = await _database.getActiveServer();
    if (active == null) return const <String, String>{};
    final customHeaders = await loadCustomHeadersForServer(active.id);
    final tokens = await loadTokensForServer(active.id);
    return <String, String>{
      ...customHeaders,
      if (tokens != null && tokens.accessToken.isNotEmpty)
        'Authorization': 'Bearer ${tokens.accessToken}',
    };
  }

  /// Deletes tokens and custom headers for [serverId].
  Future<void> clearSecretsForServer(String serverId) async {
    await _secureStorage.delete(_accessTokenKey(serverId));
    await _secureStorage.delete(_refreshTokenKey(serverId));
    await _secureStorage.delete(_customHeadersKey(serverId));
  }
}

/// Production implementation of [AuthRepository].
class AuthRepositoryImpl implements AuthRepository {
  /// Creates an [AuthRepositoryImpl].
  const new({
    required this._apiClient,
    required this._database,
    required this._credentialsStore,
    required this._logger,
    OidcAuthLauncher? oidcLauncher,
    this._uuid = const Uuid(),
  }) : _oidcLauncher = oidcLauncher ?? const WebAuthOidcLauncher();

  /// Default OIDC mobile callback URI registered in AndroidManifest/Info.plist.
  static const String oidcRedirectUri = 'shelfplus://oauth';

  /// Custom URL scheme for OIDC mobile callback.
  static const String oidcCallbackScheme = 'shelfplus';

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final AuthCredentialsStore _credentialsStore;
  final AppLogger _logger;
  final OidcAuthLauncher _oidcLauncher;
  final Uuid _uuid;

  @override
  Future<ServerProbeResult> probeServer({
    required String serverUrl,
    Map<String, String> customHeaders = const <String, String>{},
  }) {
    _logger.info('Probing Audiobookshelf server', scope: 'auth');
    return _apiClient.probeServer(
      baseUrl: serverUrl,
      customHeaders: customHeaders,
    );
  }

  @override
  Future<ServerSession> login({
    required String serverUrl,
    required String username,
    required String password,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalizedUrl = AbsUrlBuilder.normalizeBaseUrl(serverUrl);
    final sanitizedHeaders = _sanitizeHeaders(customHeaders);

    _logger.info('Signing in to $normalizedUrl as $username', scope: 'auth');
    final response = await _apiClient.login(
      baseUrl: normalizedUrl,
      username: username,
      password: password,
      customHeaders: sanitizedHeaders,
    );

    return await _persistLoginResponse(
      normalizedUrl: normalizedUrl,
      sanitizedHeaders: sanitizedHeaders,
      response: response,
    );
  }

  @override
  Future<ServerSession> loginWithOidc({
    required String serverUrl,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalizedUrl = AbsUrlBuilder.normalizeBaseUrl(serverUrl);
    final sanitizedHeaders = _sanitizeHeaders(customHeaders);
    final pkce = OidcPkcePair.generate();

    _logger.info('Starting OIDC login for $normalizedUrl', scope: 'auth');
    final startResult = await _apiClient.startOidcAuthorization(
      baseUrl: normalizedUrl,
      codeChallenge: pkce.codeChallenge,
      state: pkce.state,
      redirectUri: oidcRedirectUri,
      customHeaders: sanitizedHeaders,
    );

    final callbackUri = await _oidcLauncher.authenticate(
      authorizationUrl: startResult.authorizationUrl,
      callbackUrlScheme: oidcCallbackScheme,
    );

    final error = callbackUri.queryParameters['error'];
    if (error != null && error.isNotEmpty) {
      throw AbsApiException(
        kind: AbsApiErrorKind.invalidCredentials,
        message: callbackUri.queryParameters['error_description'] ?? error,
      );
    }

    final returnedState = callbackUri.queryParameters['state'];
    if (returnedState != pkce.state) {
      throw const AbsApiException(
        kind: AbsApiErrorKind.invalidServerResponse,
        message: 'OIDC state mismatch; please try signing in again.',
      );
    }

    final code = callbackUri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw const AbsApiException(
        kind: AbsApiErrorKind.invalidServerResponse,
        message: 'OIDC callback did not include an authorization code.',
      );
    }

    final response = await _apiClient.exchangeOidcCallback(
      baseUrl: normalizedUrl,
      code: code,
      state: pkce.state,
      codeVerifier: pkce.codeVerifier,
      sessionCookie: startResult.sessionCookie,
      customHeaders: sanitizedHeaders,
    );

    return await _persistLoginResponse(
      normalizedUrl: normalizedUrl,
      sanitizedHeaders: sanitizedHeaders,
      response: response,
    );
  }

  Future<ServerSession> _persistLoginResponse({
    required String normalizedUrl,
    required Map<String, String> sanitizedHeaders,
    required AbsLoginResponse response,
  }) async {
    final existing = await _database.findServerByUrlAndUser(
      normalizedUrl,
      response.userId,
    );
    final serverId = existing?.id ?? _uuid.v4();
    final displayName = AbsUrlBuilder.displayHost(normalizedUrl);

    await _credentialsStore.saveTokensForServer(serverId, response.tokens);
    await _credentialsStore.saveCustomHeadersForServer(
      serverId,
      sanitizedHeaders,
    );

    await _database.saveActiveServer(
      ServerProfilesCompanion.insert(
        id: serverId,
        baseUrl: normalizedUrl,
        displayName: displayName,
        serverVersion: Value(response.serverVersion),
        userId: response.userId,
        username: response.username,
        userType: Value(response.userType),
        defaultLibraryId: Value(response.defaultLibraryId),
        supportsRefreshTokens: Value(response.supportsRefreshTokens),
        isActive: const Value(true),
        lastConnectedAt: DateTime.now().toUtc(),
      ),
    );

    _logger.info(
      'Signed in to $displayName (refreshTokens: '
      '${response.supportsRefreshTokens})',
      scope: 'auth',
    );

    return ServerSession(
      serverId: serverId,
      baseUrl: normalizedUrl,
      displayName: displayName,
      userId: response.userId,
      username: response.username,
      supportsRefreshTokens: response.supportsRefreshTokens,
      serverVersion: response.serverVersion,
      userType: response.userType,
      defaultLibraryId: response.defaultLibraryId,
      customHeaders: sanitizedHeaders,
    );
  }

  @override
  Future<ServerSession> activateLocalMode({
    String displayName = 'On This Device',
  }) async {
    await _database.saveActiveServer(
      ServerProfilesCompanion.insert(
        id: ServerSession.localServerId,
        baseUrl: ServerSession.localBaseUrl,
        displayName: displayName,
        userId: 'local',
        username: 'local',
        isLocal: const Value(true),
        isActive: const Value(true),
        lastConnectedAt: DateTime.now().toUtc(),
      ),
    );
    _logger.info('Activated standalone local device mode', scope: 'auth');
    return ServerSession(
      serverId: ServerSession.localServerId,
      baseUrl: ServerSession.localBaseUrl,
      displayName: displayName,
      userId: 'local',
      username: 'local',
      supportsRefreshTokens: false,
      isLocal: true,
    );
  }

  @override
  Future<ServerSession?> loadActiveSession() async {
    final active = await _database.getActiveServer();
    if (active == null) return null;
    if (active.isLocal) {
      return await _profileToSession(active);
    }

    final tokens = await _credentialsStore.loadTokensForServer(active.id);
    if (tokens == null) {
      _logger.warning(
        'Active server found in database without stored tokens; clearing',
        scope: 'auth',
      );
      await _database.clearActiveServer();
      return null;
    }

    return await _profileToSession(active);
  }

  @override
  Future<List<ServerSession>> listSavedSessions() async {
    final profiles = await _database.getAllServers();
    final sessions = <ServerSession>[];
    for (final profile in profiles) {
      if (!profile.isLocal) {
        final tokens = await _credentialsStore.loadTokensForServer(profile.id);
        if (tokens == null) continue;
      }
      sessions.add(await _profileToSession(profile));
    }
    return sessions;
  }

  @override
  Future<ServerSession?> switchServer(String serverId) async {
    final profiles = await _database.getAllServers();
    final isLocalTarget = profiles.any((p) => p.id == serverId && p.isLocal);
    if (!isLocalTarget) {
      final tokens = await _credentialsStore.loadTokensForServer(serverId);
      if (tokens == null) return null;
    }
    final updated = await _database.setActiveServerById(serverId);
    if (updated == null) return null;
    _logger.info(
      'Switched active server to ${updated.displayName} (${updated.username})',
      scope: 'auth',
    );
    return await _profileToSession(updated);
  }

  @override
  Future<void> removeServer(String serverId) async {
    final profiles = await _database.getAllServers();
    ServerProfile? target;
    for (final p in profiles) {
      if (p.id == serverId) {
        target = p;
        break;
      }
    }
    if (target != null && !target.isLocal) {
      final tokens = await _credentialsStore.loadTokensForServer(target.id);
      final headers = await _credentialsStore.loadCustomHeadersForServer(
        target.id,
      );
      try {
        await _apiClient.logout(
          baseUrl: target.baseUrl,
          refreshToken: tokens?.refreshToken,
          customHeaders: headers,
        );
      } on Object catch (err) {
        _logger.fine(
          'Ignoring logout error while removing ${target.displayName}: $err',
          scope: 'auth',
        );
      }
    }
    await _credentialsStore.clearSecretsForServer(serverId);
    await _database.deleteServer(serverId);
  }

  Future<ServerSession> _profileToSession(ServerProfile profile) async {
    final headers = await _credentialsStore.loadCustomHeadersForServer(
      profile.id,
    );
    return ServerSession(
      serverId: profile.id,
      baseUrl: profile.baseUrl,
      displayName: profile.displayName,
      userId: profile.userId,
      username: profile.username,
      supportsRefreshTokens: profile.supportsRefreshTokens,
      serverVersion: profile.serverVersion,
      userType: profile.userType,
      defaultLibraryId: profile.defaultLibraryId,
      customHeaders: headers,
      isLocal: profile.isLocal,
    );
  }

  @override
  Future<void> logout() async {
    final active = await _database.getActiveServer();
    if (active != null) {
      if (!active.isLocal) {
        final tokens = await _credentialsStore.loadTokensForServer(active.id);
        final headers = await _credentialsStore.loadCustomHeadersForServer(
          active.id,
        );
        await _apiClient.logout(
          baseUrl: active.baseUrl,
          refreshToken: tokens?.refreshToken,
          customHeaders: headers,
        );
        await _credentialsStore.clearSecretsForServer(active.id);
      }
      await _database.clearActiveServer();
      _logger.info('Signed out from ${active.displayName}', scope: 'auth');
    }
  }

  Map<String, String> _sanitizeHeaders(Map<String, String> raw) {
    final sanitized = <String, String>{};
    for (final entry in raw.entries) {
      final key = entry.key.trim();
      final value = entry.value.trim();
      if (key.isEmpty || value.isEmpty) continue;
      sanitized[key] = value;
    }
    return Map<String, String>.unmodifiable(sanitized);
  }
}
