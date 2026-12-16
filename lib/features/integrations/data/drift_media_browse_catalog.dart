import 'dart:async';

import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/data/auth_repository_impl.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';

/// Offline-first [MediaBrowseCatalog] backed by Drift [AppDatabase] and
/// [LibraryRepository].
class DriftMediaBrowseCatalog implements MediaBrowseCatalog {
  /// Creates a [DriftMediaBrowseCatalog].
  new({
    required this._database,
    required this._libraryRepository,
    required this._authController,
    required this._credentialsStore,
  });

  final AppDatabase _database;
  final LibraryRepository _libraryRepository;
  final AuthController _authController;
  final AuthCredentialsStore _credentialsStore;

  final Map<String, Future<void>> _syncInFlightByServer =
      <String, Future<void>>{};

  static const int _recentLimit = 10;

  static const List<MediaBrowseEntry> _rootCategories = <MediaBrowseEntry>[
    MediaBrowseEntry(
      id: MediaBrowseIds.continueListening,
      title: 'Continue Listening',
      playable: false,
    ),
    MediaBrowseEntry(
      id: MediaBrowseIds.downloads,
      title: 'Downloads',
      playable: false,
    ),
    MediaBrowseEntry(
      id: MediaBrowseIds.libraries,
      title: 'Libraries',
      playable: false,
    ),
  ];

  Future<({String serverId, String baseUrl})?> _resolveActiveServer() async {
    final session = _authController.session;
    if (session != null) {
      return (serverId: session.serverId, baseUrl: session.baseUrl);
    }
    final profile = await _database.watchActiveServer().first;
    if (profile == null) return null;
    return (serverId: profile.id, baseUrl: profile.baseUrl);
  }

  @override
  Future<bool> hasActiveServer() async =>
      (await _resolveActiveServer()) != null;

  Future<void> _ensureSyncedIfEmpty(String serverId) async {
    final session = _authController.session;
    if (session == null || session.isLocal || session.serverId != serverId) {
      return;
    }
    final existing = _syncInFlightByServer[serverId];
    if (existing != null) {
      try {
        await existing;
      } on Object {
        // Offline or transient network errors should not crash media browsing.
      }
      return;
    }
    final libs = await _libraryRepository.watchLibraries(serverId).first;
    if (libs.isNotEmpty) return;
    final inFlight = _libraryRepository.syncAll(session).whenComplete(() {
      unawaited(_syncInFlightByServer.remove(serverId));
    });
    _syncInFlightByServer[serverId] = inFlight;
    try {
      await inFlight;
    } on Object {
      // Offline or transient network errors should not crash media browsing.
    }
  }

  Future<List<MediaBrowseEntry>> _loadRecentLocal(
    String serverId,
    String baseUrl,
  ) async {
    final inProgress = await _loadInProgress(serverId, baseUrl);
    if (inProgress.isNotEmpty) {
      return inProgress.take(_recentLimit).toList(growable: false);
    }
    final downloads = await _loadDownloads(serverId, baseUrl);
    if (downloads.isNotEmpty) {
      return downloads.take(_recentLimit).toList(growable: false);
    }
    final allBooks = await _libraryRepository.watchBooks(serverId).first;
    if (allBooks.isEmpty) return const <MediaBrowseEntry>[];
    final sorted = List<BookSummary>.from(allBooks)
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final headers = await _credentialsStore.loadActiveRequestHeaders();
    return sorted
        .take(_recentLimit)
        .map((book) => _bookToEntry(book, baseUrl, headers))
        .toList(growable: false);
  }

  Future<List<MediaBrowseEntry>> _loadInProgress(
    String serverId,
    String baseUrl,
  ) async {
    final books = await _libraryRepository.watchBooks(serverId).first;
    final inProgress =
        books
            .where(
              (b) =>
                  b.progress != null &&
                  b.progress!.isInProgress &&
                  !b.progress!.hideFromContinueListening,
            )
            .toList()
          ..sort(
            (a, b) =>
                b.progress!.updatedAtMs.compareTo(a.progress!.updatedAtMs),
          );
    final headers = await _credentialsStore.loadActiveRequestHeaders();
    return inProgress
        .map((book) => _bookToEntry(book, baseUrl, headers))
        .toList(growable: false);
  }

  Future<List<MediaBrowseEntry>> _loadDownloads(
    String serverId,
    String baseUrl,
  ) async {
    final rows = await _database.watchDownloadedBooks(serverId).first;
    final completed = rows.where(
      (row) => parseDownloadStatus(row.task.status) == DownloadStatus.completed,
    );
    final headers = await _credentialsStore.loadActiveRequestHeaders();
    return completed
        .map(
          (row) => _rawBookToEntry(
            itemId: row.item.id,
            title: row.item.title,
            authors: row.item.authors,
            durationSec: row.item.durationSec,
            hasCover: row.item.hasCover,
            baseUrl: baseUrl,
            headers: headers,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<MediaBrowseEntry>> getChildren(String parentMediaId) async {
    final server = await _resolveActiveServer();
    if (server == null) return const <MediaBrowseEntry>[];

    if (parentMediaId == MediaBrowseIds.root) {
      return _rootCategories;
    }

    if (parentMediaId == MediaBrowseIds.recent) {
      var entries = await _loadRecentLocal(server.serverId, server.baseUrl);
      if (entries.isEmpty) {
        await _ensureSyncedIfEmpty(server.serverId);
        entries = await _loadRecentLocal(server.serverId, server.baseUrl);
      }
      return entries;
    }

    if (parentMediaId == MediaBrowseIds.continueListening) {
      var entries = await _loadInProgress(server.serverId, server.baseUrl);
      if (entries.isEmpty) {
        await _ensureSyncedIfEmpty(server.serverId);
        entries = await _loadInProgress(server.serverId, server.baseUrl);
      }
      return entries;
    }

    if (parentMediaId == MediaBrowseIds.downloads) {
      return await _loadDownloads(server.serverId, server.baseUrl);
    }

    if (parentMediaId == MediaBrowseIds.libraries) {
      var libs = await _libraryRepository.watchLibraries(server.serverId).first;
      if (libs.isEmpty) {
        await _ensureSyncedIfEmpty(server.serverId);
        libs = await _libraryRepository.watchLibraries(server.serverId).first;
      }
      return libs
          .map(
            (lib) => MediaBrowseEntry(
              id: MediaBrowseIds.libraryId(lib.id),
              title: lib.name,
              playable: false,
            ),
          )
          .toList(growable: false);
    }

    final libraryId = MediaBrowseIds.parseLibraryId(parentMediaId);
    if (libraryId != null) {
      var books = await _libraryRepository
          .watchBooks(server.serverId, libraryId: libraryId)
          .first;
      if (books.isEmpty) {
        await _ensureSyncedIfEmpty(server.serverId);
        books = await _libraryRepository
            .watchBooks(server.serverId, libraryId: libraryId)
            .first;
      }
      final sorted = List<BookSummary>.from(
        books,
      )..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      final headers = await _credentialsStore.loadActiveRequestHeaders();
      return sorted
          .map((book) => _bookToEntry(book, server.baseUrl, headers))
          .toList(growable: false);
    }

    return const <MediaBrowseEntry>[];
  }

  @override
  Future<MediaBrowseEntry?> getItem(String mediaId) async {
    for (final category in _rootCategories) {
      if (category.id == mediaId) return category;
    }

    final server = await _resolveActiveServer();
    if (server == null) return null;

    final libraryId = MediaBrowseIds.parseLibraryId(mediaId);
    if (libraryId != null) {
      final libs = await _libraryRepository
          .watchLibraries(server.serverId)
          .first;
      for (final lib in libs) {
        if (lib.id == libraryId) {
          return MediaBrowseEntry(
            id: MediaBrowseIds.libraryId(lib.id),
            title: lib.name,
            playable: false,
          );
        }
      }
      return null;
    }

    final itemId = MediaBrowseIds.parseBookId(mediaId) ?? mediaId;
    if (itemId.isEmpty) return null;

    final detail = await _libraryRepository
        .watchBookDetail(server.serverId, itemId)
        .first;
    if (detail == null) return null;

    final headers = await _credentialsStore.loadActiveRequestHeaders();
    return _bookToEntry(detail.book, server.baseUrl, headers);
  }

  @override
  Future<List<MediaBrowseEntry>> search(String query) async {
    final server = await _resolveActiveServer();
    if (server == null) return const <MediaBrowseEntry>[];

    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return await getChildren(MediaBrowseIds.continueListening);
    }

    final matches = await _libraryRepository.searchBooks(
      serverId: server.serverId,
      query: trimmed,
    );
    final headers = await _credentialsStore.loadActiveRequestHeaders();
    return matches
        .map((book) => _bookToEntry(book, server.baseUrl, headers))
        .toList(growable: false);
  }

  MediaBrowseEntry _bookToEntry(
    BookSummary book,
    String baseUrl,
    Map<String, String> headers,
  ) {
    return _rawBookToEntry(
      itemId: book.id,
      title: book.title,
      authors: book.authorsDisplay,
      durationSec: book.durationSec,
      hasCover: book.hasCover,
      baseUrl: baseUrl,
      headers: headers,
    );
  }

  MediaBrowseEntry _rawBookToEntry({
    required String itemId,
    required String title,
    required String authors,
    required double durationSec,
    required bool hasCover,
    required String baseUrl,
    required Map<String, String> headers,
  }) {
    final artUri = hasCover
        ? Uri.parse(
            AbsApiClient.buildCoverUrl(baseUrl: baseUrl, itemId: itemId),
          )
        : null;
    return MediaBrowseEntry(
      id: MediaBrowseIds.bookId(itemId),
      title: title,
      subtitle: authors.isEmpty ? null : authors,
      playable: true,
      durationSec: durationSec > 0 ? durationSec : null,
      artUri: artUri,
      artHeaders: artUri == null ? const <String, String>{} : headers,
    );
  }
}
