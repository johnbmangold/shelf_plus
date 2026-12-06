import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/features/player/presentation/full_player_screen.dart';

import '../../../fakes/fake_audio_player_engine.dart';
import '../../../fixtures/abs_library_fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('FullPlayerScreen adaptive layout', () {
    testWidgets('renders side-by-side wide layout on landscape/tablet sizes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final engine = FakeAudioPlayerEngine();
      final deps = createTestDependencies(audioPlayerEngine: engine);
      addTearDown(deps.dispose);

      await tester.runAsync(() async {
        await deps.playerController.playBook(AbsLibraryFixtures.bookOne);
      });

      await tester.pumpLocalizedWidget(
        FullPlayerScreen(
          playerController: deps.playerController,
          themeController: deps.themeController,
          enableNetworkImages: false,
        ),
      );

      check(find.byKey(const Key('player_wide_layout')).evaluate()).isNotEmpty;
      check(find.byKey(const Key('player_play_pause_button')).evaluate())
          .isNotEmpty;
    });

    testWidgets('uses vertical layout on compact portrait phones (412x892)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final engine = FakeAudioPlayerEngine();
      final deps = createTestDependencies(audioPlayerEngine: engine);
      addTearDown(deps.dispose);

      await tester.runAsync(() async {
        await deps.playerController.playBook(AbsLibraryFixtures.bookOne);
      });

      await tester.pumpLocalizedWidget(
        FullPlayerScreen(
          playerController: deps.playerController,
          themeController: deps.themeController,
          enableNetworkImages: false,
        ),
      );

      check(find.byKey(const Key('player_wide_layout')).evaluate()).isEmpty;
    });

    testWidgets('aligns wide player layout around a foldable vertical hinge', (
      tester,
    ) async {
      final engine = FakeAudioPlayerEngine();
      final deps = createTestDependencies(audioPlayerEngine: engine);
      addTearDown(deps.dispose);

      await tester.runAsync(() async {
        await deps.playerController.playBook(AbsLibraryFixtures.bookOne);
      });

      await tester.pumpLocalizedWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(960, 700),
            displayFeatures: <DisplayFeature>[
              DisplayFeature(
                bounds: Rect.fromLTWH(470, 0, 20, 700),
                type: DisplayFeatureType.hinge,
                state: DisplayFeatureState.postureHalfOpened,
              ),
            ],
          ),
          child: FullPlayerScreen(
            playerController: deps.playerController,
            themeController: deps.themeController,
            enableNetworkImages: false,
          ),
        ),
      );

      check(find.byKey(const Key('player_wide_layout')).evaluate()).isNotEmpty;
    });
  });
}
