// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/core/theme/app_theme.dart
//
// Description:
//   Builds the three profile themes and applies optional high-contrast styling.
//   All profiles use the bundled Atkinson Hyperlegible font for clearer letter
//   shapes. The profiles change colour, spacing and typography tokens; their
//   effects on students have not been evaluated. Control sizes are set by
//   individual widgets.
// ============================================================================

import 'package:flutter/material.dart';

import 'app_palettes.dart';

/// Factory class that creates a [ThemeData] preset for each supported profile.
class AppTheme {
  AppTheme._();

  /// Bundled hyperlegible font used across every profile.
  static const fontFamily = 'Atkinson';

  /// Returns the configured [ThemeData] for the requested [ProfileType].
  ///
  /// Applies stronger outlines when the learner enables high contrast.
  static ThemeData getTheme(ProfileType profile, {bool highContrast = false}) {
    final base = switch (profile) {
      ProfileType.general => _buildGeneralTheme(),
      ProfileType.adhd => _buildAdhdTheme(),
      ProfileType.dyslexia => _buildDyslexiaTheme(),
      ProfileType.autism => _buildAutismTheme(),
    };
    final baseScheme = base.colorScheme;
    final textColor = baseScheme.onSurface;
    final outlineColor = highContrast ? textColor : baseScheme.outline;
    final radius = profile == ProfileType.autism ? 14.0 : 18.0;
    final surface = baseScheme.surface;
    final scheme = baseScheme.copyWith(
      outline: outlineColor,
      onSurfaceVariant: Color.lerp(textColor, surface, 0.32),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color.lerp(surface, baseScheme.primary, 0.03),
      surfaceContainer: Color.lerp(surface, baseScheme.primary, 0.06),
      surfaceContainerHigh: Color.lerp(surface, baseScheme.primary, 0.09),
      surfaceContainerHighest: Color.lerp(surface, baseScheme.primary, 0.13),
      primaryContainer: Color.lerp(Colors.white, baseScheme.primary, 0.14),
      onPrimaryContainer: textColor,
      secondaryContainer: Color.lerp(Colors.white, baseScheme.secondary, 0.16),
      onSecondaryContainer: textColor,
      error: const Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: const Color(0xFFF9DEDC),
      onErrorContainer: const Color(0xFF410E0B),
    );

    return base.copyWith(
      colorScheme: scheme,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: base.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: scheme.primary),
        titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(
          color: textColor,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: base.cardTheme.copyWith(
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: highContrast
              ? BorderSide(color: textColor, width: 2)
              : BorderSide(
                  color: outlineColor.withValues(alpha: 0.4),
                  width: 1.2,
                ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 70,
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
            size: 24,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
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
          borderSide: BorderSide(
            color: outlineColor.withValues(alpha: 0.45),
            width: 1.4,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: outlineColor.withValues(alpha: 0.45),
            width: 1.4,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outlineColor.withValues(alpha: 0.35),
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
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontFamily: fontFamily,
        ),
        actionTextColor: scheme.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          side: BorderSide(
            color: outlineColor.withValues(alpha: 0.7),
            width: 1.5,
          ),
          foregroundColor: scheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: outlineColor.withValues(alpha: 0.45)),
        ),
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        backgroundColor: surface,
        checkmarkColor: scheme.primary,
        labelStyle: base.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: outlineColor.withValues(alpha: 0.22),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontFamily: fontFamily,
        ),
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
        Color.lerp(scheme.primary, scheme.secondary, 0.7)!,
      ],
    );
  }

  /// Builds the neutral general learning theme for any learner or subject.
  static ThemeData _buildGeneralTheme() {
    const primary = AppPalettes.generalPrimary;
    const secondary = AppPalettes.generalSecondary;
    const bg = AppPalettes.generalBackground;
    const surface = AppPalettes.generalSurface;
    const text = AppPalettes.generalText;

    final colorScheme = const ColorScheme.light(
      primary: primary,
      secondary: secondary,
      surface: surface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: text,
      outline: Color(0xFFD5DBE1),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      fontFamily: fontFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: text,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFDDE3E8), width: 1.2),
        ),
      ),
      textTheme: _buildTextTheme(
        text,
        accent: primary,
        letterSpacing: 0.2,
        height: 1.5,
      ),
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
      fontFamily: fontFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: text,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE2E5EE), width: 1.2),
        ),
      ),
      textTheme: _buildTextTheme(
        text,
        accent: primary,
        letterSpacing: 0.1,
        height: 1.45,
      ),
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
      fontFamily: fontFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: text,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE7E0CC), width: 1.2),
        ),
      ),
      textTheme: _buildTextTheme(
        text,
        accent: primary,
        letterSpacing: 0.4,
        height: 1.6,
      ),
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
      fontFamily: fontFamily,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: primary),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: text,
          fontSize: 21,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFD3DDE0), width: 1.2),
        ),
      ),
      textTheme: _buildTextTheme(
        text,
        accent: primary,
        letterSpacing: 0.2,
        height: 1.5,
      ),
    );
  }

  /// Constructs a scalable [TextTheme] based on base text color, tracking, and line height.
  static TextTheme _buildTextTheme(
    Color baseColor, {
    required Color accent,
    required double letterSpacing,
    required double height,
  }) {
    TextStyle style(
      double size,
      FontWeight weight, {
      double? lineHeight,
      Color? color,
    }) => TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? baseColor,
      letterSpacing: letterSpacing,
      height: lineHeight ?? height,
    );

    return TextTheme(
      displayLarge: style(34, FontWeight.w800, lineHeight: height * 0.95),
      displayMedium: style(30, FontWeight.w800, lineHeight: height * 0.95),
      displaySmall: style(28, FontWeight.w800, lineHeight: height * 0.95),
      headlineLarge: style(28, FontWeight.w800, lineHeight: height * 0.95),
      headlineMedium: style(25, FontWeight.w800, lineHeight: height * 0.95),
      headlineSmall: style(21, FontWeight.w700, lineHeight: height * 0.98),
      titleLarge: style(19, FontWeight.w700, lineHeight: height * 0.98),
      titleMedium: style(16.5, FontWeight.w700, lineHeight: height * 0.98),
      titleSmall: style(14.5, FontWeight.w700, lineHeight: height * 0.98),
      bodyLarge: style(16, FontWeight.normal),
      bodyMedium: style(14.5, FontWeight.normal),
      bodySmall: style(
        12.5,
        FontWeight.normal,
        color: baseColor.withValues(alpha: 0.8),
      ),
      labelLarge: style(14, FontWeight.w700, color: accent),
      labelMedium: style(12.5, FontWeight.w700, color: accent),
      labelSmall: style(
        11.5,
        FontWeight.w600,
        color: baseColor.withValues(alpha: 0.8),
      ),
    );
  }
}
