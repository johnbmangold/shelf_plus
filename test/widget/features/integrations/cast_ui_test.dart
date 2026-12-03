import 'dart:async';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/integrations/domain/cast_service.dart';
import 'package:shelf_plus/features/integrations/presentation/cast_controller.dart';
import 'package:shelf_plus/features/player/presentation/full_player_screen.dart';

import '../../../helpers/pump_app.dart';

class _FakeCastService implements CastService {
  final StreamController<CastState> _controller =
      StreamController<CastState>.broadcast();
  CastState _state = const CastState();
  int pickerCalls = 0;
  int disconnectCalls = 0;

  void emit(CastState next) {
    _state = next;
    _controller.add(next);
  }

  @override
  CastState get currentState => _state;

  @override
  Stream<CastState> get stateStream => _controller.stream;

  @override
  Future<void> showDevicePicker() async {
    pickerCalls++;
  }

  @override
  Future<void> loadMedia(CastMediaDescriptor descriptor) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(double positionSec) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    emit(const CastState());
  }

  @override
  Future<void> dispose() => _controller.close();
}

void main() {
  group('FullPlayerScreen Cast UI', () {
    testWidgets('shows Cast button, triggers picker, and renders banner', (
      tester,
    ) async {
      final deps = createTestDependencies();
      addTearDown(deps.dispose);
      final fakeCast = _FakeCastService();
      final castController = CastController(
        castService: fakeCast,
        playerController: deps.playerController,
      );
      addTearDown(castController.dispose);

      await tester.pumpLocalizedWidget(
        FullPlayerScreen(
          playerController: deps.playerController,
          themeController: deps.themeController,
          castController: castController,
          enableNetworkImages: false,
        ),
      );

      final castButton = find.byKey(const Key('player_cast_button'));
      check(castButton.evaluate().length).equals(1);
      await tester.tap(castButton);
      await tester.pump();
      check(fakeCast.pickerCalls).equals(1);

      fakeCast.emit(
        const CastState(
          status: CastStatus.connected,
          deviceName: 'Living Room Speaker',
          isPlaying: true,
        ),
      );
      await tester.pumpAndSettle();

      check(find.byKey(const Key('player_cast_banner')).evaluate().length)
          .equals(1);
      check(find.text('Casting to Living Room Speaker').evaluate().length)
          .equals(1);

      await tester.tap(find.byKey(const Key('player_cast_disconnect_button')));
      await tester.pumpAndSettle();
      check(fakeCast.disconnectCalls).equals(1);
      check(find.byKey(const Key('player_cast_banner')).evaluate()).isEmpty;
    });
  });
}
