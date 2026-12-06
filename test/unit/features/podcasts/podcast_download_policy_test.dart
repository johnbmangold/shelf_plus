import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_download_policy.dart';
import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

void main() {
  PodcastEpisodeSummary buildEpisode({
    required String id,
    required int publishedAtMs,
    String audioIno = 'ino-1',
    bool isFinished = false,
  }) {
    return PodcastEpisodeSummary(
      id: id,
      serverId: 'srv-1',
      libraryItemId: 'pod-1',
      title: 'Episode $id',
      publishedAtMs: publishedAtMs,
      addedAtMs: publishedAtMs,
      durationSec: 1800,
      sizeBytes: 10000,
      audioIno: audioIno,
      audioFilename: '$id.mp3',
      progress: isFinished
          ? const BookProgress(
              positionSec: 1800,
              durationSec: 1800,
              progress: 1,
              isFinished: true,
              hideFromContinueListening: false,
              updatedAtMs: 5000,
            )
          : null,
    );
  }

  group('PodcastDownloadPolicy', () {
    test('selects newest unplayed episodes not already downloaded', () {
      final episodes = <PodcastEpisodeSummary>[
        buildEpisode(id: 'ep-1', publishedAtMs: 1000),
        buildEpisode(id: 'ep-2', publishedAtMs: 2000),
        buildEpisode(id: 'ep-3', publishedAtMs: 3000, isFinished: true),
        buildEpisode(id: 'ep-4', publishedAtMs: 4000),
        buildEpisode(id: 'ep-5', publishedAtMs: 5000, audioIno: ''),
      ];

      final selected = PodcastDownloadPolicy.selectEpisodesToAutoDownload(
        episodes: episodes,
        existingDownloadEpisodeIds: const <String>{'ep-4'},
        autoDownloadCount: 2,
      );

      check(selected.map((e) => e.id).toList())
          .deepEquals(const <String>['ep-2', 'ep-1']);
    });

    test('returns empty list when autoDownloadCount is 0', () {
      final selected = PodcastDownloadPolicy.selectEpisodesToAutoDownload(
        episodes: <PodcastEpisodeSummary>[
          buildEpisode(id: 'ep-1', publishedAtMs: 1000),
        ],
        existingDownloadEpisodeIds: const <String>{},
        autoDownloadCount: 0,
      );
      check(selected).isEmpty;
    });

    test('selects only finished downloaded episodes for cleanup', () {
      final episodes = <PodcastEpisodeSummary>[
        buildEpisode(id: 'ep-1', publishedAtMs: 1000, isFinished: true),
        buildEpisode(id: 'ep-2', publishedAtMs: 2000),
        buildEpisode(id: 'ep-3', publishedAtMs: 3000, isFinished: true),
      ];

      final toCleanup = PodcastDownloadPolicy.selectPlayedEpisodesToCleanup(
        episodes: episodes,
        downloadedEpisodeIds: const <String>{'ep-1', 'ep-2'},
        autoDeletePlayed: true,
      );
      check(toCleanup).deepEquals(const <String>['ep-1']);

      final disabled = PodcastDownloadPolicy.selectPlayedEpisodesToCleanup(
        episodes: episodes,
        downloadedEpisodeIds: const <String>{'ep-1', 'ep-2'},
        autoDeletePlayed: false,
      );
      check(disabled).isEmpty;
    });
  });
}
