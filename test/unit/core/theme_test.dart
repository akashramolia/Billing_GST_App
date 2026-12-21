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

  test('only light and dark are offered; old theme keys fall back (Akash 21 Dec)', () {
    expect(AppThemeKey.values.map((t) => t.label), ['Light', 'Dark']);
    for (final old in ['ocean', 'emerald', 'royal']) {
      expect(AppThemeKey.parse(old), isNull);
    }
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
