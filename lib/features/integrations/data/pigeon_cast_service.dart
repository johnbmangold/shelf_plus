import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/cast_api.g.dart';
import 'package:shelf_plus/features/integrations/domain/cast_service.dart';

/// [CastService] implementation backed by Pigeon's [CastHostApi] and
/// [CastFlutterApi].
class PigeonCastService implements CastService, CastFlutterApi {
  /// Creates a [PigeonCastService].
  new({CastHostApi? hostApi, this._logger, bool registerFlutterApi = true})
    : _hostApi = hostApi ?? CastHostApi() {
    if (registerFlutterApi) {
      try {
        CastFlutterApi.setUp(this);
      } on Object catch (err) {
        _logger?.fine(
          'CastFlutterApi setup skipped without binding: $err',
          scope: 'cast',
        );
      }
    }
  }

  final CastHostApi _hostApi;
  final AppLogger? _logger;
  final StreamController<CastState> _stateController =
      StreamController<CastState>.broadcast();
  CastState _state = const CastState();
  bool _disposed = false;

  @override
  CastState get currentState => _state;

  @override
  Stream<CastState> get stateStream => _stateController.stream;

  @override
  void onSessionStateChanged(CastSessionSnapshot snapshot) {
    if (_disposed) return;
    _state = _fromSnapshot(snapshot);
    if (!_stateController.isClosed) {
      _stateController.add(_state);
    }
  }

  @override
  Future<void> showDevicePicker() => _guard(_hostApi.showDevicePicker);

  @override
  Future<void> loadMedia(CastMediaDescriptor descriptor) {
    final request = CastMediaRequest(
      itemId: descriptor.itemId,
      title: descriptor.title,
      author: descriptor.author,
      streamUrl: descriptor.streamUrl,
      coverUrl: descriptor.coverUrl,
      contentType: descriptor.contentType,
      positionSec: descriptor.positionSec,
      durationSec: descriptor.durationSec,
      playbackRate: descriptor.playbackRate,
    );
    return _guard(() => _hostApi.loadMedia(request));
  }

  @override
  Future<void> play() => _guard(_hostApi.play);

  @override
  Future<void> pause() => _guard(_hostApi.pause);

  @override
  Future<void> seek(double positionSec) =>
      _guard(() => _hostApi.seek(positionSec));

  @override
  Future<void> setSpeed(double speed) => _guard(() => _hostApi.setSpeed(speed));

  @override
  Future<void> disconnect() => _guard(_hostApi.disconnect);

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      CastFlutterApi.setUp(null);
    } on Object {
      // Ignore teardown errors when no binding is active in unit tests.
    }
    await _stateController.close();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException catch (err) {
      _logger?.fine('Cast call skipped: ${err.message}', scope: 'cast');
    } on MissingPluginException catch (err) {
      _logger?.fine('Cast host unavailable: ${err.message}', scope: 'cast');
    }
  }

  static CastState _fromSnapshot(CastSessionSnapshot snapshot) {
    final mapped = switch (snapshot.status) {
      CastConnectionStatus.disconnected => CastStatus.disconnected,
      CastConnectionStatus.connecting => CastStatus.connecting,
      CastConnectionStatus.connected => CastStatus.connected,
    };
    return CastState(
      status: mapped,
      deviceName: snapshot.deviceName,
      positionSec: snapshot.positionSec,
      isPlaying: snapshot.isPlaying,
    );
  }
}
