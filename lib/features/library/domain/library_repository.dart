import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

/// Offline-first repository providing reactive library streams, instant FTS5
/// search, server synchronization, and live Socket.IO event ingestion.
abstract interface class LibraryRepository {
  /// Watches cached audiobook libraries for [serverId].
  Stream<List<LibrarySummary>> watchLibraries(String serverId);

  /// Watches cached books with joined progress for [serverId], optionally
  /// scoped to [libraryId].
  Stream<List<BookSummary>> watchBooks(String serverId, {String? libraryId});

  /// Watches expanded details (book, chapters, bookmarks) for [itemId].
  Stream<BookDetail?> watchBookDetail(String serverId, String itemId);

  /// Watches cached podcast episodes with joined progress for [itemId].
  Stream<List<PodcastEpisodeSummary>> watchPodcastEpisodes(
    String serverId,
    String itemId,
  );

  /// Watches per-show podcast override settings for [itemId].
  Stream<PodcastShowSettings?> watchPodcastSettings(
    String serverId,
    String itemId,
  );

  /// Persists per-show podcast override [settings] for [itemId].
  Future<void> savePodcastSettings(
    String serverId,
    String itemId,
    PodcastShowSettings settings,
  );

  /// Marks podcast episode [episodeId] of [itemId] as finished or unfinished.
  Future<void> setEpisodeFinished(
    ServerSession session,
    String itemId,
    String episodeId, {
    required bool isFinished,
    double? durationSec,
  });

  /// Watches collections for [libraryId], hydrated with cached books.
  Stream<List<BookCollection>> watchCollections(
    String serverId,
    String libraryId,
  );

  /// Watches user playlists for [libraryId], hydrated with cached books.
  Stream<List<BookPlaylist>> watchPlaylists(String serverId, String libraryId);

  /// Marks [itemId] as finished or unfinished, updating local progress
  /// optimistically and syncing with the server (or queueing offline).
  Future<void> setBookFinished(
    ServerSession session,
    String itemId, {
    required bool isFinished,
    double? durationSec,
  });

  /// Creates a user playlist on the server and caches it locally.
  Future<BookPlaylist> createPlaylist(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> itemIds = const <String>[],
  });

  /// Updates a user playlist's name, description, or item order.
  Future<void> updatePlaylist(
    ServerSession session, {
    required String playlistId,
    String? name,
    String? description,
    List<String>? itemIds,
  });

  /// Deletes a user playlist on the server and removes it from local cache.
  Future<void> deletePlaylist(ServerSession session, String playlistId);

  /// Adds [itemId] to [playlistId].
  Future<void> addPlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  });

  /// Removes [itemId] from [playlistId].
  Future<void> removePlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  });

  /// Creates a library collection on the server and caches it locally.
  Future<BookCollection> createCollection(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> bookIds = const <String>[],
  });

  /// Updates a library collection's metadata or books.
  Future<void> updateCollection(
    ServerSession session, {
    required String collectionId,
    String? name,
    String? description,
    List<String>? bookIds,
  });

  /// Deletes a library collection on the server and removes it from local
  /// cache.
  Future<void> deleteCollection(ServerSession session, String collectionId);

  /// Adds [bookId] to [collectionId].
  Future<void> addBookToCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  });

  /// Removes [bookId] from [collectionId].
  Future<void> removeBookFromCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  });

  /// Runs an instant offline FTS5 search across cached books for [serverId].
  Future<List<BookSummary>> searchBooks({
    required String serverId,
    required String query,
    String? libraryId,
  });

  /// Synchronizes libraries, items, progress, bookmarks, and collections for
  /// [session] into local Drift storage.
  Future<void> syncAll(ServerSession session);

  /// Fetches and caches expanded chapters and metadata for [itemId].
  Future<void> syncBookDetail(ServerSession session, String itemId);

  /// Applies a real-time [event] received from the server Socket.IO stream.
  Future<void> handleSocketEvent(String serverId, AbsSocketEvent event);
}
