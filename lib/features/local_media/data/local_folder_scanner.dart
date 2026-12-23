import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value;
import 'package:path_provider/path_provider.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/local_media/domain/id3_metadata_parser.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';
import 'package:shelf_plus/features/local_media/domain/mp4_chapter_parser.dart';

/// Scans user-selected local directories for `.m4b` and `.mp3` audiobooks,
/// extracts metadata, chapters, and cover art, and upserts them into Drift
/// under `ServerSession.localServerId`.
class LocalFolderScanner {
  /// Creates a [LocalFolderScanner].
  const new({
    required this._database,
    required this._logger,
    Future<Directory> Function()? getCoversRoot,
  }) : _getCoversRoot = getCoversRoot ?? _defaultCoversRoot;

  /// Synthetic library ID for local device audiobooks.
  static const String localLibraryId = 'local_lib';

  static const Set<String> _multiTrackExts = <String>{
    '.mp3',
    '.m4a',
    '.ogg',
    '.flac',
  };

  static const List<String> _coverFileNames = <String>[
    'cover.jpg',
    'cover.jpeg',
    'cover.png',
    'folder.jpg',
    'folder.png',
  ];

  static Future<Directory> _defaultCoversRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}local_covers');
  }

  final AppDatabase _database;
  final AppLogger _logger;
  final Future<Directory> Function() _getCoversRoot;

  /// Scans all registered local import folders and synchronizes Drift tables.
  /// Returns the total number of audiobooks discovered.
  Future<int> scanAllFolders() async {
    const serverId = ServerSession.localServerId;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final folders = await _database.getLocalImportFolders();

    await _database.replaceLibraries(serverId, <LibrariesCompanion>[
      LibrariesCompanion.insert(
        serverId: serverId,
        id: localLibraryId,
        name: 'Local Audiobooks',
        mediaType: 'book',
        lastSyncedAtMs: nowMs,
      ),
    ]);

    final discovered = <LocalScannedBook>[];
    for (final folder in folders) {
      final dir = Directory(folder.path);
      if (!dir.existsSync()) continue;
      await _scanDirectory(dir, discovered);
      await _database.upsertLocalImportFolder(
        LocalImportFoldersCompanion.insert(
          id: folder.id,
          path: folder.path,
          displayName: folder.displayName,
          bookmarkData: Value<String?>(folder.bookmarkData),
          lastScannedAtMs: Value<int>(nowMs),
        ),
      );
    }

    final coversRoot = await _getCoversRoot();
    final keepIds = <String>{};
    final itemCompanions = <LibraryItemsCompanion>[];

    for (final book in discovered) {
      keepIds.add(book.id);
      var coverPath = book.coverFilePath;
      if (coverPath == null &&
          book.coverImageBytes != null &&
          book.coverImageBytes!.isNotEmpty) {
        if (!coversRoot.existsSync()) {
          coversRoot.createSync(recursive: true);
        }
        final outFile = File(
          '${coversRoot.path}${Platform.pathSeparator}${book.id}.jpg',
        )..writeAsBytesSync(book.coverImageBytes!);
        coverPath = outFile.path;
      }

      itemCompanions.add(
        LibraryItemsCompanion.insert(
          serverId: serverId,
          id: book.id,
          libraryId: localLibraryId,
          mediaType: const Value<String>('book'),
          title: book.title,
          authors: Value<String>(book.author),
          authorsJson: Value<String>(
            jsonEncode(
              book.author.isEmpty ? const <String>[] : <String>[book.author],
            ),
          ),
          durationSec: Value<double>(book.durationSec),
          numChapters: Value<int>(book.chapters.length),
          hasCover: Value<bool>(coverPath != null),
          localCoverPath: Value<String?>(coverPath),
          addedAtMs: Value<int>(nowMs),
          updatedAtMs: Value<int>(nowMs),
        ),
      );

      await _database.replaceChapters(serverId, book.id, <ChaptersCompanion>[
        for (var i = 0; i < book.chapters.length; i++)
          ChaptersCompanion.insert(
            serverId: serverId,
            libraryItemId: book.id,
            chapterIndex: i,
            title: book.chapters[i].title,
            startSec: book.chapters[i].startSec,
            endSec: book.chapters[i].endSec,
          ),
      ]);

      final totalBytes = book.tracks.fold<int>(
        0,
        (sum, t) => sum + t.sizeBytes,
      );
      await _database.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: serverId,
          libraryItemId: book.id,
          status: 'completed',
          bytesDownloaded: Value<int>(totalBytes),
          totalBytes: Value<int>(totalBytes),
          trackCount: Value<int>(book.tracks.length),
          completedTracks: Value<int>(book.tracks.length),
          createdAtMs: nowMs,
          updatedAtMs: nowMs,
        ),
      );

      await _database.replaceDownloadedTracks(
        serverId,
        book.id,
        <DownloadedTracksCompanion>[
          for (final track in book.tracks)
            DownloadedTracksCompanion.insert(
              serverId: serverId,
              libraryItemId: book.id,
              trackIndex: track.index,
              ino: 'local_${track.index}',
              title: track.title,
              contentUrl: Uri.file(track.filePath).toString(),
              localPath: track.filePath,
              startOffsetSec: Value<double>(track.startOffsetSec),
              durationSec: Value<double>(track.durationSec),
              expectedBytes: Value<int>(track.sizeBytes),
              downloadedBytes: Value<int>(track.sizeBytes),
              isComplete: const Value<bool>(true),
            ),
        ],
      );
    }

    await _database.upsertLibraryItems(serverId, itemCompanions);
    await _database.pruneLibraryItemsNotIn(serverId, localLibraryId, keepIds);

    _logger.info(
      'Local scan complete: ${discovered.length} audiobook(s)',
      scope: 'local_media',
    );
    return discovered.length;
  }

  Future<void> _scanDirectory(
    Directory dir,
    List<LocalScannedBook> out, {
    int depth = 0,
  }) async {
    if (depth > 6) return;
    final List<FileSystemEntity> entries;
    try {
      entries = dir.listSync(followLinks: false);
    } on FileSystemException catch (err) {
      _logger.fine(
        'Skipping unreadable local directory ${dir.path}: $err',
        scope: 'local_media',
      );
      return;
    }
    final m4bFiles = <File>[];
    final multiTrackFiles = <File>[];
    final subdirs = <Directory>[];
    String? folderCover;

    for (final entity in entries) {
      if (entity is Directory) {
        subdirs.add(entity);
      } else if (entity is File) {
        final name = _basename(entity.path);
        final lower = name.toLowerCase();
        if (_coverFileNames.contains(lower)) {
          folderCover ??= entity.path;
        } else if (lower.endsWith('.m4b')) {
          m4bFiles.add(entity);
        } else if (_multiTrackExts.any(lower.endsWith)) {
          multiTrackFiles.add(entity);
        }
      }
    }

    for (final file in m4bFiles) {
      final meta = await Mp4ChapterParser.parseFile(file.path);
      final stat = file.statSync();
      final title = meta.title ?? _stem(file.path);
      final duration = meta.durationSec > 0 ? meta.durationSec : 1.0;
      final chapters = meta.chapters.isNotEmpty
          ? meta.chapters
          : <LocalScannedChapter>[
              LocalScannedChapter(title: title, startSec: 0, endSec: duration),
            ];
      out.add(
        LocalScannedBook(
          id: _stableId(file.path),
          title: title,
          author: meta.author ?? '',
          folderPath: dir.path,
          durationSec: duration,
          tracks: <LocalScannedTrack>[
            LocalScannedTrack(
              index: 0,
              title: title,
              filePath: file.path,
              startOffsetSec: 0,
              durationSec: duration,
              sizeBytes: stat.size,
            ),
          ],
          chapters: chapters,
          coverImageBytes: meta.coverBytes,
          coverFilePath: folderCover,
        ),
      );
    }

    if (multiTrackFiles.isNotEmpty) {
      final parsedTracks =
          <
            ({
              File file,
              int? trackNum,
              String title,
              String? author,
              String? album,
              double? durationSec,
              Uint8List? coverBytes,
              List<LocalScannedChapter> chapters,
            })
          >[];
      for (final file in multiTrackFiles) {
        final lower = file.path.toLowerCase();
        if (lower.endsWith('.mp3')) {
          final id3 = await Id3MetadataParser.parseFile(file.path);
          parsedTracks.add((
            file: file,
            trackNum: id3.trackNumber,
            title: id3.title ?? _stem(file.path),
            author: id3.author,
            album: id3.album,
            durationSec: null,
            coverBytes: id3.coverBytes,
            chapters: id3.chapters,
          ));
        } else if (lower.endsWith('.m4a')) {
          final mp4 = await Mp4ChapterParser.parseFile(file.path);
          parsedTracks.add((
            file: file,
            trackNum: null,
            title: mp4.title ?? _stem(file.path),
            author: mp4.author,
            album: mp4.album,
            durationSec: mp4.durationSec > 0 ? mp4.durationSec : null,
            coverBytes: mp4.coverBytes,
            chapters: mp4.chapters,
          ));
        } else {
          parsedTracks.add((
            file: file,
            trackNum: null,
            title: _stem(file.path),
            author: null,
            album: null,
            durationSec: null,
            coverBytes: null,
            chapters: const <LocalScannedChapter>[],
          ));
        }
      }
      parsedTracks.sort((a, b) {
        if (a.trackNum != null && b.trackNum != null) {
          final cmp = a.trackNum!.compareTo(b.trackNum!);
          if (cmp != 0) return cmp;
        }
        return _basename(a.file.path).compareTo(_basename(b.file.path));
      });

      final firstTrack = parsedTracks.first;
      final bookTitle = firstTrack.album ?? _basename(dir.path);
      final author = firstTrack.author ?? '';
      final coverBytes = parsedTracks
          .map((t) => t.coverBytes)
          .whereType<Uint8List>()
          .firstOrNull;
      final tracks = <LocalScannedTrack>[];
      final fallbackChapters = <LocalScannedChapter>[];
      final embeddedChapters = <LocalScannedChapter>[];
      var offset = 0.0;

      for (var i = 0; i < parsedTracks.length; i++) {
        final entry = parsedTracks[i];
        var size = 0;
        try {
          size = entry.file.statSync().size;
        } on FileSystemException {
          size = 0;
        }
        final estDur =
            entry.durationSec ??
            (size > 0 ? (size / 16000.0).clamp(1.0, 86400.0) : 1.0);
        tracks.add(
          LocalScannedTrack(
            index: i,
            title: entry.title,
            filePath: entry.file.path,
            startOffsetSec: offset,
            durationSec: estDur,
            sizeBytes: size,
          ),
        );
        fallbackChapters.add(
          LocalScannedChapter(
            title: entry.title,
            startSec: offset,
            endSec: offset + estDur,
          ),
        );
        for (final ch in entry.chapters) {
          embeddedChapters.add(
            LocalScannedChapter(
              title: ch.title,
              startSec: offset + ch.startSec,
              endSec: offset + ch.endSec,
            ),
          );
        }
        offset += estDur;
      }

      out.add(
        LocalScannedBook(
          id: _stableId(dir.path),
          title: bookTitle,
          author: author,
          folderPath: dir.path,
          durationSec: offset,
          tracks: tracks,
          chapters: embeddedChapters.isNotEmpty
              ? embeddedChapters
              : fallbackChapters,
          coverImageBytes: coverBytes,
          coverFilePath: folderCover,
        ),
      );
    }

    for (final subdir in subdirs) {
      await _scanDirectory(subdir, out, depth: depth + 1);
    }
  }

  static String _stableId(String path) {
    final digest = sha1.convert(utf8.encode(path)).toString();
    return 'local_${digest.substring(0, 16)}';
  }

  static String _basename(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final parts = normalized.split('/').where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? path : parts.last;
  }

  static String _stem(String path) {
    final name = _basename(path);
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }
}
