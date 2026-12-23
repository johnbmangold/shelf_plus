import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/ebook_reader/data/ebook_download_service.dart';
import 'package:shelf_plus/features/ebook_reader/domain/ebook_models.dart';
import 'package:shelf_plus/features/ebook_reader/domain/epub_parser.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';

/// ViewModel managing companion e-book downloading, parsing, reading position
/// persistence, and reader typography/theme settings.
class EbookReaderViewModel extends ChangeNotifier {
  /// Creates an [EbookReaderViewModel].
  new({
    required this._itemId,
    required this._session,
    required this._libraryRepository,
    required this._downloadService,
    required this._database,
    required this._apiClient,
    required this._logger,
    EbookDocumentParser? parser,
  }) : _parser = parser ?? const PureDartEpubParser();

  static const String _prefFontSize = 'ebook_font_size';
  static const String _prefLineHeight = 'ebook_line_height';
  static const String _prefTheme = 'ebook_theme';

  final String _itemId;
  final ServerSession _session;
  final LibraryRepository _libraryRepository;
  final EbookDownloadService _downloadService;
  final AppDatabase _database;
  final AbsApiClient _apiClient;
  final AppLogger _logger;
  final EbookDocumentParser _parser;

  BookSummary? _book;
  EbookFormat _format = EbookFormat.unknown;
  String? _localFilePath;
  EbookDocument? _document;
  int _currentChapterIndex = 0;
  int _currentPage = 1;
  int _totalPages = 1;
  EbookReaderSettings _settings = const EbookReaderSettings();
  bool _isLoading = true;
  double? _downloadProgress;
  String? _errorMessage;
  bool _disposed = false;

  /// Associated audiobook/e-book item metadata.
  BookSummary? get book => _book;

  /// Detected companion e-book format.
  EbookFormat get format => _format;

  /// Cached local file path once downloaded.
  String? get localFilePath => _localFilePath;

  /// Parsed EPUB document (non-null when [format] is [EbookFormat.epub]).
  EbookDocument? get document => _document;

  /// Current zero-based EPUB chapter index.
  int get currentChapterIndex => _currentChapterIndex;

  /// Active EPUB chapter, or `null` when unavailable.
  EbookChapter? get currentChapter {
    final doc = _document;
    if (doc == null || doc.chapters.isEmpty) return null;
    final idx = _currentChapterIndex.clamp(0, doc.chapters.length - 1);
    return doc.chapters[idx];
  }

  /// Current 1-based PDF page number.
  int get currentPage => _currentPage;

  /// Total PDF page count.
  int get totalPages => _totalPages;

  /// Current typography & theme preferences.
  EbookReaderSettings get settings => _settings;

  /// Whether downloading or parsing is in progress.
  bool get isLoading => _isLoading;

  /// Download progress in `[0.0, 1.0]`, or `null` when indeterminate.
  double? get downloadProgress => _downloadProgress;

  /// Optional error message if loading failed.
  String? get errorMessage => _errorMessage;

  /// Loads preferences, saved reading progress, and downloads/parses the
  /// companion e-book.
  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _loadSettings();
      final detail = await _libraryRepository
          .watchBookDetail(_session.serverId, _itemId)
          .first;
      if (_disposed) return;
      final book = detail?.book;
      if (book == null) {
        _errorMessage = 'Book not found.';
        _isLoading = false;
        notifyListeners();
        return;
      }
      _book = book;
      _format = parseEbookFormat(book.ebookFormat ?? book.ebookLocalPath);

      final savedProgress = await _database.getEbookProgress(
        _session.serverId,
        _itemId,
      );
      if (_disposed) return;

      final localPath = await _downloadService.ensureLocalEbook(
        session: _session,
        book: book,
        onProgress: (p) {
          if (_disposed) return;
          _downloadProgress = p;
          notifyListeners();
        },
      );
      if (_disposed) return;
      _localFilePath = localPath;
      if (_format == EbookFormat.unknown) {
        _format = parseEbookFormat(localPath);
      }

      if (_format == EbookFormat.epub) {
        final doc = await _parser.parseEpubFile(localPath);
        if (_disposed) return;
        _document = doc;
        final savedChapter = _parseChapterIndex(savedProgress?.ebookLocation);
        if (savedChapter != null && doc.chapters.isNotEmpty) {
          _currentChapterIndex = savedChapter.clamp(0, doc.chapters.length - 1);
        }
      } else if (_format == EbookFormat.pdf) {
        final savedPage = _parsePdfPage(savedProgress?.ebookLocation);
        if (savedPage != null && savedPage >= 1) {
          _currentPage = savedPage;
        }
      }
    } on Object catch (err) {
      _logger.warning('Failed to open e-book $_itemId: $err', scope: 'ebook');
      if (!_disposed) {
        _errorMessage = err.toString();
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _downloadProgress = null;
        notifyListeners();
      }
    }
  }

  /// Navigates to EPUB chapter [index] and persists reading progress.
  Future<void> goToChapter(int index) async {
    final doc = _document;
    if (doc == null || doc.chapters.isEmpty) return;
    final clamped = index.clamp(0, doc.chapters.length - 1);
    if (clamped == _currentChapterIndex) return;
    _currentChapterIndex = clamped;
    notifyListeners();
    await persistProgress();
  }

  /// Advances to the next EPUB chapter if available.
  Future<void> nextChapter() => goToChapter(_currentChapterIndex + 1);

  /// Moves to the previous EPUB chapter if available.
  Future<void> previousChapter() => goToChapter(_currentChapterIndex - 1);

  /// Updates the active PDF page and persists reading progress.
  Future<void> onPdfPageChanged(int page, int totalPages) async {
    if (_disposed) return;
    _currentPage = page < 1 ? 1 : page;
    _totalPages = totalPages < 1 ? 1 : totalPages;
    notifyListeners();
    await persistProgress();
  }

  /// Updates and persists reader typography and theme settings.
  Future<void> updateSettings(EbookReaderSettings next) async {
    if (_disposed) return;
    _settings = next;
    notifyListeners();
    await _database.setPreference(_prefFontSize, next.fontSize.toString());
    await _database.setPreference(_prefLineHeight, next.lineHeight.toString());
    await _database.setPreference(_prefTheme, next.theme.name);
  }

  /// Persists the current reading location to Drift and best-effort syncs it
  /// to Audiobookshelf.
  Future<void> persistProgress() async {
    if (_disposed || _localFilePath == null) return;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    String location;
    double progress;

    if (_format == EbookFormat.epub) {
      final total = _document?.chapters.length ?? 0;
      location = 'chapter:$_currentChapterIndex';
      progress = total > 1
          ? (_currentChapterIndex / (total - 1)).clamp(0.0, 1.0)
          : (total == 1 ? 1.0 : 0.0);
    } else if (_format == EbookFormat.pdf) {
      location = 'page:$_currentPage';
      progress = _totalPages > 0
          ? (_currentPage / _totalPages).clamp(0.0, 1.0)
          : 0.0;
    } else {
      return;
    }

    var synced = _session.isLocal;
    if (!_session.isLocal) {
      try {
        await _apiClient.patchEbookProgress(
          baseUrl: _session.baseUrl,
          itemId: _itemId,
          ebookLocation: location,
          ebookProgress: progress,
        );
        synced = true;
      } on Object catch (err) {
        _logger.fine(
          'Best-effort e-book progress sync failed for $_itemId: $err',
          scope: 'ebook',
        );
      }
    }

    await _database.upsertEbookProgress(
      EbookProgressEntriesCompanion.insert(
        serverId: _session.serverId,
        libraryItemId: _itemId,
        ebookLocation: Value<String>(location),
        progress: Value<double>(progress),
        updatedAtMs: Value<int>(nowMs),
        syncState: Value<String>(synced ? 'synced' : 'pendingPush'),
      ),
    );
  }

  Future<void> _loadSettings() async {
    final fontRaw = await _database.getPreference(_prefFontSize);
    final lineRaw = await _database.getPreference(_prefLineHeight);
    final themeRaw = await _database.getPreference(_prefTheme);
    if (_disposed) return;

    final fontSize = fontRaw == null ? null : double.tryParse(fontRaw);
    final lineHeight = lineRaw == null ? null : double.tryParse(lineRaw);
    final theme = themeRaw == null
        ? null
        : EbookReaderTheme.values.firstWhere(
            (t) => t.name == themeRaw,
            orElse: () => EbookReaderTheme.light,
          );
    _settings = EbookReaderSettings(
      fontSize: (fontSize ?? 17).clamp(13.0, 26.0),
      lineHeight: (lineHeight ?? 1.6).clamp(1.2, 2.2),
      theme: theme ?? EbookReaderTheme.light,
    );
  }

  static int? _parseChapterIndex(String? location) {
    if (location == null || !location.startsWith('chapter:')) return null;
    return int.tryParse(location.substring('chapter:'.length));
  }

  static int? _parsePdfPage(String? location) {
    if (location == null || !location.startsWith('page:')) return null;
    return int.tryParse(location.substring('page:'.length));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
