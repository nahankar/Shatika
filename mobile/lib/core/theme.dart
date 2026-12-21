import 'package:material_ui/material_ui.dart';

/// Mirrors the web theme: deep blue primary (#1a237e), pink secondary (#c2185b).
ThemeData buildTheme() {
  const primary = Color(0xFF1A237E);
  const secondary = Color(0xFFC2185B);
  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    primary: primary,
    secondary: secondary,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: const AppBarTheme(centerTitle: true),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
  );
}
