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

  // Dark theme (Akash 22 Dec: "dark theme means black, not blue"): black and neutral greys only.
  // Brand blue and orange stay on buttons, links and accents.
  static const Color black = Color(0xFF0A0A0A);
  static const Color darkCard = Color(0xFF161616);
  static const Color darkRaised = Color(0xFF1F1F1F);
  static const Color darkHigh = Color(0xFF262626);
  static const Color darkBorder = Color(0xFF2E2E2E);
  static const Color darkInk = Color(0xFFEDEDED);
  static const Color darkMuted = Color(0xFFA3A3A3);

  /// Colour for big figures (amounts, totals): navy on light, the theme's primary on dark.
  static Color figure(ThemeData theme) => theme.brightness == Brightness.dark ? theme.colorScheme.primary : navy;

  /// Background of a totals row or footer bar (white text on it): navy on light, dark grey on dark.
  static Color totalBar(ThemeData theme) => theme.brightness == Brightness.dark ? darkHigh : navy;
}

/// Themes a user can pick. Keys are shared with the web panel and stored as `theme` on the user.
enum AppThemeKey {
  // Akash 21 Dec: only light and dark. Older keys (ocean, emerald, royal) fall back to light.
  aristo('aristo', 'Light', AristoColors.blue, AristoColors.orange, Brightness.light),
  aristoDark('aristo_dark', 'Dark', Color(0xFF8A93FF), AristoColors.orange, Brightness.dark);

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
    final surface = dark ? AristoColors.black : AristoColors.surface;
    final card = dark ? AristoColors.darkCard : Colors.white;
    final border = dark ? AristoColors.darkBorder : const Color(0xFFE6E8F0);
    final ink = dark ? AristoColors.darkInk : AristoColors.ink;
    final seeded = ColorScheme.fromSeed(
      seedColor: t.primary,
      brightness: t.brightness,
      primary: t.primary,
      secondary: t.accent,
      surface: card,
    );
    // The seed would tint dialogs, sheets, menus and raised app bars blue; on dark they are neutral greys.
    final scheme = dark
        ? seeded.copyWith(
            onSurface: ink,
            onSurfaceVariant: AristoColors.darkMuted,
            surfaceTint: Colors.transparent,
            surfaceDim: AristoColors.black,
            surfaceBright: AristoColors.darkHigh,
            surfaceContainerLowest: AristoColors.black,
            surfaceContainerLow: AristoColors.darkCard,
            surfaceContainer: AristoColors.darkCard,
            surfaceContainerHigh: AristoColors.darkRaised,
            surfaceContainerHighest: AristoColors.darkHigh,
            outline: const Color(0xFF737373),
            outlineVariant: border,
            inverseSurface: AristoColors.darkInk,
            onInverseSurface: AristoColors.black,
          )
        : seeded;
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
          foregroundColor: dark ? AristoColors.black : Colors.white,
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
