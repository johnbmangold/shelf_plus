import 'package:shelf_plus/features/podcasts/domain/podcast_models.dart';

/// Pure-Dart policy evaluator for podcast episode auto-download and
/// auto-cleanup of played episodes.
abstract final class PodcastDownloadPolicy {
  /// Selects up to [autoDownloadCount] newest unplayed episodes that have
  /// playable audio (`audioIno.isNotEmpty`) and are not already in
  /// [existingDownloadEpisodeIds].
  static List<PodcastEpisodeSummary> selectEpisodesToAutoDownload({
    required List<PodcastEpisodeSummary> episodes,
    required Set<String> existingDownloadEpisodeIds,
    required int autoDownloadCount,
  }) {
    if (autoDownloadCount <= 0 || episodes.isEmpty) {
      return const <PodcastEpisodeSummary>[];
    }

    final sorted = List<PodcastEpisodeSummary>.from(episodes)
      ..sort((a, b) {
        final pubCmp = b.publishedAtMs.compareTo(a.publishedAtMs);
        if (pubCmp != 0) return pubCmp;
        return b.addedAtMs.compareTo(a.addedAtMs);
      });

    final selected = <PodcastEpisodeSummary>[];
    for (final episode in sorted) {
      if (selected.length >= autoDownloadCount) break;
      if (episode.audioIno.isEmpty) continue;
      if (episode.isFinished) continue;
      if (existingDownloadEpisodeIds.contains(episode.id)) continue;
      selected.add(episode);
    }
    return List<PodcastEpisodeSummary>.unmodifiable(selected);
  }

  /// Selects downloaded episode IDs that are marked finished when
  /// [autoDeletePlayed] is enabled.
  static List<String> selectPlayedEpisodesToCleanup({
    required List<PodcastEpisodeSummary> episodes,
    required Set<String> downloadedEpisodeIds,
    required bool autoDeletePlayed,
  }) {
    if (!autoDeletePlayed || episodes.isEmpty || downloadedEpisodeIds.isEmpty) {
      return const <String>[];
    }

    return episodes
        .where(
          (episode) =>
              episode.isFinished && downloadedEpisodeIds.contains(episode.id),
        )
        .map((episode) => episode.id)
        .toList(growable: false);
  }
}
