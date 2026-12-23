import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/network/connectivity_service.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';

/// High-level connection status between the app and the active Audiobookshelf
/// server.
enum ServerConnectionStatus {
  /// Actively connected to the Audiobookshelf server.
  connected,

  /// Attempting to establish a connection to the server.
  connecting,

  /// Not connected to the server (offline or server unreachable).
  disconnected,
}

/// Reactive controller combining Socket.IO connection state, device network
/// connectivity, and authentication session into a single
/// [ServerConnectionStatus].
class ServerConnectionController extends ChangeNotifier {
  /// Creates a [ServerConnectionController].
  new({
    required this._socketService,
    required this._connectivityService,
    required this._authController,
    required this._credentialsStore,
  }) {
    _status = _computeStatus();
    _isDeviceOffline =
        _connectivityService.currentStatus == NetworkConnectionType.offline;
    _serverDisplayName = _authController.session?.displayName;

    _socketSub = _socketService.connectionStateChanges.listen((_) {
      _recompute();
    });
    _connectivitySub = _connectivityService.onStatusChanged.listen((_) {
      _recompute();
    });
    _authController.addListener(_recompute);
  }

  final AbsSocketService _socketService;
  final ConnectivityService _connectivityService;
  final AuthController _authController;
  final AuthCredentialsStore _credentialsStore;

  late final StreamSubscription<SocketConnectionState> _socketSub;
  late final StreamSubscription<NetworkConnectionType> _connectivitySub;

  late ServerConnectionStatus _status;
  late bool _isDeviceOffline;
  String? _serverDisplayName;
  bool _disposed = false;

  /// Current connection status with the active Audiobookshelf server.
  ServerConnectionStatus get status => _status;

  /// Whether the app is currently connected to the server.
  bool get isConnected => _status == ServerConnectionStatus.connected;

  /// Whether the app is currently connecting to the server.
  bool get isConnecting => _status == ServerConnectionStatus.connecting;

  /// Whether the app is currently disconnected from the server.
  bool get isDisconnected => _status == ServerConnectionStatus.disconnected;

  /// Whether the device itself currently has no network connectivity.
  bool get isDeviceOffline => _isDeviceOffline;

  /// Display name of the active Audiobookshelf server, if signed in.
  String? get serverDisplayName => _serverDisplayName;

  bool _isReconnecting = false;

  /// Manually retries connecting to the active Audiobookshelf server.
  Future<void> reconnect() async {
    if (_isReconnecting || _disposed) return;
    _isReconnecting = true;
    try {
      final networkStatus = await _connectivityService.checkStatus();
      final session = _authController.session;
      if (networkStatus == NetworkConnectionType.offline ||
          session == null ||
          session.isLocal) {
        _recompute();
        return;
      }

      final tokens = await _credentialsStore.loadActiveTokens();
      if (tokens == null || _disposed) {
        _recompute();
        return;
      }

      await _socketService.disconnect();
      if (_disposed) return;
      await _socketService.connect(
        baseUrl: session.baseUrl,
        accessToken: tokens.accessToken,
        customHeaders: session.customHeaders,
      );
      _recompute();
    } finally {
      _isReconnecting = false;
    }
  }

  ServerConnectionStatus _computeStatus() {
    final session = _authController.session;
    if (session == null) {
      return ServerConnectionStatus.disconnected;
    }
    if (session.isLocal) {
      return ServerConnectionStatus.connected;
    }
    if (_connectivityService.currentStatus == NetworkConnectionType.offline) {
      return ServerConnectionStatus.disconnected;
    }
    switch (_socketService.connectionState) {
      case SocketConnectionState.connected:
        return ServerConnectionStatus.connected;
      case SocketConnectionState.connecting:
        return ServerConnectionStatus.connecting;
      case SocketConnectionState.disconnected:
        return ServerConnectionStatus.disconnected;
    }
  }

  void _recompute() {
    if (_disposed) return;
    final nextStatus = _computeStatus();
    final nextOffline =
        _connectivityService.currentStatus == NetworkConnectionType.offline;
    final nextServerName = _authController.session?.displayName;

    if (nextStatus == _status &&
        nextOffline == _isDeviceOffline &&
        nextServerName == _serverDisplayName) {
      return;
    }

    _status = nextStatus;
    _isDeviceOffline = nextOffline;
    _serverDisplayName = nextServerName;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_socketSub.cancel());
    unawaited(_connectivitySub.cancel());
    _authController.removeListener(_recompute);
    super.dispose();
  }
}
