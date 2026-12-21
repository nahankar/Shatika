/// Build-time configuration. Override with:
///   flutter run --dart-define=API_BASE_URL=https://your-host
/// Android emulator reaches the host machine at 10.0.2.2; iOS simulator at localhost.
class Env {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5001',
  );

  /// Public web origin used when building share links (web route is /products/:id).
  static const webBaseUrl = String.fromEnvironment(
    'WEB_BASE_URL',
    defaultValue: 'https://shatika.duckdns.org',
  );

  static String get apiUrl => '$apiBaseUrl/api';
}
