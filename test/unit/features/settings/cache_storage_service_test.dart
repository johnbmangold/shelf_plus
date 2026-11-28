import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/settings/domain/cache_storage_service.dart';

void main() {
  group('DirectoryCacheStorageService', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('shelf_plus_cache_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'computes cached byte count and clears files and image cache',
      () async {
        File('${tempDir.path}${Platform.pathSeparator}a.jpg')
            .writeAsBytesSync(List<int>.filled(512, 1));
        final sub = Directory('${tempDir.path}${Platform.pathSeparator}nested')
          ..createSync();
        File('${sub.path}${Platform.pathSeparator}b.bin')
            .writeAsBytesSync(List<int>.filled(256, 2));

        var imageCacheCleared = false;
        final service = DirectoryCacheStorageService(
          getTempDirectory: () async => tempDir,
          onClearImageCache: () => imageCacheCleared = true,
        );

        check(await service.computeCacheBytes()).equals(768);

        await service.clearCache();

        check(imageCacheCleared).isTrue;
        check(await service.computeCacheBytes()).equals(0);
      },
    );
  });
}
