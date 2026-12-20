// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/core/theme/app_theme.dart
//
// Description:
//   Builds the three profile themes and applies optional high-contrast styling.
//   The profiles change color and typography tokens; their effects on students
//   have not been evaluated. Control sizes are set by individual widgets.
// ============================================================================

import 'package:flutter/material.dart';

import 'app_palettes.dart';

/// Factory class that creates a [ThemeData] preset for each supported profile.
class AppTheme {
  AppTheme._();

  /// Returns the configured [ThemeData] for the requested [ProfileType].
  ///
  /// Applies stronger outlines when the learner enables high contrast.
  static ThemeData getTheme(ProfileType profile, {bool highContrast = false}) {
    final base = switch (profile) {
      ProfileType.adhd => _buildAdhdTheme(),
      ProfileType.dyslexia => _buildDyslexiaTheme(),
      ProfileType.autism => _buildAutismTheme(),
    };
    final baseScheme = base.colorScheme;
    final textColor = baseScheme.onSurface;
    final outlineColor = highContrast ? textColor : baseScheme.outline;
    final radius = profile == ProfileType.autism ? 10.0 : 14.0;
    final surface = baseScheme.surface;
    final scheme = baseScheme.copyWith(
      outline: outlineColor,
      onSurfaceVariant: Color.lerp(textColor, surface, 0.35),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color.lerp(surface, baseScheme.primary, 0.03),
      surfaceContainer: Color.lerp(surface, baseScheme.primary, 0.05),
      surfaceContainerHigh: Color.lerp(surface, baseScheme.primary, 0.08),
      surfaceContainerHighest: Color.lerp(surface, baseScheme.primary, 0.12),
      primaryContainer: Color.lerp(Colors.white, baseScheme.primary, 0.16),
      onPrimaryContainer: textColor,
      secondaryContainer: Color.lerp(Colors.white, baseScheme.secondary, 0.18),
      onSecondaryContainer: textColor,
      error: const Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: const Color(0xFFF9DEDC),
      onErrorContainer: const Color(0xFF410E0B),
    );

    return base.copyWith(
      colorScheme: scheme,
      cardTheme: base.cardTheme.copyWith(
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: highContrast
              ? BorderSide(color: textColor, width: 2)
              : (base.cardTheme.shape as RoundedRectangleBorder?)?.side ??
                    BorderSide(color: outlineColor.withValues(alpha: 0.45)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outlineColor, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outlineColor, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outlineColor.withValues(alpha: 0.6),
        thickness: highContrast ? 1.5 : 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius + 6),
          side: highContrast
              ? BorderSide(color: textColor, width: 2)
              : BorderSide.none,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: textColor,
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: scheme.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: outlineColor, width: 1.5),
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: outlineColor.withValues(alpha: 0.55)),
        ),
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        checkmarkColor: scheme.primary,
        labelStyle: base.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: outlineColor.withValues(alpha: 0.35),
        thumbColor: scheme.primary,
        trackHeight: 5,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: outlineColor.withValues(alpha: 0.25),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }

  /// Shared gradient used by hero banners and headers.
  static LinearGradient headerGradient(ColorScheme scheme) {
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        scheme.primary,
        Color.lerp(scheme.primary, scheme.secondary, 0.65)!,
      ],
    );
  }

  /// Builds the ADHD profile's indigo and ochre color theme.
  static ThemeData _buildAdhdTheme() {
    const primary = AppPalettes.adhdPrimary;
    const secondary = AppPalettes.adhdSecondary;
    const bg = AppPalettes.adhdBackground;
    const surface = AppPalettes.adhdSurface;
    const text = AppPalettes.adhdText;

    final colorScheme = const ColorScheme.light(
      primary: primary,
      secondary: secondary,
      surface: surface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: text,
      outline: Color(0xFFD1D5DB),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE5E7EB), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(
            double.infinity,
            52,
          ), // Satisfies >= 48dp target
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: _buildTextTheme(text, letterSpacing: 0.1, height: 1.3),
    );
  }

  /// Builds the dyslexia profile's warm background and adjusted typography.
  static ThemeData _buildDyslexiaTheme() {
    const primary = AppPalettes.dyslexiaPrimary;
    const secondary = AppPalettes.dyslexiaSecondary;
    const bg = AppPalettes.dyslexiaBackground;
    const surface = AppPalettes.dyslexiaSurface;
    const text = AppPalettes.dyslexiaText;

    final colorScheme = const ColorScheme.light(
      primary: primary,
      secondary: secondary,
      surface: surface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: text,
      outline: Color(0xFFD5CEBA),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'Segoe UI',
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE4DEC8), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(
            double.infinity,
            52,
          ), // Satisfies >= 48dp target
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
      ),
      textTheme: _buildTextTheme(text, letterSpacing: 0.6, height: 1.6),
    );
  }

  /// Builds the autism profile's muted teal palette and flat card style.
  static ThemeData _buildAutismTheme() {
    const primary = AppPalettes.autismPrimary;
    const secondary = AppPalettes.autismSecondary;
    const bg = AppPalettes.autismBackground;
    const surface = AppPalettes.autismSurface;
    const text = AppPalettes.autismText;

    final colorScheme = const ColorScheme.light(
      primary: primary,
      secondary: secondary,
      surface: surface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: text,
      outline: Color(0xFFCFD8DC),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFCFD8DC), width: 1.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(
            double.infinity,
            52,
          ), // Satisfies >= 48dp target
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
      textTheme: _buildTextTheme(text, letterSpacing: 0.2, height: 1.4),
    );
  }

  /// Constructs a scalable [TextTheme] based on base text color, tracking, and line height.
  static TextTheme _buildTextTheme(
    Color baseColor, {
    required double letterSpacing,
    required double height,
  }) {
    return TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: baseColor,
        letterSpacing: letterSpacing,
        height: height,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.normal,
        color: baseColor.withValues(alpha: 0.8),
        letterSpacing: letterSpacing,
        height: height,
      ),
    );
  }
}
