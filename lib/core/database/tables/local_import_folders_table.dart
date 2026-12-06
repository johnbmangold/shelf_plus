import 'package:drift/drift.dart';

/// User-selected device folders scanned in standalone Local Device Files Mode.
class LocalImportFolders extends Table {
  /// Stable UUID identifying this imported folder.
  TextColumn get id => text()();

  /// Absolute directory path (or platform URI) for the folder.
  TextColumn get path => text()();

  /// User-facing folder display name.
  TextColumn get displayName => text()();

  /// Optional platform bookmark data (iOS security-scoped bookmark / SAF URI).
  TextColumn get bookmarkData => text().nullable()();

  /// UTC epoch milliseconds when this folder was last scanned.
  IntColumn get lastScannedAtMs => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
