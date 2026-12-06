import 'dart:convert';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/stats/presentation/stats_screen.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_auth_repository.dart';

class _StubHttpAdapter implements HttpClientAdapter {
  new(this._jsonBody);

  final Map<String, Object?> _jsonBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(_jsonBody),
      200,
      headers: const <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets(
    'StatsScreen renders KPIs, toggles 30d chart, and lists sessions',
    (tester) async {
      final db = AppDatabase.inMemory();
      const baseUrl = 'https://abs.example.com';

      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok-1'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(),
        adapter: _StubHttpAdapter(<String, Object?>{
          'totalTime': 7200,
          'today': 1800,
          'days': <String, Object?>{'2026-12-05': 1800},
          'dayOfWeek': const <String, Object?>{},
          'items': const <String, Object?>{},
          'recentSessions': <Map<String, Object?>>[
            <String, Object?>{
              'id': 's1',
              'libraryItemId': 'book-1',
              'displayTitle': 'Project Hail Mary',
              'displayAuthor': 'Andy Weir',
              'timeListening': 1800,
              'startedAt': 1796486400000,
            },
          ],
        }),
      );
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: baseUrl,
        displayName: 'Test',
        userId: 'u1',
        username: 'reader',
        supportsRefreshTokens: true,
      );
      final authController = AuthController(
        authRepository: FakeAuthRepository(activeSession: session),
        initialSession: session,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StatsScreen(
            apiClient: apiClient,
            database: db,
            authController: authController,
            bookDetailRouteBuilder: (id) => '/book/$id',
          ),
        ),
      );
      await tester.pumpAndSettle();

      check(find.byKey(const Key('stats_total_time_card')).evaluate().length)
          .equals(1);
      expect(find.text('2h'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Project Hail Mary'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text('30d')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('30d'));
      await tester.pumpAndSettle();

      authController.dispose();
      await db.close();
    },
  );

  testWidgets('StatsScreen shows offline fallback banner on network error', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    const baseUrl = 'https://abs.example.com';
    final apiClient = AbsApiClient.create(
      loadBaseUrl: () async => baseUrl,
      loadTokens: () async => const AuthTokens(accessToken: 'tok-1'),
      saveTokens: (_) async {},
      loadCustomHeaders: () async => const <String, String>{},
      onSessionExpired: () async {},
      logger: AppLogger(),
      adapter: _FailingHttpAdapter(),
    );
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: baseUrl,
      displayName: 'Test',
      userId: 'u1',
      username: 'reader',
      supportsRefreshTokens: true,
    );
    final authController = AuthController(
      authRepository: FakeAuthRepository(activeSession: session),
      initialSession: session,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(useGoogleFonts: false),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: StatsScreen(
          apiClient: apiClient,
          database: db,
          authController: authController,
          bookDetailRouteBuilder: (id) => '/book/$id',
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Showing local listening activity while offline.'),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('No recent listening sessions yet.'), findsOneWidget);

    authController.dispose();
    await db.close();
  });
}

class _FailingHttpAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(requestOptions: options);
  }

  @override
  void close({bool force = false}) {}
}
