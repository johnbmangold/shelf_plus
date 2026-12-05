import 'dart:async';

import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';

/// In-memory [AbsSocketService] fake for testing foreground lifecycle and
/// real-time event emission without network sockets.
class FakeAbsSocketService implements AbsSocketService {
  final StreamController<AbsSocketEvent> _controller =
      StreamController<AbsSocketEvent>.broadcast();
  final StreamController<SocketConnectionState> _connectionStateController =
      StreamController<SocketConnectionState>.broadcast();
  final Set<String> _selfSessionIds = <String>{};

  SocketConnectionState _connectionState = SocketConnectionState.disconnected;

  /// Number of [connect] invocations.
  int connectCalls = 0;

  /// Number of [disconnect] invocations.
  int disconnectCalls = 0;

  @override
  Stream<AbsSocketEvent> get events => _controller.stream;

  @override
  SocketConnectionState get connectionState => _connectionState;

  @override
  Stream<SocketConnectionState> get connectionStateChanges =>
      _connectionStateController.stream;

  @override
  bool get isConnected => _connectionState == SocketConnectionState.connected;

  /// Updates [connectionState] and notifies listeners for tests.
  void setConnectionState(SocketConnectionState state) {
    if (_connectionState == state) return;
    _connectionState = state;
    if (!_connectionStateController.isClosed) {
      _connectionStateController.add(state);
    }
  }

  @override
  Future<void> connect({
    required String baseUrl,
    required String accessToken,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    connectCalls++;
    setConnectionState(SocketConnectionState.connected);
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    setConnectionState(SocketConnectionState.disconnected);
  }

  /// Pushes a synthetic [event] to listeners.
  void emit(AbsSocketEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  @override
  void registerSelfSessionId(String sessionId) {
    _selfSessionIds.add(sessionId);
  }

  @override
  void unregisterSelfSessionId(String sessionId) {
    _selfSessionIds.remove(sessionId);
  }

  @override
  void dispose() {
    unawaited(_controller.close());
    unawaited(_connectionStateController.close());
  }
}
