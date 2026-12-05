import 'package:drift/drift.dart';

/// Cached Audiobookshelf user playlists scoped by `serverId` and `libraryId`.
class Playlists extends Table {
  /// Owning server profile ID.
  TextColumn get serverId => text()();

  /// Audiobookshelf playlist ID.
  TextColumn get id => text()();

  /// Owning library ID.
  TextColumn get libraryId => text()();

  /// Playlist name.
  TextColumn get name => text()();

  /// Optional playlist description.
  TextColumn get description => text().nullable()();

  /// JSON-encoded ordered list of library item IDs in this playlist.
  TextColumn get itemsJson => text().withDefault(const Constant('[]'))();

  /// Epoch milliseconds when the playlist was last updated.
  IntColumn get updatedAtMs => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{serverId, id};
}
