import 'package:aristo_billing/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  test('dark theme is black and neutral grey, not blue (Akash 22 Dec)', () {
    bool neutralDark(Color c) {
      final rgb = [c.r, c.g, c.b].map((v) => (v * 255).round()).toList()..sort();
      return rgb.last - rgb.first <= 6 && rgb.last <= 0x30;
    }

    final theme = AppTheme.build(AppThemeKey.aristoDark);
    final s = theme.colorScheme;
    final backgrounds = {
      'scaffold': theme.scaffoldBackgroundColor,
      'surface': s.surface,
      'app bar': theme.appBarTheme.backgroundColor!,
      'card': theme.cardTheme.color!,
      'input': theme.inputDecorationTheme.fillColor!,
      'nav bar': theme.navigationBarTheme.backgroundColor!,
      'surfaceContainerLow': s.surfaceContainerLow,
      'surfaceContainer': s.surfaceContainer,
      'surfaceContainerHigh': s.surfaceContainerHigh,
      'surfaceContainerHighest': s.surfaceContainerHighest,
    };
    backgrounds.forEach((name, c) => expect(neutralDark(c), isTrue, reason: '$name is $c'));
    expect(s.surfaceTint.a, 0, reason: 'raised surfaces must not get a blue tint');
    expect(AristoColors.totalBar(theme), AristoColors.darkHigh);
    expect(AristoColors.figure(theme), s.primary);
    // Brand colours stay for buttons.
    expect(s.primary, AppThemeKey.aristoDark.primary);
    expect(theme.floatingActionButtonTheme.backgroundColor, AristoColors.orange);
  });
}
