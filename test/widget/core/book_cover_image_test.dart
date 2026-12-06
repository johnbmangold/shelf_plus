import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/core/widgets/book_cover_image.dart';

// 1x1 transparent PNG.
const String _tinyPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
    'hKmMIQAAAABJRU5ErkJggg==';

void main() {
  group('BookCoverImage localCoverPath', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('shelf_plus_cover_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets('renders local file image when localCoverPath exists', (
      tester,
    ) async {
      final imageFile = File('${tempDir.path}${Platform.pathSeparator}c.png')
        ..writeAsBytesSync(base64Decode(_tinyPngBase64));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          home: Scaffold(
            body: BookCoverImage(
              title: 'Local Book',
              size: 96,
              localCoverPath: imageFile.path,
              enableNetworkImage: false,
            ),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      check(imageFinder.evaluate().length).equals(1);
    });

    testWidgets('falls back to monogram placeholder when file does not exist', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          home: const Scaffold(
            body: BookCoverImage(
              title: 'Missing Cover',
              size: 96,
              localCoverPath: '/nonexistent/path/cover.png',
              enableNetworkImage: false,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      check(find.text('M').evaluate().length).equals(1);
    });
  });
}
