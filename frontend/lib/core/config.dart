import 'package:flutter/foundation.dart';

/// Build-time settings, passed with --dart-define.
abstract final class AppConfig {
  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// The server's address, for example https://fire.saark.in. The desktop
  /// version defaults to the address it was opened from. The mobile app has no
  /// such default and must be built with one.
  static String get apiBaseUrl =>
      _apiBaseUrl.isEmpty && kIsWeb ? Uri.base.origin : _apiBaseUrl;
}
