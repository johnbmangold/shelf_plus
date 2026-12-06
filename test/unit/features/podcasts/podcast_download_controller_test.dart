import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/downloads/domain/download_models.dart';
import 'package:shelf_plus/features/downloads/presentation/download_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_connectivity_service.dart';
import '../../../fakes/fake_download_transport.dart';

class _EpisodeExpandedAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{
        'id': 'pod-1',
        'libraryId': 'lib-pod',
        'mediaType': 'podcast',
        'media': <String, Object?>{
          'metadata': <String, Object?>{'title': 'Tech Show'},
          'episodes': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'ep-1',
              'title': 'Episode 1',
              'publishedAt': 1000,
              'audioFile': <String, Object?>{
                'ino': 'ino-ep-1',
                'duration': 600,
                'metadata': <String, Object?>{
                  'filename': 'ep1.mp3',
                  'size': 2048,
                },
              },
            },
            <String, Object?>{
              'id': 'ep-2',
              'title': 'Episode 2',
              'publishedAt': 2000,
              'audioFile': <String, Object?>{
                'ino': 'ino-ep-2',
                'duration': 900,
                'metadata': <String, Object?>{
                  'filename': 'ep2.mp3',
                  'size': 2048,
                },
              },
            },
          ],
        },
      }),
      200,
      headers: const <String, List<String>>{
        'content-type': <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('DownloadController downloads podcast episode, applies policies, '
      'and cleans up played episodes', () async {
    final dlRoot = Directory.systemTemp.createTempSync('shelf_plus_pod_dl_');
    addTearDown(() {
      if (dlRoot.existsSync()) dlRoot.deleteSync(recursive: true);
    });

    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final logger = AppLogger();
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: 'https://abs.example.com',
      displayName: 'ABS',
      userId: 'u1',
      username: 'alice',
      supportsRefreshTokens: false,
    );
    final authController = AuthController(
      authRepository: FakeAuthRepository(activeSession: session),
    );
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
      logger: logger,
      adapter: _EpisodeExpandedAdapter(),
    );
    final transport = FakeDownloadTransport();
    final controller = DownloadController(
      apiClient: apiClient,
      database: db,
      authController: authController,
      connectivityService: connectivity,
      transport: transport,
      logger: logger,
      getDownloadsRoot: () async => dlRoot,
    );
    addTearDown(controller.dispose);

    const podcast = BookSummary(
      id: 'pod-1',
      serverId: 'srv-1',
      libraryId: 'lib-pod',
      mediaType: 'podcast',
      title: 'Tech Show',
      authorsDisplay: 'Host',
      authorNames: <String>['Host'],
      narratorsDisplay: '',
      narratorNames: <String>[],
      seriesRefs: <SeriesRef>[],
      genres: <String>[],
      durationSec: 0,
      numChapters: 0,
      hasCover: false,
      addedAtMs: 1000,
    );
    const ep1 = PodcastEpisodeSummary(
      id: 'ep-1',
      serverId: 'srv-1',
      libraryItemId: 'pod-1',
      title: 'Episode 1',
      publishedAtMs: 1000,
      addedAtMs: 1000,
      durationSec: 600,
      sizeBytes: 2048,
      audioIno: 'ino-ep-1',
      audioFilename: 'ep1.mp3',
    );
    const ep2 = PodcastEpisodeSummary(
      id: 'ep-2',
      serverId: 'srv-1',
      libraryItemId: 'pod-1',
      title: 'Episode 2',
      publishedAtMs: 2000,
      addedAtMs: 2000,
      durationSec: 900,
      sizeBytes: 2048,
      audioIno: 'ino-ep-2',
      audioFilename: 'ep2.mp3',
    );

    await controller.enqueueEpisodeDownload(podcast, ep1);
    await Future<void>.delayed(const Duration(milliseconds: 120));

    final tracks = await controller.resolveLocalEpisodeTracks(
      'srv-1',
      'pod-1',
      'ep-1',
    );
    check(tracks).isNotNull();
    check(tracks!).length.equals(1);
    check(File(tracks.first.localPath).existsSync()).isTrue;

    // Mark ep1 finished and run policies: should delete ep1 and enqueue ep2.
    const ep1Finished = PodcastEpisodeSummary(
      id: 'ep-1',
      serverId: 'srv-1',
      libraryItemId: 'pod-1',
      title: 'Episode 1',
      publishedAtMs: 1000,
      addedAtMs: 1000,
      durationSec: 600,
      sizeBytes: 2048,
      audioIno: 'ino-ep-1',
      audioFilename: 'ep1.mp3',
      progress: BookProgress(
        positionSec: 600,
        durationSec: 600,
        progress: 1,
        isFinished: true,
        hideFromContinueListening: false,
        updatedAtMs: 5000,
      ),
    );
    await controller.applyPodcastPoliciesForShow(
      podcast: podcast,
      episodes: const <PodcastEpisodeSummary>[ep1Finished, ep2],
      effectiveAutoDownloadCount: 1,
      effectiveAutoDeletePlayed: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));

    check(File(tracks.first.localPath).existsSync()).isFalse;
    final ep2Task = controller.taskForEpisode('pod-1', 'ep-2');
    check(ep2Task?.status).equals(DownloadStatus.completed.name);
  });
}
