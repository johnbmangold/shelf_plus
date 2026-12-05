import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/stats/presentation/stats_view_model.dart';

void main() {
  group('StatsViewModel', () {
    late HttpServer server;
    late String baseUrl;
    late AppDatabase db;
    late AbsApiClient apiClient;
    late ServerSession session;
    var failStats = false;

    setUp(() async {
      failStats = false;
      db = AppDatabase.inMemory();
      apiClient = AbsApiClient.create(
        loadBaseUrl: () async => baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok-1'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: AppLogger(),
      );
      server = await shelf_io.serve(
        (request) {
          if (failStats) return Response.internalServerError();
          return Response.ok(
            jsonEncode(<String, Object?>{
              'totalTime': 7200,
              'today': 1800,
              'days': <String, Object?>{'2026-12-05': 1800},
              'dayOfWeek': const <String, Object?>{},
              'items': const <String, Object?>{},
              'recentSessions': const <Object?>[],
            }),
            headers: <String, String>{'content-type': 'application/json'},
          );
        },
        InternetAddress.loopbackIPv4,
        0,
      );
      baseUrl = 'http://127.0.0.1:${server.port}';
      session = ServerSession(
        serverId: 'srv-1',
        baseUrl: baseUrl,
        displayName: 'Test',
        userId: 'u1',
        username: 'reader',
        supportsRefreshTokens: true,
      );
    });

    tearDown(() async {
      await server.close(force: true);
      await db.close();
    });

    test('loads remote stats and toggles 30-day range', () async {
      final vm = StatsViewModel(
        apiClient: apiClient,
        database: db,
        session: session,
        now: () => DateTime(2026, 12, 5),
      );
      await vm.load();
      check(vm.stats?.totalTimeSec).equals(7200);
      check(vm.stats?.isOfflineFallback).equals(false);
      check(vm.show30Days).equals(false);
      vm.setShow30Days(true);
      check(vm.show30Days).equals(true);
      vm.dispose();
    });

    test('falls back to local Drift history when server fails', () async {
      failStats = true;
      await db.recordPlaybackHistory(
        serverId: 'srv-1',
        libraryItemId: 'book-1',
        positionSec: 120,
        reason: 'pause',
        createdAtMs: DateTime.utc(2026, 12, 5, 12).millisecondsSinceEpoch,
      );
      final vm = StatsViewModel(
        apiClient: apiClient,
        database: db,
        session: session,
        now: () => DateTime(2026, 12, 5),
      );
      await vm.load();
      check(vm.stats?.isOfflineFallback).equals(true);
      check(vm.stats?.recentSessions.length).equals(1);
      vm.dispose();
    });
  });
}
