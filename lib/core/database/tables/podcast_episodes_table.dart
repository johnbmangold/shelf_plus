import 'package:drift/drift.dart';

/// Cached Audiobookshelf podcast episodes scoped by `serverId` and
/// `libraryItemId`.
class PodcastEpisodes extends Table {
  /// Owning server profile ID.
  TextColumn get serverId => text()();

  /// Owning podcast library item ID.
  TextColumn get libraryItemId => text()();

  /// Audiobookshelf episode ID.
  TextColumn get id => text()();

  /// Episode title.
  TextColumn get title => text()();

  /// Optional episode subtitle.
  TextColumn get subtitle => text().nullable()();

  /// Optional episode description/show notes.
  TextColumn get description => text().nullable()();

  /// Optional season identifier.
  TextColumn get season => text().nullable()();

  /// Optional episode number string.
  TextColumn get episodeNumber => text().nullable()();

  /// UTC epoch milliseconds when the episode was published.
  IntColumn get publishedAtMs => integer().withDefault(const Constant(0))();

  /// UTC epoch milliseconds when the episode was added to the server.
  IntColumn get addedAtMs => integer().withDefault(const Constant(0))();

  /// Audio duration in seconds.
  RealColumn get durationSec => real().withDefault(const Constant(0))();

  /// Audio file size in bytes.
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();

  /// Server audio file `ino` identifier.
  TextColumn get audioIno => text().withDefault(const Constant(''))();

  /// Original audio filename.
  TextColumn get audioFilename => text().withDefault(const Constant(''))();

  /// Optional audio MIME type.
  TextColumn get audioMimeType => text().nullable()();

  /// JSON-encoded chapter list for this episode.
  TextColumn get chaptersJson => text().withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{
    serverId,
    libraryItemId,
    id,
  };
}
