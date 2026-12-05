import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Cryptographic PKCE (`S256`) and OAuth `state` parameters for an OpenID
/// Connect authorization request.
@immutable
class OidcPkcePair {
  /// Creates an [OidcPkcePair].
  const new({
    required this.codeVerifier,
    required this.codeChallenge,
    required this.state,
  });

  /// Generates a fresh cryptographically random [OidcPkcePair].
  factory generate([Random? random]) {
    final rng = random ?? Random.secure();
    final verifierBytes = List<int>.generate(64, (_) => rng.nextInt(256));
    final stateBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final codeVerifier = _base64UrlNoPad(verifierBytes);
    final challengeDigest = sha256.convert(utf8.encode(codeVerifier));
    final codeChallenge = _base64UrlNoPad(challengeDigest.bytes);
    final state = _base64UrlNoPad(stateBytes);
    return OidcPkcePair(
      codeVerifier: codeVerifier,
      codeChallenge: codeChallenge,
      state: state,
    );
  }

  /// High-entropy PKCE verifier sent during the callback token exchange.
  final String codeVerifier;

  /// `BASE64URL(SHA256(codeVerifier))` sent in the authorization request.
  final String codeChallenge;

  /// Random CSRF protection token validated on callback.
  final String state;

  static String _base64UrlNoPad(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');
}
