import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:shelf_plus/core/logging/app_logger.dart';

class _LocalFileRoute {
  const new({required this.filePath, required this.contentType});

  final String filePath;
  final String contentType;
}

class _RemoteStreamRoute {
  const new({
    required this.upstreamUri,
    required this.headers,
    required this.contentType,
  });

  final Uri upstreamUri;
  final Map<String, String> headers;
  final String contentType;
}

/// Ephemeral local LAN HTTP proxy used exclusively while a Google Cast session
/// is active so Cast receivers can stream locally downloaded files or
/// custom-header-protected Audiobookshelf streams (e.g., Cloudflare Access).
///
/// Every session generates a cryptographically random path token so only the
/// active Cast receiver given the URL can access proxied media.
class LanMediaProxyServer {
  /// Creates a [LanMediaProxyServer].
  new({
    this._logger,
    Future<String?> Function()? lanAddressResolver,
    InternetAddress? bindAddress,
  }) : _lanAddressResolver = lanAddressResolver ?? _defaultLanAddressResolver,
       _bindAddress = bindAddress ?? InternetAddress.anyIPv4;

  final AppLogger? _logger;
  final Future<String?> Function() _lanAddressResolver;
  final InternetAddress _bindAddress;

  HttpServer? _server;
  Future<bool>? _startFuture;
  HttpClient? _httpClient;
  String? _sessionToken;
  String? _lanAddress;
  int _routeCounter = 0;

  final Map<String, _LocalFileRoute> _localRoutes = <String, _LocalFileRoute>{};
  final Map<String, _RemoteStreamRoute> _remoteRoutes =
      <String, _RemoteStreamRoute>{};

  /// Whether the proxy server is currently listening.
  bool get isRunning => _server != null;

  /// Bound TCP port, or `null` when stopped.
  int? get port => _server?.port;

  int _generation = 0;

  /// Starts the ephemeral HTTP server if not already running.
  Future<bool> start() {
    if (_server != null) return Future<bool>.syncValue(true);
    return _startFuture ??= _doStart(_generation).whenComplete(() {
      _startFuture = null;
    });
  }

  Future<bool> _doStart(int startGeneration) async {
    if (_server != null) return true;
    final lanIp = await _lanAddressResolver();
    if (startGeneration != _generation) return false;
    if (lanIp == null || lanIp.isEmpty) {
      _logger?.warning(
        'Unable to resolve LAN IPv4 address for Cast proxy',
        scope: 'cast_proxy',
      );
      return false;
    }

    final server = await HttpServer.bind(_bindAddress, 0);
    if (startGeneration != _generation) {
      await server.close(force: true);
      return false;
    }
    _server = server;
    _httpClient = HttpClient();
    _lanAddress = lanIp;
    _sessionToken = _generateToken();
    server.listen(
      (request) => unawaited(_handleRequest(request)),
      onError: (Object err) {
        _logger?.fine('Cast proxy listener error: $err', scope: 'cast_proxy');
      },
    );
    _logger?.info(
      'Started ephemeral Cast LAN proxy on $lanIp:${server.port}',
      scope: 'cast_proxy',
    );
    return true;
  }

  /// Registers a local downloaded file and returns its LAN-reachable URL.
  Future<Uri?> registerLocalFile(
    String filePath, {
    String contentType = 'audio/mpeg',
  }) async {
    if (!await start()) return null;
    final routeId = 'local_${++_routeCounter}';
    _localRoutes[routeId] = _LocalFileRoute(
      filePath: filePath,
      contentType: contentType,
    );
    return Uri.parse(
      'http://$_lanAddress:${_server!.port}/$_sessionToken/$routeId',
    );
  }

  /// Registers an authenticated remote stream and returns its LAN URL.
  Future<Uri?> registerRemoteStream(
    Uri upstreamUri, {
    Map<String, String> headers = const <String, String>{},
    String contentType = 'audio/mpeg',
  }) async {
    if (!await start()) return null;
    final routeId = 'remote_${++_routeCounter}';
    _remoteRoutes[routeId] = _RemoteStreamRoute(
      upstreamUri: upstreamUri,
      headers: Map<String, String>.unmodifiable(headers),
      contentType: contentType,
    );
    return Uri.parse(
      'http://$_lanAddress:${_server!.port}/$_sessionToken/$routeId',
    );
  }

  /// Stops the HTTP server and clears all registered routes and session tokens.
  Future<void> stop() async {
    _generation++;
    final server = _server;
    _server = null;
    _sessionToken = null;
    _lanAddress = null;
    _localRoutes.clear();
    _remoteRoutes.clear();
    _httpClient?.close(force: true);
    _httpClient = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      final segments = request.uri.pathSegments;
      if (segments.length != 2 || segments[0] != _sessionToken) {
        response.statusCode = HttpStatus.forbidden;
        await response.close();
        return;
      }

      final routeId = segments[1];
      final localRoute = _localRoutes[routeId];
      if (localRoute != null) {
        await _serveLocalFile(request, localRoute);
        return;
      }

      final remoteRoute = _remoteRoutes[routeId];
      if (remoteRoute != null) {
        await _relayRemoteStream(request, remoteRoute);
        return;
      }

      response.statusCode = HttpStatus.notFound;
      await response.close();
    } on Object catch (err) {
      _logger?.fine('Cast proxy request error: $err', scope: 'cast_proxy');
      try {
        response.statusCode = HttpStatus.badGateway;
        await response.close();
      } on Object catch (_) {}
    }
  }

  Future<void> _serveLocalFile(
    HttpRequest request,
    _LocalFileRoute route,
  ) async {
    final response = request.response;
    final file = File(route.filePath);
    if (!file.existsSync()) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }

    final totalLength = await file.length();
    final isHead = request.method.toUpperCase() == 'HEAD';
    response.headers
      ..set(HttpHeaders.contentTypeHeader, route.contentType)
      ..set(HttpHeaders.acceptRangesHeader, 'bytes');

    if (totalLength == 0) {
      response
        ..statusCode = HttpStatus.ok
        ..headers.set(HttpHeaders.contentLengthHeader, 0);
      await response.close();
      return;
    }

    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final spec = rangeHeader.substring('bytes='.length).split(',').first;
      final parts = spec.split('-');
      final rawStart = parts[0].trim();
      final rawEnd = parts.length > 1 ? parts[1].trim() : '';
      late final int clampedStart;
      late final int clampedEnd;
      if (rawStart.isEmpty && rawEnd.isNotEmpty) {
        final suffix = int.tryParse(rawEnd) ?? 0;
        if (suffix <= 0) {
          response
            ..statusCode = HttpStatus.requestedRangeNotSatisfiable
            ..headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes */$totalLength',
            );
          await response.close();
          return;
        }
        clampedStart = (totalLength - suffix).clamp(0, totalLength - 1);
        clampedEnd = totalLength - 1;
      } else {
        final start = int.tryParse(rawStart) ?? 0;
        if (start < 0 || start >= totalLength) {
          response
            ..statusCode = HttpStatus.requestedRangeNotSatisfiable
            ..headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes */$totalLength',
            );
          await response.close();
          return;
        }
        final end = rawEnd.isNotEmpty
            ? (int.tryParse(rawEnd) ?? (totalLength - 1))
            : (totalLength - 1);
        if (end < start) {
          response
            ..statusCode = HttpStatus.requestedRangeNotSatisfiable
            ..headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes */$totalLength',
            );
          await response.close();
          return;
        }
        clampedStart = start;
        clampedEnd = end.clamp(clampedStart, totalLength - 1);
      }
      final chunkLength = clampedEnd - clampedStart + 1;

      response
        ..statusCode = HttpStatus.partialContent
        ..headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $clampedStart-$clampedEnd/$totalLength',
        )
        ..headers.set(HttpHeaders.contentLengthHeader, chunkLength);
      if (!isHead) {
        await response.addStream(file.openRead(clampedStart, clampedEnd + 1));
      }
      await response.close();
      return;
    }

    response
      ..statusCode = HttpStatus.ok
      ..headers.set(HttpHeaders.contentLengthHeader, totalLength);
    if (!isHead) {
      await response.addStream(file.openRead());
    }
    await response.close();
  }

  Future<void> _relayRemoteStream(
    HttpRequest request,
    _RemoteStreamRoute route,
  ) async {
    final client = _httpClient;
    final response = request.response;
    if (client == null) {
      response.statusCode = HttpStatus.serviceUnavailable;
      await response.close();
      return;
    }

    final method = request.method.toUpperCase() == 'HEAD' ? 'HEAD' : 'GET';
    final upstreamReq = await client.openUrl(method, route.upstreamUri);
    route.headers.forEach(upstreamReq.headers.set);
    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    if (rangeHeader != null) {
      upstreamReq.headers.set(HttpHeaders.rangeHeader, rangeHeader);
    }

    final upstreamRes = await upstreamReq.close();
    response.statusCode = upstreamRes.statusCode;
    final contentType =
        upstreamRes.headers.value(HttpHeaders.contentTypeHeader) ??
        route.contentType;
    response.headers.set(HttpHeaders.contentTypeHeader, contentType);
    for (final header in const <String>[
      HttpHeaders.contentLengthHeader,
      HttpHeaders.contentRangeHeader,
      HttpHeaders.acceptRangesHeader,
    ]) {
      final value = upstreamRes.headers.value(header);
      if (value != null) {
        response.headers.set(header, value);
      }
    }

    if (method == 'HEAD') {
      await upstreamRes.drain<void>();
    } else {
      await response.addStream(upstreamRes);
    }
    await response.close();
  }

  static String _generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Future<String?> _defaultLanAddressResolver() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      String? preferred;
      String? standard;
      String? fallback;
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        final isDeprioritized =
            name.startsWith('tun') ||
            name.startsWith('utun') ||
            name.startsWith('rmnet') ||
            name.startsWith('pdp_ip') ||
            name.startsWith('ccmni') ||
            name.startsWith('ppp') ||
            name.startsWith('bridge') ||
            name.startsWith('awdl') ||
            name.startsWith('llw');
        final isPreferred =
            !isDeprioritized &&
            (name.startsWith('en') ||
                name.startsWith('wlan') ||
                name.startsWith('wl') ||
                name.startsWith('eth'));
        for (final addr in iface.addresses) {
          if (addr.isLoopback || addr.address.startsWith('169.254.')) continue;
          if (isPreferred) {
            preferred ??= addr.address;
          } else if (!isDeprioritized) {
            standard ??= addr.address;
          } else {
            fallback ??= addr.address;
          }
        }
      }
      return preferred ?? standard ?? fallback;
    } on Object catch (_) {}
    return null;
  }
}
