import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/carplay_api.g.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';

/// Bridges native Apple CarPlay templates and Siri App Intents to
/// [MediaBrowseCatalog] and [PlayerController] via [CarPlayFlutterApi].
class PigeonCarPlayBridge implements CarPlayFlutterApi {
  /// Creates a [PigeonCarPlayBridge].
  new({
    required this._browseCatalog,
    required this._playerController,
    this._logger,
    bool registerFlutterApi = true,
  }) {
    if (registerFlutterApi) {
      try {
        CarPlayFlutterApi.setUp(this);
      } on Object catch (err) {
        _logger?.fine(
          'CarPlayFlutterApi setup skipped without binding: $err',
          scope: 'carplay',
        );
      }
    }
  }

  /// Playback speed presets cycled by CarPlay's Now Playing speed button.
  static const List<double> speedPresets = <double>[1, 1.25, 1.5, 1.75, 2];

  final MediaBrowseCatalog _browseCatalog;
  final PlayerController _playerController;
  final AppLogger? _logger;

  @override
  Future<List<CarPlayBrowseItem>> getChildren(String parentMediaId) async {
    final entries = await _browseCatalog.getChildren(parentMediaId);
    return entries
        .map(
          (entry) => CarPlayBrowseItem(
            id: entry.id,
            title: entry.title,
            subtitle: entry.subtitle,
            playable: entry.playable,
            durationSec: entry.durationSec,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> playMediaId(String mediaId) async {
    final itemId = MediaBrowseIds.parseBookId(mediaId) ?? mediaId;
    if (itemId.isEmpty) return;
    await _playerController.playBookById(itemId);
  }

  @override
  Future<void> playFromSearch(String query) async {
    await _playerController.playFromSearchQuery(query);
  }

  @override
  Future<void> togglePlayPause() async {
    if (!_playerController.hasActiveBook) {
      await _playerController.playFromSearchQuery('');
      return;
    }
    await _playerController.togglePlayPause();
  }

  @override
  Future<void> skipForward() async {
    await _playerController.forward();
  }

  @override
  Future<void> skipBackward() async {
    await _playerController.rewind();
  }

  @override
  Future<void> cyclePlaybackSpeed() async {
    final current = _playerController.speed;
    final next = speedPresets.firstWhere(
      (preset) => preset > current + 0.01,
      orElse: () => speedPresets.first,
    );
    await _playerController.setSpeed(next);
  }

  /// Unregisters the Pigeon FlutterApi callback handler.
  void dispose() {
    try {
      CarPlayFlutterApi.setUp(null);
    } on Object {
      // Ignore teardown errors when no binding is active in unit tests.
    }
  }
}
