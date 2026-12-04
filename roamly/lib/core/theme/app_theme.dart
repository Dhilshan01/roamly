// The app's visual theme (colours, app bar style, text field style).
// Light and dark themes are built by the same method so they always match.

import 'package:material_ui/material_ui.dart';

class AppTheme {
  // Lagoon teal: the single "seed" colour. Material 3 generates the whole
  // palette (primary, secondary, surface, ...) from it.
  static const _seed = Color(0xFF0E7C86);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      appBarTheme: AppBarTheme(
        centerTitle: false, // titles left-aligned on both Android and iOS
        backgroundColor: scheme.surface,
      ),
      // Default look for every TextField in the app (used from lesson 2).
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
