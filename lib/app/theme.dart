import 'package:material_ui/material_ui.dart';

/// Aristo brand colours (from the Aristo app's logo).
class AristoColors {
  AristoColors._();

  static const Color blue = Color(0xFF1B27C1);
  static const Color navy = Color(0xFF0B1460);
  static const Color orange = Color(0xFFEA8B0F);
  static const Color surface = Color(0xFFF6F7FB);
  static const Color ink = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
}

/// Themes a user can pick. Keys are shared with the web panel and stored as `theme` on the user.
enum AppThemeKey {
  aristo('aristo', 'Aristo', AristoColors.blue, AristoColors.orange, Brightness.light),
  aristoDark('aristo_dark', 'Aristo Dark', Color(0xFF8A93FF), AristoColors.orange, Brightness.dark),
  ocean('ocean', 'Ocean', Color(0xFF0E7490), Color(0xFFF59E0B), Brightness.light),
  emerald('emerald', 'Emerald', Color(0xFF047857), Color(0xFFEA8B0F), Brightness.light),
  royal('royal', 'Royal', Color(0xFF6D28D9), Color(0xFFEC4899), Brightness.light);

  const AppThemeKey(this.key, this.label, this.primary, this.accent, this.brightness);

  final String key;
  final String label;
  final Color primary;
  final Color accent;
  final Brightness brightness;

  static const AppThemeKey fallback = AppThemeKey.aristo;

  static AppThemeKey? parse(String? key) => AppThemeKey.values.where((t) => t.key == key).firstOrNull;
}

/// Builds a theme in the Aristo app's style (white cards, pill buttons, soft surface) in the given colours.
class AppTheme {
  AppTheme._();

  static ThemeData build(AppThemeKey t) {
    final dark = t.brightness == Brightness.dark;
    final surface = dark ? const Color(0xFF0A0F2E) : AristoColors.surface;
    final card = dark ? const Color(0xFF141A45) : Colors.white;
    final border = dark ? const Color(0xFF262E66) : const Color(0xFFE6E8F0);
    final ink = dark ? const Color(0xFFE8EAF6) : AristoColors.ink;
    final scheme = ColorScheme.fromSeed(
      seedColor: t.primary,
      brightness: t.brightness,
      primary: t.primary,
      secondary: t.accent,
      surface: card,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: card,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: dark ? AristoColors.navy : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.accent,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        indicatorColor: t.primary.withValues(alpha: 0.14),
      ),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    );
  }
}
