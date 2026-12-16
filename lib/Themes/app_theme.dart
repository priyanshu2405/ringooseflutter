import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_color.dart';

/// Light and dark [ThemeData] for the whole app.
///
/// Both are built from the same [_build] function so every component theme
/// stays in sync. Widgets read colors from `Theme.of(context).colorScheme`:
///   - primary            -> brand red
///   - onSurface          -> main text (black / white)
///   - onSurfaceVariant   -> secondary text, hints
///   - outline            -> borders, dividers
///   - surface            -> page background
///   - surfaceContainer   -> cards, text field fill
class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'Poppins';

  static final ThemeData light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: AppColor.primary,
      onPrimary: AppColor.white,
      secondary: AppColor.primaryLight,
      onSecondary: AppColor.white,
      error: AppColor.error,
      onError: AppColor.white,
      surface: AppColor.lightBackground,
      onSurface: AppColor.black,
      onSurfaceVariant: AppColor.lightTextSecondary,
      surfaceContainer: AppColor.lightSurface,
      outline: AppColor.lightBorder,
      outlineVariant: AppColor.lightDivider,
    ),
  );

  static final ThemeData dark = _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: AppColor.primary,
      onPrimary: AppColor.white,
      secondary: AppColor.primaryLight,
      onSecondary: AppColor.white,
      error: AppColor.error,
      onError: AppColor.white,
      surface: AppColor.darkBackground,
      onSurface: AppColor.white,
      onSurfaceVariant: AppColor.darkTextSecondary,
      surfaceContainer: AppColor.darkSurface,
      outline: AppColor.darkBorder,
      outlineVariant: AppColor.darkDivider,
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    // Apply the font here too: component styles below (buttons, inputs) use
    // this textTheme directly and wouldn't otherwise get Poppins.
    final textTheme = _textTheme(scheme).apply(fontFamily: fontFamily);
    final fieldRadius = BorderRadius.circular(12);
    final hintColor = isDark ? AppColor.darkHint : AppColor.lightHint;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: scheme.surface,
      dividerColor: scheme.outlineVariant,
      hintColor: hintColor,
      iconTheme: IconThemeData(color: scheme.onSurface),
      // iOS-style chevron for every back button, matching the designs.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(Icons.arrow_back_ios_new),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleMedium,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: fieldRadius),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: scheme.primary),
          shape: RoundedRectangleBorder(borderRadius: fieldRadius),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: hintColor),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      // Outlined box with a tick in the text color (checked or not).
      checkboxTheme: CheckboxThemeData(
        fillColor: const WidgetStatePropertyAll(AppColor.transparent),
        checkColor: WidgetStatePropertyAll(scheme.onSurface),
        side: WidgetStateBorderSide.resolveWith(
          (_) => BorderSide(color: scheme.onSurface, width: 2),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(AppColor.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.outline,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(AppColor.transparent),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        textColor: scheme.onSurface,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    final primaryText = scheme.onSurface;
    final secondaryText = scheme.onSurfaceVariant;

    return TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: primaryText,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: primaryText,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: primaryText,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: primaryText,
      ),
      titleSmall: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: primaryText,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: primaryText,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: secondaryText,
      ),
      labelLarge: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      labelMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: primaryText,
      ),
      labelSmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondaryText,
      ),
    );
  }
}
