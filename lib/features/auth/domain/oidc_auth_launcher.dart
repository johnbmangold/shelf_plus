/// Platform launcher for browser-based PKCE OAuth/OIDC flows
/// (`ASWebAuthenticationSession` on iOS, Chrome Custom Tabs on Android).
abstract interface class OidcAuthLauncher {
  /// Opens [authorizationUrl] in an ephemeral/system browser session and
  /// returns the redirect [Uri] matching [callbackUrlScheme].
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackUrlScheme,
  });
}
