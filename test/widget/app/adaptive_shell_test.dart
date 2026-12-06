import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/app/app.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('AppShellScaffold adaptive navigation', () {
    testWidgets('uses NavigationBar on compact phones', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = createTestDependencies();
      addTearDown(deps.dispose);

      await tester.pumpWidget(ShelfPlusApp(dependencies: deps));
      await tester.pumpAndSettle();

      check(find.byType(NavigationBar).evaluate()).isNotEmpty;
      check(find.byType(NavigationRail).evaluate()).isEmpty;
    });

    testWidgets('uses compact NavigationRail on medium screens (700x900)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(700, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = createTestDependencies();
      addTearDown(deps.dispose);

      await tester.pumpWidget(ShelfPlusApp(dependencies: deps));
      await tester.pumpAndSettle();

      check(find.byType(NavigationBar).evaluate()).isEmpty;
      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_navigation_rail')),
      );
      check(rail.extended).isFalse;
    });

    testWidgets('uses extended NavigationRail on large screens (1200x900)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = createTestDependencies();
      addTearDown(deps.dispose);

      await tester.pumpWidget(ShelfPlusApp(dependencies: deps));
      await tester.pumpAndSettle();

      final rail = tester.widget<NavigationRail>(
        find.byKey(const Key('app_navigation_rail')),
      );
      check(rail.extended).isTrue;
    });
  });
}
