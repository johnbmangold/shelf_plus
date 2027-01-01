import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';

/// ViewModel managing the Home tab shelves (`Continue listening`,
/// `In progress`, `Recently added`, `Downloaded`, `Recent series`, `Genres`,
/// and `Authors`) and background/manual sync.
class HomeViewModel extends ChangeNotifier {
  /// Creates a [HomeViewModel].
  new({
    required this._libraryRepository,
    required this._session,
    required this._loadImageHeaders,
    required this._logger,
    this._downloadController,
  });

  final LibraryRepository _libraryRepository;
  final ServerSession _session;
  final Future<Map<String, String>> Function() _loadImageHeaders;
  final AppLogger _logger;
  final DownloadController? _downloadController;

  StreamSubscription<List<BookSummary>>? _booksSub;
  bool _listeningToDownloads = false;
  List<BookSummary> _allBooks = const <BookSummary>[];
  Map<String, String> _imageHeaders = const <String, String>{};
  bool _isSyncing = false;
  bool _hasSyncError = false;
  bool _disposed = false;
  bool _hasLoadedInitial = false;

  /// Whether a server sync is currently running.
  bool get isSyncing => _isSyncing;

  /// Whether the most recent sync failed (non-blocking if cached data exists).
  bool get hasSyncError => _hasSyncError;

  /// Whether at least one cache snapshot has been received.
  bool get hasLoadedInitial => _hasLoadedInitial;

  /// Headers required to load authenticated cover images.
  Map<String, String> get imageHeaders => _imageHeaders;

  /// Top in-progress book for the Continue Listening hero card.
  BookSummary? get heroContinueBook =>
      inProgressBooks.isEmpty ? null : inProgressBooks.first;

  /// Books currently in progress, ordered by most recently updated.
  List<BookSummary> get inProgressBooks {
    final active =
        _allBooks
            .where(
              (b) =>
                  b.progress != null &&
                  b.progress!.isInProgress &&
                  !b.progress!.hideFromContinueListening,
            )
            .toList(growable: true)
          ..sort(
            (a, b) => (b.progress?.updatedAtMs ?? 0).compareTo(
              a.progress?.updatedAtMs ?? 0,
            ),
          );
    return List<BookSummary>.unmodifiable(active);
  }

  /// Most recently added audiobooks.
  List<BookSummary> get recentlyAddedBooks {
    final sorted = _allBooks.toList(growable: true)
      ..sort((a, b) => b.addedAtMs.compareTo(a.addedAtMs));
    return List<BookSummary>.unmodifiable(sorted.take(20));
  }

  /// Books with completed local offline downloads, ordered by most recent
  /// listening activity then download completion time.
  List<BookSummary> get downloadedBooks {
    final controller = _downloadController;
    if (controller == null) return const <BookSummary>[];

    final completedUpdatedAt = <String, int>{};
    for (final row in controller.downloads) {
      if (row.task.episodeId.isEmpty &&
          row.task.status == DownloadStatus.completed.name) {
        completedUpdatedAt[row.task.libraryItemId] = row.task.updatedAtMs;
      }
    }
    if (completedUpdatedAt.isEmpty) return const <BookSummary>[];

    final matched =
        _allBooks
            .where((book) => completedUpdatedAt.containsKey(book.id))
            .toList(growable: true)
          ..sort((a, b) {
            final progCmp = (b.progress?.updatedAtMs ?? 0).compareTo(
              a.progress?.updatedAtMs ?? 0,
            );
            if (progCmp != 0) return progCmp;
            return (completedUpdatedAt[b.id] ?? 0).compareTo(
              completedUpdatedAt[a.id] ?? 0,
            );
          });
    return List<BookSummary>.unmodifiable(matched.take(20));
  }

  /// Whether [itemId] has a completed offline download on this device.
  bool isDownloaded(String itemId) {
    final task = _downloadController?.taskForBook(itemId);
    return task != null && task.status == DownloadStatus.completed.name;
  }

  /// Series ordered by most recent listening activity, then most recently
  /// added book.
  List<SeriesGroup> get recentSeries => List<SeriesGroup>.unmodifiable(
    LibraryCatalogHelpers.groupBySeriesByRecency(_allBooks).take(12),
  );

  /// Genres ordered by book count descending.
  List<GenreGroup> get topGenres => List<GenreGroup>.unmodifiable(
    LibraryCatalogHelpers.groupByGenre(_allBooks).take(15),
  );

  /// Authors ordered by recent listening activity then book count descending.
  List<AuthorGroup> get featuredAuthors => List<AuthorGroup>.unmodifiable(
    LibraryCatalogHelpers.groupByAuthorByActivity(_allBooks).take(12),
  );

  /// Whether there are any cached books to display.
  bool get isEmpty => _allBooks.isEmpty;

  /// Returns whether cached item [itemId] is a podcast show.
  bool isPodcast(String itemId) =>
      _allBooks.any((book) => book.id == itemId && book.isPodcast);

  /// Builds a subpath-safe cover URL for [book], or `null` if no cover
  /// exists.
  String? coverUrlFor(BookSummary book) {
    if (!book.hasCover) return null;
    return AbsApiClient.buildCoverUrl(
      baseUrl: _session.baseUrl,
      itemId: book.id,
    );
  }

  /// Starts watching local cached books and triggers an initial background
  /// sync.
  void start({bool autoSync = true}) {
    _booksSub ??= _libraryRepository.watchBooks(_session.serverId).listen((
      books,
    ) {
      if (_disposed) return;
      _allBooks = books;
      _hasLoadedInitial = true;
      notifyListeners();
    });
    if (_downloadController != null && !_listeningToDownloads) {
      _listeningToDownloads = true;
      _downloadController.addListener(_onDownloadsChanged);
    }
    unawaited(_refreshImageHeaders());
    if (autoSync) {
      unawaited(refresh());
    }
  }

  void _onDownloadsChanged() {
    if (_disposed) return;
    notifyListeners();
  }

  Future<void> _refreshImageHeaders() async {
    final headers = await _loadImageHeaders();
    if (_disposed) return;
    _imageHeaders = headers;
    notifyListeners();
  }

  /// Synchronizes libraries, items, and progress from the server.
  Future<void> refresh() async {
    if (_disposed || _isSyncing) return;
    _isSyncing = true;
    _hasSyncError = false;
    notifyListeners();

    try {
      await _refreshImageHeaders();
      await _libraryRepository.syncAll(_session);
      await _refreshImageHeaders();
    } on Exception catch (err) {
      _hasSyncError = true;
      _logger.warning(
        'Home sync failed; using cached data',
        scope: 'home',
        error: err,
      );
    } finally {
      _isSyncing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_listeningToDownloads) {
      _downloadController?.removeListener(_onDownloadsChanged);
      _listeningToDownloads = false;
    }
    unawaited(_booksSub?.cancel());
    super.dispose();
  }
}
