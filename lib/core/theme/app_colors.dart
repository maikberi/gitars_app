import 'package:flutter/material.dart';

/// Тёмно-синяя палитра с голубым акцентом.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF090D21);
  static const Color surface = Color(0xFF131B38);
  static const Color surfaceElevated = Color(0xFF1C2850);
  static const Color divider = Color(0xFF293763);

  static const Color primary = Color(0xFF64E3FF);
  static const Color primaryDark = Color(0xFF39BCEB);
  static const Color headerGlow = Color(0xFF232A81);
  static const Color tintedSurface = Color(0xFF172651);
  static const Color onPrimary = Color(0xFF081627);
  static const Color primaryMuted = Color(0xFF16375E);

  static const Color textPrimary = Color(0xFFF4F7FF);
  static const Color textSecondary = Color(0xFFACB9D8);
  static const Color textDisabled = Color(0xFF8592B2);

  static const Color error = Color(0xFFFF766D);
  static const Color warning = Color(0xFFFFCA6B);

  static const List<Color> heroGradient = [primary, Color(0xFF7798FF)];
}
