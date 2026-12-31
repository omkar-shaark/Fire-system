/// Build-time settings.
abstract final class AppConfig {
  /// Empty in production, where the API shares the page's origin. During
  /// development, pass --dart-define=API_BASE_URL=http://localhost:3000.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static Uri get apiBase => apiBaseUrl.isEmpty ? Uri.base : Uri.parse(apiBaseUrl);
}
