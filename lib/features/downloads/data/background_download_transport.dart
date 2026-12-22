import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart' as bg;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/domain/download_transport.dart';

/// Final status of a background download transfer.
enum BackgroundDownloadStatus {
  /// Transfer completed successfully.
  complete,

  /// Transfer was canceled by the caller or OS.
  canceled,

  /// Transfer failed due to a network or storage error.
  failed,
}

/// Result returned by [BackgroundDownloaderClient.download].
@immutable
class BackgroundDownloadOutcome {
  /// Creates a [BackgroundDownloadOutcome].
  const new({required this.status, this.errorMessage});

  /// Final transfer status.
  final BackgroundDownloadStatus status;

  /// Optional failure description when [status] is
  /// [BackgroundDownloadStatus.failed].
  final String? errorMessage;
}

/// Progress callback invoked with normalized `[0.0, 1.0]` progress and
/// optional expected file size in bytes (`-1` when unknown).
typedef BackgroundProgressCallback = void Function(
  double progress,
  int expectedFileSize,
);

/// Thin client abstraction over `background_downloader`'s [bg.FileDownloader]
/// enabling unit testing without platform channels.
abstract interface class BackgroundDownloaderClient {
  /// Downloads [url] into [directory]/[filename] with [headers], reporting
  /// progress to [onProgress] and cancelling when [cancelToken] triggers.
  Future<BackgroundDownloadOutcome> download({
    required String url,
    required String directory,
    required String filename,
    required Map<String, String> headers,
    required CancelToken cancelToken,
    bool requiresWiFi = false,
    BackgroundProgressCallback? onProgress,
  });
}

/// Production [BackgroundDownloaderClient] backed by `background_downloader`
/// (`URLSession` on iOS, `WorkManager` on Android).
class FileDownloaderClient implements BackgroundDownloaderClient {
  /// Creates a [FileDownloaderClient].
  new({bg.FileDownloader? downloader})
    : _downloader = downloader ?? bg.FileDownloader();

  final bg.FileDownloader _downloader;

  @override
  Future<BackgroundDownloadOutcome> download({
    required String url,
    required String directory,
    required String filename,
    required Map<String, String> headers,
    required CancelToken cancelToken,
    bool requiresWiFi = false,
    BackgroundProgressCallback? onProgress,
  }) async {
    if (cancelToken.isCancelled) {
      return const BackgroundDownloadOutcome(
        status: BackgroundDownloadStatus.canceled,
      );
    }
    final task = bg.DownloadTask(
      url: url,
      filename: filename,
      directory: directory,
      baseDirectory: bg.BaseDirectory.root,
      headers: headers,
      requiresWiFi: requiresWiFi,
      allowPause: true,
      updates: bg.Updates.statusAndProgress,
      retries: 3,
    );

    var isDone = false;

    unawaited(
      cancelToken.whenCancel.then((_) async {
        if (isDone) return;
        await _downloader.cancelTaskWithId(task.taskId);
      }),
    );

    try {
      final result = await _downloader.download(
        task,
        onProgress: (progress) {
          if (progress >= 0 && progress <= 1) {
            onProgress?.call(progress, -1);
          }
        },
      );

      return switch (result.status) {
        bg.TaskStatus.complete => const BackgroundDownloadOutcome(
          status: BackgroundDownloadStatus.complete,
        ),
        bg.TaskStatus.canceled => const BackgroundDownloadOutcome(
          status: BackgroundDownloadStatus.canceled,
        ),
        _ => BackgroundDownloadOutcome(
          status: BackgroundDownloadStatus.failed,
          errorMessage: _describeFailure(result),
        ),
      };
    } finally {
      isDone = true;
    }
  }

  static String _describeFailure(bg.TaskStatusUpdate result) {
    final description = result.exception?.description.trim();
    if (description != null && description.isNotEmpty) {
      return description;
    }
    if (result.status == bg.TaskStatus.notFound) {
      return 'Audio file not found on server (HTTP 404).';
    }
    final statusCode = result.responseStatusCode;
    if (statusCode != null && statusCode > 0) {
      return 'Download failed (HTTP $statusCode).';
    }
    return 'Background download failed (${result.status.name}).';
  }
}

/// Native background [DownloadTransport] powered by `background_downloader`
/// (`URLSession` on iOS, `WorkManager` on Android) with custom header
/// forwarding.
class BackgroundDownloadTransport implements DownloadTransport {
  /// Creates a [BackgroundDownloadTransport].
  new({
    required this._loadHeaders,
    BackgroundDownloaderClient? client,
    this._logger,
  }) : _client = client ?? FileDownloaderClient();

  final Future<Map<String, String>> Function() _loadHeaders;
  final BackgroundDownloaderClient _client;
  final AppLogger? _logger;

  @override
  Future<DownloadTransferResult> downloadTrack({
    required String url,
    required String destinationPath,
    required int existingBytes,
    required CancelToken cancelToken,
    int expectedBytes = 0,
    bool wifiOnly = false,
    DownloadProgressCallback? onProgress,
  }) async {
    final destFile = File(destinationPath);
    await destFile.parent.create(recursive: true);

    final headers = await _loadHeaders();
    final filename = destFile.uri.pathSegments.lastWhere(
      (segment) => segment.isNotEmpty,
      orElse: () => 'track.bin',
    );
    final directory = destFile.parent.path;

    _logger?.fine(
      'Starting native background download for $filename',
      scope: 'downloads',
    );

    final outcome = await _client.download(
      url: url,
      directory: directory,
      filename: filename,
      headers: headers,
      cancelToken: cancelToken,
      requiresWiFi: wifiOnly,
      onProgress: (progress, expectedFileSize) {
        if (onProgress == null) return;
        final resolvedExpected = expectedFileSize > 0
            ? expectedFileSize
            : expectedBytes;
        if (resolvedExpected > 0) {
          final received = (progress * resolvedExpected).round().clamp(
            0,
            resolvedExpected,
          );
          onProgress(received, resolvedExpected);
        }
      },
    );

    if (cancelToken.isCancelled ||
        outcome.status == BackgroundDownloadStatus.canceled) {
      throw DioException.requestCancelled(
        requestOptions: RequestOptions(path: url),
        reason: cancelToken.cancelError?.error,
      );
    }

    if (outcome.status == BackgroundDownloadStatus.failed) {
      throw StateError(outcome.errorMessage ?? 'Background download failed');
    }

    if (!destFile.existsSync()) {
      throw StateError(
        'Background download completed but file missing at $destinationPath',
      );
    }

    final finalBytes = destFile.lengthSync();
    onProgress?.call(finalBytes, finalBytes);
    return DownloadTransferResult(
      finalPath: destinationPath,
      totalBytes: finalBytes,
    );
  }
}
