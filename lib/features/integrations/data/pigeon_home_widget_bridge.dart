import 'package:flutter/services.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/home_widget_api.g.dart';
import 'package:shelf_plus/features/integrations/domain/home_widget_bridge.dart';

/// [HomeWidgetBridge] implementation backed by Pigeon's generated
/// [HomeWidgetHostApi].
class PigeonHomeWidgetBridge implements HomeWidgetBridge {
  /// Creates a [PigeonHomeWidgetBridge].
  new({HomeWidgetHostApi? api, this._logger})
    : _api = api ?? HomeWidgetHostApi();

  final HomeWidgetHostApi _api;
  final AppLogger? _logger;

  @override
  Future<void> updateSnapshot(HomeWidgetSnapshot snapshot) async {
    final payload = HomeWidgetPayload(
      itemId: snapshot.itemId,
      title: snapshot.title,
      author: snapshot.author,
      chapterTitle: snapshot.chapterTitle,
      progressRatio: snapshot.progressRatio.clamp(0.0, 1.0),
      remainingSec: snapshot.remainingSec < 0 ? 0 : snapshot.remainingSec,
      isPlaying: snapshot.isPlaying,
      coverPath: snapshot.coverPath,
      updatedAtMs: snapshot.updatedAtMs,
    );
    try {
      await _api.updateWidget(payload);
    } on PlatformException catch (err) {
      _logger?.fine(
        'Home widget update skipped on this platform: ${err.message}',
        scope: 'widget',
      );
    } on MissingPluginException catch (err) {
      _logger?.fine(
        'Home widget host unavailable: ${err.message}',
        scope: 'widget',
      );
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _api.clearWidget();
    } on PlatformException catch (err) {
      _logger?.fine(
        'Home widget clear skipped on this platform: ${err.message}',
        scope: 'widget',
      );
    } on MissingPluginException catch (err) {
      _logger?.fine(
        'Home widget host unavailable: ${err.message}',
        scope: 'widget',
      );
    }
  }
}
