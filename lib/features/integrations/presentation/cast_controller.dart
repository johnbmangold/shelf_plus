import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/lan_media_proxy_server.dart';
import 'package:shelf_plus/features/integrations/domain/cast_service.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';

/// Coordinates Google Cast discovery, ephemeral LAN HTTP proxying for local or
/// custom-header streams, and seamless position handoff with
/// [PlayerController].
class CastController extends ChangeNotifier {
  /// Creates a [CastController].
  new({
    required this._castService,
    required this._playerController,
    LanMediaProxyServer? proxyServer,
    this._logger,
  }) : _proxyServer = proxyServer ?? LanMediaProxyServer(logger: _logger),
       _state = _castService.currentState {
    _stateSub = _castService.stateStream.listen(_handleCastState);
  }

  final CastService _castService;
  final PlayerController _playerController;
  final LanMediaProxyServer _proxyServer;
  final AppLogger? _logger;

  StreamSubscription<CastState>? _stateSub;
  CastState _state;
  double _lastRemotePositionSec = 0;
  bool _disposed = false;

  /// Latest Cast session state.
  CastState get state => _state;

  /// Whether a Cast receiver is connected.
  bool get isConnected => _state.isConnected;

  /// Whether a Cast connection is in progress.
  bool get isConnecting => _state.isConnecting;

  /// Friendly name of the connected Cast device, if any.
  String? get deviceName => _state.deviceName;

  /// Opens the native Cast device chooser/controller dialog.
  Future<void> showDevicePicker() => _castService.showDevicePicker();

  /// Toggles remote Cast play/pause when connected.
  Future<void> togglePlayPause() async {
    if (!isConnected) return;
    if (_state.isPlaying) {
      await _castService.pause();
    } else {
      await _castService.play();
    }
  }

  /// Seeks remote Cast playback to [positionSec].
  Future<void> seek(double positionSec) async {
    if (!isConnected) return;
    await _castService.seek(positionSec < 0 ? 0 : positionSec);
  }

  /// Updates remote Cast playback speed.
  Future<void> setSpeed(double speed) async {
    if (!isConnected) return;
    await _castService.setSpeed(speed);
  }

  /// Disconnects from the active Cast receiver.
  Future<void> disconnect() => _castService.disconnect();

  void _handleCastState(CastState next) {
    if (_disposed) return;
    final wasConnected = _state.isConnected;
    _state = next;
    if (next.isConnected && next.positionSec > 0) {
      _lastRemotePositionSec = next.positionSec;
    }

    if (!wasConnected && next.isConnected) {
      unawaited(_handoffActiveBookToCast());
    } else if (wasConnected && !next.isConnected) {
      unawaited(_handleDisconnect());
    }
    notifyListeners();
  }

  Future<void> _handoffActiveBookToCast() async {
    final book = _playerController.activeBook;
    final rawUri = _playerController.activeStreamUri;
    if (book == null || rawUri == null) return;

    if (_playerController.isPlaying) {
      await _playerController.pause();
    }

    final headers = _playerController.activeCoverHeaders;
    Uri? targetUri;
    if (rawUri.scheme == 'file') {
      targetUri = await _proxyServer.registerLocalFile(rawUri.toFilePath());
    } else if (headers.isNotEmpty) {
      targetUri = await _proxyServer.registerRemoteStream(
        rawUri,
        headers: headers,
      );
    } else {
      targetUri = rawUri;
    }

    if (targetUri == null || _disposed) {
      _logger?.warning(
        'Unable to resolve Cast-reachable stream URL for ${book.id}',
        scope: 'cast',
      );
      return;
    }

    final startPos = _playerController.positionSec;
    _lastRemotePositionSec = startPos;
    await _castService.loadMedia(
      CastMediaDescriptor(
        itemId: book.id,
        title: book.title,
        author: book.authorsDisplay,
        streamUrl: targetUri.toString(),
        coverUrl: _playerController.activeCoverUrl,
        contentType: _inferContentType(rawUri.path),
        positionSec: startPos,
        durationSec: _playerController.durationSec,
        playbackRate: _playerController.speed,
      ),
    );
  }

  Future<void> _handleDisconnect() async {
    await _proxyServer.stop();
    if (_disposed) return;
    if (_lastRemotePositionSec > 0 && _playerController.hasActiveBook) {
      final pos = _lastRemotePositionSec;
      _lastRemotePositionSec = 0;
      await _playerController.seekToBookPosition(
        pos,
        historyReason: 'cast_disconnect',
      );
    }
  }

  static String _inferContentType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.m3u8')) return 'application/x-mpegurl';
    if (lower.endsWith('.m4b') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.mp4')) {
      return 'audio/mp4';
    }
    if (lower.endsWith('.ogg') || lower.endsWith('.opus')) return 'audio/ogg';
    if (lower.endsWith('.flac')) return 'audio/flac';
    return 'audio/mpeg';
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stateSub?.cancel());
    unawaited(_proxyServer.stop());
    unawaited(_castService.dispose());
    super.dispose();
  }
}
