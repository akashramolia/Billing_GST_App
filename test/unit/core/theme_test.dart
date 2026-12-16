import 'package:aristo_billing/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Aristo is the default theme and keys round-trip', () {
    expect(AppThemeKey.fallback, AppThemeKey.aristo);
    for (final t in AppThemeKey.values) {
      expect(AppThemeKey.parse(t.key), t);
    }
    expect(AppThemeKey.parse('unknown'), isNull);
    expect(AppThemeKey.aristoDark.key, 'aristo_dark');
  });

  test('every theme builds with its brand colours', () {
    for (final t in AppThemeKey.values) {
      final theme = AppTheme.build(t);
      expect(theme.colorScheme.primary, t.primary);
      expect(theme.colorScheme.brightness, t.brightness);
    }
    expect(AppTheme.build(AppThemeKey.aristo).scaffoldBackgroundColor, AristoColors.surface);
  });
}
