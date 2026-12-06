import 'package:drift/drift.dart';

/// Per-podcast override settings for auto-download and auto-cleanup policies.
class PodcastSettings extends Table {
  /// Owning server profile ID.
  TextColumn get serverId => text()();

  /// Owning podcast library item ID.
  TextColumn get libraryItemId => text()();

  /// Optional override for how many latest unplayed episodes to auto-download.
  IntColumn get autoDownloadCount => integer().nullable()();

  /// Optional override for deleting downloaded episodes once played.
  BoolColumn get autoDeletePlayed => boolean().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    serverId,
    libraryItemId,
  };
}
