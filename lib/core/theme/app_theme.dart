import 'package:flutter/cupertino.dart' show CupertinoThemeData;
import 'package:flutter/material.dart';

class AppTheme {
  // Light Theme Color Tokens
  static const Color lightScaffold = Color(0xFFF5F6F8);
  static const Color lightSurface = Colors.white;
  static const Color lightSurfaceContainerHighest = Color(0xFFF0F2F5);
  static const Color lightOnSurface = Color(0xFF1A1D21);
  static const Color lightOnSurfaceVariant = Color(0xFF6B7280);
  static const Color lightOutlineVariant = Color(0xFFE5E7EB);

  // Dark Theme Color Tokens
  static const Color darkScaffold = Color(0xFF0F1115); // Deep Charcoal
  static const Color darkSurface = Color(0xFF1A1D24); // Elevated Dark Card
  static const Color darkSurfaceContainerHighest = Color(0xFF252932); // Sub-cards / Pills / Icon Circles
  static const Color darkOnSurface = Color(0xFFF3F4F6); // Primary Text
  static const Color darkOnSurfaceVariant = Color(0xFF9CA3AF); // Secondary Text
  static const Color darkOutlineVariant = Color(0xFF2E333D); // Borders / Dividers

  // Brand Accents
  static const Color primaryBlue = Color(0xFF007AFF);
  static const Color primaryPurple = Color(0xFF5856D6);
  static const Color accentGreen = Color(0xFF34C759);
  static const Color accentOrange = Color(0xFFFF9500);
  static const Color accentRed = Color(0xFFFF3B30);

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: primaryBlue,
      secondary: primaryPurple,
      surface: lightSurface,
      surfaceContainerHighest: lightSurfaceContainerHighest,
      onSurface: lightOnSurface,
      onSurfaceVariant: lightOnSurfaceVariant,
      outlineVariant: lightOutlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      platform: TargetPlatform.iOS,
      scaffoldBackgroundColor: lightScaffold,
      cardColor: lightSurface,
      dividerColor: lightOutlineVariant,
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: lightScaffold,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: lightOnSurface,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          fontFamily: 'Cairo',
        ),
        iconTheme: IconThemeData(color: primaryBlue),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(primaryColor: primaryBlue, primaryContrastingColor: Colors.white),
      fontFamily: 'Cairo',
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: primaryBlue,
      secondary: primaryPurple,
      surface: darkSurface,
      surfaceContainerHighest: darkSurfaceContainerHighest,
      onSurface: darkOnSurface,
      onSurfaceVariant: darkOnSurfaceVariant,
      outlineVariant: darkOutlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      platform: TargetPlatform.iOS,
      scaffoldBackgroundColor: darkScaffold,
      cardColor: darkSurface,
      dividerColor: darkOutlineVariant,
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: darkScaffold,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: darkOnSurface,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          fontFamily: 'Cairo',
        ),
        iconTheme: IconThemeData(color: primaryBlue),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(primaryColor: primaryBlue, primaryContrastingColor: Colors.white),
      fontFamily: 'Cairo',
    );
  }
}
