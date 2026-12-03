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

  /// Starts the ephemeral HTTP server if not already running.
  Future<bool> start() async {
    if (_server != null) return true;
    final lanIp = await _lanAddressResolver();
    if (lanIp == null || lanIp.isEmpty) {
      _logger?.warning(
        'Unable to resolve LAN IPv4 address for Cast proxy',
        scope: 'cast_proxy',
      );
      return false;
    }

    final server = await HttpServer.bind(_bindAddress, 0);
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
    response.headers
      ..set(HttpHeaders.contentTypeHeader, route.contentType)
      ..set(HttpHeaders.acceptRangesHeader, 'bytes');

    final rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final spec = rangeHeader.substring('bytes='.length).split(',').first;
      final parts = spec.split('-');
      final start = int.tryParse(parts[0].trim()) ?? 0;
      final end = parts.length > 1 && parts[1].trim().isNotEmpty
          ? (int.tryParse(parts[1].trim()) ?? (totalLength - 1))
          : (totalLength - 1);
      final clampedStart = start.clamp(0, totalLength - 1);
      final clampedEnd = end.clamp(clampedStart, totalLength - 1);
      final chunkLength = clampedEnd - clampedStart + 1;

      response
        ..statusCode = HttpStatus.partialContent
        ..headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $clampedStart-$clampedEnd/$totalLength',
        )
        ..headers.set(HttpHeaders.contentLengthHeader, chunkLength);
      await response.addStream(file.openRead(clampedStart, clampedEnd + 1));
      await response.close();
      return;
    }

    response
      ..statusCode = HttpStatus.ok
      ..headers.set(HttpHeaders.contentLengthHeader, totalLength);
    await response.addStream(file.openRead());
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

    final upstreamReq = await client.getUrl(route.upstreamUri);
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

    await response.addStream(upstreamRes);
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
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.address.startsWith('169.254.')) {
            return addr.address;
          }
        }
      }
    } on Object catch (_) {}
    return null;
  }
}
