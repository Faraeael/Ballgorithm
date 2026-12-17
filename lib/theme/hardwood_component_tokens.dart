import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'hardwood_primitives.dart';

/// Layer C: Component-level design tokens for Hardwood UI modules.
@immutable
class HardwoodComponentTokens extends ThemeExtension<HardwoodComponentTokens> {
  const HardwoodComponentTokens({
    required this.navHeight,
    required this.navIndicatorThickness,
    required this.navIconSize,
    required this.matchupHeroVerticalPadding,
    required this.matchupHeroHorizontalPadding,
    required this.matchupAccentBar,
    required this.rosterRowMinHeight,
    required this.rosterHeaderHeight,
    required this.playerHeaderAvatarSize,
    required this.playerWatermarkOpacity,
    required this.attributeBarHeight,
    required this.financialValueGap,
    required this.dialogMaxWidth,
    required this.dialogAccentBorder,
    required this.primaryCtaMinHeight,
    required this.secondaryButtonMinHeight,
  });

  static const HardwoodComponentTokens standard = HardwoodComponentTokens(
    navHeight: 62.0,
    navIndicatorThickness: HardwoodPrimitives.borderActiveTab,
    navIconSize: 20.0,
    matchupHeroVerticalPadding: 14.0,
    matchupHeroHorizontalPadding: 16.0,
    matchupAccentBar: HardwoodPrimitives.borderAccent,
    rosterRowMinHeight: 48.0,
    rosterHeaderHeight: 36.0,
    playerHeaderAvatarSize: 56.0,
    playerWatermarkOpacity: 0.09,
    attributeBarHeight: 6.0,
    financialValueGap: 6.0,
    dialogMaxWidth: 420.0,
    dialogAccentBorder: HardwoodPrimitives.borderAccent,
    primaryCtaMinHeight: 50.0,
    secondaryButtonMinHeight: HardwoodPrimitives.touchMin,
  );

  final double navHeight;
  final double navIndicatorThickness;
  final double navIconSize;
  final double matchupHeroVerticalPadding;
  final double matchupHeroHorizontalPadding;
  final double matchupAccentBar;
  final double rosterRowMinHeight;
  final double rosterHeaderHeight;
  final double playerHeaderAvatarSize;
  final double playerWatermarkOpacity;
  final double attributeBarHeight;
  final double financialValueGap;
  final double dialogMaxWidth;
  final double dialogAccentBorder;
  final double primaryCtaMinHeight;
  final double secondaryButtonMinHeight;

  static HardwoodComponentTokens of(BuildContext context) {
    return Theme.of(context).extension<HardwoodComponentTokens>() ?? standard;
  }

  @override
  HardwoodComponentTokens copyWith({
    double? navHeight,
    double? navIndicatorThickness,
    double? navIconSize,
    double? matchupHeroVerticalPadding,
    double? matchupHeroHorizontalPadding,
    double? matchupAccentBar,
    double? rosterRowMinHeight,
    double? rosterHeaderHeight,
    double? playerHeaderAvatarSize,
    double? playerWatermarkOpacity,
    double? attributeBarHeight,
    double? financialValueGap,
    double? dialogMaxWidth,
    double? dialogAccentBorder,
    double? primaryCtaMinHeight,
    double? secondaryButtonMinHeight,
  }) {
    return HardwoodComponentTokens(
      navHeight: navHeight ?? this.navHeight,
      navIndicatorThickness:
          navIndicatorThickness ?? this.navIndicatorThickness,
      navIconSize: navIconSize ?? this.navIconSize,
      matchupHeroVerticalPadding:
          matchupHeroVerticalPadding ?? this.matchupHeroVerticalPadding,
      matchupHeroHorizontalPadding:
          matchupHeroHorizontalPadding ?? this.matchupHeroHorizontalPadding,
      matchupAccentBar: matchupAccentBar ?? this.matchupAccentBar,
      rosterRowMinHeight: rosterRowMinHeight ?? this.rosterRowMinHeight,
      rosterHeaderHeight: rosterHeaderHeight ?? this.rosterHeaderHeight,
      playerHeaderAvatarSize:
          playerHeaderAvatarSize ?? this.playerHeaderAvatarSize,
      playerWatermarkOpacity:
          playerWatermarkOpacity ?? this.playerWatermarkOpacity,
      attributeBarHeight: attributeBarHeight ?? this.attributeBarHeight,
      financialValueGap: financialValueGap ?? this.financialValueGap,
      dialogMaxWidth: dialogMaxWidth ?? this.dialogMaxWidth,
      dialogAccentBorder: dialogAccentBorder ?? this.dialogAccentBorder,
      primaryCtaMinHeight: primaryCtaMinHeight ?? this.primaryCtaMinHeight,
      secondaryButtonMinHeight:
          secondaryButtonMinHeight ?? this.secondaryButtonMinHeight,
    );
  }

  @override
  HardwoodComponentTokens lerp(
    ThemeExtension<HardwoodComponentTokens>? other,
    double t,
  ) {
    if (other is! HardwoodComponentTokens) return this;
    return HardwoodComponentTokens(
      navHeight: lerpDouble(navHeight, other.navHeight, t)!,
      navIndicatorThickness: lerpDouble(
        navIndicatorThickness,
        other.navIndicatorThickness,
        t,
      )!,
      navIconSize: lerpDouble(navIconSize, other.navIconSize, t)!,
      matchupHeroVerticalPadding: lerpDouble(
        matchupHeroVerticalPadding,
        other.matchupHeroVerticalPadding,
        t,
      )!,
      matchupHeroHorizontalPadding: lerpDouble(
        matchupHeroHorizontalPadding,
        other.matchupHeroHorizontalPadding,
        t,
      )!,
      matchupAccentBar: lerpDouble(
        matchupAccentBar,
        other.matchupAccentBar,
        t,
      )!,
      rosterRowMinHeight: lerpDouble(
        rosterRowMinHeight,
        other.rosterRowMinHeight,
        t,
      )!,
      rosterHeaderHeight: lerpDouble(
        rosterHeaderHeight,
        other.rosterHeaderHeight,
        t,
      )!,
      playerHeaderAvatarSize: lerpDouble(
        playerHeaderAvatarSize,
        other.playerHeaderAvatarSize,
        t,
      )!,
      playerWatermarkOpacity: lerpDouble(
        playerWatermarkOpacity,
        other.playerWatermarkOpacity,
        t,
      )!,
      attributeBarHeight: lerpDouble(
        attributeBarHeight,
        other.attributeBarHeight,
        t,
      )!,
      financialValueGap: lerpDouble(
        financialValueGap,
        other.financialValueGap,
        t,
      )!,
      dialogMaxWidth: lerpDouble(dialogMaxWidth, other.dialogMaxWidth, t)!,
      dialogAccentBorder: lerpDouble(
        dialogAccentBorder,
        other.dialogAccentBorder,
        t,
      )!,
      primaryCtaMinHeight: lerpDouble(
        primaryCtaMinHeight,
        other.primaryCtaMinHeight,
        t,
      )!,
      secondaryButtonMinHeight: lerpDouble(
        secondaryButtonMinHeight,
        other.secondaryButtonMinHeight,
        t,
      )!,
    );
  }
}

extension HardwoodComponentTokensX on BuildContext {
  HardwoodComponentTokens get componentTokens =>
      HardwoodComponentTokens.of(this);
}
