import 'dart:convert';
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
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/library/data/library_repository_impl.dart';
import 'package:shelf_plus/features/sync/presentation/offline_sync_controller.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';

class _PodcastMockAdapter implements HttpClientAdapter {
  final List<String> patchedPaths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (options.method == 'PATCH' && path.startsWith('/api/me/progress/')) {
      patchedPaths.add(path);
      return ResponseBody.fromString(
        '{}',
        200,
        headers: const <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      );
    }
    if (path == '/api/libraries') {
      return _json(<String, Object?>{
        'libraries': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'lib-pod',
            'name': 'Podcasts',
            'mediaType': 'podcast',
            'icon': 'podcast',
            'displayOrder': 1,
          },
        ],
      });
    }
    if (path == '/api/libraries/lib-pod/items') {
      return _json(<String, Object?>{
        'total': 1,
        'page': 0,
        'limit': 50,
        'results': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'pod-1',
            'libraryId': 'lib-pod',
            'mediaType': 'podcast',
            'addedAt': 1000,
            'updatedAt': 2000,
            'media': <String, Object?>{
              'metadata': <String, Object?>{
                'title': 'Dart Daily',
                'author': 'Flutter Team',
              },
              'episodes': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 'ep-1',
                  'title': 'Null Safety Deep Dive',
                  'publishedAt': 5000,
                  'addedAt': 5000,
                  'duration': 1800,
                  'audioFile': <String, Object?>{
                    'ino': 'ino-ep-1',
                    'duration': 1800,
                    'mimeType': 'audio/mpeg',
                    'metadata': <String, Object?>{
                      'filename': 'ep1.mp3',
                      'size': 25000000,
                    },
                  },
                },
              ],
            },
          },
        ],
      });
    }
    if (path == '/api/me') {
      return _json(<String, Object?>{
        'mediaProgress': <Map<String, Object?>>[
          <String, Object?>{
            'libraryItemId': 'pod-1',
            'episodeId': 'ep-1',
            'duration': 1800,
            'currentTime': 600,
            'progress': 0.333,
            'isFinished': false,
            'hideFromContinueListening': false,
            'lastUpdate': 6000,
          },
        ],
        'bookmarks': const <Object?>[],
      });
    }
    return _json(const <String, Object?>{});
  }

  ResponseBody _json(Map<String, Object?> body) => ResponseBody.fromString(
    jsonEncode(body),
    200,
    headers: const <String, List<String>>{
      'content-type': <String>['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  test('AbsBookItemDto parses podcast author and episodes', () {
    final dto = AbsBookItemDto.fromJson(const <String, dynamic>{
      'id': 'pod-1',
      'libraryId': 'lib-pod',
      'mediaType': 'podcast',
      'media': <String, dynamic>{
        'metadata': <String, dynamic>{
          'title': 'Show Title',
          'author': 'Host Name',
        },
        'episodes': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'ep-1',
            'title': 'Pilot',
            'publishedAt': 1000,
            'audioFile': <String, dynamic>{
              'ino': 'ino-1',
              'duration': 900,
              'metadata': <String, dynamic>{
                'filename': 'pilot.mp3',
                'size': 1234,
              },
            },
          },
        ],
      },
    });

    check(dto.mediaType).equals('podcast');
    check(dto.authors.first.name).equals('Host Name');
    check(dto.episodes).length.equals(1);
    check(dto.episodes.first.audioIno).equals('ino-1');
    check(dto.episodes.first.durationSec).equals(900);
  });

  test('LibraryRepositoryImpl syncs podcast library, episodes, progress, '
      'and marks episode finished', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final adapter = _PodcastMockAdapter();
    final apiClient = AbsApiClient.create(
      loadBaseUrl: () async => 'https://abs.example.com',
      loadTokens: () async => const AuthTokens(accessToken: 'tok'),
      saveTokens: (_) async {},
      loadCustomHeaders: () async => const <String, String>{},
      onSessionExpired: () async {},
      logger: AppLogger(),
      adapter: adapter,
    );
    final repo = LibraryRepositoryImpl(
      apiClient: apiClient,
      database: db,
      logger: AppLogger(),
    );
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: 'https://abs.example.com',
      displayName: 'ABS',
      userId: 'u1',
      username: 'alice',
      supportsRefreshTokens: false,
    );

    await repo.syncAll(session);

    final libs = await repo.watchLibraries('srv-1').first;
    check(libs).length.equals(1);
    check(libs.first.mediaType).equals('podcast');

    final items = await repo.watchBooks('srv-1', libraryId: 'lib-pod').first;
    check(items).length.equals(1);
    check(items.first.isPodcast).isTrue;

    final episodes = await repo.watchPodcastEpisodes('srv-1', 'pod-1').first;
    check(episodes).length.equals(1);
    check(episodes.first.id).equals('ep-1');
    check(episodes.first.progress?.positionSec).equals(600);

    await repo.setEpisodeFinished(
      session,
      'pod-1',
      'ep-1',
      isFinished: true,
      durationSec: 1800,
    );
    check(adapter.patchedPaths).contains('/api/me/progress/pod-1/ep-1');

    final updated = await repo.watchPodcastEpisodes('srv-1', 'pod-1').first;
    check(updated.first.isFinished).isTrue;
  });

  test(
    'OfflineSyncController flushes queued episode progress to episode endpoint',
    () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final adapter = _PodcastMockAdapter();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'ABS',
        userId: 'u1',
        username: 'alice',
        supportsRefreshTokens: false,
      );
      final authRepo = FakeAuthRepository(activeSession: session);
      final authController = AuthController(authRepository: authRepo);
      await authController.initialize();
      addTearDown(authController.dispose);

      final connectivity = FakeConnectivityService();
      addTearDown(connectivity.dispose);

      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => session.baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(),
        adapter: adapter,
      );

      await db.enqueueSyncMutation(
        serverId: 'srv-1',
        libraryItemId: 'pod-1',
        episodeId: 'ep-1',
        mutationType: 'progress',
        payloadJson: jsonEncode(const <String, Object?>{
          'currentTime': 900,
          'duration': 1800,
          'isFinished': false,
          'episodeId': 'ep-1',
        }),
        createdAtMs: 7000,
      );

      final syncController = OfflineSyncController(
        apiClient: apiClient,
        database: db,
        authController: authController,
        connectivityService: connectivity,
        logger: AppLogger(),
      );
      addTearDown(syncController.dispose);

      await syncController.flushPendingMutations();

      check(adapter.patchedPaths).contains('/api/me/progress/pod-1/ep-1');
      final progress = await db.getMediaProgress(
        'srv-1',
        'pod-1',
        episodeId: 'ep-1',
      );
      check(progress?.localPositionSec).equals(900);
      check(progress?.syncState).equals('synced');
    },
  );
}
