import 'package:drift/drift.dart';

/// Ordered Up Next listening queue entries scoped by `serverId`.
class ListeningQueueEntries extends Table {
  /// Auto-incrementing row ID.
  IntColumn get id => integer().autoIncrement()();

  /// Owning server profile ID.
  TextColumn get serverId => text()();

  /// Queued library item ID.
  TextColumn get libraryItemId => text()();

  /// Podcast episode ID (`''` for audiobooks).
  TextColumn get episodeId => text().withDefault(const Constant(''))();

  /// Zero-based position in the Up Next queue.
  IntColumn get sortOrder => integer()();

  /// UTC epoch milliseconds when the item was added to the queue.
  IntColumn get addedAtMs => integer()();
}
