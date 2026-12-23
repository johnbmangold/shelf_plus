import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shelf_plus/app/app.dart';
import 'package:shelf_plus/app/app_dependencies.dart';
import 'package:shelf_plus/app/flavor_config.dart';

/// Production flavor entrypoint (`com.shcworks.shelfplus`).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final dependencies = AppDependencies.create(
    flavorConfig: const FlavorConfig.prod(),
  );
  await dependencies.authController.initialize();
  unawaited(dependencies.playerController.warmUpEngine());
  runApp(ShelfPlusApp(dependencies: dependencies));
}
