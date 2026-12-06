import 'dart:io';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_library_models.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/ebook_reader/data/ebook_download_service.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

class _EbookHttpAdapter implements HttpClientAdapter {
  int downloadCalls = 0;
  String? lastPath;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    downloadCalls++;
    lastPath = options.uri.path;
    return ResponseBody.fromBytes(
      Uint8List.fromList(<int>[80, 75, 3, 4, 1, 2, 3, 4]),
      200,
      headers: const <String, List<String>>{
        'content-type': <String>['application/epub+zip'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('AbsBookItemDto parses media.ebookFile metadata', () {
    final dto = AbsBookItemDto.fromJson(const <String, dynamic>{
      'id': 'book-1',
      'libraryId': 'lib-1',
      'mediaType': 'book',
      'media': <String, dynamic>{
        'metadata': <String, dynamic>{'title': 'Dune'},
        'ebookFile': <String, dynamic>{
          'ino': 'ino-ebook-1',
          'ebookFormat': 'EPUB',
          'metadata': <String, dynamic>{
            'filename': 'dune.epub',
            'size': 2048000,
          },
        },
      },
    });

    check(dto.ebookFile).isNotNull();
    check(dto.ebookFile!.ino).equals('ino-ebook-1');
    check(dto.ebookFile!.ebookFormat).equals('epub');
    check(dto.ebookFile!.sizeBytes).equals(2048000);
  });

  test(
    'EbookDownloadService downloads with subpath and caches locally',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('shelf_plus_eb_dl_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await db.upsertLibraryItems('srv-1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 'srv-1',
          id: 'book-1',
          libraryId: 'lib-1',
          title: 'Dune',
        ),
      ]);

      final adapter = _EbookHttpAdapter();
      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => 'https://abs.example.com/abs',
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(),
        adapter: adapter,
      );
      final service = EbookDownloadService(
        apiClient: apiClient,
        database: db,
        getEbooksRoot: () async => tempDir,
      );
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com/abs',
        displayName: 'ABS',
        userId: 'u1',
        username: 'alice',
        supportsRefreshTokens: false,
      );
      const book = BookSummary(
        id: 'book-1',
        serverId: 'srv-1',
        libraryId: 'lib-1',
        title: 'Dune',
        authorsDisplay: 'Frank Herbert',
        authorNames: <String>['Frank Herbert'],
        narratorsDisplay: '',
        narratorNames: <String>[],
        seriesRefs: <SeriesRef>[],
        genres: <String>[],
        durationSec: 3600,
        numChapters: 1,
        hasCover: false,
        addedAtMs: 1000,
        ebookIno: 'ino-ebook-1',
        ebookFormat: 'epub',
      );

      final firstPath = await service.ensureLocalEbook(
        session: session,
        book: book,
      );
      check(adapter.downloadCalls).equals(1);
      check(adapter.lastPath).equals('/abs/api/items/book-1/ebook');
      check(File(firstPath).existsSync()).isTrue;

      // Second call returns cached file without hitting network.
      final secondPath = await service.ensureLocalEbook(
        session: session,
        book: book,
      );
      check(secondPath).equals(firstPath);
      check(adapter.downloadCalls).equals(1);
    },
  );
}
