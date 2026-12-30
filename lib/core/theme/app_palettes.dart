// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/core/theme/app_palettes.dart
//
// Description:
//   Color tokens for the three selectable presentation presets in the initial
//   project scope. Their visual or educational effects have not been evaluated.
// ============================================================================

import 'package:flutter/material.dart';

export '../models/profile_type.dart';

/// Static palette tokens for the three selectable profile presets.
class AppPalettes {
  AppPalettes._();

  // --------------------------------------------------------------------------
  // Neutral general learning preset colors.
  // --------------------------------------------------------------------------
  static const generalPrimary = Color(0xFF2F5D62); // Calm teal
  static const generalSecondary = Color(0xFF8A5A2B); // Warm earth accent
  static const generalBackground = Color(
    0xFFF7F8FA,
  ); // Light neutral background
  static const generalSurface = Colors.white;
  static const generalText = Color(0xFF1F2933); // Dark slate text

  // --------------------------------------------------------------------------
  // ADHD profile preset colors.
  // --------------------------------------------------------------------------
  static const adhdPrimary = Color(0xFF3F51B5); // Deep Indigo
  static const adhdSecondary = Color(0xFFB45309); // Warm amber / ochre accent
  static const adhdBackground = Color(0xFFF8F9FA); // Light neutral background
  static const adhdSurface = Colors.white;
  static const adhdText = Color(0xFF1A1A24); // High contrast dark charcoal

  // --------------------------------------------------------------------------
  // Dyslexia profile preset colors.
  // --------------------------------------------------------------------------
  static const dyslexiaPrimary = Color(0xFF1E3A8A); // Slate Blue
  static const dyslexiaSecondary = Color(0xFF0F766E); // Deep teal accent
  static const dyslexiaBackground = Color(0xFFFBF8EE); // Warm cream background
  static const dyslexiaSurface = Color(0xFFFFFDF8); // Soft off-white surface
  static const dyslexiaText = Color(0xFF2B2D42); // Dark charcoal text

  // --------------------------------------------------------------------------
  // Autism profile preset colors.
  // --------------------------------------------------------------------------
  static const autismPrimary = Color(0xFF3D6B7A); // Muted Sage / Slate Teal
  static const autismSecondary = Color(0xFF2E5B66); // Deep slate teal accent
  static const autismBackground = Color(0xFFEEF3F4); // Gentle Ice Mist
  static const autismSurface = Color(0xFFF8FAFB); // Very soft neutral surface
  static const autismText = Color(0xFF263238); // Low-saturation Navy Grey
}
