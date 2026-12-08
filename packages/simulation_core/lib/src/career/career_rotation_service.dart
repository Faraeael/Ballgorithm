import '../models/ids.dart';
import '../models/player.dart';
import '../models/position.dart';
import '../models/team.dart';
import '../simulation/court_lineup.dart';
import '../simulation/game_input.dart';
import '../simulation/game_rules.dart';
import '../simulation/game_validation.dart';
import '../simulation/rotation_plan.dart';
import 'career_rotation_settings.dart';
import 'coach_rotation_policy.dart';
import 'gm_career.dart';
import 'regular_season_game_adapter.dart';
import 'staff_member.dart';

/// Why a manual plan does not resolve against the current standard roster.
enum CareerRotationIssueCode {
  /// A saved starter is no longer on the standard roster.
  starterUnavailable,

  /// A player with positive custom seconds is no longer on the standard roster.
  targetPlayerUnavailable,

  /// The M005 lineup/plan validation rejected the resolved plan; see
  /// [CareerRotationIssue.validationCode].
  planInvalid,
}

final class CareerRotationIssue {
  const CareerRotationIssue({
    required this.code,
    required this.message,
    this.playerId,
    this.slot,
    this.seconds,
    this.validationCode,
  });

  final CareerRotationIssueCode code;
  final String message;
  final PlayerId? playerId;
  final Position? slot;
  final int? seconds;
  final GameValidationCode? validationCode;

  @override
  String toString() => '${code.name}: $message';
}

/// The lineup and plan for one team side, or the reasons it cannot be built.
final class CareerRotationResolution {
  const CareerRotationResolution({
    this.lineup,
    this.plan,
    this.issues = const [],
    this.unassignedPlayerIds = const [],
  });

  final CourtLineup? lineup;
  final TeamRotationPlan? plan;
  final List<CareerRotationIssue> issues;

  /// Standard players absent from a custom plan (new since the last edit).
  /// They play 0 s and are informational, not blocking.
  final List<PlayerId> unassignedPlayerIds;

  bool get isValid => issues.isEmpty;
}

/// A deterministic, unapplied repair of an obsolete manual plan.
final class CareerRotationRepairProposal {
  const CareerRotationRepairProposal({
    required this.settings,
    required this.remainingIssues,
  });

  final CareerRotationSettings settings;

  /// Issues the repair cannot fix without redistributing custom seconds.
  final List<CareerRotationIssue> remainingIssues;

  bool get isApplicable => remainingIssues.isEmpty;
}

/// Thrown when a manual plan cannot be used for a simulation or entry.
final class CareerRotationInvalidException implements Exception {
  CareerRotationInvalidException(List<CareerRotationIssue> issues)
    : issues = List.unmodifiable(issues);

  final List<CareerRotationIssue> issues;

  @override
  String toString() =>
      'Manual rotation is invalid: ${issues.map((i) => i.message).join('; ')}';
}

/// Who decides a team's lineup and playing time for the next game.
enum RotationAuthority {
  /// Coaching disabled: the M010 automatic lineup and balanced preset.
  automatic,

  /// The human franchise's saved MANUAL plan.
  manual,

  /// The team's employed head coach's philosophy (coaching enabled).
  headCoach,

  /// Coaching enabled but no employed head coach: automatic rotation.
  vacantFallback,

  /// Coaching enabled, but the coach's plan failed validation for this
  /// roster: automatic rotation (M011 §3 safety rule).
  coachPlanUnavailable,
}

/// The lineup and plan one team side will use, and who chose it.
final class TeamRotationDecision {
  const TeamRotationDecision({
    required this.authority,
    required this.lineup,
    required this.plan,
    this.coach,
  });

  final RotationAuthority authority;
  final CourtLineup lineup;
  final TeamRotationPlan plan;

  /// The employed head coach when coaching is enabled (also set for
  /// [RotationAuthority.manual] and [RotationAuthority.coachPlanUnavailable]).
  final StaffMember? coach;
}

/// Resolves the human franchise's persisted preferences into the existing
/// M005 lineup and plan contracts. Pure, deterministic, no randomness.
abstract final class CareerRotationService {
  /// Automatic rotation selection: ranks eligible standard players by overall
  /// rating descending with stable player-ID tie-breaking (independent of roster
  /// insertion order), picks the best available player per natural position with
  /// OVR fallback for thin positions, and allocates balanced minutes across the
  /// top nine eligible players.
  static ({CourtLineup lineup, TeamRotationPlan plan}) automaticFor(
    Team standardTeam, {
    GameRules? rules,
  }) {
    final effectiveRules = rules ?? GameRules.standard;
    final eligible = standardTeam.roster.standardPlayers;
    if (eligible.length < 5) {
      throw GameValidationException([
        GameValidationIssue(
          code: GameValidationCode.invalidRosterSizeForRotation,
          path: 'rotationPlan.targets',
          message:
              'rotation requires at least five players, got ${eligible.length}',
        ),
      ]);
    }
    final ranked = [...eligible]
      ..sort((a, b) {
        final byOvr = b.attributes.overallRating.compareTo(
          a.attributes.overallRating,
        );
        if (byOvr != 0) return byOvr;
        return a.id.value.compareTo(b.id.value);
      });

    final chosenBySlot = <Position, Player>{};
    final starterIds = <PlayerId>{};
    // Pass 1: assign the highest-ranked eligible natural-position player per slot
    // so an out-of-position fallback never consumes another slot's sole natural fit.
    for (final slot in Position.values) {
      for (final p in ranked) {
        if (!starterIds.contains(p.id) && p.position == slot) {
          chosenBySlot[slot] = p;
          starterIds.add(p.id);
          break;
        }
      }
    }
    // Pass 2: fill any remaining thin/empty slots with highest-ranked remaining players.
    for (final slot in Position.values) {
      if (chosenBySlot.containsKey(slot)) continue;
      final fallback = ranked.firstWhere((p) => !starterIds.contains(p.id));
      chosenBySlot[slot] = fallback;
      starterIds.add(fallback.id);
    }
    final chosen = [for (final slot in Position.values) chosenBySlot[slot]!];
    final lineup = CourtLineup.create(
      team: standardTeam,
      slotOrderedPlayers: chosen,
    );

    final cap = RotationPlan.regulationCap(effectiveRules);
    final total = RotationPlan.regulationTeamTotal(effectiveRules);
    final seconds = <PlayerId, int>{};
    if (eligible.length == 5) {
      for (final p in chosen) {
        seconds[p.id] = cap;
      }
    } else {
      const preferred = 9;
      final reserveCount =
          (eligible.length < preferred ? eligible.length : preferred) - 5;
      const starterWeight = 3;
      const reserveWeight = 2;
      final weightTotal = 5 * starterWeight + reserveCount * reserveWeight;
      final reserves = ranked
          .where((p) => !starterIds.contains(p.id))
          .take(reserveCount)
          .toList();
      final participants = [...chosen, ...reserves];
      for (final p in participants) {
        final weight = starterIds.contains(p.id)
            ? starterWeight
            : reserveWeight;
        seconds[p.id] = total * weight ~/ weightTotal;
      }
      var remainder = total - seconds.values.fold<int>(0, (a, b) => a + b);
      for (var i = 0; remainder > 0; i = (i + 1) % participants.length) {
        final id = participants[i].id;
        seconds[id] = seconds[id]! + 1;
        remainder--;
      }
    }

    final plan = TeamRotationPlan.create(
      team: standardTeam,
      preset: RotationPreset.custom,
      targets: [
        for (final p in standardTeam.players)
          RotationTarget(playerId: p.id, seconds: seconds[p.id] ?? 0),
      ],
    );
    return (lineup: lineup, plan: plan);
  }

  /// Resolves [settings] against [standardTeam] (standard roster only, in
  /// canonical roster order, as used for career game inputs).
  static CareerRotationResolution resolve(
    CareerRotationSettings settings,
    Team standardTeam, {
    GameRules? rules,
  }) {
    final effectiveRules = rules ?? GameRules.standard;
    if (!settings.isManual) {
      final auto = automaticFor(standardTeam, rules: effectiveRules);
      return CareerRotationResolution(lineup: auto.lineup, plan: auto.plan);
    }
    final byId = {
      for (final player in standardTeam.players) player.id.value: player,
    };
    final issues = <CareerRotationIssue>[];
    for (var index = 0; index < settings.starters.length; index++) {
      final id = settings.starters[index];
      if (!byId.containsKey(id.value)) {
        final slot = Position.values[index];
        issues.add(
          CareerRotationIssue(
            code: CareerRotationIssueCode.starterUnavailable,
            playerId: id,
            slot: slot,
            message:
                '${slot.shortName} starter ${id.value} is not on the standard '
                'roster',
          ),
        );
      }
    }
    final isCustom = settings.preset == RotationPreset.custom;
    final unassigned = <PlayerId>[];
    if (isCustom) {
      for (final entry in settings.customTargets.entries) {
        if (entry.value > 0 && !byId.containsKey(entry.key)) {
          issues.add(
            CareerRotationIssue(
              code: CareerRotationIssueCode.targetPlayerUnavailable,
              playerId: PlayerId(entry.key),
              seconds: entry.value,
              message:
                  '${entry.key} has ${entry.value} s assigned but is not on '
                  'the standard roster',
            ),
          );
        }
      }
      for (final player in standardTeam.players) {
        if (!settings.customTargets.containsKey(player.id.value)) {
          unassigned.add(player.id);
        }
      }
    }
    if (issues.isNotEmpty) {
      return CareerRotationResolution(
        issues: issues,
        unassignedPlayerIds: unassigned,
      );
    }
    try {
      final lineup = CourtLineup.create(
        team: standardTeam,
        slotOrderedPlayers: [
          for (final id in settings.starters) byId[id.value]!,
        ],
      );
      final Map<PlayerId, int> seconds = isCustom
          ? {
              for (final player in standardTeam.players)
                player.id: settings.customTargets[player.id.value] ?? 0,
            }
          : RotationPlan.expandPreset(
              preset: settings.preset,
              team: standardTeam,
              lineup: lineup,
              rules: effectiveRules,
            );
      final plan = TeamRotationPlan.create(
        team: standardTeam,
        preset: settings.preset,
        targets: [
          for (final player in standardTeam.players)
            RotationTarget(playerId: player.id, seconds: seconds[player.id]!),
        ],
      );
      GameInput.validateLineupAndPlan(
        team: standardTeam,
        lineup: lineup,
        plan: plan,
        rules: effectiveRules,
      );
      return CareerRotationResolution(
        lineup: lineup,
        plan: plan,
        unassignedPlayerIds: unassigned,
      );
    } on GameValidationException catch (error) {
      return CareerRotationResolution(
        issues: [
          for (final issue in error.issues)
            CareerRotationIssue(
              code: CareerRotationIssueCode.planInvalid,
              validationCode: issue.code,
              message: '${issue.code.name}: ${issue.message}',
            ),
        ],
        unassignedPlayerIds: unassigned,
      );
    }
  }

  /// Resolves the career's saved preferences for the human franchise.
  static CareerRotationResolution resolveForCareer(GmCareer career) => resolve(
    career.userRotation,
    RegularSeasonGameAdapter.standardTeamFor(career.userTeam),
  );

  /// The single authoritative rotation decision for any team in [career]
  /// (M011 §4). [standardTeam] must be the team's standard roster.
  ///
  /// Coaching disabled: human MANUAL, otherwise [automaticFor] (M010).
  /// Coaching enabled: human MANUAL still takes precedence; every other side
  /// uses its employed head coach, or [automaticFor] when vacant. Dismissed
  /// staff are never employed and so never decide. An invalid MANUAL plan
  /// throws [CareerRotationInvalidException]; it never falls back to AUTO.
  static TeamRotationDecision decisionFor(
    GmCareer career,
    Team standardTeam, {
    GameRules? rules,
  }) {
    final effectiveRules = rules ?? GameRules.standard;
    final staff = career.staff;
    final coach = staff.coachingEnabled
        ? staff.employedHeadCoach(standardTeam.id)
        : null;
    if (standardTeam.id == career.userFranchiseId &&
        career.userRotation.isManual) {
      final resolution = resolve(
        career.userRotation,
        standardTeam,
        rules: effectiveRules,
      );
      if (!resolution.isValid) {
        throw CareerRotationInvalidException(resolution.issues);
      }
      return TeamRotationDecision(
        authority: RotationAuthority.manual,
        lineup: resolution.lineup!,
        plan: resolution.plan!,
        coach: coach,
      );
    }
    return autoDecisionFor(career, standardTeam, rules: effectiveRules);
  }

  /// What AUTO means for [standardTeam] right now, ignoring any human MANUAL
  /// plan: the employed head coach when coaching is enabled, otherwise
  /// [automaticFor]. Used by game inputs and by the AUTO preview.
  static TeamRotationDecision autoDecisionFor(
    GmCareer career,
    Team standardTeam, {
    GameRules? rules,
  }) {
    final effectiveRules = rules ?? GameRules.standard;
    final staff = career.staff;
    final coach = staff.coachingEnabled
        ? staff.employedHeadCoach(standardTeam.id)
        : null;
    if (coach != null) {
      final planned = CoachRotationPolicy.planFor(
        coach.philosophy!,
        standardTeam,
        rules: effectiveRules,
      );
      if (planned != null) {
        return TeamRotationDecision(
          authority: RotationAuthority.headCoach,
          lineup: planned.lineup,
          plan: planned.plan,
          coach: coach,
        );
      }
    }
    final auto = automaticFor(standardTeam, rules: effectiveRules);
    return TeamRotationDecision(
      authority: !staff.coachingEnabled
          ? RotationAuthority.automatic
          : coach == null
          ? RotationAuthority.vacantFallback
          : RotationAuthority.coachPlanUnavailable,
      lineup: auto.lineup,
      plan: auto.plan,
      coach: coach,
    );
  }

  /// [decisionFor] the human franchise.
  static TeamRotationDecision decisionForUser(GmCareer career) => decisionFor(
    career,
    RegularSeasonGameAdapter.standardTeamFor(career.userTeam),
  );

  /// Proposes a deterministic repair for an obsolete manual plan without
  /// applying it. Returns `null` when there is nothing to repair.
  ///
  /// Unavailable starters are replaced by the first standard non-starter whose
  /// primary position matches the slot, else the first standard non-starter,
  /// in roster order. Departed players' custom targets are dropped; custom
  /// seconds are never redistributed, so a resulting budget shortfall stays a
  /// remaining issue.
  static CareerRotationRepairProposal? proposeRepair(
    CareerRotationSettings settings,
    Team standardTeam, {
    GameRules? rules,
  }) {
    if (!settings.isManual) return null;
    final current = resolve(settings, standardTeam, rules: rules);
    if (current.isValid) return null;

    final rosterIds = {for (final p in standardTeam.players) p.id.value};
    final starters = <PlayerId?>[
      for (final id in settings.starters)
        rosterIds.contains(id.value) ? id : null,
    ];
    final taken = {
      for (final id in starters)
        if (id != null) id.value,
    };
    for (var index = 0; index < starters.length; index++) {
      if (starters[index] != null) continue;
      final slot = Position.values[index];
      final free = [
        for (final p in standardTeam.players)
          if (!taken.contains(p.id.value)) p,
      ];
      final Player? pick =
          free.where((p) => p.position == slot).firstOrNull ?? free.firstOrNull;
      if (pick == null) {
        return CareerRotationRepairProposal(
          settings: settings,
          remainingIssues: current.issues,
        );
      }
      starters[index] = pick.id;
      taken.add(pick.id.value);
    }
    final isCustom = settings.preset == RotationPreset.custom;
    final proposed = CareerRotationSettings.manual(
      starters: [for (final id in starters) id!],
      preset: settings.preset,
      customTargets: isCustom
          ? {
              for (final entry in settings.customTargets.entries)
                if (rosterIds.contains(entry.key)) entry.key: entry.value,
            }
          : null,
    );
    return CareerRotationRepairProposal(
      settings: proposed,
      remainingIssues: resolve(proposed, standardTeam, rules: rules).issues,
    );
  }
}
