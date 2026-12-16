import 'package:material_ui/material_ui.dart';

/// Aristo brand colours (same as the Aristo app's logo: blue with an orange accent).
class AppTheme {
  AppTheme._();

  static const Color seed = Color(0xFF1B27C1);
  static const Color orange = Color(0xFFEA8B0F);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      primary: brightness == Brightness.light ? seed : null,
      secondary: orange,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4)),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      appBarTheme: const AppBarTheme(centerTitle: false),
    );
  }
}
