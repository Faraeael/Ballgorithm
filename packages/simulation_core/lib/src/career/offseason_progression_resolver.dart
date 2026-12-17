import '../draft/ai_rookie_signing_service.dart';
import '../models/free_agent_market.dart';
import '../models/position.dart';
import '../models/roster_rules.dart';
import 'career_phase.dart';
import 'career_rotation_service.dart';
import 'gm_career.dart';

/// Authoritative player-facing next action for opening-offseason progression.
enum OffseasonNextActionKind {
  recoveryRequired,
  enterDraft,
  continueDraft,
  reviewRookieSignings,
  enterFreeAgency,
  completeFreeAgency,
  resolveTeamNeeds,
  repairRotation,
  startSeason,
}

/// Immutable player-facing offseason progression summary derived from [GmCareer].
final class OffseasonProgressionState {
  const OffseasonProgressionState({
    required this.kind,
    required this.badgeLabel,
    required this.statusRight,
    required this.description,
    required this.ctaLabel,
    required this.draftComplete,
    required this.rookieSigningsComplete,
    required this.freeAgencyComplete,
    required this.humanStandardMissing,
    required this.humanMissingPositions,
    required this.readyToStartSeason,
  });

  final OffseasonNextActionKind kind;
  final String badgeLabel;
  final String statusRight;
  final String description;
  final String ctaLabel;
  final bool draftComplete;
  final bool rookieSigningsComplete;
  final bool freeAgencyComplete;
  final int humanStandardMissing;
  final List<Position> humanMissingPositions;
  final bool readyToStartSeason;
}

/// Pure resolver mapping authoritative [GmCareer] state to player-facing
/// offseason progression without exposing internal clearance services.
final class OffseasonProgressionResolver {
  const OffseasonProgressionResolver();

  OffseasonProgressionState evaluate(
    GmCareer career, {
    bool recoveryRequired = false,
  }) {
    final draftDone = career.draftExecutionState.isCompleted;
    final pendingAiRookies = draftDone
        ? const RookieAiSigningService().pendingRights(career).length
        : 0;
    final rookiesDone = draftDone && pendingAiRookies == 0;
    final market = career.freeAgentMarket;
    final freeAgencyDone =
        market.status == FreeAgentMarketStatus.marketComplete &&
        market.roundNumber == 2 &&
        market.completedRounds == 2;

    final standardCount = career.userTeam.roster.standardCount;
    final missingStandard = standardCount < RosterRules.minRegularSeasonStandard
        ? RosterRules.minRegularSeasonStandard - standardCount
        : 0;
    final missingPositions = [
      for (final pos in Position.values)
        if (!career.userTeam.roster.covers(pos)) pos,
    ];
    final humanRosterLegal = missingStandard == 0 && missingPositions.isEmpty;

    final userUnsignedCount = career.unsignedDraftRights
        .where((r) => r.owningTeamId == career.userFranchiseId)
        .length;

    if (recoveryRequired) {
      return OffseasonProgressionState(
        kind: OffseasonNextActionKind.recoveryRequired,
        badgeLabel: 'Save Recovery',
        statusRight: 'Reload Needed',
        description:
            'A previous save did not complete cleanly. Reload your saved career before continuing.',
        ctaLabel: 'Reload Saved Career',
        draftComplete: draftDone,
        rookieSigningsComplete: rookiesDone,
        freeAgencyComplete: freeAgencyDone,
        humanStandardMissing: missingStandard,
        humanMissingPositions: missingPositions,
        readyToStartSeason: false,
      );
    }

    if (!draftDone) {
      final isNotStarted = career.draftExecutionState.isNotStarted;
      return OffseasonProgressionState(
        kind: isNotStarted
            ? OffseasonNextActionKind.enterDraft
            : OffseasonNextActionKind.continueDraft,
        badgeLabel: 'Rookie Draft',
        statusRight: 'Year ${career.currentYear}',
        description: isNotStarted
            ? 'The 60-pick Rookie Draft is ready to begin.'
            : '${career.draftExecutionState.completedSelectionsCount}/60 selections complete.',
        ctaLabel: isNotStarted ? 'Enter Draft' : 'Continue Draft',
        draftComplete: false,
        rookieSigningsComplete: false,
        freeAgencyComplete: false,
        humanStandardMissing: missingStandard,
        humanMissingPositions: missingPositions,
        readyToStartSeason: false,
      );
    }

    if (!rookiesDone) {
      return OffseasonProgressionState(
        kind: OffseasonNextActionKind.reviewRookieSignings,
        badgeLabel: 'Rookie Signings',
        statusRight: '$pendingAiRookies League Pending',
        description: userUnsignedCount > 0
            ? 'Finish remaining league rookie signings. You can sign or keep your $userUnsignedCount unsigned right(s) at any time.'
            : 'Finish remaining league rookie signings before Free Agency.',
        ctaLabel: 'Review Rookie Signings',
        draftComplete: true,
        rookieSigningsComplete: false,
        freeAgencyComplete: false,
        humanStandardMissing: missingStandard,
        humanMissingPositions: missingPositions,
        readyToStartSeason: false,
      );
    }

    if (!freeAgencyDone) {
      final isRoundOneStart =
          market.roundNumber == 1 &&
          market.completedRounds == 0 &&
          !market.isResolvable;
      return OffseasonProgressionState(
        kind: isRoundOneStart
            ? OffseasonNextActionKind.enterFreeAgency
            : OffseasonNextActionKind.completeFreeAgency,
        badgeLabel: 'Free Agency',
        statusRight: 'Round ${market.roundNumber} of 2',
        description: missingStandard > 0
            ? 'Your team needs $missingStandard more standard player(s). Complete both Free Agency rounds before tip-off.'
            : 'Complete both Free Agency rounds before starting Season ${career.currentYear}.',
        ctaLabel: isRoundOneStart
            ? 'Enter Free Agency'
            : 'Complete Free Agency',
        draftComplete: true,
        rookieSigningsComplete: true,
        freeAgencyComplete: false,
        humanStandardMissing: missingStandard,
        humanMissingPositions: missingPositions,
        readyToStartSeason: false,
      );
    }

    if (!humanRosterLegal) {
      final needs = <String>[];
      if (missingStandard > 0) {
        needs.add(
          'Your team needs $missingStandard more standard player${missingStandard == 1 ? '' : 's'} '
          '(minimum ${RosterRules.minRegularSeasonStandard}).',
        );
      }
      if (missingPositions.isNotEmpty) {
        needs.add(
          'Your roster needs coverage at ${missingPositions.map((p) => p.shortName).join(', ')}.',
        );
      }
      return OffseasonProgressionState(
        kind: OffseasonNextActionKind.resolveTeamNeeds,
        badgeLabel: 'Team Needs',
        statusRight: 'Roster Action Needed',
        description: needs.join(' '),
        ctaLabel: 'Resolve Team Needs',
        draftComplete: true,
        rookieSigningsComplete: true,
        freeAgencyComplete: true,
        humanStandardMissing: missingStandard,
        humanMissingPositions: missingPositions,
        readyToStartSeason: false,
      );
    }

    if (career.phase == CareerPhase.openingOffseason &&
        career.userRotation.isManual &&
        !CareerRotationService.resolveForCareer(career).isValid) {
      return OffseasonProgressionState(
        kind: OffseasonNextActionKind.repairRotation,
        badgeLabel: 'Lineup & Rotation',
        statusRight: 'Update Needed',
        description:
            'Your manual rotation references players no longer on the roster. Update your lineup before tip-off.',
        ctaLabel: 'Update Rotation',
        draftComplete: true,
        rookieSigningsComplete: true,
        freeAgencyComplete: true,
        humanStandardMissing: 0,
        humanMissingPositions: const [],
        readyToStartSeason: false,
      );
    }

    return OffseasonProgressionState(
      kind: OffseasonNextActionKind.startSeason,
      badgeLabel: 'Ready for Tip-Off',
      statusRight: 'Season ${career.currentYear}',
      description:
          'Draft and Free Agency are complete. Start Season ${career.currentYear} to finalize league rosters and generate the schedule.',
      ctaLabel: 'Start Season',
      draftComplete: true,
      rookieSigningsComplete: true,
      freeAgencyComplete: true,
      humanStandardMissing: 0,
      humanMissingPositions: const [],
      readyToStartSeason: true,
    );
  }
}
