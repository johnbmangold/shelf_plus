import 'package:drift/drift.dart';

/// Persisted companion e-book reading progress scoped by `serverId` and
/// `libraryItemId`.
class EbookProgressEntries extends Table {
  /// Owning server profile ID.
  TextColumn get serverId => text()();

  /// Owning library item ID.
  TextColumn get libraryItemId => text()();

  /// Reader location token (EPUB CFI/chapter offset or PDF page index).
  TextColumn get ebookLocation => text().withDefault(const Constant(''))();

  /// Normalized reading progress in `[0.0, 1.0]`.
  RealColumn get progress => real().withDefault(const Constant(0))();

  /// UTC epoch milliseconds of the latest reading progress update.
  IntColumn get updatedAtMs => integer().withDefault(const Constant(0))();

  /// Sync status (`synced` or `pendingPush`).
  TextColumn get syncState => text().withDefault(const Constant('synced'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    serverId,
    libraryItemId,
  };
}
