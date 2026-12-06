import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/local_media/data/file_picker_directory_picker.dart';
import 'package:shelf_plus/features/local_media/data/local_folder_scanner.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';
import 'package:uuid/uuid.dart';

/// Controller managing imported local audiobook folders and library rescans.
class LocalLibraryController extends ChangeNotifier {
  /// Creates a [LocalLibraryController].
  new({
    required this._database,
    required this._scanner,
    required this._logger,
    LocalDirectoryPicker? directoryPicker,
  }) : _directoryPicker = directoryPicker ?? const FilePickerDirectoryPicker() {
    _foldersSub = _database.watchLocalImportFolders().listen((rows) {
      if (_disposed) return;
      _folders = rows;
      notifyListeners();
    });
  }

  static const Uuid _uuid = Uuid();

  final AppDatabase _database;
  final LocalFolderScanner _scanner;
  final AppLogger _logger;
  final LocalDirectoryPicker _directoryPicker;

  StreamSubscription<List<LocalImportFolder>>? _foldersSub;
  List<LocalImportFolder> _folders = const <LocalImportFolder>[];
  bool _isScanning = false;
  int _lastScannedCount = 0;
  String? _errorMessage;
  bool _disposed = false;

  /// Registered local audiobook folders.
  List<LocalImportFolder> get folders => _folders;

  /// Whether a folder scan is currently running.
  bool get isScanning => _isScanning;

  /// Number of audiobooks discovered during the most recent scan.
  int get lastScannedCount => _lastScannedCount;

  /// Optional error message from the last scan attempt.
  String? get errorMessage => _errorMessage;

  /// Prompts the user to pick a directory, registers it, and rescans.
  Future<bool> pickAndImportFolder() async {
    final path = await _directoryPicker.pickDirectory();
    if (path == null || path.trim().isEmpty) return false;
    await importFolderPath(path.trim());
    return true;
  }

  /// Registers [path] as a local import folder and rescans all folders.
  Future<void> importFolderPath(String path) async {
    final existing = _folders.where((f) => f.path == path);
    if (existing.isEmpty) {
      final normalized = path.replaceAll(r'\', '/');
      final parts = normalized.split('/').where((p) => p.isNotEmpty).toList();
      final displayName = parts.isEmpty ? path : parts.last;
      await _database.upsertLocalImportFolder(
        LocalImportFoldersCompanion.insert(
          id: _uuid.v4(),
          path: path,
          displayName: displayName,
          lastScannedAtMs: const Value<int>(0),
        ),
      );
    }
    await rescanAll();
  }

  /// Removes a registered local folder by [id] and rescans remaining folders.
  Future<void> removeFolder(String id) async {
    await _database.deleteLocalImportFolder(id);
    await rescanAll();
  }

  /// Rescans all registered local folders and updates Drift.
  Future<int> rescanAll() async {
    if (_disposed || _isScanning) return _lastScannedCount;
    _isScanning = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return _lastScannedCount = await _scanner.scanAllFolders();
    } on Object catch (err) {
      _logger.warning('Local folder scan failed: $err', scope: 'local_media');
      _errorMessage = err.toString();
      return _lastScannedCount;
    } finally {
      if (!_disposed) {
        _isScanning = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_foldersSub?.cancel());
    super.dispose();
  }
}
