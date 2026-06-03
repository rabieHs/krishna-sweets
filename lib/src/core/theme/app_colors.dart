import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ─── Brand — gold (primary), matching krishnasweetsparis.com ─────────────
  static const Color gold = Color(0xFFB8923B);      // Primary brand gold
  static const Color goldDark = Color(0xFF8C6E2A);  // Darker gold for depth
  static const Color goldLight = Color(0xFFD4AF5C); // Soft gold for backgrounds
  static const Color goldPale = Color(0xFFF5EAC9);  // Very pale gold tint

  // Navy retained for the logo plate, dark hero blocks, deep accents
  static const Color navy = Color(0xFF0F1B2D);
  static const Color navyDeep = Color(0xFF050B18);
  static const Color navyDark = Color(0xFF081220);

  // Lime kept for the cart badge / status pills (legacy logo rim)
  static const Color lime = Color(0xFFC9DB4A);
  static const Color limeDark = Color(0xFFA8BE36);

  // Accent for festive badges
  static const Color rose = Color(0xFFE85C5C);

  // Surfaces
  static const Color cream = Color(0xFFFFF8EE);
  static const Color background = Color(0xFFFAF7F0);
  static const Color surface = Colors.white;

  // Text / dividers
  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF7A7566);
  static const Color divider = Color(0xFFEDE6D5);

  // Semantic
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFEF6C00);
  static const Color error = Color(0xFFC62828);
  static const Color info = Color(0xFF1565C0);
}
