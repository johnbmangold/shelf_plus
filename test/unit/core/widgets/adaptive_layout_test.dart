import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/widgets/adaptive_layout.dart';

void main() {
  group('AdaptiveLayout', () {
    test('maps widths to Material 3 WindowSizeClass breakpoints', () {
      check(AdaptiveLayout.sizeClassFromWidth(390))
          .equals(WindowSizeClass.compact);
      check(AdaptiveLayout.sizeClassFromWidth(600))
          .equals(WindowSizeClass.medium);
      check(AdaptiveLayout.sizeClassFromWidth(840))
          .equals(WindowSizeClass.expanded);
      check(AdaptiveLayout.sizeClassFromWidth(1200))
          .equals(WindowSizeClass.large);
    });

    testWidgets('detects foldable vertical hinge and aligns split pane width', (
      tester,
    ) async {
      Rect? detectedHinge;
      double? primaryWidth;
      bool? widePlayer;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(900, 800),
            displayFeatures: <DisplayFeature>[
              DisplayFeature(
                bounds: Rect.fromLTWH(440, 0, 20, 800),
                type: DisplayFeatureType.hinge,
                state: DisplayFeatureState.postureHalfOpened,
              ),
            ],
          ),
          child: Builder(
            builder: (context) {
              detectedHinge = AdaptiveLayout.verticalHingeBoundsOf(context);
              primaryWidth = AdaptiveLayout.splitPanePrimaryWidth(
                context,
                availableWidth: 900,
              );
              widePlayer = AdaptiveLayout.useWidePlayer(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      check(detectedHinge).equals(const Rect.fromLTWH(440, 0, 20, 800));
      check(primaryWidth).equals(440);
      check(widePlayer).equals(true);
    });
  });
}
