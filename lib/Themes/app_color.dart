import 'package:flutter/material.dart';

/// Raw brand palette. Widgets should normally read colors from the theme
/// (`Theme.of(context).colorScheme` / `context.appColors`) so they follow
/// light/dark mode. Use these constants directly only on fixed-color screens.
class AppColor {
  const AppColor._();

  // Brand
  static const Color primary = Color(0xFFE2283E);
  static const Color primaryLight = Color(0xFFF66262);

  // Neutrals
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);

  // Light mode
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF7F7F7);
  static const Color lightTextSecondary = Color(0xFF6B6B6B);
  static const Color lightHint = Color(0xFF9E9E9E);
  static const Color lightBorder = Color(0xFF8E8E8E);
  static const Color lightDivider = Color(0xFFE0E0E0);

  // Dark mode
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkTextSecondary = Color(0xFFB3B3B3);
  static const Color darkHint = Color(0xFF7A7A7A);
  static const Color darkBorder = Color(0xFF5C5C5C);
  static const Color darkDivider = Color(0xFF333333);

  // Status
  static const Color success = Color(0xFF2E9E5B);
  static const Color error = Color(0xFFD32F2F);

  /// Light on top, brand red at the bottom (matches intro_bg.png).
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [primaryLight, primary],
  );
}
