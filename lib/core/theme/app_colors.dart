import 'package:flutter/material.dart';

/// Semantic color tokens for TripLedger's FinTech & Travel UI.
abstract final class AppColors {
  // Brand & Core Palette
  static const Color primaryIndigo = Color(0xFF1E3A8A);
  static const Color royalBlue = Color(0xFF2B4EFF);
  static const Color secondaryPurple = Color(0xFF7C3AED);
  static const Color accentTeal = Color(0xFF0D9488);
  static const Color brightTurquoise = Color(0xFF14B8A6);

  // Semantic Status Colors
  static const Color successEmerald = Color(0xFF10B981);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color expenseCoral = Color(0xFFF43F5E);
  static const Color infoBlue = Color(0xFF3B82F6);

  // Light Mode Surfaces
  static const Color lightBackground = Color(0xFFF6F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEEF2FA);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // Dark Mode Surfaces
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkSurfaceElevated = Color(0xFF1E293B);
  static const Color darkBorder = Color(0xFF283548);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Chart Palette (distinct, high-contrast colors)
  static const List<Color> chartPalette = [
    royalBlue,
    secondaryPurple,
    brightTurquoise,
    warningAmber,
    expenseCoral,
    successEmerald,
    Color(0xFFEC4899),
    Color(0xFF6366F1),
  ];

  // Brand Gradients
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1E3A8A),
      Color(0xFF4338CA),
      Color(0xFF7C3AED),
    ],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF2B4EFF),
      Color(0xFF0D9488),
    ],
  );

  static const LinearGradient darkHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF172554),
      Color(0xFF312E81),
      Color(0xFF134E4A),
    ],
  );
}
