import 'dart:async';

import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

/// In-memory [LibraryRepository] fake for fast ViewModel and widget tests.
class FakeLibraryRepository implements LibraryRepository {
  /// Creates a [FakeLibraryRepository] pre-populated with optional data.
  new({
    this._libraries = const <LibrarySummary>[],
    this._books = const <BookSummary>[],
    this._collections = const <BookCollection>[],
    this._playlists = const <BookPlaylist>[],
    Map<String, List<ChapterInfo>> chaptersByBookId =
        const <String, List<ChapterInfo>>{},
    Map<String, List<BookmarkEntry>> bookmarksByBookId =
        const <String, List<BookmarkEntry>>{},
  }) : _chaptersByBookId = Map<String, List<ChapterInfo>>.from(
         chaptersByBookId,
       ),
       _bookmarksByBookId = Map<String, List<BookmarkEntry>>.from(
         bookmarksByBookId,
       );

  final StreamController<List<LibrarySummary>> _librariesController =
      StreamController<List<LibrarySummary>>.broadcast();
  final StreamController<List<BookSummary>> _booksController =
      StreamController<List<BookSummary>>.broadcast();
  final StreamController<List<BookCollection>> _collectionsController =
      StreamController<List<BookCollection>>.broadcast();
  final StreamController<List<BookPlaylist>> _playlistsController =
      StreamController<List<BookPlaylist>>.broadcast();

  List<LibrarySummary> _libraries;
  List<BookSummary> _books;
  List<BookCollection> _collections;
  List<BookPlaylist> _playlists;
  final Map<String, List<ChapterInfo>> _chaptersByBookId;
  final Map<String, List<BookmarkEntry>> _bookmarksByBookId;

  /// Optional podcast episodes keyed by show `itemId` for widget tests.
  final Map<String, List<PodcastEpisodeSummary>> episodesByShowId =
      <String, List<PodcastEpisodeSummary>>{};

  /// Optional podcast settings keyed by show `itemId` for widget tests.
  final Map<String, PodcastShowSettings> podcastSettingsByShowId =
      <String, PodcastShowSettings>{};

  final StreamController<void> _podcastUpdates =
      StreamController<void>.broadcast();

  @override
  Stream<List<PodcastEpisodeSummary>> watchPodcastEpisodes(
    String serverId,
    String itemId,
  ) async* {
    yield episodesByShowId[itemId] ?? const <PodcastEpisodeSummary>[];
    await for (final _ in _podcastUpdates.stream) {
      yield episodesByShowId[itemId] ?? const <PodcastEpisodeSummary>[];
    }
  }

  @override
  Stream<PodcastShowSettings?> watchPodcastSettings(
    String serverId,
    String itemId,
  ) async* {
    yield podcastSettingsByShowId[itemId];
    await for (final _ in _podcastUpdates.stream) {
      yield podcastSettingsByShowId[itemId];
    }
  }

  @override
  Future<void> savePodcastSettings(
    String serverId,
    String itemId,
    PodcastShowSettings settings,
  ) async {
    podcastSettingsByShowId[itemId] = settings;
    if (!_podcastUpdates.isClosed) _podcastUpdates.add(null);
  }

  @override
  Future<void> setEpisodeFinished(
    ServerSession session,
    String itemId,
    String episodeId, {
    required bool isFinished,
    double? durationSec,
  }) async {
    final current = episodesByShowId[itemId];
    if (current == null) return;
    episodesByShowId[itemId] = current
        .map((ep) {
          if (ep.id != episodeId) return ep;
          final dur = durationSec ?? ep.durationSec;
          return PodcastEpisodeSummary(
            id: ep.id,
            serverId: ep.serverId,
            libraryItemId: ep.libraryItemId,
            title: ep.title,
            subtitle: ep.subtitle,
            description: ep.description,
            season: ep.season,
            episodeNumber: ep.episodeNumber,
            publishedAtMs: ep.publishedAtMs,
            addedAtMs: ep.addedAtMs,
            durationSec: ep.durationSec,
            sizeBytes: ep.sizeBytes,
            audioIno: ep.audioIno,
            audioFilename: ep.audioFilename,
            audioMimeType: ep.audioMimeType,
            chapters: ep.chapters,
            progress: BookProgress(
              positionSec: isFinished ? dur : 0,
              durationSec: dur,
              progress: isFinished ? 1 : 0,
              isFinished: isFinished,
              hideFromContinueListening: false,
              updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
            ),
          );
        })
        .toList(growable: false);
    if (!_podcastUpdates.isClosed) _podcastUpdates.add(null);
  }

  /// Optional error thrown on [syncAll].
  Exception? syncError;

  /// Count of [syncAll] invocations.
  int syncAllCalls = 0;

  /// Count of [syncBookDetail] invocations.
  int syncBookDetailCalls = 0;

  /// Updates stored books and emits on watchers.
  void setBooks(List<BookSummary> books) {
    _books = books;
    if (!_booksController.isClosed) _booksController.add(books);
  }

  /// Updates stored libraries and emits on watchers.
  void setLibraries(List<LibrarySummary> libraries) {
    _libraries = libraries;
    if (!_librariesController.isClosed) _librariesController.add(libraries);
  }

  /// Updates stored collections and emits on watchers.
  void setCollections(List<BookCollection> collections) {
    _collections = collections;
    if (!_collectionsController.isClosed) {
      _collectionsController.add(collections);
    }
  }

  /// Updates stored playlists and emits on watchers.
  void setPlaylists(List<BookPlaylist> playlists) {
    _playlists = playlists;
    if (!_playlistsController.isClosed) {
      _playlistsController.add(playlists);
    }
  }

  @override
  Stream<List<LibrarySummary>> watchLibraries(String serverId) {
    return Stream<List<LibrarySummary>>.multi((controller) {
      controller.add(_libraries);
      final sub = _librariesController.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<BookSummary>> watchBooks(String serverId, {String? libraryId}) {
    return Stream<List<BookSummary>>.multi((controller) {
      List<BookSummary> filter(List<BookSummary> all) => libraryId == null
          ? all
          : all.where((b) => b.libraryId == libraryId).toList();

      controller.add(filter(_books));
      final sub = _booksController.stream.listen(
        (all) => controller.add(filter(all)),
      );
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<BookDetail?> watchBookDetail(String serverId, String itemId) async* {
    BookDetail? buildDetail(List<BookSummary> list) {
      for (final book in list) {
        if (book.id == itemId) {
          return BookDetail(
            book: book,
            chapters: _chaptersByBookId[itemId] ?? const <ChapterInfo>[],
            bookmarks: _bookmarksByBookId[itemId] ?? const <BookmarkEntry>[],
          );
        }
      }
      return null;
    }

    yield buildDetail(_books);
    await for (final list in _booksController.stream) {
      yield buildDetail(list);
    }
  }

  @override
  Stream<List<BookCollection>> watchCollections(
    String serverId,
    String libraryId,
  ) {
    return Stream<List<BookCollection>>.multi((controller) {
      controller.add(
        _collections.where((c) => c.libraryId == libraryId).toList(),
      );
      final sub = _collectionsController.stream.listen(
        (cols) => controller.add(
          cols.where((c) => c.libraryId == libraryId).toList(),
        ),
      );
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<BookPlaylist>> watchPlaylists(String serverId, String libraryId) {
    return Stream<List<BookPlaylist>>.multi((controller) {
      controller.add(
        _playlists.where((p) => p.libraryId == libraryId).toList(),
      );
      final sub = _playlistsController.stream.listen(
        (all) =>
            controller.add(all.where((p) => p.libraryId == libraryId).toList()),
      );
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> setBookFinished(
    ServerSession session,
    String itemId, {
    required bool isFinished,
    double? durationSec,
  }) async {
    _books = _books
        .map((book) {
          if (book.id != itemId) return book;
          final dur = durationSec ?? book.durationSec;
          return BookSummary(
            id: book.id,
            serverId: book.serverId,
            libraryId: book.libraryId,
            title: book.title,
            subtitle: book.subtitle,
            authorsDisplay: book.authorsDisplay,
            authorNames: book.authorNames,
            narratorsDisplay: book.narratorsDisplay,
            narratorNames: book.narratorNames,
            seriesRefs: book.seriesRefs,
            seriesName: book.seriesName,
            seriesSequence: book.seriesSequence,
            genres: book.genres,
            description: book.description,
            publisher: book.publisher,
            publishedYear: book.publishedYear,
            durationSec: book.durationSec,
            numChapters: book.numChapters,
            hasCover: book.hasCover,
            addedAtMs: book.addedAtMs,
            progress: BookProgress(
              positionSec: isFinished ? dur : 0,
              durationSec: dur,
              progress: isFinished ? 1 : 0,
              isFinished: isFinished,
              hideFromContinueListening: false,
              updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
            ),
          );
        })
        .toList(growable: false);
    if (!_booksController.isClosed) _booksController.add(_books);
  }

  @override
  Future<BookPlaylist> createPlaylist(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> itemIds = const <String>[],
  }) async {
    final created = BookPlaylist(
      id: 'pl-${_playlists.length + 1}',
      libraryId: libraryId,
      name: name,
      description: description,
      books: _books.where((b) => itemIds.contains(b.id)).toList(),
    );
    setPlaylists(<BookPlaylist>[..._playlists, created]);
    return created;
  }

  @override
  Future<void> updatePlaylist(
    ServerSession session, {
    required String playlistId,
    String? name,
    String? description,
    List<String>? itemIds,
  }) async {
    setPlaylists(
      _playlists
          .map((p) {
            if (p.id != playlistId) return p;
            return BookPlaylist(
              id: p.id,
              libraryId: p.libraryId,
              name: name ?? p.name,
              description: description ?? p.description,
              books: itemIds != null
                  ? _books.where((b) => itemIds.contains(b.id)).toList()
                  : p.books,
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<void> deletePlaylist(ServerSession session, String playlistId) async {
    setPlaylists(_playlists.where((p) => p.id != playlistId).toList());
  }

  @override
  Future<void> addPlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  }) async {
    final book = _books.where((b) => b.id == itemId).firstOrNull;
    if (book == null) return;
    setPlaylists(
      _playlists
          .map((p) {
            if (p.id != playlistId) return p;
            if (p.books.any((b) => b.id == itemId)) return p;
            return BookPlaylist(
              id: p.id,
              libraryId: p.libraryId,
              name: p.name,
              description: p.description,
              books: <BookSummary>[...p.books, book],
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<void> removePlaylistItem(
    ServerSession session, {
    required String playlistId,
    required String itemId,
  }) async {
    setPlaylists(
      _playlists
          .map((p) {
            if (p.id != playlistId) return p;
            return BookPlaylist(
              id: p.id,
              libraryId: p.libraryId,
              name: p.name,
              description: p.description,
              books: p.books.where((b) => b.id != itemId).toList(),
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<BookCollection> createCollection(
    ServerSession session, {
    required String libraryId,
    required String name,
    String? description,
    List<String> bookIds = const <String>[],
  }) async {
    final created = BookCollection(
      id: 'col-${_collections.length + 1}',
      libraryId: libraryId,
      name: name,
      description: description,
      books: _books.where((b) => bookIds.contains(b.id)).toList(),
    );
    setCollections(<BookCollection>[..._collections, created]);
    return created;
  }

  @override
  Future<void> updateCollection(
    ServerSession session, {
    required String collectionId,
    String? name,
    String? description,
    List<String>? bookIds,
  }) async {
    setCollections(
      _collections
          .map((c) {
            if (c.id != collectionId) return c;
            return BookCollection(
              id: c.id,
              libraryId: c.libraryId,
              name: name ?? c.name,
              description: description ?? c.description,
              books: bookIds != null
                  ? _books.where((b) => bookIds.contains(b.id)).toList()
                  : c.books,
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<void> deleteCollection(
    ServerSession session,
    String collectionId,
  ) async {
    setCollections(_collections.where((c) => c.id != collectionId).toList());
  }

  @override
  Future<void> addBookToCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  }) async {
    final book = _books.where((b) => b.id == bookId).firstOrNull;
    if (book == null) return;
    setCollections(
      _collections
          .map((c) {
            if (c.id != collectionId) return c;
            if (c.books.any((b) => b.id == bookId)) return c;
            return BookCollection(
              id: c.id,
              libraryId: c.libraryId,
              name: c.name,
              description: c.description,
              books: <BookSummary>[...c.books, book],
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<void> removeBookFromCollection(
    ServerSession session, {
    required String collectionId,
    required String bookId,
  }) async {
    setCollections(
      _collections
          .map((c) {
            if (c.id != collectionId) return c;
            return BookCollection(
              id: c.id,
              libraryId: c.libraryId,
              name: c.name,
              description: c.description,
              books: c.books.where((b) => b.id != bookId).toList(),
            );
          })
          .toList(growable: false),
    );
  }

  @override
  Future<List<BookSummary>> searchBooks({
    required String serverId,
    required String query,
    String? libraryId,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <BookSummary>[];
    return _books
        .where((b) {
          if (libraryId != null && b.libraryId != libraryId) return false;
          return b.title.toLowerCase().contains(q) ||
              b.authorsDisplay.toLowerCase().contains(q) ||
              b.narratorsDisplay.toLowerCase().contains(q) ||
              (b.seriesName?.toLowerCase().contains(q) ?? false);
        })
        .toList(growable: false);
  }

  @override
  Future<void> syncAll(ServerSession session) async {
    syncAllCalls++;
    if (syncError != null) throw syncError!;
  }

  @override
  Future<void> syncBookDetail(ServerSession session, String itemId) async {
    syncBookDetailCalls++;
  }

  @override
  Future<void> handleSocketEvent(String serverId, AbsSocketEvent event) async {}

  /// Releases stream controllers.
  Future<void> dispose() async {
    await _librariesController.close();
    await _booksController.close();
    await _collectionsController.close();
    await _playlistsController.close();
  }
}
