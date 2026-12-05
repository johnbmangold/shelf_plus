import 'dart:convert';
import 'dart:math';

import 'package:checks/checks.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/auth/domain/oidc_pkce.dart';

void main() {
  group('OidcPkcePair', () {
    test('generates valid S256 challenge and state without padding', () {
      final pair = OidcPkcePair.generate(Random(42));

      check(pair.codeVerifier.length).isGreaterOrEqual(43);
      check(pair.codeVerifier.contains('=')).equals(false);
      check(pair.codeChallenge.contains('=')).equals(false);
      check(pair.state.contains('=')).equals(false);

      final expected = base64UrlEncode(
        sha256.convert(utf8.encode(pair.codeVerifier)).bytes,
      ).replaceAll('=', '');
      check(pair.codeChallenge).equals(expected);
    });

    test('produces distinct verifiers and states across calls', () {
      final a = OidcPkcePair.generate();
      final b = OidcPkcePair.generate();
      check(a.codeVerifier == b.codeVerifier).equals(false);
      check(a.state == b.state).equals(false);
    });
  });
}
