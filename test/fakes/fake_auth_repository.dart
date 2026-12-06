import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/features/auth/domain/auth_repository.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';

/// Configurable in-memory [AuthRepository] fake for ViewModel and widget tests.
class FakeAuthRepository implements AuthRepository {
  /// Creates a [FakeAuthRepository].
  new({this.activeSession, List<ServerSession>? savedSessions})
    : savedSessions = List<ServerSession>.from(
        savedSessions ?? <ServerSession>[?activeSession],
      );

  /// Currently stored session returned by [loadActiveSession].
  ServerSession? activeSession;

  /// All saved sessions managed by this fake.
  final List<ServerSession> savedSessions;

  /// Optional probe result returned by [probeServer].
  ServerProbeResult? probeResult;

  /// Optional exception thrown by [probeServer].
  AbsApiException? probeError;

  /// Optional exception thrown by [login].
  AbsApiException? loginError;

  /// Count of [logout] invocations.
  int logoutCalls = 0;

  @override
  Future<ServerProbeResult> probeServer({
    required String serverUrl,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    if (probeError != null) throw probeError!;
    return probeResult ??
        ServerProbeResult(
          normalizedBaseUrl: serverUrl.trim(),
          isInitialized: true,
          serverVersion: '2.26.0',
          authMethods: const <String>['local'],
        );
  }

  @override
  Future<ServerSession> login({
    required String serverUrl,
    required String username,
    required String password,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    if (loginError != null) throw loginError!;
    final session = ServerSession(
      serverId: 'fake-server-1',
      baseUrl: serverUrl.trim(),
      displayName: 'Fake ABS Server',
      userId: 'user-1',
      username: username,
      supportsRefreshTokens: true,
      serverVersion: '2.26.0',
      customHeaders: customHeaders,
    );
    activeSession = session;
    savedSessions
      ..removeWhere((s) => s.serverId == session.serverId)
      ..insert(0, session);
    return session;
  }

  @override
  Future<ServerSession> loginWithOidc({
    required String serverUrl,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    if (loginError != null) throw loginError!;
    final session = ServerSession(
      serverId: 'fake-oidc-server-1',
      baseUrl: serverUrl.trim(),
      displayName: 'Fake OIDC ABS Server',
      userId: 'oidc-user-1',
      username: 'oidc-reader',
      supportsRefreshTokens: true,
      serverVersion: '2.26.0',
      customHeaders: customHeaders,
    );
    activeSession = session;
    savedSessions
      ..removeWhere((s) => s.serverId == session.serverId)
      ..insert(0, session);
    return session;
  }

  @override
  Future<ServerSession> activateLocalMode({
    String displayName = 'On This Device',
  }) async {
    final local = ServerSession(
      serverId: ServerSession.localServerId,
      baseUrl: ServerSession.localBaseUrl,
      displayName: displayName,
      userId: 'local',
      username: 'local',
      supportsRefreshTokens: false,
      isLocal: true,
    );
    activeSession = local;
    return local;
  }

  @override
  Future<ServerSession?> loadActiveSession() async => activeSession;

  @override
  Future<List<ServerSession>> listSavedSessions() async =>
      List<ServerSession>.unmodifiable(savedSessions);

  @override
  Future<ServerSession?> switchServer(String serverId) async {
    for (final s in savedSessions) {
      if (s.serverId == serverId) {
        activeSession = s;
        savedSessions
          ..remove(s)
          ..insert(0, s);
        return s;
      }
    }
    return null;
  }

  @override
  Future<void> removeServer(String serverId) async {
    savedSessions.removeWhere((s) => s.serverId == serverId);
    if (activeSession?.serverId == serverId) {
      activeSession = null;
    }
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    if (activeSession != null) {
      savedSessions.removeWhere((s) => s.serverId == activeSession!.serverId);
    }
    activeSession = null;
  }
}
