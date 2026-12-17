import 'package:flutter/material.dart';

/// Layer A: Immutable primitive design tokens for the Hardwood visual system.
///
/// Widgets should consume semantic/component extensions (`context.tokens`,
/// `context.typeScale`, `context.componentTokens`) rather than referencing
/// primitive palette values directly.
@immutable
abstract final class HardwoodPrimitives {
  // Arena dark surface scale
  static const Color arenaVoid = Color(0xFF06080D);
  static const Color arenaCanvas = Color(0xFF0A0D14);
  static const Color arenaSurface = Color(0xFF111622);
  static const Color arenaElevated = Color(0xFF182030);
  static const Color arenaHeader = Color(0xFF131A26);
  static const Color arenaHairline = Color(0xFF1E2636);
  static const Color arenaBorderStrong = Color(0xFF2B364B);

  // Brand & court accents
  static const Color gold400 = Color(0xFFFBBF24);
  static const Color gold500 = Color(0xFFF5A623);
  static const Color gold600 = Color(0xFFD97706);
  static const Color goldTint = Color(0x24F5A623);

  static const Color cyan400 = Color(0xFF38BDF8);
  static const Color cyan500 = Color(0xFF0EA5E9);
  static const Color cyan200 = Color(0xFFE0F2FE);
  static const Color cyan950 = Color(0xFF0C2D48);

  // Status palette
  static const Color emerald500 = Color(0xFF10B981);
  static const Color emerald400 = Color(0xFF34D399);
  static const Color emerald950 = Color(0xFF064E3B);

  static const Color amber500 = Color(0xFFF97316);
  static const Color amber300 = Color(0xFFFDBA74);
  static const Color amber950 = Color(0xFF431407);

  static const Color crimson500 = Color(0xFFEF4444);
  static const Color crimson300 = Color(0xFFFCA5A5);
  static const Color crimson950 = Color(0xFF450A0A);

  // Text ink scale
  static const Color inkPrimary = Color(0xFFF3F4F6);
  static const Color inkSecondary = Color(0xFF9CA3AF);
  static const Color inkMuted = Color(0xFF7C8EA6);
  static const Color inkDisabled = Color(0xFF526075);

  // Spacing scale (4dp grid)
  static const double space100 = 4.0;
  static const double space200 = 8.0;
  static const double space300 = 12.0;
  static const double space400 = 16.0;
  static const double space500 = 20.0;
  static const double space600 = 24.0;

  // Restrained sports-broadcast radii
  static const double radiusNone = 0.0;
  static const double radiusSharp = 2.0;
  static const double radiusControl = 4.0;
  static const double radiusSm = 4.0;
  static const double radiusMd = 6.0;
  static const double radiusLg = 8.0;
  static const double radiusPill = 999.0;

  // Borders & touch minimum
  static const double borderHairline = 1.0;
  static const double borderAccent = 2.0;
  static const double borderActiveTab = 3.0;
  static const double touchMin = 48.0;

  // Motion durations
  static const Duration motionFast = Duration(milliseconds: 90);
  static const Duration motionStandard = Duration(milliseconds: 180);
  static const Duration motionSlow = Duration(milliseconds: 280);
}
