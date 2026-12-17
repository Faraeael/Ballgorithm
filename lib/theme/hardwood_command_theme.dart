import 'package:flutter/material.dart';

import 'hardwood_component_tokens.dart';
import 'hardwood_franchise_theme.dart';
import 'hardwood_primitives.dart';
import 'hardwood_typography.dart';

export 'hardwood_component_tokens.dart';
export 'hardwood_franchise_theme.dart';
export 'hardwood_primitives.dart';
export 'hardwood_typography.dart';

/// Immutable Layer B semantic design tokens for the Hardwood visual system.
@immutable
class HardwoodCommandTokens extends ThemeExtension<HardwoodCommandTokens> {
  const HardwoodCommandTokens({
    required this.bgCanvas,
    required this.bgSurface,
    required this.bgElevated,
    required this.bgGlassHeader,
    required this.borderSubtle,
    required this.borderActive,
    required this.hairlineDivider,
    required this.focusRing,
    required this.accentPrimary,
    required this.accentPrimaryFg,
    required this.accentPrimaryTint,
    required this.accentSecondary,
    required this.accentSecondaryFg,
    required this.accentSecondaryBg,
    required this.teamPrimary,
    required this.teamSecondary,
    required this.statusSuccess,
    required this.statusSuccessFg,
    required this.statusSuccessBg,
    required this.statusWarning,
    required this.statusWarningFg,
    required this.statusWarningBg,
    required this.statusDanger,
    required this.statusDangerFg,
    required this.statusDangerBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textDisabled,
    required this.space100,
    required this.space200,
    required this.space300,
    required this.space400,
    required this.space600,
    required this.touchMin,
    required this.radiusSharp,
    required this.radiusControl,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusPill,
    required this.borderHairline,
    required this.borderAccent,
    required this.motionFast,
    required this.motionStandard,
  });

  static const HardwoodCommandTokens dark = HardwoodCommandTokens(
    bgCanvas: HardwoodPrimitives.arenaCanvas,
    bgSurface: HardwoodPrimitives.arenaSurface,
    bgElevated: HardwoodPrimitives.arenaElevated,
    bgGlassHeader: HardwoodPrimitives.arenaHeader,
    borderSubtle: HardwoodPrimitives.arenaHairline,
    borderActive: HardwoodPrimitives.gold500,
    hairlineDivider: HardwoodPrimitives.arenaHairline,
    focusRing: HardwoodPrimitives.cyan400,
    accentPrimary: HardwoodPrimitives.gold500,
    accentPrimaryFg: HardwoodPrimitives.arenaCanvas,
    accentPrimaryTint: HardwoodPrimitives.goldTint,
    accentSecondary: HardwoodPrimitives.cyan400,
    accentSecondaryFg: HardwoodPrimitives.cyan200,
    accentSecondaryBg: HardwoodPrimitives.cyan950,
    teamPrimary: Color(0xFF102A54),
    teamSecondary: HardwoodPrimitives.cyan400,
    statusSuccess: HardwoodPrimitives.emerald500,
    statusSuccessFg: HardwoodPrimitives.emerald400,
    statusSuccessBg: HardwoodPrimitives.emerald950,
    statusWarning: HardwoodPrimitives.amber500,
    statusWarningFg: HardwoodPrimitives.amber300,
    statusWarningBg: HardwoodPrimitives.amber950,
    statusDanger: HardwoodPrimitives.crimson500,
    statusDangerFg: HardwoodPrimitives.crimson300,
    statusDangerBg: HardwoodPrimitives.crimson950,
    textPrimary: HardwoodPrimitives.inkPrimary,
    textSecondary: HardwoodPrimitives.inkSecondary,
    textMuted: HardwoodPrimitives.inkMuted,
    textDisabled: HardwoodPrimitives.inkDisabled,
    space100: HardwoodPrimitives.space100,
    space200: HardwoodPrimitives.space200,
    space300: HardwoodPrimitives.space300,
    space400: HardwoodPrimitives.space400,
    space600: HardwoodPrimitives.space600,
    touchMin: HardwoodPrimitives.touchMin,
    radiusSharp: HardwoodPrimitives.radiusSharp,
    radiusControl: HardwoodPrimitives.radiusControl,
    radiusSm: HardwoodPrimitives.radiusSm,
    radiusMd: HardwoodPrimitives.radiusMd,
    radiusLg: HardwoodPrimitives.radiusLg,
    radiusPill: HardwoodPrimitives.radiusPill,
    borderHairline: HardwoodPrimitives.borderHairline,
    borderAccent: HardwoodPrimitives.borderAccent,
    motionFast: HardwoodPrimitives.motionFast,
    motionStandard: HardwoodPrimitives.motionStandard,
  );

  final Color bgCanvas;
  final Color bgSurface;
  final Color bgElevated;
  final Color bgGlassHeader;
  final Color borderSubtle;
  final Color borderActive;
  final Color hairlineDivider;
  final Color focusRing;

  final Color accentPrimary;
  final Color accentPrimaryFg;
  final Color accentPrimaryTint;
  final Color accentSecondary;
  final Color accentSecondaryFg;
  final Color accentSecondaryBg;
  final Color teamPrimary;
  final Color teamSecondary;

  final Color statusSuccess;
  final Color statusSuccessFg;
  final Color statusSuccessBg;
  final Color statusWarning;
  final Color statusWarningFg;
  final Color statusWarningBg;
  final Color statusDanger;
  final Color statusDangerFg;
  final Color statusDangerBg;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textDisabled;

  final double space100;
  final double space200;
  final double space300;
  final double space400;
  final double space600;
  final double touchMin;
  final double radiusSharp;
  final double radiusControl;
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusPill;
  final double borderHairline;
  final double borderAccent;
  final Duration motionFast;
  final Duration motionStandard;

  HardwoodCommandTokens withFranchise(HardwoodFranchiseIdentity identity) {
    return copyWith(
      teamPrimary: identity.primaryColor,
      teamSecondary: identity.secondaryColor,
    );
  }

  static HardwoodCommandTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<HardwoodCommandTokens>();
    return ext ?? dark;
  }

  @override
  HardwoodCommandTokens copyWith({
    Color? bgCanvas,
    Color? bgSurface,
    Color? bgElevated,
    Color? bgGlassHeader,
    Color? borderSubtle,
    Color? borderActive,
    Color? hairlineDivider,
    Color? focusRing,
    Color? accentPrimary,
    Color? accentPrimaryFg,
    Color? accentPrimaryTint,
    Color? accentSecondary,
    Color? accentSecondaryFg,
    Color? accentSecondaryBg,
    Color? teamPrimary,
    Color? teamSecondary,
    Color? statusSuccess,
    Color? statusSuccessFg,
    Color? statusSuccessBg,
    Color? statusWarning,
    Color? statusWarningFg,
    Color? statusWarningBg,
    Color? statusDanger,
    Color? statusDangerFg,
    Color? statusDangerBg,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textDisabled,
    double? space100,
    double? space200,
    double? space300,
    double? space400,
    double? space600,
    double? touchMin,
    double? radiusSharp,
    double? radiusControl,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusPill,
    double? borderHairline,
    double? borderAccent,
    Duration? motionFast,
    Duration? motionStandard,
  }) {
    return HardwoodCommandTokens(
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface: bgSurface ?? this.bgSurface,
      bgElevated: bgElevated ?? this.bgElevated,
      bgGlassHeader: bgGlassHeader ?? this.bgGlassHeader,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderActive: borderActive ?? this.borderActive,
      hairlineDivider: hairlineDivider ?? this.hairlineDivider,
      focusRing: focusRing ?? this.focusRing,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentPrimaryFg: accentPrimaryFg ?? this.accentPrimaryFg,
      accentPrimaryTint: accentPrimaryTint ?? this.accentPrimaryTint,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentSecondaryFg: accentSecondaryFg ?? this.accentSecondaryFg,
      accentSecondaryBg: accentSecondaryBg ?? this.accentSecondaryBg,
      teamPrimary: teamPrimary ?? this.teamPrimary,
      teamSecondary: teamSecondary ?? this.teamSecondary,
      statusSuccess: statusSuccess ?? this.statusSuccess,
      statusSuccessFg: statusSuccessFg ?? this.statusSuccessFg,
      statusSuccessBg: statusSuccessBg ?? this.statusSuccessBg,
      statusWarning: statusWarning ?? this.statusWarning,
      statusWarningFg: statusWarningFg ?? this.statusWarningFg,
      statusWarningBg: statusWarningBg ?? this.statusWarningBg,
      statusDanger: statusDanger ?? this.statusDanger,
      statusDangerFg: statusDangerFg ?? this.statusDangerFg,
      statusDangerBg: statusDangerBg ?? this.statusDangerBg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textDisabled: textDisabled ?? this.textDisabled,
      space100: space100 ?? this.space100,
      space200: space200 ?? this.space200,
      space300: space300 ?? this.space300,
      space400: space400 ?? this.space400,
      space600: space600 ?? this.space600,
      touchMin: touchMin ?? this.touchMin,
      radiusSharp: radiusSharp ?? this.radiusSharp,
      radiusControl: radiusControl ?? this.radiusControl,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
      radiusPill: radiusPill ?? this.radiusPill,
      borderHairline: borderHairline ?? this.borderHairline,
      borderAccent: borderAccent ?? this.borderAccent,
      motionFast: motionFast ?? this.motionFast,
      motionStandard: motionStandard ?? this.motionStandard,
    );
  }

  @override
  HardwoodCommandTokens lerp(
    ThemeExtension<HardwoodCommandTokens>? other,
    double t,
  ) {
    if (other is! HardwoodCommandTokens) return this;
    return HardwoodCommandTokens(
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t)!,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t)!,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t)!,
      bgGlassHeader: Color.lerp(bgGlassHeader, other.bgGlassHeader, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderActive: Color.lerp(borderActive, other.borderActive, t)!,
      hairlineDivider: Color.lerp(hairlineDivider, other.hairlineDivider, t)!,
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentPrimaryFg: Color.lerp(accentPrimaryFg, other.accentPrimaryFg, t)!,
      accentPrimaryTint: Color.lerp(
        accentPrimaryTint,
        other.accentPrimaryTint,
        t,
      )!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      accentSecondaryFg: Color.lerp(
        accentSecondaryFg,
        other.accentSecondaryFg,
        t,
      )!,
      accentSecondaryBg: Color.lerp(
        accentSecondaryBg,
        other.accentSecondaryBg,
        t,
      )!,
      teamPrimary: Color.lerp(teamPrimary, other.teamPrimary, t)!,
      teamSecondary: Color.lerp(teamSecondary, other.teamSecondary, t)!,
      statusSuccess: Color.lerp(statusSuccess, other.statusSuccess, t)!,
      statusSuccessFg: Color.lerp(statusSuccessFg, other.statusSuccessFg, t)!,
      statusSuccessBg: Color.lerp(statusSuccessBg, other.statusSuccessBg, t)!,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t)!,
      statusWarningFg: Color.lerp(statusWarningFg, other.statusWarningFg, t)!,
      statusWarningBg: Color.lerp(statusWarningBg, other.statusWarningBg, t)!,
      statusDanger: Color.lerp(statusDanger, other.statusDanger, t)!,
      statusDangerFg: Color.lerp(statusDangerFg, other.statusDangerFg, t)!,
      statusDangerBg: Color.lerp(statusDangerBg, other.statusDangerBg, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      space100: space100,
      space200: space200,
      space300: space300,
      space400: space400,
      space600: space600,
      touchMin: touchMin,
      radiusSharp: radiusSharp,
      radiusControl: radiusControl,
      radiusSm: radiusSm,
      radiusMd: radiusMd,
      radiusLg: radiusLg,
      radiusPill: radiusPill,
      borderHairline: borderHairline,
      borderAccent: borderAccent,
      motionFast: motionFast,
      motionStandard: motionStandard,
    );
  }
}

extension HardwoodTokensX on BuildContext {
  HardwoodCommandTokens get tokens => HardwoodCommandTokens.of(this);
}

ThemeData buildHardwoodCommandTheme({HardwoodFranchiseIdentity? franchise}) {
  final identity = franchise ?? HardwoodFranchiseCatalog.auroraComets;
  final t = HardwoodCommandTokens.dark.withFranchise(identity);
  const typeScale = HardwoodTypography.standard;
  const componentTokens = HardwoodComponentTokens.standard;
  final franchiseExt = HardwoodFranchiseTheme(identity: identity);

  final scheme = ColorScheme.dark(
    primary: t.accentPrimary,
    onPrimary: t.accentPrimaryFg,
    secondary: t.accentSecondary,
    onSecondary: t.accentSecondaryFg,
    surface: t.bgSurface,
    onSurface: t.textPrimary,
    onSurfaceVariant: t.textSecondary,
    surfaceContainerHighest: t.bgElevated,
    outline: t.borderSubtle,
    error: t.statusDanger,
    onError: Colors.white,
    primaryContainer: t.accentSecondaryBg,
    onPrimaryContainer: t.accentSecondaryFg,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: HardwoodTypography.bodyFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bgCanvas,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    hoverColor: Colors.transparent,
    textTheme: TextTheme(
      displayLarge: typeScale.gameWordmark,
      headlineMedium: typeScale.sportsHeadline,
      titleLarge: typeScale.screenTitle,
      titleMedium: typeScale.sectionHeading,
      bodyLarge: typeScale.bodyText,
      bodyMedium: typeScale.bodyText,
      bodySmall: typeScale.secondaryLabel,
      labelLarge: typeScale.buttonLabel,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.bgGlassHeader,
      foregroundColor: t.textPrimary,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: typeScale.screenTitle,
    ),
    cardTheme: CardThemeData(
      color: t.bgSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radiusControl),
        side: BorderSide(color: t.borderSubtle),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: t.hairlineDivider,
      thickness: t.borderHairline,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.bgElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radiusControl),
        side: BorderSide(color: t.borderSubtle),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(t.touchMin, t.touchMin),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
        ),
        textStyle: typeScale.buttonLabel,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(t.touchMin, t.touchMin),
        foregroundColor: t.accentSecondaryFg,
        side: BorderSide(color: t.borderSubtle),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radiusControl),
        ),
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[
      t,
      typeScale,
      componentTokens,
      franchiseExt,
    ],
  );
}
