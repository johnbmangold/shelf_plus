import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shelf_plus/features/integrations/domain/media_browse_catalog.dart';
import 'package:shelf_plus/features/player/data/shelf_audio_handler.dart';
import 'package:shelf_plus/features/player/domain/audio_player_engine.dart';
import 'package:shelf_plus/features/player/domain/book_timeline_mapper.dart';
import 'package:shelf_plus/features/player/domain/headset_skip_action.dart';

class _FakeMediaBrowseCatalog implements MediaBrowseCatalog {
  bool activeServer = true;

  @override
  Future<bool> hasActiveServer() async => activeServer;

  final Map<String, List<MediaBrowseEntry>> childrenByParent =
      <String, List<MediaBrowseEntry>>{
        MediaBrowseIds.root: const <MediaBrowseEntry>[
          MediaBrowseEntry(
            id: MediaBrowseIds.continueListening,
            title: 'Continue Listening',
            playable: false,
          ),
        ],
        MediaBrowseIds.continueListening: <MediaBrowseEntry>[
          MediaBrowseEntry(
            id: MediaBrowseIds.bookId('item-1'),
            title: 'Project Hail Mary',
            subtitle: 'Andy Weir',
            playable: true,
            durationSec: 600,
            artUri: Uri.parse('https://abs.example/api/items/item-1/cover'),
            artHeaders: const <String, String>{'Authorization': 'Bearer tok'},
          ),
        ],
      };

  @override
  Future<List<MediaBrowseEntry>> getChildren(String parentMediaId) async {
    return childrenByParent[parentMediaId] ?? const <MediaBrowseEntry>[];
  }

  @override
  Future<MediaBrowseEntry?> getItem(String mediaId) async {
    for (final list in childrenByParent.values) {
      for (final entry in list) {
        if (entry.id == mediaId) return entry;
      }
    }
    return null;
  }

  @override
  Future<List<MediaBrowseEntry>> search(String query) async {
    if (query.toLowerCase().contains('hail')) {
      return childrenByParent[MediaBrowseIds.continueListening]!;
    }
    return const <MediaBrowseEntry>[];
  }
}

class _FakeShelfAudioBackend implements ShelfAudioBackend {
  final StreamController<PlaybackEvent> _events =
      StreamController<PlaybackEvent>.broadcast();
  final StreamController<bool> _playing = StreamController<bool>.broadcast();

  @override
  bool playing = false;

  @override
  ProcessingState processingState = ProcessingState.idle;

  @override
  int? currentIndex = 0;

  @override
  Duration position = Duration.zero;

  @override
  Duration bufferedPosition = Duration.zero;

  @override
  Duration? duration = const Duration(minutes: 10);

  @override
  double speed = 1;

  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  Duration? lastSeek;
  double? lastSpeed;

  @override
  Stream<PlaybackEvent> get playbackEventStream => _events.stream;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Future<void> play() async {
    playCalls++;
    playing = true;
    emitEvent();
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    playing = false;
    emitEvent();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    playing = false;
    processingState = ProcessingState.idle;
    emitEvent();
  }

  int? lastSeekIndex;

  @override
  Future<void> seek(Duration position, {int? index}) async {
    if (index != null) {
      currentIndex = index;
    }
    this.position = position;
    lastSeek = position;
    lastSeekIndex = index;
    emitEvent();
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
    lastSpeed = speed;
    emitEvent();
  }

  void emitEvent({int? currentIndex}) {
    _events.add(PlaybackEvent(currentIndex: currentIndex));
  }

  void emitPlaying(bool isPlaying) {
    playing = isPlaying;
    _playing.add(isPlaying);
  }

  Future<void> dispose() async {
    await _events.close();
    await _playing.close();
  }
}

void main() {
  group('ShelfAudioHandler', () {
    late _FakeShelfAudioBackend backend;
    late ShelfAudioHandler handler;

    setUp(() {
      backend = _FakeShelfAudioBackend();
      handler = ShelfAudioHandler(backend: backend);
    });

    tearDown(() async {
      await handler.dispose();
      await backend.dispose();
    });

    test('forwards transport, clamped rewind/fastForward, and speed', () async {
      handler.setNowPlaying(const MediaItem(id: 'item-1', title: 'Hail Mary'));
      check(handler.mediaItem.value?.id).equals('item-1');

      await handler.play();
      check(backend.playCalls).equals(1);
      check(handler.playbackState.value.playing).isTrue;

      await handler.setSpeed(1.5);
      check(backend.lastSpeed).equals(1.5);

      backend.position = const Duration(seconds: 5);
      await handler.rewind();
      check(backend.lastSeek).equals(Duration.zero);

      backend.position = const Duration(minutes: 9, seconds: 50);
      await handler.fastForward();
      check(backend.lastSeek).equals(const Duration(minutes: 10));

      await handler.seek(const Duration(seconds: 42));
      check(backend.lastSeek).equals(const Duration(seconds: 42));

      await handler.pause();
      check(backend.pauseCalls).equals(1);
      await handler.stop();
      check(backend.stopCalls).equals(1);
    });

    test('broadcasts all processing states and emits skip requests', () async {
      var nextCount = 0;
      var prevCount = 0;
      final subNext = handler.onSkipNextRequest.listen((_) => nextCount++);
      final subPrev = handler.onSkipPreviousRequest.listen((_) => prevCount++);

      await handler.skipToNext();
      await handler.skipToPrevious();
      await Future<void>.delayed(Duration.zero);
      check(nextCount).equals(1);
      check(prevCount).equals(1);

      for (final state in ProcessingState.values) {
        backend
          ..processingState = state
          ..emitEvent(currentIndex: 1);
      }
      await Future<void>.delayed(Duration.zero);
      check(handler.playbackState.value.processingState)
          .equals(AudioProcessingState.completed);
      check(handler.playbackState.value.queueIndex).equals(1);

      await subNext.cancel();
      await subPrev.cancel();
    });

    test(
      'replaceBackend switches control delegation and stream updates',
      () async {
        final replacement = _FakeShelfAudioBackend();
        addTearDown(replacement.dispose);

        await handler.replaceBackend(replacement);
        await handler.play();
        check(backend.playCalls).equals(0);
        check(replacement.playCalls).equals(1);
        check(handler.playbackState.value.playing).isTrue;

        // Old backend events should be ignored after replacement.
        backend
          ..processingState = ProcessingState.completed
          ..emitEvent(currentIndex: 99);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.queueIndex).isNull;

        replacement
          ..processingState = ProcessingState.ready
          ..emitEvent(currentIndex: 0);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.processingState)
            .equals(AudioProcessingState.ready);
        check(handler.playbackState.value.queueIndex).equals(0);
      },
    );

    test('updates rewind and fast-forward intervals dynamically', () async {
      handler.setSkipIntervals(
        rewindInterval: const Duration(seconds: 10),
        fastForwardInterval: const Duration(seconds: 45),
      );

      backend.position = const Duration(seconds: 30);
      await handler.fastForward();
      check(backend.lastSeek).equals(const Duration(seconds: 75));

      await handler.rewind();
      check(backend.lastSeek).equals(const Duration(seconds: 65));
    });

    test(
      'routes headset next/previous to interval skip when configured',
      () async {
        var nextCount = 0;
        var prevCount = 0;
        final subNext = handler.onSkipNextRequest.listen((_) => nextCount++);
        final subPrev = handler.onSkipPreviousRequest.listen(
          (_) => prevCount++,
        );
        addTearDown(subNext.cancel);
        addTearDown(subPrev.cancel);

        handler.headsetSkipAction = HeadsetSkipAction.skipInterval;
        backend.position = const Duration(seconds: 60);

        await handler.skipToNext();
        check(backend.lastSeek).equals(const Duration(seconds: 90));
        await handler.skipToPrevious();
        check(backend.lastSeek).equals(const Duration(seconds: 75));
        await Future<void>.delayed(Duration.zero);
        check(nextCount).equals(0);
        check(prevCount).equals(0);
      },
    );

    test('click handles media toggle, next, and previous buttons', () async {
      await handler.click();
      check(backend.playCalls).equals(1);
      await handler.click();
      check(backend.pauseCalls).equals(1);

      handler.headsetSkipAction = HeadsetSkipAction.skipInterval;
      backend.position = const Duration(seconds: 60);
      await handler.click(MediaButton.next);
      check(backend.lastSeek).equals(const Duration(seconds: 90));
      await handler.click(MediaButton.previous);
      check(backend.lastSeek).equals(const Duration(seconds: 75));
    });

    test(
      'exposes browse tree, item lookup, search, and play requests',
      () async {
        // Without a catalog, browse/search return empty safely.
        check(await handler.getChildren(MediaBrowseIds.root)).isEmpty;
        check(await handler.getMediaItem('book:item-1')).isNull;
        check(await handler.search('hail')).isEmpty;

        final catalogHandler = ShelfAudioHandler(
          backend: backend,
          browseCatalog: _FakeMediaBrowseCatalog(),
        );
        addTearDown(catalogHandler.dispose);

        final root = await catalogHandler.getChildren(MediaBrowseIds.root);
        check(root.length).equals(1);
        check(root.first.id).equals(MediaBrowseIds.continueListening);
        check(root.first.playable).equals(false);

        final items = await catalogHandler.getChildren(
          MediaBrowseIds.continueListening,
        );
        check(items.length).equals(1);
        check(items.first.id).equals('book:item-1');
        check(items.first.title).equals('Project Hail Mary');
        check(items.first.artist).equals('Andy Weir');
        check(items.first.playable).equals(true);
        check(items.first.duration).equals(const Duration(seconds: 600));
        check(items.first.artHeaders?['Authorization']).equals('Bearer tok');

        final single = await catalogHandler.getMediaItem('book:item-1');
        check(single?.title).equals('Project Hail Mary');

        final found = await catalogHandler.search('Hail');
        check(found.length).equals(1);
        check(found.first.id).equals('book:item-1');

        final playedIds = <String>[];
        final queries = <String>[];
        final subId = catalogHandler.onPlayMediaIdRequest.listen(playedIds.add);
        final subSearch = catalogHandler.onPlaySearchRequest.listen(
          queries.add,
        );
        addTearDown(subId.cancel);
        addTearDown(subSearch.cancel);

        await catalogHandler.playFromMediaId('book:item-1');
        await catalogHandler.playFromMediaId('raw-item-2');
        await catalogHandler.playFromSearch('  Hail Mary  ');
        await Future<void>.delayed(Duration.zero);

        check(playedIds).deepEquals(<String>['item-1', 'raw-item-2']);
        check(queries).deepEquals(<String>['Hail Mary']);
      },
    );

    test(
      'broadcasts playing transitions from playingStream without PlaybackEvent',
      () async {
        backend
          ..processingState = ProcessingState.ready
          ..emitEvent(currentIndex: 2);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.playing).isFalse;
        check(handler.playbackState.value.queueIndex).equals(2);
        check(handler.playbackState.value.controls).contains(MediaControl.play);

        backend.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.playing).isTrue;
        check(handler.playbackState.value.queueIndex).equals(2);
        check(handler.playbackState.value.controls)
            .contains(MediaControl.pause);

        backend.emitPlaying(false);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.playing).isFalse;
        check(handler.playbackState.value.controls).contains(MediaControl.play);

        final replacement = _FakeShelfAudioBackend()
          ..processingState = ProcessingState.ready;
        addTearDown(replacement.dispose);
        await handler.replaceBackend(replacement);

        replacement.emitPlaying(true);
        await Future<void>.delayed(Duration.zero);
        check(handler.playbackState.value.playing).isTrue;
        check(handler.playbackState.value.controls)
            .contains(MediaControl.pause);
      },
    );

    test(
      'maps multi-track positions and seeks across track boundaries',
      () async {
        handler.setBookTimeline(
          BookTimelineMapper(const <TrackSegment>[
            TrackSegment(index: 0, startOffsetSec: 0, durationSec: 300),
            TrackSegment(index: 1, startOffsetSec: 300, durationSec: 300),
          ]),
          totalDurationSec: 600,
        );

        backend
          ..processingState = ProcessingState.ready
          ..currentIndex = 1
          ..position = const Duration(seconds: 10)
          ..bufferedPosition = const Duration(seconds: 25)
          ..emitEvent(currentIndex: 1);
        await Future<void>.delayed(Duration.zero);

        // Book-level position = 300s + 10s = 310s.
        check(handler.playbackState.value.updatePosition)
            .equals(const Duration(seconds: 310));
        check(handler.playbackState.value.bufferedPosition)
            .equals(const Duration(seconds: 325));

        // Rewind 15s from 310s crosses back into Track 0 at 295s.
        await handler.rewind();
        check(backend.lastSeekIndex).equals(0);
        check(backend.lastSeek).equals(const Duration(seconds: 295));

        // Fast-forward 30s from 295s crosses into Track 1 at 25s.
        await handler.fastForward();
        check(backend.lastSeekIndex).equals(1);
        check(backend.lastSeek).equals(const Duration(seconds: 25));

        // Explicit book-level seek to 450s jumps to Track 1 at 150s.
        await handler.seek(const Duration(seconds: 450));
        check(backend.lastSeekIndex).equals(1);
        check(backend.lastSeek).equals(const Duration(seconds: 150));
      },
    );

    test(
      'reports auth-expired error when unauthenticated and clears on sign-in',
      () async {
        final catalog = _FakeMediaBrowseCatalog()..activeServer = false;
        final catalogHandler = ShelfAudioHandler(
          backend: backend,
          browseCatalog: catalog,
        );
        addTearDown(catalogHandler.dispose);

        final playedIds = <String>[];
        final queries = <String>[];
        final subId = catalogHandler.onPlayMediaIdRequest.listen(playedIds.add);
        final subSearch = catalogHandler.onPlaySearchRequest.listen(
          queries.add,
        );
        addTearDown(subId.cancel);
        addTearDown(subSearch.cancel);

        final root = await catalogHandler.getChildren(MediaBrowseIds.root);
        check(root).isEmpty;
        check(catalogHandler.playbackState.value.processingState)
            .equals(AudioProcessingState.error);
        check(catalogHandler.playbackState.value.errorCode)
            .equals(MediaErrorCodes.authenticationExpired);
        check(catalogHandler.playbackState.value.errorMessage).isNotNull();

        final searchResults = await catalogHandler.search('Hail');
        check(searchResults).isEmpty;
        check(catalogHandler.playbackState.value.processingState)
            .equals(AudioProcessingState.error);
        check(catalogHandler.playbackState.value.errorCode)
            .equals(MediaErrorCodes.authenticationExpired);

        await catalogHandler.playFromMediaId('book:item-1');
        await catalogHandler.playFromSearch('Hail');
        await catalogHandler.play();
        await Future<void>.delayed(Duration.zero);
        check(playedIds).isEmpty;
        check(queries).isEmpty;
        check(backend.playCalls).equals(0);

        // Once signed in, browsing succeeds and clears the auth error.
        catalog.activeServer = true;
        final loaded = await catalogHandler.getChildren(MediaBrowseIds.root);
        check(loaded.length).equals(1);
        check(catalogHandler.playbackState.value.processingState)
            .equals(AudioProcessingState.idle);
        check(catalogHandler.playbackState.value.errorCode).isNull;
      },
    );

    test(
      'cold-start play delegates to empty search resume when nothing loaded',
      () async {
        final catalogHandler = ShelfAudioHandler(
          backend: backend,
          browseCatalog: _FakeMediaBrowseCatalog(),
        );
        addTearDown(catalogHandler.dispose);

        final queries = <String>[];
        final sub = catalogHandler.onPlaySearchRequest.listen(queries.add);
        addTearDown(sub.cancel);

        await catalogHandler.play();
        await Future<void>.delayed(Duration.zero);

        check(backend.playCalls).equals(0);
        check(queries).deepEquals(<String>['']);
      },
    );

    test('reportError broadcasts error code and message', () {
      handler.reportError('Failed to load stream.');
      check(handler.playbackState.value.processingState)
          .equals(AudioProcessingState.error);
      check(handler.playbackState.value.errorCode)
          .equals(MediaErrorCodes.appError);
      check(handler.playbackState.value.errorMessage)
          .equals('Failed to load stream.');
    });

    test(
      'preserves repeatMode, shuffleMode, and captioningEnabled on broadcast',
      () async {
        handler.playbackState.add(
          handler.playbackState.value.copyWith(
            repeatMode: AudioServiceRepeatMode.one,
            shuffleMode: AudioServiceShuffleMode.all,
            captioningEnabled: true,
          ),
        );
        backend
          ..processingState = ProcessingState.ready
          ..emitEvent(currentIndex: 0);
        await Future<void>.delayed(Duration.zero);

        check(handler.playbackState.value.repeatMode)
            .equals(AudioServiceRepeatMode.one);
        check(handler.playbackState.value.shuffleMode)
            .equals(AudioServiceShuffleMode.all);
        check(handler.playbackState.value.captioningEnabled).isTrue;
      },
    );
  });
}
