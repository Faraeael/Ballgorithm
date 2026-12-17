import 'package:flutter/material.dart';

import 'hardwood_primitives.dart';

/// Layer B (Typography): Semantic typography roles for the Hardwood design system.
///
/// Uses bundled SIL OFL 1.1 `BarlowCondensed` for sports headlines, wordmarks,
/// and high-impact numerals, paired with `Barlow` for body copy and compact
/// tabular data.
@immutable
class HardwoodTypography extends ThemeExtension<HardwoodTypography> {
  const HardwoodTypography({
    required this.gameWordmark,
    required this.sportsHeadline,
    required this.screenTitle,
    required this.playerName,
    required this.sectionHeading,
    required this.overallRating,
    required this.largeStatistic,
    required this.tableData,
    required this.bodyText,
    required this.buttonLabel,
    required this.secondaryLabel,
  });

  static const String displayFamily = 'BarlowCondensed';
  static const String bodyFamily = 'Barlow';
  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const HardwoodTypography standard = HardwoodTypography(
    gameWordmark: TextStyle(
      fontFamily: displayFamily,
      fontSize: 34,
      fontWeight: FontWeight.w800,
      height: 1.0,
      letterSpacing: 1.1,
      color: HardwoodPrimitives.inkPrimary,
    ),
    sportsHeadline: TextStyle(
      fontFamily: displayFamily,
      fontSize: 24,
      fontWeight: FontWeight.w800,
      height: 1.08,
      letterSpacing: 0.4,
      color: HardwoodPrimitives.inkPrimary,
    ),
    screenTitle: TextStyle(
      fontFamily: displayFamily,
      fontSize: 20,
      fontWeight: FontWeight.w800,
      height: 1.1,
      letterSpacing: 0.35,
      color: HardwoodPrimitives.inkPrimary,
    ),
    playerName: TextStyle(
      fontFamily: bodyFamily,
      fontSize: 20,
      fontWeight: FontWeight.w800,
      height: 1.15,
      letterSpacing: -0.2,
      color: HardwoodPrimitives.inkPrimary,
    ),
    sectionHeading: TextStyle(
      fontFamily: displayFamily,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.5,
      color: HardwoodPrimitives.inkPrimary,
    ),
    overallRating: TextStyle(
      fontFamily: displayFamily,
      fontSize: 32,
      fontWeight: FontWeight.w800,
      height: 0.98,
      fontFeatures: tabularFeatures,
      color: HardwoodPrimitives.gold500,
    ),
    largeStatistic: TextStyle(
      fontFamily: displayFamily,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.08,
      fontFeatures: tabularFeatures,
      color: HardwoodPrimitives.inkPrimary,
    ),
    tableData: TextStyle(
      fontFamily: bodyFamily,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.25,
      fontFeatures: tabularFeatures,
      color: HardwoodPrimitives.inkPrimary,
    ),
    bodyText: TextStyle(
      fontFamily: bodyFamily,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.38,
      color: HardwoodPrimitives.inkPrimary,
    ),
    buttonLabel: TextStyle(
      fontFamily: displayFamily,
      fontSize: 15.5,
      fontWeight: FontWeight.w800,
      height: 1.1,
      letterSpacing: 0.6,
      color: HardwoodPrimitives.arenaCanvas,
    ),
    secondaryLabel: TextStyle(
      fontFamily: bodyFamily,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.25,
      fontFeatures: tabularFeatures,
      color: HardwoodPrimitives.inkSecondary,
    ),
  );

  final TextStyle gameWordmark;
  final TextStyle sportsHeadline;
  final TextStyle screenTitle;
  final TextStyle playerName;
  final TextStyle sectionHeading;
  final TextStyle overallRating;
  final TextStyle largeStatistic;
  final TextStyle tableData;
  final TextStyle bodyText;
  final TextStyle buttonLabel;
  final TextStyle secondaryLabel;

  static HardwoodTypography of(BuildContext context) {
    return Theme.of(context).extension<HardwoodTypography>() ?? standard;
  }

  @override
  HardwoodTypography copyWith({
    TextStyle? gameWordmark,
    TextStyle? sportsHeadline,
    TextStyle? screenTitle,
    TextStyle? playerName,
    TextStyle? sectionHeading,
    TextStyle? overallRating,
    TextStyle? largeStatistic,
    TextStyle? tableData,
    TextStyle? bodyText,
    TextStyle? buttonLabel,
    TextStyle? secondaryLabel,
  }) {
    return HardwoodTypography(
      gameWordmark: gameWordmark ?? this.gameWordmark,
      sportsHeadline: sportsHeadline ?? this.sportsHeadline,
      screenTitle: screenTitle ?? this.screenTitle,
      playerName: playerName ?? this.playerName,
      sectionHeading: sectionHeading ?? this.sectionHeading,
      overallRating: overallRating ?? this.overallRating,
      largeStatistic: largeStatistic ?? this.largeStatistic,
      tableData: tableData ?? this.tableData,
      bodyText: bodyText ?? this.bodyText,
      buttonLabel: buttonLabel ?? this.buttonLabel,
      secondaryLabel: secondaryLabel ?? this.secondaryLabel,
    );
  }

  @override
  HardwoodTypography lerp(ThemeExtension<HardwoodTypography>? other, double t) {
    if (other is! HardwoodTypography) return this;
    return HardwoodTypography(
      gameWordmark: TextStyle.lerp(gameWordmark, other.gameWordmark, t)!,
      sportsHeadline: TextStyle.lerp(sportsHeadline, other.sportsHeadline, t)!,
      screenTitle: TextStyle.lerp(screenTitle, other.screenTitle, t)!,
      playerName: TextStyle.lerp(playerName, other.playerName, t)!,
      sectionHeading: TextStyle.lerp(sectionHeading, other.sectionHeading, t)!,
      overallRating: TextStyle.lerp(overallRating, other.overallRating, t)!,
      largeStatistic: TextStyle.lerp(largeStatistic, other.largeStatistic, t)!,
      tableData: TextStyle.lerp(tableData, other.tableData, t)!,
      bodyText: TextStyle.lerp(bodyText, other.bodyText, t)!,
      buttonLabel: TextStyle.lerp(buttonLabel, other.buttonLabel, t)!,
      secondaryLabel: TextStyle.lerp(secondaryLabel, other.secondaryLabel, t)!,
    );
  }
}

extension HardwoodTypographyX on BuildContext {
  HardwoodTypography get typeScale => HardwoodTypography.of(this);
}
