import 'package:flutter/material.dart';

/// AeroStream design tokens — premium, human-made Material 3 look.
abstract final class AeroColors {
  static const seed = Color(0xFF6C5CE7); // aero violet
  static const accent = Color(0xFF00D4FF); // aero cyan
  static const ink = Color(0xFF0B0B12);
  static const surface = Color(0xFF14141D);
  static const surfaceAlt = Color(0xFF1C1C28);
  static const outline = Color(0xFF2A2A3A);
  static const textDim = Color(0xFF9A9AB0);
}

abstract final class AeroRadius {
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class AeroTheme {
  static ThemeData dark(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AeroColors.ink,
      fontFamily: 'Outfit',
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AeroColors.surface.withOpacity(0.85),
        indicatorColor: scheme.primary.withOpacity(0.25),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
        ),
      ),
      cardTheme: CardThemeData(
        color: AeroColors.surfaceAlt,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AeroRadius.md),
          side: const BorderSide(color: AeroColors.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AeroColors.surfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AeroRadius.md),
          borderSide: BorderSide.none,
        ),
        hintStyle: const TextStyle(color: AeroColors.textDim),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AeroRadius.md)),
      ),
    );
  }

  static LinearGradient heroGradient(ColorScheme scheme) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          scheme.primary.withOpacity(0.55),
          AeroColors.ink.withOpacity(0.0),
          AeroColors.ink,
        ],
        stops: const [0.0, 0.55, 1.0],
      );

  static BoxDecoration glass(ColorScheme scheme) => BoxDecoration(
        color: scheme.surface.withOpacity(0.55),
        borderRadius: BorderRadius.circular(AeroRadius.lg),
        border: Border.all(color: scheme.outline.withOpacity(0.35)),
      );
}
