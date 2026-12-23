/// Placeholder inserted whenever a sensitive value is redacted.
const String redactedPlaceholder = '[REDACTED]';

/// Redacts sensitive credentials, tokens, and secrets from log output.
abstract final class LogRedactor {
  static final RegExp _bearerPattern = RegExp(
    r'((?:Bearer|Basic)\s+)([^\s,;"]+)',
    caseSensitive: false,
  );

  static final RegExp _jsonSecretPattern = RegExp(
    '("(?:authorization|x-refresh-token|cf-access-client-secret|password|'
    'token|access_?token|refresh_?token|id_?token|api_?key|client_?secret|'
    r'code_?verifier|cookie|set-cookie)"\s*:\s*")([^"]*)(")',
    caseSensitive: false,
  );

  static final RegExp _keyValueSecretPattern = RegExp(
    r'(\b(?:authorization|x-refresh-token|cf-access-client-secret|password|'
    'token|access_?token|refresh_?token|id_?token|api_?key|client_?secret|'
    r'code_?verifier|cookie|set-cookie)\s*[:=]\s*)'
    r'(?!\[REDACTED\]|(?:bearer|basic)\s+\[REDACTED\])([^\s,;&\r\n]+)',
    caseSensitive: false,
  );

  static final RegExp _queryCodePattern = RegExp(
    r'([?&]code=)(?!\[REDACTED\])([^&\s]+)',
    caseSensitive: false,
  );

  static final Set<String> _sensitiveKeys = <String>{
    'authorization',
    'x-refresh-token',
    'cf-access-client-secret',
    'password',
    'token',
    'accesstoken',
    'access_token',
    'refreshtoken',
    'refresh_token',
    'idtoken',
    'id_token',
    'apikey',
    'api_key',
    'clientsecret',
    'client_secret',
    'codeverifier',
    'code_verifier',
    'code',
    'cookie',
    'set-cookie',
  };

  /// Returns [input] with bearer/basic tokens and known secret fields replaced
  /// by [redactedPlaceholder].
  static String redact(String input) {
    if (input.isEmpty) return input;
    var output = input.replaceAllMapped(
      _bearerPattern,
      (match) => '${match.group(1)}$redactedPlaceholder',
    );
    output = output.replaceAllMapped(
      _jsonSecretPattern,
      (match) => '${match.group(1)}$redactedPlaceholder${match.group(3)}',
    );
    output = output.replaceAllMapped(
      _keyValueSecretPattern,
      (match) => '${match.group(1)}$redactedPlaceholder',
    );
    output = output.replaceAllMapped(
      _queryCodePattern,
      (match) => '${match.group(1)}$redactedPlaceholder',
    );
    return output;
  }

  /// Returns a shallow-copied map with sensitive values redacted recursively.
  static Map<String, Object?> redactMap(Map<String, Object?> map) {
    final result = <String, Object?>{};
    for (final entry in map.entries) {
      final normalizedKey = entry.key.toLowerCase();
      final value = entry.value;
      if (_sensitiveKeys.contains(normalizedKey)) {
        result[entry.key] = redactedPlaceholder;
      } else {
        result[entry.key] = _redactValue(value);
      }
    }
    return result;
  }

  static Object? _redactValue(Object? value) {
    if (value is Map<String, Object?>) {
      return redactMap(value);
    }
    if (value is List<Object?>) {
      return value.map(_redactValue).toList(growable: false);
    }
    if (value is String) {
      return redact(value);
    }
    return value;
  }
}
