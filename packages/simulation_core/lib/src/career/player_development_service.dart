import 'dart:convert';
import 'dart:math' as math;

import '../generation/deterministic_random.dart';
import '../models/ids.dart';
import '../models/player_attributes.dart';
import '../models/player_career_profile.dart';

/// Attribute aging families for annual player progression and regression
/// (`ALPHA-04` / `C3`, policy version 1).
enum AttributeAgingFamily {
  physicalMotor,
  perimeterBallSkills,
  interiorTwoWay,
  mentalIQ,
}

/// Neutral extension boundary for future coaching, staff, and facility
/// development modifiers. No active modifiers exist in `ALPHA-04`.
final class DevelopmentModifierContext {
  const DevelopmentModifierContext();
}

/// Authoritative inputs for a single-season deterministic player development
/// evaluation.
final class PlayerDevelopmentRequest {
  const PlayerDevelopmentRequest({
    required this.attributes,
    required this.age,
    required this.potential,
    required this.trajectory,
    required this.playerId,
    required this.generationSeed,
    required this.completedSeasonYear,
    this.policyVersion = PlayerDevelopmentService.currentPolicyVersion,
    this.modifiers = const DevelopmentModifierContext(),
  });

  final PlayerAttributes attributes;
  final int age;
  final int potential;
  final DevelopmentTrajectory trajectory;
  final PlayerId playerId;
  final int generationSeed;
  final int completedSeasonYear;
  final int policyVersion;
  final DevelopmentModifierContext modifiers;
}

/// Immutable result of evaluating one player's annual development.
final class PlayerDevelopmentResult {
  PlayerDevelopmentResult({
    required this.playerId,
    required this.completedSeasonYear,
    required this.policyVersion,
    required this.preAgingAge,
    required this.previousAttributes,
    required this.updatedAttributes,
    required Map<String, int> attributeDeltas,
    required this.previousPotential,
    required this.updatedPotential,
    required this.isBreakoutOutcome,
  }) : attributeDeltas = Map.unmodifiable(attributeDeltas);

  final PlayerId playerId;
  final int completedSeasonYear;
  final int policyVersion;
  final int preAgingAge;
  final PlayerAttributes previousAttributes;
  final PlayerAttributes updatedAttributes;
  final Map<String, int> attributeDeltas;
  final int previousPotential;
  final int updatedPotential;
  final bool isBreakoutOutcome;

  int get previousOverallRating => previousAttributes.overallRating;
  int get updatedOverallRating => updatedAttributes.overallRating;
  int get overallDelta => updatedOverallRating - previousOverallRating;
  int get potentialDelta => updatedPotential - previousPotential;
  bool get exceededPreviousPotential =>
      updatedOverallRating > previousPotential;
}

/// Pure, deterministic attribute-level annual player development engine
/// (`ALPHA-04` / `C3`).
///
/// Isolated from `SeasonRolloverPlanner`, `SeasonRolloverService`, and game
/// simulation PRNG streams. Uses pre-aging age (`19..37`) and Option C soft
/// potential constraint (`potential = max(potential, updatedOverallRating)`).
final class PlayerDevelopmentService {
  const PlayerDevelopmentService();

  static const int currentPolicyVersion = 1;
  static const int minSupportedAge = PlayerCareerProfile.minAge;
  static const int maxSupportedDevelopmentAge = PlayerCareerProfile.maxAge - 1;
  static const int minAnnualAttributeDelta = -7;
  static const int maxAnnualAttributeDelta = 8;

  /// Maps every [PlayerAttributes.attributeNames] entry to its unique
  /// [AttributeAgingFamily].
  static AttributeAgingFamily familyForAttribute(String attributeName) {
    return switch (attributeName) {
      'athleticism' || 'stamina' => AttributeAgingFamily.physicalMotor,
      'threePoint' ||
      'midrange' ||
      'freeThrow' ||
      'ballHandling' ||
      'passing' => AttributeAgingFamily.perimeterBallSkills,
      'insideScoring' ||
      'perimeterDefense' ||
      'interiorDefense' ||
      'rebounding' => AttributeAgingFamily.interiorTwoWay,
      'basketballIQ' => AttributeAgingFamily.mentalIQ,
      _ => throw ArgumentError.value(
        attributeName,
        'attributeName',
        'Unknown PlayerAttributes field',
      ),
    };
  }

  /// Computes a stable 31-bit non-negative seed from `(generationSeed,
  /// completedSeasonYear, playerId, policyVersion)` using 32-bit FNV-1a.
  ///
  /// Independent of player iteration order, `GmCareer.id`, and wall-clock time.
  static int derivePlayerSeed({
    required int generationSeed,
    required int completedSeasonYear,
    required PlayerId playerId,
    int policyVersion = currentPolicyVersion,
  }) {
    final canonical =
        'alpha04-dev|v$policyVersion|s$generationSeed|y$completedSeasonYear|p${playerId.value}';
    final bytes = utf8.encode(canonical);
    var hash = 0x811C9DC5;
    for (final byte in bytes) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  PlayerDevelopmentResult develop(PlayerDevelopmentRequest request) {
    _validateRequest(request);

    final seed = derivePlayerSeed(
      generationSeed: request.generationSeed,
      completedSeasonYear: request.completedSeasonYear,
      playerId: request.playerId,
      policyVersion: request.policyVersion,
    );
    final rng = DeterministicRandom(seed);

    final previousOverall = request.attributes.overallRating;
    final headroom = (request.potential - previousOverall).clamp(0, 100);
    final effectiveAge = _effectiveAge(request.age, request.trajectory);
    final varianceScale = _varianceScale(request.trajectory);

    final (isBreakout, seasonMomentum) = _drawSeasonMomentum(
      rng: rng,
      age: request.age,
      headroom: headroom,
      trajectory: request.trajectory,
      varianceScale: varianceScale,
    );

    final prevMap = request.attributes.asMap;
    final nextMap = <String, int>{};
    final deltas = <String, int>{};

    for (final attrName in PlayerAttributes.attributeNames) {
      final oldValue = prevMap[attrName]!;
      final family = familyForAttribute(attrName);
      final base = _baseAgeCurve(
        effectiveAge: effectiveAge,
        family: family,
        attributeName: attrName,
      );

      final scaledBase = _scaleBaseForHeadroom(
        base: base,
        headroom: headroom,
        age: request.age,
        trajectory: request.trajectory,
        isBreakout: isBreakout,
      );

      // Draw symmetric noise in [-1.0, +1.0] * varianceScale.
      final attrNoise = ((rng.nextInt(21) - 10) / 10.0) * varianceScale;
      final rawDelta = scaledBase + seasonMomentum * 0.75 + attrNoise;
      final clampedStep = rawDelta.round().clamp(
        minAnnualAttributeDelta,
        maxAnnualAttributeDelta,
      );
      final nextValue = (oldValue + clampedStep).clamp(
        PlayerAttributes.minRating,
        PlayerAttributes.maxRating,
      );

      nextMap[attrName] = nextValue;
      deltas[attrName] = nextValue - oldValue;
    }

    var updatedAttributes = PlayerAttributes.fromJson(nextMap);
    if (!isBreakout && updatedAttributes.overallRating > request.potential) {
      _capOrdinaryOverallAtPotential(
        prevMap: prevMap,
        nextMap: nextMap,
        deltas: deltas,
        potential: request.potential,
      );
      updatedAttributes = PlayerAttributes.fromJson(nextMap);
    }
    final updatedOverall = updatedAttributes.overallRating;
    final updatedPotential = math.max(request.potential, updatedOverall);

    return PlayerDevelopmentResult(
      playerId: request.playerId,
      completedSeasonYear: request.completedSeasonYear,
      policyVersion: request.policyVersion,
      preAgingAge: request.age,
      previousAttributes: request.attributes,
      updatedAttributes: updatedAttributes,
      attributeDeltas: deltas,
      previousPotential: request.potential,
      updatedPotential: updatedPotential,
      isBreakoutOutcome: isBreakout,
    );
  }

  void _validateRequest(PlayerDevelopmentRequest request) {
    if (request.policyVersion != currentPolicyVersion) {
      throw UnsupportedError(
        'Unsupported development policy version: ${request.policyVersion} '
        '(expected $currentPolicyVersion)',
      );
    }
    if (request.playerId.value.trim().isEmpty) {
      throw ArgumentError.value(
        request.playerId.value,
        'playerId',
        'PlayerId must be non-empty',
      );
    }
    if (request.completedSeasonYear < 1) {
      throw ArgumentError.value(
        request.completedSeasonYear,
        'completedSeasonYear',
        'Completed season year must be >= 1',
      );
    }
    if (request.age < minSupportedAge ||
        request.age > maxSupportedDevelopmentAge) {
      throw RangeError.range(
        request.age,
        minSupportedAge,
        maxSupportedDevelopmentAge,
        'age',
        'Surviving-player development age must be $minSupportedAge..$maxSupportedDevelopmentAge',
      );
    }
    final overall = request.attributes.overallRating;
    if (request.potential < overall || request.potential > 100) {
      throw ArgumentError.value(
        request.potential,
        'potential',
        'Potential must be between current overall ($overall) and 100',
      );
    }
  }

  static int _effectiveAge(int age, DevelopmentTrajectory trajectory) {
    return switch (trajectory) {
      DevelopmentTrajectory.earlyBloomer => age + 2,
      DevelopmentTrajectory.steady => age,
      DevelopmentTrajectory.lateBloomer => age - 2,
      DevelopmentTrajectory.volatile => age,
    };
  }

  static double _varianceScale(DevelopmentTrajectory trajectory) {
    return switch (trajectory) {
      DevelopmentTrajectory.earlyBloomer => 1.0,
      DevelopmentTrajectory.steady => 0.8,
      DevelopmentTrajectory.lateBloomer => 1.0,
      DevelopmentTrajectory.volatile => 1.5,
    };
  }

  static (bool, double) _drawSeasonMomentum({
    required DeterministicRandom rng,
    required int age,
    required int headroom,
    required DevelopmentTrajectory trajectory,
    required double varianceScale,
  }) {
    final roll = rng.nextInt(1000);
    final volatileBonus = trajectory == DevelopmentTrajectory.volatile ? 10 : 0;
    final breakoutThreshold = age <= 24
        ? 30 + volatileBonus
        : age <= 26
        ? 20 + volatileBonus
        : age <= 29
        ? 8 + (volatileBonus ~/ 2)
        : 0;

    if (roll < breakoutThreshold) {
      final mag = 2.6 + (rng.nextInt(15) / 10.0); // +2.6..+4.0
      return (true, mag);
    }

    final slumpThreshold =
        breakoutThreshold +
        switch (trajectory) {
          DevelopmentTrajectory.steady => 50,
          DevelopmentTrajectory.volatile => 120,
          DevelopmentTrajectory.earlyBloomer ||
          DevelopmentTrajectory.lateBloomer => 75,
        };
    if (roll < slumpThreshold) {
      final mag = -(1.0 + (rng.nextInt(13) / 10.0)); // -1.0..-2.2
      return (false, mag);
    }

    if (headroom == 0) {
      // At ceiling in an ordinary year: allow plateau/rebalancing without
      // positive momentum drift.
      final drop = rng.nextInt(13) / 10.0; // 0.0..1.2
      return (false, -drop * varianceScale);
    }
    // Ordinary year with headroom: centered [-1.2, +1.2] * varianceScale.
    final unit = (rng.nextInt(25) - 12) / 10.0; // -1.2..+1.2
    return (false, unit * varianceScale);
  }

  static void _capOrdinaryOverallAtPotential({
    required Map<String, int> prevMap,
    required Map<String, int> nextMap,
    required Map<String, int> deltas,
    required int potential,
  }) {
    // Trim positive attribute gains deterministically (1 point per pass in
    // canonical attribute order) until ordinary overallRating <= potential.
    while (PlayerAttributes.fromJson(nextMap).overallRating > potential) {
      var trimmed = false;
      for (final name in PlayerAttributes.attributeNames) {
        if (deltas[name]! > 0) {
          nextMap[name] = nextMap[name]! - 1;
          deltas[name] = nextMap[name]! - prevMap[name]!;
          trimmed = true;
          if (PlayerAttributes.fromJson(nextMap).overallRating <= potential) {
            break;
          }
        }
      }
      if (!trimmed) break;
    }
  }

  static double _baseAgeCurve({
    required int effectiveAge,
    required AttributeAgingFamily family,
    required String attributeName,
  }) {
    switch (family) {
      case AttributeAgingFamily.physicalMotor:
        if (effectiveAge <= 22) return 1.9;
        if (effectiveAge <= 24) return 1.0;
        if (effectiveAge <= 26) return 0.0;
        if (effectiveAge <= 28) return -0.7;
        if (effectiveAge <= 31) return -1.7;
        if (effectiveAge <= 34) return -2.7;
        return -3.6;

      case AttributeAgingFamily.perimeterBallSkills:
        if (effectiveAge <= 22) return 2.1;
        if (effectiveAge <= 25) return 1.3;
        if (effectiveAge <= 27) return 0.5;
        if (effectiveAge <= 30) return -0.2;
        if (effectiveAge <= 32) return -0.8;
        if (effectiveAge <= 35) return -1.7;
        return -2.5;

      case AttributeAgingFamily.interiorTwoWay:
        final isPerimeterD = attributeName == 'perimeterDefense';
        if (effectiveAge <= 22) return 2.0;
        if (effectiveAge <= 25) return 1.2;
        if (effectiveAge <= 27) return 0.4;
        if (effectiveAge <= 30) return -0.3;
        if (effectiveAge <= 32) return isPerimeterD ? -1.4 : -1.2;
        if (effectiveAge <= 35) return isPerimeterD ? -2.4 : -2.1;
        return -2.9;

      case AttributeAgingFamily.mentalIQ:
        if (effectiveAge <= 23) return 1.8;
        if (effectiveAge <= 27) return 1.1;
        if (effectiveAge <= 30) return 0.5;
        if (effectiveAge <= 33) return 0.0;
        if (effectiveAge <= 35) return -0.5;
        return -1.0;
    }
  }

  static double _trajectoryGrowthMultiplier(
    int age,
    DevelopmentTrajectory trajectory,
  ) {
    return switch (trajectory) {
      DevelopmentTrajectory.earlyBloomer =>
        age <= 22 ? 1.30 : (age <= 25 ? 0.85 : 1.0),
      DevelopmentTrajectory.lateBloomer =>
        age <= 22 ? 0.70 : (age <= 28 ? 1.25 : 1.0),
      DevelopmentTrajectory.steady || DevelopmentTrajectory.volatile => 1.0,
    };
  }

  static double _scaleBaseForHeadroom({
    required double base,
    required int headroom,
    required int age,
    required DevelopmentTrajectory trajectory,
    required bool isBreakout,
  }) {
    if (base <= 0) {
      return base;
    }
    if (headroom == 0 && !isBreakout) {
      return 0.0;
    }
    final headroomFactor = headroom == 0
        ? 0.25
        : (headroom / 15.0).clamp(0.10, 1.80);
    final trajMult = _trajectoryGrowthMultiplier(age, trajectory);
    final scaled = base * headroomFactor * trajMult;
    if (age >= 29) {
      return math.min(scaled, 0.4);
    }
    return scaled;
  }
}
