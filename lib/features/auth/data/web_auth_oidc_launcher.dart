import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shelf_plus/features/auth/domain/oidc_auth_launcher.dart';

/// Production [OidcAuthLauncher] backed by `flutter_web_auth_2`.
class WebAuthOidcLauncher implements OidcAuthLauncher {
  /// Creates a [WebAuthOidcLauncher].
  const new();

  @override
  Future<Uri> authenticate({
    required Uri authorizationUrl,
    required String callbackUrlScheme,
  }) async {
    final result = await FlutterWebAuth2.authenticate(
      url: authorizationUrl.toString(),
      callbackUrlScheme: callbackUrlScheme,
    );
    return Uri.parse(result);
  }
}
