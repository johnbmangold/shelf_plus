import 'dart:io';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';

import '../../../fakes/mock_abs_server.dart';

class _ErrorAdapter implements HttpClientAdapter {
  new(this.onFetch);

  final Future<ResponseBody> Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => onFetch(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  group('AbsApiClient', () {
    test('probes subpath server with required custom headers', () async {
      final server = await MockAbsServer.start(
        basePathPrefix: '/audiobookshelf',
        requiredHeaders: const <String, String>{
          'CF-Access-Client-Id': 'client-123',
          'CF-Access-Client-Secret': 'cf-super-secret',
        },
      );
      addTearDown(server.close);

      final logger = AppLogger(level: Level.FINE, forwardToDeveloperLog: false);
      final client = AbsApiClient.create(
        loadBaseUrl: () async => server.baseUrl,
        loadTokens: () async => null,
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: logger,
      );

      final probe = await client.probeServer(
        baseUrl: '${server.baseUrl}/',
        customHeaders: const <String, String>{
          'CF-Access-Client-Id': 'client-123',
          'CF-Access-Client-Secret': 'cf-super-secret',
        },
      );

      check(probe.normalizedBaseUrl).equals(server.baseUrl);
      check(probe.isInitialized).isTrue;
      check(probe.serverVersion).equals('2.26.0');
      check(probe.authMethods).deepEquals(<String>['local']);
      check(logger.exportAsText().contains('cf-super-secret')).isFalse;
    });

    test('maps proxy 403 on probe to proxyAuthRequired', () async {
      final server = await MockAbsServer.start(
        requiredHeaders: const <String, String>{'X-Proxy-Auth': 'yes'},
      );
      addTearDown(server.close);

      final client = AbsApiClient.create(
        loadBaseUrl: () async => null,
        loadTokens: () async => null,
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(forwardToDeveloperLog: false),
      );

      try {
        await client.probeServer(baseUrl: server.baseUrl);
        fail('Expected AbsApiException');
      } on AbsApiException catch (err) {
        check(err.kind).equals(AbsApiErrorKind.proxyAuthRequired);
      }
    });

    test('maps non-ABS ping payload to invalidServerResponse', () async {
      final server = await MockAbsServer.start()
        ..invalidPingPayload = true;
      addTearDown(server.close);

      final client = AbsApiClient.create(
        loadBaseUrl: () async => null,
        loadTokens: () async => null,
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(forwardToDeveloperLog: false),
      );

      try {
        await client.probeServer(baseUrl: server.baseUrl);
        fail('Expected AbsApiException');
      } on AbsApiException catch (err) {
        check(err.kind).equals(AbsApiErrorKind.invalidServerResponse);
      }
    });

    test(
      'logs in with v2.26+ refresh tokens and legacy token fallback',
      () async {
        final modernServer = await MockAbsServer.start();
        addTearDown(modernServer.close);

        final logger = AppLogger(
          level: Level.FINE,
          forwardToDeveloperLog: false,
        );
        final client = AbsApiClient.create(
          loadBaseUrl: () async => null,
          loadTokens: () async => null,
          saveTokens: (_) async {},
          loadCustomHeaders: () async => const <String, String>{},
          onSessionExpired: () async {},
          logger: logger,
        );

        final modern = await client.login(
          baseUrl: modernServer.baseUrl,
          username: 'reader',
          password: 'secret-password',
        );
        check(modern.supportsRefreshTokens).isTrue;
        check(modern.tokens).equals(
          const AuthTokens(
            accessToken: 'access_token_1',
            refreshToken: 'refresh_token_1',
          ),
        );
        check(modern.serverVersion).equals('2.26.0');
        check(logger.exportAsText().contains('secret-password')).isFalse;
        check(logger.exportAsText().contains('access_token_1')).isFalse;

        final legacyServer = await MockAbsServer.start(
          supportsRefreshTokens: false,
          serverVersion: '2.20.0',
        );
        addTearDown(legacyServer.close);

        final legacy = await client.login(
          baseUrl: legacyServer.baseUrl,
          username: 'reader',
          password: 'secret-password',
        );
        check(legacy.supportsRefreshTokens).isFalse;
        check(legacy.tokens.refreshToken).isNull;
        check(legacy.tokens.accessToken).equals('access_token_1');
      },
    );

    test('maps wrong credentials to invalidCredentials', () async {
      final server = await MockAbsServer.start();
      addTearDown(server.close);

      final client = AbsApiClient.create(
        loadBaseUrl: () async => null,
        loadTokens: () async => null,
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(forwardToDeveloperLog: false),
      );

      try {
        await client.login(
          baseUrl: server.baseUrl,
          username: 'reader',
          password: 'wrong',
        );
        fail('Expected AbsApiException');
      } on AbsApiException catch (err) {
        check(err.kind).equals(AbsApiErrorKind.invalidCredentials);
      }
    });

    test('maps invalid URLs and DioException variants accurately', () async {
      DioException? nextError;
      final adapter = _ErrorAdapter((options) async {
        throw nextError!;
      });

      final client = AbsApiClient.create(
        loadBaseUrl: () async => 'https://abs.example.com',
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(forwardToDeveloperLog: false),
        adapter: adapter,
      );

      // Invalid URL -> AbsApiErrorKind.invalidUrl
      try {
        await client.probeServer(baseUrl: 'not-a-valid-url');
        fail('Expected AbsApiException');
      } on AbsApiException catch (err) {
        check(err.kind).equals(AbsApiErrorKind.invalidUrl);
      }

      final cases = <(DioException Function(RequestOptions), AbsApiErrorKind)>[
        (
          (opts) => DioException.connectionTimeout(
            timeout: const Duration(seconds: 1),
            requestOptions: opts,
          ),
          AbsApiErrorKind.timeout,
        ),
        (
          (opts) => DioException.badCertificate(requestOptions: opts),
          AbsApiErrorKind.tlsCertificate,
        ),
        (
          (opts) => DioException.connectionError(
            requestOptions: opts,
            reason: 'refused',
          ),
          AbsApiErrorKind.unreachable,
        ),
        (
          (opts) => DioException.badResponse(
            statusCode: 403,
            requestOptions: opts,
            response: Response<Object?>(requestOptions: opts, statusCode: 403),
          ),
          AbsApiErrorKind.proxyAuthRequired,
        ),
        (
          (opts) => DioException.badResponse(
            statusCode: 500,
            requestOptions: opts,
            response: Response<Object?>(requestOptions: opts, statusCode: 500),
          ),
          AbsApiErrorKind.invalidServerResponse,
        ),
        (
          (opts) => DioException(
            requestOptions: opts,
            error: const HandshakeException('tls failed'),
          ),
          AbsApiErrorKind.tlsCertificate,
        ),
        (
          (opts) => DioException(
            requestOptions: opts,
            error: const SocketException('no route'),
          ),
          AbsApiErrorKind.unreachable,
        ),
        (
          (opts) =>
              DioException(requestOptions: opts, error: StateError('other')),
          AbsApiErrorKind.unknown,
        ),
      ];

      for (final (buildErr, expectedKind) in cases) {
        nextError = buildErr(
          RequestOptions(
            path: 'https://abs.example.com/api/me/listening-stats',
          ),
        );
        try {
          await client.fetchListeningStats(baseUrl: 'https://abs.example.com');
          fail('Expected AbsApiException for $expectedKind');
        } on AbsApiException catch (err) {
          check(err.kind).equals(expectedKind);
        }
      }

      // Empty response body on authenticated endpoints -> invalidServerResponse
      final emptyClient = AbsApiClient.create(
        loadBaseUrl: () async => 'https://abs.example.com',
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(forwardToDeveloperLog: false),
        adapter: _ErrorAdapter(
          (_) async => ResponseBody.fromString(
            '',
            200,
            headers: const <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          ),
        ),
      );

      // Empty response body on list/fallback endpoints returns empty/default.
      check(
        await emptyClient.fetchCollections(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
      ).isEmpty;
      check(
        await emptyClient.fetchPlaylists(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
      ).isEmpty;
      final fallbackBookmark = await emptyClient.createBookmark(
        baseUrl: 'https://abs.example.com',
        itemId: 'item-1',
        timeSec: 10,
        title: 'Note',
      );
      check(fallbackBookmark.libraryItemId).equals('item-1');
      check(fallbackBookmark.title).equals('Note');

      final emptyCalls = <Future<Object?> Function()>[
        () => emptyClient.fetchLibraries(baseUrl: 'https://abs.example.com'),
        () =>
            emptyClient.fetchListeningStats(baseUrl: 'https://abs.example.com'),
        () => emptyClient.fetchMe(baseUrl: 'https://abs.example.com'),
        () => emptyClient.fetchLibraryItems(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
        () => emptyClient.fetchItemExpanded(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
        ),
        () => emptyClient.createPlaylist(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
          name: 'P',
        ),
        () => emptyClient.updatePlaylist(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          name: 'P2',
        ),
        () => emptyClient.addPlaylistItem(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          libraryItemId: 'item-1',
        ),
        () => emptyClient.removePlaylistItem(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          libraryItemId: 'item-1',
        ),
        () => emptyClient.createCollection(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
          name: 'C',
        ),
        () => emptyClient.updateCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          name: 'C2',
        ),
        () => emptyClient.addBookToCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          bookId: 'book-1',
        ),
        () => emptyClient.removeBookFromCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          bookId: 'book-1',
        ),
        () => emptyClient.startPlaybackSession(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
          deviceId: 'dev-1',
        ),
      ];

      // Also verify DioException mapping across remaining endpoints.
      nextError = DioException.connectionError(
        requestOptions: RequestOptions(path: '/'),
        reason: 'offline',
      );
      final errorCalls = <Future<Object?> Function()>[
        () => client.fetchLibraries(baseUrl: 'https://abs.example.com'),
        () => client.fetchLibraryItems(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
        () => client.fetchItemExpanded(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
        ),
        () => client.fetchMe(baseUrl: 'https://abs.example.com'),
        () => client.fetchCollections(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
        () => client.startPlaybackSession(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
          deviceId: 'dev-1',
        ),
        () => client.createBookmark(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
          timeSec: 10,
          title: 'Note',
        ),
        () => client.deleteBookmark(
          baseUrl: 'https://abs.example.com',
          itemId: 'item-1',
          timeSec: 10,
        ),
        () => client.fetchPlaylists(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
        ),
        () => client.createPlaylist(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
          name: 'P',
        ),
        () => client.updatePlaylist(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          name: 'P2',
        ),
        () => client.deletePlaylist(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
        ),
        () => client.addPlaylistItem(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          libraryItemId: 'item-1',
        ),
        () => client.removePlaylistItem(
          baseUrl: 'https://abs.example.com',
          playlistId: 'pl-1',
          libraryItemId: 'item-1',
        ),
        () => client.createCollection(
          baseUrl: 'https://abs.example.com',
          libraryId: 'lib-1',
          name: 'C',
        ),
        () => client.updateCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          name: 'C2',
        ),
        () => client.deleteCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
        ),
        () => client.addBookToCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          bookId: 'book-1',
        ),
        () => client.removeBookFromCollection(
          baseUrl: 'https://abs.example.com',
          collectionId: 'col-1',
          bookId: 'book-1',
        ),
      ];
      for (final call in errorCalls) {
        try {
          await call();
          fail('Expected AbsApiException for DioException');
        } on AbsApiException catch (err) {
          check(err.kind).equals(AbsApiErrorKind.unreachable);
        }
      }

      for (final call in emptyCalls) {
        try {
          await call();
          fail('Expected AbsApiException for empty response');
        } on AbsApiException catch (err) {
          check(err.kind).equals(AbsApiErrorKind.invalidServerResponse);
        }
      }
    });
  });
}
