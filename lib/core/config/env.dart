/// Build flavor and environment settings, read from `--dart-define`.
///
/// Example: `flutter run --dart-define=FLAVOR=dev --dart-define=API_BASE_URL=https://...`
enum Flavor { dev, staging, prod }

class Env {
  Env._();

  static const String _flavorName = String.fromEnvironment('FLAVOR', defaultValue: 'prod');

  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static Flavor get flavor => switch (_flavorName) {
    'dev' => Flavor.dev,
    'staging' => Flavor.staging,
    _ => Flavor.prod,
  };

  /// API base URL including the version segment, without a trailing slash.
  static String get apiBaseUrl {
    if (_baseUrlOverride.isNotEmpty) return _baseUrlOverride;
    return switch (flavor) {
      // TODO(APP-INF-02): confirm dev/staging URLs with the web repo.
      Flavor.dev => 'https://aristo.org.in/billing/api/v1',
      Flavor.staging => 'https://aristo.org.in/billing/api/v1',
      Flavor.prod => 'https://aristo.org.in/billing/api/v1',
    };
  }

  static String get appName => switch (flavor) {
    Flavor.dev => 'Aristo Dev',
    Flavor.staging => 'Aristo Staging',
    Flavor.prod => 'Aristo: Billing & GST',
  };

  static bool get isProd => flavor == Flavor.prod;
}
