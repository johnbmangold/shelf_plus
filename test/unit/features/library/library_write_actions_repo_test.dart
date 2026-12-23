import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/library/data/library_repository_impl.dart';

void main() {
  group('Library write actions, playlists, collections & socket events', () {
    late HttpServer server;
    late String baseUrl;
    late AppDatabase db;
    late AbsApiClient apiClient;
    late LibraryRepositoryImpl repo;
    late ServerSession session;
    var failProgressPatch = false;

    setUp(() async {
      failProgressPatch = false;
      db = AppDatabase.inMemory();
      apiClient = AbsApiClient.create(
        loadBaseUrl: () async => baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok-1'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(),
      );
      repo = LibraryRepositoryImpl(
        apiClient: apiClient,
        database: db,
        logger: AppLogger(),
      );

      server = await shelf_io.serve(
        (request) async {
          final path = '/${request.url.path}';
          final method = request.method;
          final bodyStr = await request.readAsString();
          final body = bodyStr.isEmpty
              ? <String, dynamic>{}
              : jsonDecode(bodyStr) as Map<String, dynamic>;

          if (method == 'GET' && path == '/api/libraries/lib-1/playlists') {
            return Response.ok(
              jsonEncode(<String, Object?>{
                'results': <Map<String, Object?>>[
                  <String, Object?>{
                    'id': 'pl-1',
                    'libraryId': 'lib-1',
                    'name': 'Road Trip',
                    'items': <Map<String, Object?>>[
                      <String, Object?>{'libraryItemId': 'book-1'},
                    ],
                    'lastUpdate': 1000,
                  },
                ],
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'POST' && path == '/api/playlists') {
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': 'pl-new',
                'libraryId': body['libraryId'],
                'name': body['name'],
                'items': body['items'] ?? const <Object?>[],
                'lastUpdate': 2000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'PATCH' && path.startsWith('/api/playlists/')) {
            final id = path.split('/').last;
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': id,
                'libraryId': 'lib-1',
                'name': body['name'] ?? 'Renamed',
                'items': const <Object?>[],
                'lastUpdate': 3000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'POST' && path.endsWith('/item')) {
            final id = path.split('/')[3];
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': id,
                'libraryId': 'lib-1',
                'name': 'Road Trip',
                'items': <Map<String, Object?>>[
                  <String, Object?>{'libraryItemId': body['libraryItemId']},
                ],
                'lastUpdate': 4000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'DELETE' && path.contains('/api/playlists/')) {
            if (path.contains('/item/')) {
              final id = path.split('/')[3];
              return Response.ok(
                jsonEncode(<String, Object?>{
                  'id': id,
                  'libraryId': 'lib-1',
                  'name': 'Road Trip',
                  'items': const <Object?>[],
                  'lastUpdate': 5000,
                }),
                headers: <String, String>{'content-type': 'application/json'},
              );
            }
            return Response.ok('');
          }
          if (method == 'POST' && path == '/api/collections') {
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': 'col-new',
                'libraryId': body['libraryId'],
                'name': body['name'],
                'books': body['books'] ?? const <Object?>[],
                'lastUpdate': 2000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'PATCH' && path.startsWith('/api/collections/')) {
            final id = path.split('/').last;
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': id,
                'libraryId': 'lib-1',
                'name': body['name'] ?? 'Renamed Col',
                'books': const <Object?>[],
                'lastUpdate': 3000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'POST' && path.endsWith('/book')) {
            final id = path.split('/')[3];
            return Response.ok(
              jsonEncode(<String, Object?>{
                'id': id,
                'libraryId': 'lib-1',
                'name': 'Sci-Fi',
                'books': <Object?>[body['id']],
                'lastUpdate': 4000,
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          if (method == 'DELETE' && path.contains('/api/collections/')) {
            if (path.contains('/book/')) {
              final id = path.split('/')[3];
              return Response.ok(
                jsonEncode(<String, Object?>{
                  'id': id,
                  'libraryId': 'lib-1',
                  'name': 'Sci-Fi',
                  'books': const <Object?>[],
                  'lastUpdate': 5000,
                }),
                headers: <String, String>{'content-type': 'application/json'},
              );
            }
            return Response.ok('');
          }
          if (method == 'PATCH' && path.startsWith('/api/me/progress/')) {
            if (failProgressPatch) return Response.internalServerError();
            return Response.ok('');
          }
          if (method == 'GET' && path == '/api/me/listening-stats') {
            return Response.ok(
              jsonEncode(<String, Object?>{
                'totalTime': 3600,
                'today': 600,
                'days': <String, Object?>{'2026-12-05': 600},
                'dayOfWeek': <String, Object?>{'Saturday': 600},
                'items': <String, Object?>{
                  'book-1': <String, Object?>{
                    'id': 'book-1',
                    'timeListening': 3600,
                    'mediaMetadata': <String, Object?>{
                      'title': 'Dune',
                      'authorName': 'Frank Herbert',
                    },
                  },
                },
                'recentSessions': const <Object?>[],
              }),
              headers: <String, String>{'content-type': 'application/json'},
            );
          }
          return Response.notFound('not found');
        },
        InternetAddress.loopbackIPv4,
        0,
      );
      baseUrl = 'http://127.0.0.1:${server.port}';
      session = ServerSession(
        serverId: 'srv-1',
        baseUrl: baseUrl,
        displayName: 'Test',
        userId: 'u1',
        username: 'admin',
        userType: 'admin',
        supportsRefreshTokens: true,
      );
    });

    tearDown(() async {
      await server.close(force: true);
      await db.close();
    });

    test('executes playlist & collection CRUD and watches playlists', () async {
      final createdPl = await repo.createPlaylist(
        session,
        libraryId: 'lib-1',
        name: 'Favorites',
      );
      check(createdPl.id).equals('pl-new');
      await repo.updatePlaylist(session, playlistId: 'pl-new', name: 'Top');
      await repo.addPlaylistItem(
        session,
        playlistId: 'pl-new',
        itemId: 'book-1',
      );
      await repo.removePlaylistItem(
        session,
        playlistId: 'pl-new',
        itemId: 'book-1',
      );
      final watched = await repo.watchPlaylists('srv-1', 'lib-1').first;
      check(watched.length).equals(1);
      await repo.deletePlaylist(session, 'pl-new');
      final afterDelete = await repo.watchPlaylists('srv-1', 'lib-1').first;
      check(afterDelete.isEmpty).equals(true);

      final createdCol = await repo.createCollection(
        session,
        libraryId: 'lib-1',
        name: 'Sci-Fi',
      );
      check(createdCol.id).equals('col-new');
      await repo.updateCollection(
        session,
        collectionId: 'col-new',
        name: 'Classics',
      );
      await repo.addBookToCollection(
        session,
        collectionId: 'col-new',
        bookId: 'book-1',
      );
      await repo.removeBookFromCollection(
        session,
        collectionId: 'col-new',
        bookId: 'book-1',
      );
      await repo.deleteCollection(session, 'col-new');

      final stats = await apiClient.fetchListeningStats(baseUrl: baseUrl);
      check(stats.totalTimeSec).equals(3600);
      check(stats.items.length).equals(1);
      check(stats.items.first.title).equals('Dune');
    });

    test('setBookFinished syncs online and queues mutation offline', () async {
      await repo.setBookFinished(
        session,
        'book-1',
        isFinished: true,
        durationSec: 1200,
      );
      final synced = await db.getMediaProgress('srv-1', 'book-1');
      check(synced?.isFinished).equals(true);
      check(synced?.syncState).equals('synced');
      check(await db.getFinishedBookCount('srv-1')).equals(1);

      failProgressPatch = true;
      await repo.setBookFinished(
        session,
        'book-1',
        isFinished: false,
        durationSec: 1200,
      );
      final pending = await db.getMediaProgress('srv-1', 'book-1');
      check(pending?.isFinished).equals(false);
      check(pending?.syncState).equals('pendingPush');
      check(pending?.lastSyncedPositionSec).equals(1200);
      final mutations = await db.getPendingSyncMutations('srv-1');
      check(mutations.length).equals(1);
    });

    test('parses and applies playlist and collection socket events', () async {
      final plAdded = AbsSocketEventParser.parse(
        'playlist_added',
        <String, dynamic>{
          'id': 'pl-s1',
          'libraryId': 'lib-1',
          'name': 'Live PL',
          'items': const <Object?>[],
        },
      );
      check(plAdded).isA<PlaylistUpdatedEvent>();
      await repo.handleSocketEvent('srv-1', plAdded!);
      check((await repo.watchPlaylists('srv-1', 'lib-1').first).length)
          .equals(1);

      final plRemoved = AbsSocketEventParser.parse(
        'playlist_removed',
        <String, dynamic>{'id': 'pl-s1'},
      );
      check(plRemoved).isA<PlaylistRemovedEvent>();
      await repo.handleSocketEvent('srv-1', plRemoved!);
      check((await repo.watchPlaylists('srv-1', 'lib-1').first).isEmpty)
          .equals(true);

      final colAdded = AbsSocketEventParser.parse(
        'collection_added',
        <String, dynamic>{
          'id': 'col-s1',
          'libraryId': 'lib-1',
          'name': 'Live Col',
          'books': const <Object?>[],
        },
      );
      check(colAdded).isA<CollectionUpdatedEvent>();
      await repo.handleSocketEvent('srv-1', colAdded!);

      final colRemoved = AbsSocketEventParser.parse(
        'collection_removed',
        <String, dynamic>{'id': 'col-s1'},
      );
      check(colRemoved).isA<CollectionRemovedEvent>();
      await repo.handleSocketEvent('srv-1', colRemoved!);
    });
  });
}
