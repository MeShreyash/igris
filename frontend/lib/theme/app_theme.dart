import 'package:flutter/material.dart';

class AppTheme {
  static const background = Color(0xFF050507);
  static const panel = Color(0xFF0F1017);
  static const panelAlt = Color(0xFF141622);
  static const line = Color(0xFF24273A);
  static const textPrimary = Color(0xFFF4F1FF);
  static const textMuted = Color(0xFF8F93A8);
  static const neonPurple = Color(0xFF9B5CFF);
  static const electricViolet = Color(0xFFC379FF);
  static const softBlue = Color(0xFF6FA8FF);

  static ThemeData get theme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: neonPurple,
        secondary: softBlue,
        surface: panel,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      cardColor: panel,
      dividerColor: line,
      splashColor: neonPurple.withValues(alpha: 0.1),
      highlightColor: neonPurple.withValues(alpha: 0.05),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
