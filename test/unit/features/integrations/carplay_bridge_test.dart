import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/integrations/data/pigeon_carplay_bridge.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

class _StubBrowseCatalog implements MediaBrowseCatalog {
  @override
  Future<bool> hasActiveServer() async => true;

  @override
  Future<List<MediaBrowseEntry>> getChildren(String parentMediaId) async {
    if (parentMediaId == MediaBrowseIds.continueListening) {
      return const <MediaBrowseEntry>[
        MediaBrowseEntry(
          id: 'book:item-1',
          title: 'Project Hail Mary',
          subtitle: 'Andy Weir',
          playable: true,
          durationSec: 1800,
        ),
      ];
    }
    return const <MediaBrowseEntry>[];
  }

  @override
  Future<MediaBrowseEntry?> getItem(String mediaId) async => null;

  @override
  Future<List<MediaBrowseEntry>> search(String query) async =>
      const <MediaBrowseEntry>[];
}

void main() {
  group('PigeonCarPlayBridge', () {
    test(
      'maps browse catalog and delegates playback & speed actions',
      () async {
        final engine = FakeAudioPlayerEngine();
        final deps = createTestDependencies(audioPlayerEngine: engine);
        addTearDown(deps.dispose);

        final bridge = PigeonCarPlayBridge(
          browseCatalog: _StubBrowseCatalog(),
          playerController: deps.playerController,
          registerFlutterApi: false,
        );

        final children = await bridge.getChildren(
          MediaBrowseIds.continueListening,
        );
        check(children.length).equals(1);
        check(children.first.id).equals('book:item-1');
        check(children.first.title).equals('Project Hail Mary');
        check(children.first.subtitle).equals('Andy Weir');
        check(children.first.playable).isTrue;
        check(children.first.durationSec).equals(1800);

        await deps.playerController.playBook(
          AbsLibraryFixtures.bookOne,
          chapters: const <ChapterInfo>[
            ChapterInfo(index: 0, title: 'Ch 1', startSec: 0, endSec: 1800),
          ],
          startPositionSec: 100,
        );
        check(deps.playerController.isPlaying).isTrue;

        await bridge.togglePlayPause();
        check(deps.playerController.isPlaying).isFalse;

        await bridge.playFromSearch('');
        check(deps.playerController.isPlaying).isTrue;

        await bridge.skipForward();
        check(deps.playerController.positionSec).equals(130);

        await bridge.skipBackward();
        check(deps.playerController.positionSec).equals(115);

        // Cycle through speed presets and wrap back to 1.0x.
        await bridge.cyclePlaybackSpeed();
        check(deps.playerController.speed).equals(1.25);
        await bridge.cyclePlaybackSpeed();
        check(deps.playerController.speed).equals(1.5);
        await bridge.cyclePlaybackSpeed();
        check(deps.playerController.speed).equals(1.75);
        await bridge.cyclePlaybackSpeed();
        check(deps.playerController.speed).equals(2);
        await bridge.cyclePlaybackSpeed();
        check(deps.playerController.speed).equals(1);

        // playMediaId parses book: prefix safely.
        await bridge.playMediaId('book:item-1');
        await bridge.playMediaId('');
      },
    );
  });
}
