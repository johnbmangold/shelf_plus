import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/stats/domain/listening_stats.dart';
import 'package:shelf_plus/features/stats/domain/listening_stats_calculator.dart';

/// ViewModel loading listening statistics from ABS `/api/me/listening-stats`
/// with graceful offline fallback to local Drift playback history.
class StatsViewModel extends ChangeNotifier {
  /// Creates a [StatsViewModel].
  new({
    required this._apiClient,
    required this._database,
    required this._session,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final ServerSession _session;
  final DateTime Function() _now;

  ListeningStats? _stats;
  bool _isLoading = false;
  bool _show30Days = false;
  bool _disposed = false;

  /// Loaded listening statistics, or `null` before first load completes.
  ListeningStats? get stats => _stats;

  /// Whether stats are currently loading.
  bool get isLoading => _isLoading;

  /// Whether the activity chart is showing 30 days (vs 7 days).
  bool get show30Days => _show30Days;

  /// Switches between 7-day and 30-day activity chart ranges.
  void setShow30Days(bool show30) {
    if (_disposed || _show30Days == show30) return;
    _show30Days = show30;
    notifyListeners();
  }

  /// Loads listening stats from the server, falling back to local Drift data
  /// if offline or on error.
  Future<void> load() async {
    if (_disposed || _isLoading) return;
    _isLoading = true;
    notifyListeners();

    try {
      final finishedCount = await _database.getFinishedBookCount(
        _session.serverId,
      );
      if (_disposed) return;

      try {
        final dto = await _apiClient.fetchListeningStats(
          baseUrl: _session.baseUrl,
        );
        if (_disposed) return;
        _stats = ListeningStatsCalculator.fromRemote(
          dto: dto,
          finishedBooksCount: finishedCount,
          today: _now(),
        );
      } on Object {
        final history = await _database.getPlaybackHistoryForServer(
          _session.serverId,
        );
        final items = await _database
            .watchItemsWithProgress(_session.serverId)
            .first;
        if (_disposed) return;
        final titles = <String, String>{
          for (final row in items) row.item.id: row.item.title,
        };
        _stats = ListeningStatsCalculator.fromLocalFallback(
          history: history,
          titlesByItemId: titles,
          finishedBooksCount: finishedCount,
          today: _now(),
        );
      }
    } finally {
      _isLoading = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
