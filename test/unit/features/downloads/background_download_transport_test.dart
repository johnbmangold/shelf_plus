import 'dart:io';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/downloads/data/background_download_transport.dart';

class _FakeBackgroundDownloaderClient implements BackgroundDownloaderClient {
  new({
    required this.outcome,
    this.progressUpdates = const <double>[0.25, 0.75, 1],
    this.reportedExpectedFileSize = 2048,
  });

  final BackgroundDownloadOutcome outcome;
  final List<double> progressUpdates;
  final int expectedFileSize = 2048;
  final int reportedExpectedFileSize;

  String? lastUrl;
  String? lastDirectory;
  String? lastFilename;
  Map<String, String>? lastHeaders;
  bool? lastRequiresWiFi;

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
    lastUrl = url;
    lastDirectory = directory;
    lastFilename = filename;
    lastHeaders = headers;
    lastRequiresWiFi = requiresWiFi;

    for (final progress in progressUpdates) {
      onProgress?.call(progress, reportedExpectedFileSize);
    }

    if (outcome.status == BackgroundDownloadStatus.complete) {
      final file = File('$directory${Platform.pathSeparator}$filename');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(List<int>.filled(expectedFileSize, 42));
    }
    return outcome;
  }
}

void main() {
  group('BackgroundDownloadTransport', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('shelf_plus_bg_dl_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'forwards headers, reports progress, and returns final file bytes',
      () async {
        final client = _FakeBackgroundDownloaderClient(
          outcome: const BackgroundDownloadOutcome(
            status: BackgroundDownloadStatus.complete,
          ),
        );
        final transport = BackgroundDownloadTransport(
          loadHeaders: () async => <String, String>{
            'Authorization': 'Bearer token-123',
            'CF-Access-Client-Id': 'proxy-id',
          },
          client: client,
        );

        final progressEvents = <(int, int)>[];
        final destPath = '${tempDir.path}${Platform.pathSeparator}track01.m4b';
        final result = await transport.downloadTrack(
          url: 'https://abs.example.com/api/items/book-1/file/f-1',
          destinationPath: destPath,
          existingBytes: 0,
          cancelToken: CancelToken(),
          onProgress: (received, total) =>
              progressEvents.add((received, total)),
        );

        check(client.lastFilename).equals('track01.m4b');
        check(client.lastHeaders).isNotNull().deepEquals(<String, String>{
          'Authorization': 'Bearer token-123',
          'CF-Access-Client-Id': 'proxy-id',
        });
        check(progressEvents).isNotEmpty;
        check(progressEvents.last).equals((2048, 2048));
        check(result.finalPath).equals(destPath);
        check(result.totalBytes).equals(2048);
      },
    );

    test('throws DioException.requestCancelled when canceled', () async {
      final client = _FakeBackgroundDownloaderClient(
        outcome: const BackgroundDownloadOutcome(
          status: BackgroundDownloadStatus.canceled,
        ),
        progressUpdates: const <double>[],
      );
      final transport = BackgroundDownloadTransport(
        loadHeaders: () async => const <String, String>{},
        client: client,
      );

      DioException? caught;
      try {
        await transport.downloadTrack(
          url: 'https://abs.example.com/file.m4b',
          destinationPath: '${tempDir.path}${Platform.pathSeparator}t.m4b',
          existingBytes: 0,
          cancelToken: CancelToken(),
        );
      } on DioException catch (err) {
        caught = err;
      }
      check(caught?.type).equals(DioExceptionType.cancel);
    });

    test('throws StateError when background transfer fails', () async {
      final client = _FakeBackgroundDownloaderClient(
        outcome: const BackgroundDownloadOutcome(
          status: BackgroundDownloadStatus.failed,
          errorMessage: 'HTTP 502',
        ),
        progressUpdates: const <double>[],
      );
      final transport = BackgroundDownloadTransport(
        loadHeaders: () async => const <String, String>{},
        client: client,
      );

      await check(
        transport.downloadTrack(
          url: 'https://abs.example.com/file.m4b',
          destinationPath: '${tempDir.path}${Platform.pathSeparator}t.m4b',
          existingBytes: 0,
          cancelToken: CancelToken(),
        ),
      ).throws<StateError>();
    });

    test(
      'falls back to expectedBytes for progress when client reports -1',
      () async {
        final client = _FakeBackgroundDownloaderClient(
          outcome: const BackgroundDownloadOutcome(
            status: BackgroundDownloadStatus.complete,
          ),
          reportedExpectedFileSize: -1,
        );
        final transport = BackgroundDownloadTransport(
          loadHeaders: () async => const <String, String>{},
          client: client,
        );

        final progressEvents = <(int, int)>[];
        final destPath = '${tempDir.path}${Platform.pathSeparator}track02.m4b';
        await transport.downloadTrack(
          url: 'https://abs.example.com/api/items/book-1/file/f-2/download',
          destinationPath: destPath,
          existingBytes: 0,
          expectedBytes: 2048,
          cancelToken: CancelToken(),
          onProgress: (received, total) =>
              progressEvents.add((received, total)),
        );

        check(progressEvents).contains((512, 2048));
        check(progressEvents).contains((1536, 2048));
        check(progressEvents.last).equals((2048, 2048));
      },
    );

    test('buildAudioFileUrl targets Audiobookshelf /download endpoint', () {
      check(
        AbsApiClient.buildAudioFileUrl(
          baseUrl: 'https://abs.example.com/audiobooks',
          itemId: 'item-1',
          ino: 'ino-42',
        ),
      ).equals(
        'https://abs.example.com/audiobooks/api/items/item-1/file/ino-42/download',
      );
    });
  });
}
