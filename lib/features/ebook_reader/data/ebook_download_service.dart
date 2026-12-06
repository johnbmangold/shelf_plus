import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

/// Downloads and caches companion e-book files (`.epub` / `.pdf`) on device
/// storage while preserving reverse-proxy subpaths and custom HTTP headers.
class EbookDownloadService {
  /// Creates an [EbookDownloadService].
  const new({
    required this._apiClient,
    required this._database,
    Future<Directory> Function()? getEbooksRoot,
  }) : _getEbooksRoot = getEbooksRoot ?? _defaultEbooksRoot;

  static Future<Directory> _defaultEbooksRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}ebooks');
  }

  final AbsApiClient _apiClient;
  final AppDatabase _database;
  final Future<Directory> Function() _getEbooksRoot;

  /// Ensures the companion e-book for [book] is cached locally and returns its
  /// file path.
  Future<String> ensureLocalEbook({
    required ServerSession session,
    required BookSummary book,
    void Function(double progress)? onProgress,
  }) async {
    final existingPath = book.ebookLocalPath;
    if (existingPath != null && existingPath.isNotEmpty) {
      final existingFile = File(existingPath);
      if (existingFile.existsSync() && existingFile.lengthSync() > 0) {
        return existingPath;
      }
    }

    final root = await _getEbooksRoot();
    final serverDir = Directory(
      '${root.path}${Platform.pathSeparator}${session.serverId}',
    );
    if (!serverDir.existsSync()) {
      serverDir.createSync(recursive: true);
    }

    final ext = (book.ebookFormat ?? 'epub').trim().toLowerCase();
    final safeExt = ext.isEmpty ? 'epub' : ext;
    final destPath =
        '${serverDir.path}${Platform.pathSeparator}${book.id}.$safeExt';
    final destFile = File(destPath);
    if (destFile.existsSync() && destFile.lengthSync() > 0) {
      await _database.updateEbookLocalPath(session.serverId, book.id, destPath);
      return destPath;
    }

    final partPath = '$destPath.part';
    final url = AbsApiClient.buildEbookUrl(
      baseUrl: session.baseUrl,
      itemId: book.id,
    );

    final partFile = File(partPath);
    try {
      await _apiClient.authenticatedDio.download(
        url,
        partPath,
        onReceiveProgress: (received, total) {
          if (onProgress != null && total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        },
      );
    } on Object catch (_) {
      if (partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } on Object {
          // Ignore best-effort cleanup failure.
        }
      }
      rethrow;
    }

    if (destFile.existsSync()) {
      destFile.deleteSync();
    }
    partFile.renameSync(destPath);
    await _database.updateEbookLocalPath(session.serverId, book.id, destPath);
    return destPath;
  }
}
