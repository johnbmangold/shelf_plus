import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/theme/app_theme_mode.dart';

/// Manages the active [AppThemeMode] across the application.
class ThemeController extends ChangeNotifier {
  /// Creates a [ThemeController] defaulting to [initialMode], optionally
  /// persisting changes to [AppDatabase].
  new({AppThemeMode initialMode = AppThemeMode.system, this._database})
    : _mode = initialMode {
    if (_database != null) {
      unawaited(_loadSavedMode());
    }
  }

  /// Preference key stored in `app_preferences`.
  static const String prefKey = 'app_theme_mode';

  final AppDatabase? _database;
  AppThemeMode _mode;
  bool _disposed = false;

  /// Currently selected [AppThemeMode].
  AppThemeMode get mode => _mode;

  /// Whether the true-black AMOLED dark theme is active.
  bool get isAmoled => _mode == AppThemeMode.amoled;

  /// Maps [_mode] to Flutter's [ThemeMode] for [MaterialApp.router].
  ThemeMode get flutterThemeMode => switch (_mode) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark || AppThemeMode.amoled => ThemeMode.dark,
  };

  Future<void> _loadSavedMode() async {
    final raw = await _database?.getPreference(prefKey);
    if (_disposed || raw == null) return;
    for (final candidate in AppThemeMode.values) {
      if (candidate.name == raw) {
        if (_mode != candidate) {
          _mode = candidate;
          notifyListeners();
        }
        return;
      }
    }
  }

  /// Updates the active theme [mode] and notifies listeners when changed.
  void setMode(AppThemeMode mode) {
    if (_disposed || _mode == mode) return;
    _mode = mode;
    notifyListeners();
    final db = _database;
    if (db != null) {
      unawaited(db.setPreference(prefKey, mode.name));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
