import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/home_widget_api.g.dart';
import 'package:shelf_plus/features/integrations/data/pigeon_home_widget_bridge.dart';
import 'package:shelf_plus/features/integrations/domain/home_widget_bridge.dart';

class _FakeHomeWidgetHostApi extends HomeWidgetHostApi {
  final List<HomeWidgetPayload> updates = <HomeWidgetPayload>[];
  int clearCalls = 0;
  Exception? errorToThrow;

  @override
  Future<void> updateWidget(HomeWidgetPayload payload) async {
    if (errorToThrow != null) throw errorToThrow!;
    updates.add(payload);
  }

  @override
  Future<void> clearWidget() async {
    if (errorToThrow != null) throw errorToThrow!;
    clearCalls++;
  }
}

void main() {
  group('HomeWidgetSnapshot & NoOpHomeWidgetBridge', () {
    test('hasSameContent compares semantic fields ignoring updatedAtMs', () {
      const a = HomeWidgetSnapshot(
        itemId: 'item-1',
        title: 'Hail Mary',
        author: 'Andy Weir',
        chapterTitle: 'Chapter 1',
        progressRatio: 0.25,
        remainingSec: 3600,
        isPlaying: true,
        updatedAtMs: 1000,
      );
      const b = HomeWidgetSnapshot(
        itemId: 'item-1',
        title: 'Hail Mary',
        author: 'Andy Weir',
        chapterTitle: 'Chapter 1',
        progressRatio: 0.25,
        remainingSec: 3600,
        isPlaying: true,
        updatedAtMs: 9999,
      );
      const c = HomeWidgetSnapshot(
        itemId: 'item-1',
        title: 'Hail Mary',
        author: 'Andy Weir',
        chapterTitle: 'Chapter 1',
        progressRatio: 0.25,
        remainingSec: 3600,
        isPlaying: false,
        updatedAtMs: 9999,
      );

      check(a.hasSameContent(b)).isTrue;
      check(a.hasSameContent(c)).isFalse;
    });

    test('NoOpHomeWidgetBridge completes without throwing', () async {
      const bridge = NoOpHomeWidgetBridge();
      await bridge.updateSnapshot(
        const HomeWidgetSnapshot(
          itemId: 'item-1',
          title: 'Book',
          author: 'Author',
          progressRatio: 0,
          remainingSec: 0,
          isPlaying: false,
          updatedAtMs: 0,
        ),
      );
      await bridge.clear();
    });
  });

  group('PigeonHomeWidgetBridge', () {
    test('maps snapshot to clamped payload and forwards clear', () async {
      final api = _FakeHomeWidgetHostApi();
      final bridge = PigeonHomeWidgetBridge(
        api: api,
        logger: AppLogger(level: Level.FINE, forwardToDeveloperLog: false),
      );

      await bridge.updateSnapshot(
        const HomeWidgetSnapshot(
          itemId: 'item-1',
          title: 'Project Hail Mary',
          author: 'Andy Weir',
          chapterTitle: 'Chapter 2',
          progressRatio: 1.5,
          remainingSec: -10,
          isPlaying: true,
          coverPath: '/tmp/cover.jpg',
          updatedAtMs: 12345,
        ),
      );

      check(api.updates.length).equals(1);
      final payload = api.updates.first;
      check(payload.itemId).equals('item-1');
      check(payload.title).equals('Project Hail Mary');
      check(payload.author).equals('Andy Weir');
      check(payload.chapterTitle).equals('Chapter 2');
      check(payload.progressRatio).equals(1);
      check(payload.remainingSec).equals(0);
      check(payload.isPlaying).isTrue;
      check(payload.coverPath).equals('/tmp/cover.jpg');
      check(payload.updatedAtMs).equals(12345);

      await bridge.clear();
      check(api.clearCalls).equals(1);
    });

    test('swallows PlatformException and MissingPluginException', () async {
      final api = _FakeHomeWidgetHostApi();
      final bridge = PigeonHomeWidgetBridge(
        api: api,
        logger: AppLogger(level: Level.FINE, forwardToDeveloperLog: false),
      );

      api.errorToThrow = PlatformException(code: 'unavailable');
      await bridge.updateSnapshot(
        const HomeWidgetSnapshot(
          itemId: 'item-1',
          title: 'Book',
          author: 'Author',
          progressRatio: 0.5,
          remainingSec: 100,
          isPlaying: true,
          updatedAtMs: 1,
        ),
      );
      await bridge.clear();

      api.errorToThrow = MissingPluginException('missing');
      await bridge.updateSnapshot(
        const HomeWidgetSnapshot(
          itemId: 'item-1',
          title: 'Book',
          author: 'Author',
          progressRatio: 0.5,
          remainingSec: 100,
          isPlaying: true,
          updatedAtMs: 2,
        ),
      );
      await bridge.clear();
    });
  });
}
