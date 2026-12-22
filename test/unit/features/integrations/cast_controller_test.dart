import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/features/integrations/data/cast_api.g.dart';
import 'package:shelf_plus/features/integrations/data/lan_media_proxy_server.dart';
import 'package:shelf_plus/features/integrations/data/pigeon_cast_service.dart';
import 'package:shelf_plus/features/integrations/domain/cast_service.dart';
import 'package:shelf_plus/features/integrations/presentation/cast_controller.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';

import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

class _FakeCastHostApi extends CastHostApi {
  int pickerCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int disconnectCalls = 0;
  double? lastSeek;
  double? lastSpeed;
  CastMediaRequest? lastLoaded;
  Exception? errorToThrow;

  @override
  Future<void> showDevicePicker() async {
    if (errorToThrow != null) throw errorToThrow!;
    pickerCalls++;
  }

  @override
  Future<void> loadMedia(CastMediaRequest request) async {
    if (errorToThrow != null) throw errorToThrow!;
    lastLoaded = request;
  }

  @override
  Future<void> play() async {
    if (errorToThrow != null) throw errorToThrow!;
    playCalls++;
  }

  @override
  Future<void> pause() async {
    if (errorToThrow != null) throw errorToThrow!;
    pauseCalls++;
  }

  @override
  Future<void> seek(double positionSec) async {
    if (errorToThrow != null) throw errorToThrow!;
    lastSeek = positionSec;
  }

  @override
  Future<void> setSpeed(double speed) async {
    if (errorToThrow != null) throw errorToThrow!;
    lastSpeed = speed;
  }

  @override
  Future<void> disconnect() async {
    if (errorToThrow != null) throw errorToThrow!;
    disconnectCalls++;
  }
}

void main() {
  group('CastState & NoOpCastService', () {
    test('CastState helpers and copyWith preserve and clear fields', () {
      const initial = CastState();
      check(initial.isConnected).isFalse;
      check(initial.isConnecting).isFalse;

      final connecting = initial.copyWith(
        status: CastStatus.connecting,
        deviceName: 'Kitchen Speaker',
        positionSec: 42,
        isPlaying: true,
        errorMessage: 'transient',
      );
      check(connecting.isConnecting).isTrue;
      check(connecting.isConnected).isFalse;
      check(connecting.deviceName).equals('Kitchen Speaker');
      check(connecting.positionSec).equals(42);
      check(connecting.isPlaying).isTrue;
      check(connecting.errorMessage).equals('transient');

      final cleared = connecting.copyWith(
        status: CastStatus.disconnected,
        clearDeviceName: true,
        clearError: true,
      );
      check(cleared.deviceName).isNull;
      check(cleared.errorMessage).isNull;
      check(cleared.positionSec).equals(42);
    });

    test('NoOpCastService completes all methods without throwing', () async {
      const service = NoOpCastService();
      check(service.currentState.status).equals(CastStatus.disconnected);
      check(await service.stateStream.isEmpty).isTrue;

      await service.showDevicePicker();
      await service.loadMedia(
        const CastMediaDescriptor(
          itemId: 'item-1',
          title: 'Book',
          author: 'Author',
          streamUrl: 'http://127.0.0.1/stream.mp3',
          contentType: 'audio/mpeg',
          positionSec: 0,
          durationSec: 100,
          playbackRate: 1,
        ),
      );
      await service.play();
      await service.pause();
      await service.seek(10);
      await service.setSpeed(1.25);
      await service.disconnect();
      await service.dispose();
    });
  });

  group('PigeonCastService', () {
    test(
      'forwards host calls, emits session snapshots, and handles errors',
      () async {
        final host = _FakeCastHostApi();
        final service = PigeonCastService(
          hostApi: host,
          logger: AppLogger(level: Level.FINE, forwardToDeveloperLog: false),
          registerFlutterApi: false,
        );
        addTearDown(service.dispose);

        final states = <CastState>[];
        final sub = service.stateStream.listen(states.add);
        addTearDown(sub.cancel);

        await service.showDevicePicker();
        await service.loadMedia(
          const CastMediaDescriptor(
            itemId: 'item-1',
            title: 'Hail Mary',
            author: 'Andy Weir',
            streamUrl: 'http://127.0.0.1/stream.mp3',
            contentType: 'audio/mpeg',
            positionSec: 120,
            durationSec: 3600,
            playbackRate: 1.25,
          ),
        );
        await service.play();
        await service.pause();
        await service.seek(200);
        await service.setSpeed(1.5);
        await service.disconnect();

        check(host.pickerCalls).equals(1);
        check(host.lastLoaded?.title).equals('Hail Mary');
        check(host.playCalls).equals(1);
        check(host.pauseCalls).equals(1);
        check(host.lastSeek).equals(200);
        check(host.lastSpeed).equals(1.5);
        check(host.disconnectCalls).equals(1);

        service.onSessionStateChanged(
          CastSessionSnapshot(
            status: CastConnectionStatus.connected,
            deviceName: 'Living Room Speaker',
            positionSec: 250,
            isPlaying: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        check(service.currentState.isConnected).isTrue;
        check(service.currentState.deviceName).equals('Living Room Speaker');
        check(states.length).equals(1);

        // Graceful PlatformException handling.
        host.errorToThrow = PlatformException(code: 'cast_unavailable');
        await service.showDevicePicker();
      },
    );
  });

  group('CastController', () {
    test(
      'hands off active book to Cast and restores position on disconnect',
      () async {
        final host = _FakeCastHostApi();
        final service = PigeonCastService(
          hostApi: host,
          registerFlutterApi: false,
        );
        final engine = FakeAudioPlayerEngine();
        final deps = createTestDependencies(audioPlayerEngine: engine);
        addTearDown(deps.dispose);

        final proxy = LanMediaProxyServer(
          bindAddress: InternetAddress.loopbackIPv4,
          lanAddressResolver: () async => '127.0.0.1',
        );
        final controller = CastController(
          castService: service,
          playerController: deps.playerController,
          proxyServer: proxy,
        );
        addTearDown(controller.dispose);

        await deps.playerController.playBook(
          AbsLibraryFixtures.bookOne,
          chapters: const <ChapterInfo>[
            ChapterInfo(index: 0, title: 'Ch 1', startSec: 0, endSec: 1800),
          ],
          startPositionSec: 120,
        );
        check(deps.playerController.isPlaying).isTrue;

        // Simulate Cast connecting.
        service.onSessionStateChanged(
          CastSessionSnapshot(
            status: CastConnectionStatus.connected,
            deviceName: 'Office Nest',
            positionSec: 120,
            isPlaying: true,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));

        check(controller.isConnected).isTrue;
        check(controller.deviceName).equals('Office Nest');
        check(deps.playerController.isPlaying).isFalse;
        check(host.lastLoaded).isNotNull();
        check(host.lastLoaded!.itemId).equals(AbsLibraryFixtures.bookOne.id);

        // Remote controls forward to host.
        await controller.togglePlayPause();
        check(host.pauseCalls).equals(1);
        await controller.seek(300);
        check(host.lastSeek).equals(300);

        // Simulate remote progress update then disconnect.
        service
          ..onSessionStateChanged(
            CastSessionSnapshot(
              status: CastConnectionStatus.connected,
              deviceName: 'Office Nest',
              positionSec: 450,
              isPlaying: false,
            ),
          )
          ..onSessionStateChanged(
            CastSessionSnapshot(
              status: CastConnectionStatus.disconnected,
              positionSec: 0,
              isPlaying: false,
            ),
          );
        await Future<void>.delayed(const Duration(milliseconds: 150));

        check(controller.isConnected).isFalse;
        check(proxy.isRunning).isFalse;
        check(deps.playerController.positionSec).equals(450);
      },
    );
  });
}
