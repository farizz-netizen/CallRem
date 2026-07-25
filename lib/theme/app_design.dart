import 'package:flutter/material.dart';

/// Centralised design tokens for the CallRem app.
///
/// Dark purple theme matching the UI design spec.
class AppDesign {
  AppDesign._();

  // ── Background & Surface ──────────────────────────────────────────────
  static const Color background = Color(0xFF0A0A12);
  static const Color surface = Color(0xFF0A0A12);
  static const Color card = Color(0xFF161625);
  static const Color cardLight = Color(0xFF1E1E30);
  static const Color divider = Color(0xFF1E1E30);

  // ── Accent ────────────────────────────────────────────────────────────
  static const Color accent = Color(0xFF7C4DFF);
  static const Color accentLight = Color(0xFFB388FF);
  static const Color accentDark = Color(0xFF5C3CBF);

  // ── Text ──────────────────────────────────────────────────────────────
  static const Color onSurface = Color(0xFFE8E8F0);
  static const Color onSurfaceDim = Color(0xFF7A7A90);
  static const Color onSurfaceMuted = Color(0xFF50506A);

  // ── Status ────────────────────────────────────────────────────────────
  static const Color error = Color(0xFFFF5252);
  static const Color success = Color(0xFF69F0AE);

  // ── Radii ─────────────────────────────────────────────────────────────
  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 20;
  static const double radiusXl = 28;
  static const double radiusFull = 100;

  // ── Spacing ───────────────────────────────────────────────────────────
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  // ── Animation durations ───────────────────────────────────────────────
  static const Duration animFast = Duration(milliseconds: 200);
  static const Duration animMedium = Duration(milliseconds: 350);
  static const Duration animSlow = Duration(milliseconds: 500);
}
