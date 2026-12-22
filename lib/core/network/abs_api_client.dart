import 'dart:io';

import 'package:dio/dio.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_models.dart';
import 'package:shelf_plus/core/network/abs_library_models.dart';
import 'package:shelf_plus/core/network/abs_playback_models.dart';
import 'package:shelf_plus/core/network/abs_stats_models.dart';
import 'package:shelf_plus/core/network/abs_url_builder.dart';
import 'package:shelf_plus/core/network/auth_token_refresh_interceptor.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/network/custom_headers_interceptor.dart';
import 'package:shelf_plus/core/network/redacted_logging_interceptor.dart';

/// HTTP client for Audiobookshelf REST endpoints.
class AbsApiClient {
  /// Creates an [AbsApiClient] wired with custom headers, redacted logging, and
  /// automatic serialized token refresh.
  factory create({
    required Future<String?> Function() loadBaseUrl,
    required Future<AuthTokens?> Function() loadTokens,
    required Future<void> Function(AuthTokens tokens) saveTokens,
    required Future<Map<String, String>> Function() loadCustomHeaders,
    required Future<void> Function() onSessionExpired,
    required AppLogger logger,
    Duration connectTimeout = const Duration(seconds: 15),
    Duration receiveTimeout = const Duration(seconds: 20),
    HttpClientAdapter? adapter,
  }) {
    final baseOptions = BaseOptions(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      headers: const <String, Object?>{'Accept': 'application/json'},
    );

    final unauthenticatedDio = Dio(baseOptions);
    final authenticatedDio = Dio(baseOptions);
    if (adapter != null) {
      unauthenticatedDio.httpClientAdapter = adapter;
      authenticatedDio.httpClientAdapter = adapter;
    }

    final loggingInterceptor = RedactedLoggingInterceptor(logger: logger);
    unauthenticatedDio.interceptors.add(loggingInterceptor);

    authenticatedDio.interceptors.addAll(<Interceptor>[
      CustomHeadersInterceptor(loadHeaders: loadCustomHeaders),
      AuthTokenRefreshInterceptor(
        loadBaseUrl: loadBaseUrl,
        loadTokens: loadTokens,
        saveTokens: saveTokens,
        loadCustomHeaders: loadCustomHeaders,
        onSessionExpired: onSessionExpired,
        refreshDio: unauthenticatedDio,
        logger: logger,
      ),
      loggingInterceptor,
    ]);

    return AbsApiClient._(
      unauthenticatedDio: unauthenticatedDio,
      authenticatedDio: authenticatedDio,
    );
  }

  new _({required this._unauthenticatedDio, required this._authenticatedDio});

  final Dio _unauthenticatedDio;
  final Dio _authenticatedDio;

  /// Exposes the authenticated [Dio] instance for streaming downloads with
  /// custom proxy headers and serialized token refresh.
  Dio get authenticatedDio => _authenticatedDio;

  /// Validates [baseUrl], verifies `/ping`, and inspects `/status`.
  Future<ServerProbeResult> probeServer({
    required String baseUrl,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);

    try {
      final pingUrl = AbsUrlBuilder.resolve(normalized, '/ping');
      final pingResponse = await _unauthenticatedDio.get<Map<String, dynamic>>(
        pingUrl,
        options: Options(headers: customHeaders),
      );
      final pingData = pingResponse.data;
      if (pingData == null || pingData['success'] != true) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Ping did not confirm Audiobookshelf.',
        );
      }

      final statusUrl = AbsUrlBuilder.resolve(normalized, '/status');
      final statusResponse = await _unauthenticatedDio
          .get<Map<String, dynamic>>(
            statusUrl,
            options: Options(headers: customHeaders),
          );
      final statusData = statusResponse.data;
      if (statusData == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Status response was empty.',
        );
      }

      final isInit = statusData['isInit'] == true;
      final serverVersion = statusData['serverVersion'] as String?;
      final rawMethods = statusData['authMethods'];
      final authMethods = rawMethods is List
          ? rawMethods.whereType<String>().toList(growable: false)
          : const <String>[];
      final authFormData = statusData['authFormData'];
      String? oidcButtonText;
      var oidcAutoLaunch = false;
      if (authFormData is Map<String, dynamic>) {
        oidcButtonText = _nonEmptyString(authFormData['authOpenIDButtonText']);
        oidcAutoLaunch = authFormData['authOpenIDAutoLaunch'] == true;
      }

      return ServerProbeResult(
        normalizedBaseUrl: normalized,
        isInitialized: isInit,
        serverVersion: serverVersion,
        authMethods: authMethods,
        oidcButtonText: oidcButtonText,
        oidcAutoLaunch: oidcAutoLaunch,
      );
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err, isProbe: true);
    }
  }

  /// Authenticates with `POST /login` using `x-return-tokens: true`.
  ///
  /// Supports both modern ABS v2.26+ responses (`accessToken` + `refreshToken`)
  /// and legacy token-only (`user.token`) responses.
  Future<AbsLoginResponse> login({
    required String baseUrl,
    required String username,
    required String password,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final loginUrl = AbsUrlBuilder.resolve(normalized, '/login');

    try {
      final response = await _unauthenticatedDio.post<Map<String, dynamic>>(
        loginUrl,
        data: <String, Object?>{'username': username, 'password': password},
        options: Options(
          headers: <String, Object?>{
            ...customHeaders,
            'x-return-tokens': 'true',
          },
        ),
      );

      return _parseLoginResponse(response.data);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Initiates an OpenID Connect PKCE login via `GET /auth/openid` without
  /// following the IdP redirect, returning the `Location` URI and any session
  /// cookies required for `/auth/openid/callback`.
  Future<AbsOidcStartResult> startOidcAuthorization({
    required String baseUrl,
    required String codeChallenge,
    required String state,
    required String redirectUri,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final openIdUrl = AbsUrlBuilder.resolve(normalized, '/auth/openid');

    try {
      final response = await _unauthenticatedDio.get<Object?>(
        openIdUrl,
        queryParameters: <String, Object?>{
          'code_challenge': codeChallenge,
          'code_challenge_method': 'S256',
          'response_type': 'code',
          'redirect_uri': redirectUri,
          'state': state,
        },
        options: Options(
          headers: customHeaders,
          followRedirects: false,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 400,
        ),
      );

      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || location.trim().isEmpty) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'OIDC authorization endpoint did not return a redirect URL.',
        );
      }

      final authorizationUrl = Uri.parse(openIdUrl).resolve(location.trim());
      final setCookies = response.headers[HttpHeaders.setCookieHeader];
      final cookiePairs = <String>[
        if (setCookies != null)
          for (final raw in setCookies)
            if (raw.split(';').first.trim().isNotEmpty)
              raw.split(';').first.trim(),
      ];

      return AbsOidcStartResult(
        authorizationUrl: authorizationUrl,
        sessionCookie: cookiePairs.isEmpty ? null : cookiePairs.join('; '),
      );
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    } on FormatException catch (err) {
      throw AbsApiException(
        kind: AbsApiErrorKind.invalidServerResponse,
        message: 'Invalid OIDC redirect URL: ${err.message}',
      );
    }
  }

  /// Exchanges an OpenID Connect authorization [code] and PKCE [codeVerifier]
  /// at `GET /auth/openid/callback` with `x-return-tokens: true`.
  Future<AbsLoginResponse> exchangeOidcCallback({
    required String baseUrl,
    required String code,
    required String state,
    required String codeVerifier,
    String? sessionCookie,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final callbackUrl = AbsUrlBuilder.resolve(
      normalized,
      '/auth/openid/callback',
    );

    try {
      final response = await _unauthenticatedDio.get<Map<String, dynamic>>(
        callbackUrl,
        queryParameters: <String, Object?>{
          'code': code,
          'state': state,
          'code_verifier': codeVerifier,
        },
        options: Options(
          headers: <String, Object?>{
            ...customHeaders,
            'x-return-tokens': 'true',
            if (sessionCookie != null && sessionCookie.isNotEmpty)
              HttpHeaders.cookieHeader: sessionCookie,
          },
        ),
      );

      return _parseLoginResponse(response.data);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  AbsLoginResponse _parseLoginResponse(Map<String, dynamic>? data) {
    final user = data?['user'];
    if (data == null || user is! Map<String, dynamic>) {
      throw const AbsApiException(
        kind: AbsApiErrorKind.invalidServerResponse,
        message: 'Login response did not include a user object.',
      );
    }

    final userId = user['id'];
    final resolvedUsername = user['username'];
    final accessToken =
        _nonEmptyString(user['accessToken']) ??
        _nonEmptyString(data['accessToken']) ??
        _nonEmptyString(user['token']) ??
        _nonEmptyString(data['token']);

    if (userId is! String ||
        resolvedUsername is! String ||
        accessToken == null) {
      throw const AbsApiException(
        kind: AbsApiErrorKind.invalidServerResponse,
        message: 'Login response missed required user or token fields.',
      );
    }

    final refreshToken =
        _nonEmptyString(user['refreshToken']) ??
        _nonEmptyString(data['refreshToken']);

    final serverSettings = data['serverSettings'];
    final serverVersion = serverSettings is Map<String, dynamic>
        ? _nonEmptyString(serverSettings['version'])
        : null;

    return AbsLoginResponse(
      userId: userId,
      username: resolvedUsername,
      tokens: AuthTokens(accessToken: accessToken, refreshToken: refreshToken),
      supportsRefreshTokens: refreshToken != null,
      userType: _nonEmptyString(user['type']),
      defaultLibraryId: _nonEmptyString(data['userDefaultLibraryId']),
      serverVersion: serverVersion,
    );
  }

  /// Validates the active session via `POST /api/authorize`.
  Future<AbsAuthorizeResponse> authorize({required String baseUrl}) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/authorize');

    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(url);
      final data = response.data;
      final user = data?['user'];
      if (data == null || user is! Map<String, dynamic>) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Authorize response did not include a user object.',
        );
      }

      final userId = user['id'];
      final username = user['username'];
      if (userId is! String || username is! String) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Authorize response missed required user fields.',
        );
      }

      final serverSettings = data['serverSettings'];
      final serverVersion = serverSettings is Map<String, dynamic>
          ? _nonEmptyString(serverSettings['version'])
          : null;

      return AbsAuthorizeResponse(
        userId: userId,
        username: username,
        userType: _nonEmptyString(user['type']),
        defaultLibraryId: _nonEmptyString(data['userDefaultLibraryId']),
        serverVersion: serverVersion,
      );
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Sends a best-effort `POST /logout` request.
  Future<void> logout({
    required String baseUrl,
    String? refreshToken,
    Map<String, String> customHeaders = const <String, String>{},
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/logout');
    try {
      await _unauthenticatedDio.post<dynamic>(
        url,
        options: Options(
          headers: <String, Object?>{
            ...customHeaders,
            if (refreshToken != null && refreshToken.isNotEmpty)
              'x-refresh-token': refreshToken,
          },
        ),
      );
    } on DioException {
      // Best-effort logout; local credential cleanup proceeds regardless.
    }
  }

  /// Fetches all libraries visible to the authenticated user (`GET /api/libraries`).
  Future<List<AbsLibraryDto>> fetchLibraries({required String baseUrl}) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/libraries');

    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(url);
      final data = response.data;
      final rawLibraries = data?['libraries'];
      if (rawLibraries is! List) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Libraries response did not include a libraries array.',
        );
      }
      return rawLibraries
          .whereType<Map<String, dynamic>>()
          .map(AbsLibraryDto.fromJson)
          .where((lib) => lib.id.isNotEmpty)
          .toList(growable: false);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches a page of items for [libraryId] (`GET /api/libraries/:id/items`).
  Future<AbsLibraryItemsPageDto> fetchLibraryItems({
    required String baseUrl,
    required String libraryId,
    int page = 0,
    int limit = 100,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/libraries/$libraryId/items',
    );

    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(
        url,
        queryParameters: <String, Object?>{
          'page': page,
          'limit': limit,
          'minified': 0,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Library items response was empty.',
        );
      }
      return AbsLibraryItemsPageDto.fromJson(data);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches an expanded single item (`GET /api/items/:id?expanded=1`).
  Future<AbsBookItemDto> fetchItemExpanded({
    required String baseUrl,
    required String itemId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/items/$itemId');

    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(
        url,
        queryParameters: const <String, Object?>{'expanded': 1},
      );
      final data = response.data;
      if (data == null || data['id'] is! String) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Expanded item response was invalid.',
        );
      }
      return AbsBookItemDto.fromJson(data);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches the authenticated user's progress and bookmarks (`GET /api/me`).
  Future<AbsUserProfileSyncDto> fetchMe({required String baseUrl}) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/me');

    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(url);
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'User profile response was empty.',
        );
      }
      return AbsUserProfileSyncDto.fromJson(data);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches collections for [libraryId] (`GET /api/libraries/:id/collections`).
  Future<List<AbsCollectionDto>> fetchCollections({
    required String baseUrl,
    required String libraryId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/libraries/$libraryId/collections',
    );

    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(url);
      final data = response.data;
      final rawCollections = data?['results'] ?? data?['collections'];
      if (rawCollections is! List) {
        return const <AbsCollectionDto>[];
      }
      return rawCollections
          .whereType<Map<String, dynamic>>()
          .map(AbsCollectionDto.fromJson)
          .where((c) => c.id.isNotEmpty)
          .toList(growable: false);
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Starts a server playback session (`POST /api/items/:id/play` or
  /// `POST /api/items/:id/play/:episodeId` for podcasts).
  Future<AbsPlaybackSessionDto> startPlaybackSession({
    required String baseUrl,
    required String itemId,
    required String deviceId,
    String episodeId = '',
    bool forceDirectPlay = true,
    bool forceTranscode = false,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final endpoint = episodeId.isNotEmpty
        ? '/api/items/$itemId/play/$episodeId'
        : '/api/items/$itemId/play';
    final url = AbsUrlBuilder.resolve(normalized, endpoint);

    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{
          'deviceInfo': <String, String>{
            'clientName': 'Shelf Plus',
            'deviceId': deviceId,
          },
          'supportedMimeTypes': const <String>[
            'audio/flac',
            'audio/mpeg',
            'audio/mp4',
            'audio/ogg',
            'audio/aac',
            'audio/x-m4a',
            'audio/x-m4b',
          ],
          'forceDirectPlay': forceDirectPlay,
          'forceTranscode': forceTranscode,
          'mediaPlayer': 'just_audio',
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Playback session response was empty.',
        );
      }
      final session = AbsPlaybackSessionDto.fromJson(data);
      if (session.sessionId.isEmpty || session.audioTracks.isEmpty) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Playback session did not return playable audio tracks.',
        );
      }
      return session;
    } on AbsApiException {
      rethrow;
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Reports active playback progress (`POST /api/session/:id/sync`).
  Future<void> syncPlaybackSession({
    required String baseUrl,
    required String sessionId,
    required double currentTimeSec,
    required double timeListenedSec,
    required double durationSec,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/session/$sessionId/sync',
    );
    try {
      await _authenticatedDio.post<void>(
        url,
        data: <String, Object?>{
          'currentTime': currentTimeSec,
          'timeListened': timeListenedSec,
          'duration': durationSec,
        },
      );
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Closes an active playback session (`POST /api/session/:id/close`).
  Future<void> closePlaybackSession({
    required String baseUrl,
    required String sessionId,
    required double currentTimeSec,
    required double timeListenedSec,
    required double durationSec,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/session/$sessionId/close',
    );
    try {
      await _authenticatedDio.post<void>(
        url,
        data: <String, Object?>{
          'currentTime': currentTimeSec,
          'timeListened': timeListenedSec,
          'duration': durationSec,
        },
      );
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Creates or updates a user bookmark (`POST /api/me/item/:id/bookmark`).
  Future<AbsBookmarkDto> createBookmark({
    required String baseUrl,
    required String itemId,
    required double timeSec,
    required String title,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/me/item/$itemId/bookmark',
    );
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{'time': timeSec, 'title': title},
      );
      final data = response.data;
      if (data == null) {
        return AbsBookmarkDto(
          libraryItemId: itemId,
          timeSec: timeSec,
          title: title,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        );
      }
      return AbsBookmarkDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Deletes a user bookmark (`DELETE /api/me/item/:id/bookmark/:time`).
  Future<void> deleteBookmark({
    required String baseUrl,
    required String itemId,
    required double timeSec,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final formattedTime = timeSec == timeSec.roundToDouble()
        ? timeSec.toInt().toString()
        : timeSec.toString();
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/me/item/$itemId/bookmark/$formattedTime',
    );
    try {
      await _authenticatedDio.delete<void>(url);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Syncs a completed or in-progress offline local playback session
  /// (`POST /api/syncLocalSession`).
  Future<void> syncLocalSession({
    required String baseUrl,
    required Map<String, Object?> sessionPayload,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/syncLocalSession');
    try {
      await _authenticatedDio.post<void>(url, data: sessionPayload);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Builds a subpath-safe URL for downloading a companion e-book
  /// (`GET /api/items/:id/ebook`).
  static String buildEbookUrl({
    required String baseUrl,
    required String itemId,
  }) {
    final normalized = AbsUrlBuilder.normalizeBaseUrl(baseUrl);
    return AbsUrlBuilder.resolve(normalized, '/api/items/$itemId/ebook');
  }

  /// Updates server e-book reading progress (`PATCH /api/me/progress/:id`).
  Future<void> patchEbookProgress({
    required String baseUrl,
    required String itemId,
    required String ebookLocation,
    required double ebookProgress,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/me/progress/$itemId');
    try {
      await _authenticatedDio.patch<void>(
        url,
        data: <String, Object?>{
          'ebookLocation': ebookLocation,
          'ebookProgress': ebookProgress.clamp(0.0, 1.0),
        },
      );
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Updates server listening progress (`PATCH /api/me/progress/:id` or
  /// `PATCH /api/me/progress/:id/:episodeId` for podcasts).
  Future<void> patchMediaProgress({
    required String baseUrl,
    required String itemId,
    required double currentTimeSec,
    required double durationSec,
    required bool isFinished,
    String episodeId = '',
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final endpoint = episodeId.isNotEmpty
        ? '/api/me/progress/$itemId/$episodeId'
        : '/api/me/progress/$itemId';
    final url = AbsUrlBuilder.resolve(normalized, endpoint);
    final progress = durationSec > 0
        ? (currentTimeSec / durationSec).clamp(0.0, 1.0)
        : 0.0;
    try {
      await _authenticatedDio.patch<void>(
        url,
        data: <String, Object?>{
          'currentTime': currentTimeSec,
          'duration': durationSec,
          'progress': progress,
          'isFinished': isFinished,
        },
      );
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches playlists for [libraryId] (`GET /api/libraries/:id/playlists`).
  Future<List<AbsPlaylistDto>> fetchPlaylists({
    required String baseUrl,
    required String libraryId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/libraries/$libraryId/playlists',
    );
    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(url);
      final raw = response.data?['results'];
      if (raw is! List) return const <AbsPlaylistDto>[];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(AbsPlaylistDto.fromJson)
          .where((p) => p.id.isNotEmpty)
          .toList(growable: false);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Creates a user playlist (`POST /api/playlists`).
  Future<AbsPlaylistDto> createPlaylist({
    required String baseUrl,
    required String libraryId,
    required String name,
    String? description,
    List<String> itemIds = const <String>[],
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/playlists');
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{
          'libraryId': libraryId,
          'name': name,
          if (description != null && description.isNotEmpty)
            'description': description,
          'items': <Map<String, String>>[
            for (final id in itemIds) <String, String>{'libraryItemId': id},
          ],
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Create playlist response was empty.',
        );
      }
      return AbsPlaylistDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Updates a user playlist (`PATCH /api/playlists/:id`).
  Future<AbsPlaylistDto> updatePlaylist({
    required String baseUrl,
    required String playlistId,
    String? name,
    String? description,
    List<String>? itemIds,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/playlists/$playlistId');
    try {
      final response = await _authenticatedDio.patch<Map<String, dynamic>>(
        url,
        data: <String, Object?>{
          'name': ?name,
          'description': ?description,
          if (itemIds != null)
            'items': <Map<String, String>>[
              for (final id in itemIds) <String, String>{'libraryItemId': id},
            ],
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Update playlist response was empty.',
        );
      }
      return AbsPlaylistDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Deletes a user playlist (`DELETE /api/playlists/:id`).
  Future<void> deletePlaylist({
    required String baseUrl,
    required String playlistId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/playlists/$playlistId');
    try {
      await _authenticatedDio.delete<void>(url);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Adds an item to a playlist (`POST /api/playlists/:id/item`).
  Future<AbsPlaylistDto> addPlaylistItem({
    required String baseUrl,
    required String playlistId,
    required String libraryItemId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/playlists/$playlistId/item',
    );
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{'libraryItemId': libraryItemId},
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Add playlist item response was empty.',
        );
      }
      return AbsPlaylistDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Removes an item from a playlist (`DELETE /api/playlists/:id/item/:itemId`).
  Future<AbsPlaylistDto> removePlaylistItem({
    required String baseUrl,
    required String playlistId,
    required String libraryItemId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/playlists/$playlistId/item/$libraryItemId',
    );
    try {
      final response = await _authenticatedDio.delete<Map<String, dynamic>>(
        url,
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Remove playlist item response was empty.',
        );
      }
      return AbsPlaylistDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Creates a library collection (`POST /api/collections`).
  Future<AbsCollectionDto> createCollection({
    required String baseUrl,
    required String libraryId,
    required String name,
    String? description,
    List<String> bookIds = const <String>[],
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/collections');
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{
          'libraryId': libraryId,
          'name': name,
          if (description != null && description.isNotEmpty)
            'description': description,
          'books': bookIds,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Create collection response was empty.',
        );
      }
      return AbsCollectionDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Updates a library collection (`PATCH /api/collections/:id`).
  Future<AbsCollectionDto> updateCollection({
    required String baseUrl,
    required String collectionId,
    String? name,
    String? description,
    List<String>? bookIds,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/collections/$collectionId',
    );
    try {
      final response = await _authenticatedDio.patch<Map<String, dynamic>>(
        url,
        data: <String, Object?>{
          'name': ?name,
          'description': ?description,
          'books': ?bookIds,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Update collection response was empty.',
        );
      }
      return AbsCollectionDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Deletes a library collection (`DELETE /api/collections/:id`).
  Future<void> deleteCollection({
    required String baseUrl,
    required String collectionId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/collections/$collectionId',
    );
    try {
      await _authenticatedDio.delete<void>(url);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Adds a book to a collection (`POST /api/collections/:id/book`).
  Future<AbsCollectionDto> addBookToCollection({
    required String baseUrl,
    required String collectionId,
    required String bookId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/collections/$collectionId/book',
    );
    try {
      final response = await _authenticatedDio.post<Map<String, dynamic>>(
        url,
        data: <String, Object?>{'id': bookId},
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Add book to collection response was empty.',
        );
      }
      return AbsCollectionDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Removes a book from a collection (`DELETE /api/collections/:id/book/:id`).
  Future<AbsCollectionDto> removeBookFromCollection({
    required String baseUrl,
    required String collectionId,
    required String bookId,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(
      normalized,
      '/api/collections/$collectionId/book/$bookId',
    );
    try {
      final response = await _authenticatedDio.delete<Map<String, dynamic>>(
        url,
      );
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Remove book from collection response was empty.',
        );
      }
      return AbsCollectionDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Fetches listening statistics for the authenticated user
  /// (`GET /api/me/listening-stats`).
  Future<AbsListeningStatsDto> fetchListeningStats({
    required String baseUrl,
  }) async {
    final normalized = _normalizeOrThrow(baseUrl);
    final url = AbsUrlBuilder.resolve(normalized, '/api/me/listening-stats');
    try {
      final response = await _authenticatedDio.get<Map<String, dynamic>>(url);
      final data = response.data;
      if (data == null) {
        throw const AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          message: 'Listening stats response was empty.',
        );
      }
      return AbsListeningStatsDto.fromJson(data);
    } on DioException catch (err) {
      throw _mapDioException(err);
    }
  }

  /// Builds a subpath-safe download URL for audio file [ino] of [itemId].
  static String buildAudioFileUrl({
    required String baseUrl,
    required String itemId,
    required String ino,
  }) {
    return AbsUrlBuilder.resolve(
      baseUrl,
      '/api/items/$itemId/file/$ino/download',
    );
  }

  /// Builds a subpath-safe cover image URL for [itemId].
  static String buildCoverUrl({
    required String baseUrl,
    required String itemId,
    int width = 600,
  }) {
    final resolved = AbsUrlBuilder.resolve(baseUrl, '/api/items/$itemId/cover');
    return '$resolved?width=$width';
  }

  String _normalizeOrThrow(String rawUrl) {
    try {
      return AbsUrlBuilder.normalizeBaseUrl(rawUrl);
    } on FormatException catch (err) {
      throw AbsApiException(
        kind: AbsApiErrorKind.invalidUrl,
        message: err.message,
      );
    }
  }

  AbsApiException _mapDioException(DioException err, {bool isProbe = false}) {
    final statusCode = err.response?.statusCode;
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return AbsApiException(
          kind: AbsApiErrorKind.timeout,
          statusCode: statusCode,
          message: err.message,
        );
      case DioExceptionType.badCertificate:
        return AbsApiException(
          kind: AbsApiErrorKind.tlsCertificate,
          statusCode: statusCode,
          message: err.message,
        );
      case DioExceptionType.connectionError:
        return AbsApiException(
          kind: AbsApiErrorKind.unreachable,
          statusCode: statusCode,
          message: err.message,
        );
      case DioExceptionType.badResponse:
        if (isProbe && (statusCode == 401 || statusCode == 403)) {
          return AbsApiException(
            kind: AbsApiErrorKind.proxyAuthRequired,
            statusCode: statusCode,
            message: err.message,
          );
        }
        if (!isProbe && statusCode == 401) {
          return AbsApiException(
            kind: AbsApiErrorKind.invalidCredentials,
            statusCode: statusCode,
            message: err.message,
          );
        }
        if (!isProbe && statusCode == 403) {
          return AbsApiException(
            kind: AbsApiErrorKind.proxyAuthRequired,
            statusCode: statusCode,
            message: err.message,
          );
        }
        return AbsApiException(
          kind: AbsApiErrorKind.invalidServerResponse,
          statusCode: statusCode,
          message: err.message,
        );
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        if (err.error is HandshakeException ||
            err.error is TlsException ||
            err.error is CertificateException) {
          return AbsApiException(
            kind: AbsApiErrorKind.tlsCertificate,
            statusCode: statusCode,
            message: err.message,
          );
        }
        if (err.error is SocketException) {
          return AbsApiException(
            kind: AbsApiErrorKind.unreachable,
            statusCode: statusCode,
            message: err.message,
          );
        }
        return AbsApiException(
          kind: AbsApiErrorKind.unknown,
          statusCode: statusCode,
          message: err.message,
        );
    }
  }

  static String? _nonEmptyString(Object? value) {
    if (value is String && value.isNotEmpty) return value;
    return null;
  }
}
