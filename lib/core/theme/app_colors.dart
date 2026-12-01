import 'package:flutter/material.dart';

/// Semantic GreenOrange color tokens for Goban.
class AppColors {
  AppColors._();

  // Brand GreenOrange palette.
  static const Color green = Color(0xFF2E7D32);
  static const Color greenDark = Color(0xFF1B5E20);
  static const Color greenLight = Color(0xFFE8F5E9);
  static const Color accentOrange = Color(0xFFF57C00);
  static const Color accentOrangeLight = Color(0xFFFFF3E0);
  // Source domain orange retained separately from secondary accentOrange.
  static const Color statusOrange = Color(0xFFF4A300);
  static const Color statusOrangeLight = Color(0xFFFFF8E1);

  // Canvas and structural surfaces.
  static const Color canvas = Color(0xFFF8FAF8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF2F5F2);
  static const Color surfaceRaised = Color(0xFFFCFEFC);

  // Structural ink and boundaries.
  static const Color ink = Color(0xFF1B1B1F);
  static const Color inkMuted = Color(0xFF667085);
  static const Color outline = Color(0xFF98A2B3);
  static const Color outlineVariant = Color(0xFFE5E7EB);
  static const Color disabledFill = Color(0xFFE5E7EB);
  static const Color disabledInk = Color(0xFF98A2B3);

  // Primary action tokens.
  static const Color actionPrimary = green;
  static const Color actionPrimaryPressed = greenDark;
  static const Color actionPrimaryContainer = greenLight;
  static const Color onActionPrimary = Color(0xFFFFFFFF);

  // Domain status colors (never recolored arbitrarily).
  static const Color success = Color(0xFF2E7D32);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color warning = statusOrange;
  static const Color onWarning = Color(0xFF1B1B1F);
  static const Color error = Color(0xFFD32F2F);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color info = Color(0xFF1E88E5);
  static const Color onInfo = Color(0xFFFFFFFF);
  static const Color neutral = Color(0xFF6C757D);

  // Compatibility aliases for existing feature code.
  static const Color primary = green;
  static const Color primaryLight = greenLight;
  static const Color primaryDark = greenDark;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color secondary = accentOrange;
  static const Color secondaryLight = accentOrangeLight;
  static const Color secondaryDark = Color(0xFFE65100);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color background = canvas;
  static const Color surfaceVariant = surfaceMuted;
  static const Color onBackground = ink;
  static const Color onSurface = ink;
  static const Color onSurfaceVariant = inkMuted;

  static const Color statusWaiting = statusOrange;
  static const Color statusAccepted = info;
  static const Color statusOngoing = accentOrange;
  static const Color statusCompleted = success;
  static const Color statusCancelled = error;

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [green, greenDark],
  );

  static const LinearGradient secondaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentOrange, secondaryDark],
  );

  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [greenLight, canvas],
  );

  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0D000000),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> elevatedShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x18000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];
}
