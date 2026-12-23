import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/integrations/data/lan_media_proxy_server.dart';

void main() {
  group('LanMediaProxyServer', () {
    late LanMediaProxyServer proxy;
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('shelf_cast_proxy_test_');
      proxy = LanMediaProxyServer(
        bindAddress: InternetAddress.loopbackIPv4,
        lanAddressResolver: () async => '127.0.0.1',
      );
    });

    tearDown(() async {
      await proxy.stop();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('serves local file with full 200 and Range 206 responses', () async {
      final file = File('${tempDir.path}/chapter1.mp3');
      await file.writeAsBytes(utf8.encode('0123456789abcdefghij'));

      final uri = await proxy.registerLocalFile(file.path);
      check(uri).isNotNull();
      check(proxy.isRunning).isTrue;
      check(proxy.port).isNotNull();

      final client = HttpClient();
      addTearDown(() => client.close(force: true));

      // Full 200 response.
      final fullReq = await client.getUrl(uri!);
      final fullRes = await fullReq.close();
      check(fullRes.statusCode).equals(HttpStatus.ok);
      final fullBody = await utf8.decodeStream(fullRes);
      check(fullBody).equals('0123456789abcdefghij');

      // Range 206 response.
      final rangeReq = await client.getUrl(uri);
      rangeReq.headers.set(HttpHeaders.rangeHeader, 'bytes=4-9');
      final rangeRes = await rangeReq.close();
      check(rangeRes.statusCode).equals(HttpStatus.partialContent);
      check(rangeRes.headers.value(HttpHeaders.contentRangeHeader))
          .equals('bytes 4-9/20');
      final rangeBody = await utf8.decodeStream(rangeRes);
      check(rangeBody).equals('456789');

      // Invalid token returns 403 Forbidden.
      final badTokenUri = uri.replace(path: '/wrong-token/local_1');
      final badReq = await client.getUrl(badTokenUri);
      final badRes = await badReq.close();
      check(badRes.statusCode).equals(HttpStatus.forbidden);
      await badRes.drain<void>();
    });

    test('relays remote stream attaching custom HTTP headers', () async {
      final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => upstream.close(force: true));

      String? capturedAuth;
      String? capturedCf;
      upstream.listen((req) async {
        capturedAuth = req.headers.value('authorization');
        capturedCf = req.headers.value('cf-access-client-id');
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.set(HttpHeaders.contentTypeHeader, 'audio/mp4')
          ..write('relayed-audio-bytes');
        await req.response.close();
      });

      final proxyUri = await proxy.registerRemoteStream(
        Uri.parse('http://127.0.0.1:${upstream.port}/api/items/1/file'),
        headers: const <String, String>{
          'Authorization': 'Bearer secret-tok',
          'CF-Access-Client-Id': 'cf-id-123',
        },
        contentType: 'audio/mp4',
      );
      check(proxyUri).isNotNull();

      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final req = await client.getUrl(proxyUri!);
      final res = await req.close();
      check(res.statusCode).equals(HttpStatus.ok);
      final body = await utf8.decodeStream(res);
      check(body).equals('relayed-audio-bytes');
      check(capturedAuth).equals('Bearer secret-tok');
      check(capturedCf).equals('cf-id-123');
    });

    test(
      'handles concurrent start, 0-byte files, suffix ranges, and HEAD',
      () async {
        final results = await Future.wait<bool>(<Future<bool>>[
          proxy.start(),
          proxy.start(),
        ]);
        check(results).deepEquals(<bool>[true, true]);

        final tempDir = Directory.systemTemp.createTempSync('proxy_edge_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final emptyFile = File('${tempDir.path}/empty.m4b')..createSync();
        final emptyUri = await proxy.registerLocalFile(
          emptyFile.path,
          contentType: 'audio/mp4',
        );
        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        final emptyRes = await (await client.getUrl(emptyUri!)).close();
        check(emptyRes.statusCode).equals(HttpStatus.ok);
        check(emptyRes.contentLength).equals(0);
        await emptyRes.drain<void>();

        final dataFile = File('${tempDir.path}/sample.m4b')
          ..writeAsStringSync('0123456789');
        final dataUri = await proxy.registerLocalFile(
          dataFile.path,
          contentType: 'audio/mp4',
        );

        // Suffix byte range bytes=-4 returns last 4 bytes ("6789").
        final suffixReq = await client.getUrl(dataUri!);
        suffixReq.headers.set(HttpHeaders.rangeHeader, 'bytes=-4');
        final suffixRes = await suffixReq.close();
        check(suffixRes.statusCode).equals(HttpStatus.partialContent);
        check(await utf8.decodeStream(suffixRes)).equals('6789');

        // HEAD request returns headers with empty body.
        final headReq = await client.openUrl('HEAD', dataUri);
        final headRes = await headReq.close();
        check(headRes.statusCode).equals(HttpStatus.ok);
        check(headRes.contentLength).equals(10);
        check(await utf8.decodeStream(headRes)).equals('');

        // Out-of-bounds byte range returns 416 Range Not Satisfiable.
        final oobReq = await client.getUrl(dataUri);
        oobReq.headers.set(HttpHeaders.rangeHeader, 'bytes=50-60');
        final oobRes = await oobReq.close();
        check(oobRes.statusCode)
            .equals(HttpStatus.requestedRangeNotSatisfiable);
        await oobRes.drain<void>();
      },
    );

    test(
      'returns null when LAN IP is unavailable and 404 for missing routes',
      () async {
        final noLanProxy = LanMediaProxyServer(
          bindAddress: InternetAddress.loopbackIPv4,
          lanAddressResolver: () async => null,
        );
        addTearDown(noLanProxy.stop);

        check(await noLanProxy.start()).isFalse;
        check(await noLanProxy.registerLocalFile('/tmp/a.mp3')).isNull;
        check(
          await noLanProxy.registerRemoteStream(
            Uri.parse('http://127.0.0.1/a.mp3'),
          ),
        ).isNull;

        final file = File('${tempDir.path}/ephemeral.mp3')
          ..writeAsStringSync('abc');
        final fileUri = await proxy.registerLocalFile(file.path);
        check(fileUri).isNotNull();

        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        // Unknown route with valid session token returns 404.
        final token = fileUri!.pathSegments.first;
        final unknownUri = fileUri.replace(path: '/$token/does_not_exist');
        final unknownRes = await (await client.getUrl(unknownUri)).close();
        check(unknownRes.statusCode).equals(HttpStatus.notFound);
        await unknownRes.drain<void>();

        // Deleted local file returns 404.
        await file.delete();
        final missingRes = await (await client.getUrl(fileUri)).close();
        check(missingRes.statusCode).equals(HttpStatus.notFound);
        await missingRes.drain<void>();
      },
    );

    test(
      'relays remote Range and HEAD requests and maps upstream errors to 502',
      () async {
        final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => upstream.close(force: true));

        String? capturedRange;
        String? capturedMethod;
        upstream.listen((req) async {
          capturedMethod = req.method;
          capturedRange = req.headers.value(HttpHeaders.rangeHeader);
          req.response
            ..statusCode = capturedRange != null
                ? HttpStatus.partialContent
                : HttpStatus.ok
            ..headers.set(HttpHeaders.contentTypeHeader, 'audio/mpeg')
            ..headers.set(HttpHeaders.acceptRangesHeader, 'bytes')
            ..headers.set(HttpHeaders.contentLengthHeader, 5);
          if (capturedRange != null) {
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes 0-4/10',
            );
          }
          if (req.method != 'HEAD') {
            req.response.write('12345');
          }
          await req.response.close();
        });

        final proxyUri = await proxy.registerRemoteStream(
          Uri.parse('http://127.0.0.1:${upstream.port}/stream.mp3'),
        );
        check(proxyUri).isNotNull();

        final client = HttpClient();
        addTearDown(() => client.close(force: true));

        // Remote Range request.
        final rangeReq = await client.getUrl(proxyUri!);
        rangeReq.headers.set(HttpHeaders.rangeHeader, 'bytes=0-4');
        final rangeRes = await rangeReq.close();
        check(rangeRes.statusCode).equals(HttpStatus.partialContent);
        check(capturedRange).equals('bytes=0-4');
        check(await utf8.decodeStream(rangeRes)).equals('12345');

        // Remote HEAD request.
        final headReq = await client.openUrl('HEAD', proxyUri);
        final headRes = await headReq.close();
        check(headRes.statusCode).equals(HttpStatus.ok);
        check(capturedMethod).equals('HEAD');
        await headRes.drain<void>();

        // Upstream closed -> 502 Bad Gateway.
        await upstream.close(force: true);
        final errRes = await (await client.getUrl(proxyUri)).close();
        check(errRes.statusCode).equals(HttpStatus.badGateway);
        await errRes.drain<void>();
      },
    );

    test('default LAN address resolver runs cleanly', () async {
      final defaultProxy = LanMediaProxyServer(
        bindAddress: InternetAddress.loopbackIPv4,
      );
      addTearDown(defaultProxy.stop);

      final started = await defaultProxy.start();
      check(started).isA<bool>();
    });
  });
}
