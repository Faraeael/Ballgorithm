import '../finance/career_finances.dart';
import '../models/free_agent.dart';
import '../models/free_agent_acquisition.dart';
import '../models/guaranteed_liability.dart';
import '../models/ids.dart';
import '../models/league.dart';
import '../models/player_career_profile.dart';
import '../models/player_contract.dart';
import '../models/position.dart';
import '../models/release_ledger.dart';
import '../models/roster_category.dart';
import '../models/team.dart';
import 'career_phase.dart';
import 'career_rotation_service.dart';
import 'career_rotation_settings.dart';
import 'gm_career.dart';
import 'regular_season_game_adapter.dart';

/// Outcome of submitting a player-release confirmation.
enum PlayerReleaseOutcome {
  accepted('accepted'),
  invalidOrStale('invalidOrStale');

  const PlayerReleaseOutcome(this.jsonValue);

  final String jsonValue;
}

/// Non-mutating financial, roster, and rotation preview of releasing a player.
final class PlayerReleasePreview {
  const PlayerReleasePreview({
    required this.isEligible,
    required this.reasonCode,
    required this.explanation,
    required this.teamId,
    required this.playerId,
    this.activeContractId,
    this.futureExtensionContractId,
    this.category,
    this.terminatedContractIds = const [],
    this.retainedCurrentYearSalary = 0,
    this.retainedFutureGuaranteedByYear = const {},
    this.beforeCapPayroll = 0,
    this.afterCapPayroll = 0,
    this.beforeCashPayroll = 0,
    this.afterCashPayroll = 0,
    this.beforeStandardCount = 0,
    this.afterStandardCount = 0,
    this.beforeTwoWayCount = 0,
    this.afterTwoWayCount = 0,
    this.repairsManualRotation = false,
    this.entersFreeAgentPool = false,
    this.sameSeasonResignRestricted = false,
  });

  final bool isEligible;
  final String reasonCode;
  final String explanation;
  final TeamId teamId;
  final PlayerId playerId;
  final String? activeContractId;
  final String? futureExtensionContractId;
  final RosterCategory? category;
  final List<String> terminatedContractIds;
  final int retainedCurrentYearSalary;
  final Map<int, int> retainedFutureGuaranteedByYear;
  final int beforeCapPayroll;
  final int afterCapPayroll;
  final int beforeCashPayroll;
  final int afterCashPayroll;
  final int beforeStandardCount;
  final int afterStandardCount;
  final int beforeTwoWayCount;
  final int afterTwoWayCount;
  final bool repairsManualRotation;
  final bool entersFreeAgentPool;
  final bool sameSeasonResignRestricted;
}

/// Atomic result of confirming a player release.
final class PlayerReleaseResult {
  const PlayerReleaseResult({
    required this.outcome,
    required this.reasonCode,
    required this.explanation,
    required this.career,
    required this.preview,
    this.releaseRecord,
    this.createdLiabilities = const [],
  });

  final PlayerReleaseOutcome outcome;
  final String reasonCode;
  final String explanation;
  final GmCareer career;
  final PlayerReleasePreview preview;
  final ReleaseRecord? releaseRecord;
  final List<GuaranteedLiability> createdLiabilities;
}

/// Authoritative domain service for releasing contracted players (ALPHA-05 T02).
final class PlayerReleaseService {
  const PlayerReleaseService();

  /// Pure non-mutating preview of a proposed release.
  PlayerReleasePreview prepareRelease({
    required GmCareer career,
    required TeamId teamId,
    required PlayerId playerId,
  }) {
    final beforeCap = career.finances.capPayrollFor(teamId, career.currentYear);
    final beforeCash = career.finances.cashPayrollFor(
      teamId,
      career.currentYear,
    );

    PlayerReleasePreview reject(
      String code,
      String explanation, {
      Team? team,
      PlayerContract? activeContract,
      PlayerContract? futureExtension,
    }) {
      return PlayerReleasePreview(
        isEligible: false,
        reasonCode: code,
        explanation: explanation,
        teamId: teamId,
        playerId: playerId,
        activeContractId: activeContract?.id,
        futureExtensionContractId: futureExtension?.id,
        category: activeContract?.category,
        beforeCapPayroll: beforeCap,
        afterCapPayroll: beforeCap,
        beforeCashPayroll: beforeCash,
        afterCashPayroll: beforeCash,
        beforeStandardCount: team?.roster.standardCount ?? 0,
        afterStandardCount: team?.roster.standardCount ?? 0,
        beforeTwoWayCount: team?.roster.twoWayCount ?? 0,
        afterTwoWayCount: team?.roster.twoWayCount ?? 0,
      );
    }

    if (career.phase != CareerPhase.openingOffseason &&
        career.phase != CareerPhase.regularSeason) {
      return reject(
        'ineligiblePhase',
        'Player releases are only permitted in opening offseason or regular season.',
      );
    }

    final team = _findTeam(career, teamId);
    if (team == null) {
      return reject('unknownTeam', 'Franchise does not exist.');
    }

    final player = team.players.where((p) => p.id == playerId).firstOrNull;
    if (player == null) {
      return reject(
        'notOnRoster',
        'Player is not an active member of the requesting franchise.',
        team: team,
      );
    }

    final activeContract = career.finances.contractForPlayer(playerId);
    if (activeContract == null ||
        activeContract.teamId != teamId ||
        !activeContract.isActiveIn(career.currentYear)) {
      return reject(
        'notContracted',
        'Player does not have an active contract with this franchise.',
        team: team,
      );
    }

    if (activeContract.category != RosterCategory.standard &&
        activeContract.category != RosterCategory.twoWay) {
      return reject(
        'unsupportedCategory',
        'Only standard and two-way contracts may be released.',
        team: team,
        activeContract: activeContract,
      );
    }

    final isHardship = career.freeAgentPool.acquisitions.entries.values.any(
      (a) =>
          a.contractId == activeContract.id &&
          a.origin == AcquisitionOrigin.hardship,
    );
    final isEmergency =
        career.emergencySettlement?.offers.any(
          (o) =>
              o.playerId == playerId &&
              o.seasonYear == career.currentYear &&
              o.teamId == teamId,
        ) ??
        false;
    if (isHardship || isEmergency) {
      return reject(
        'hardshipExcluded',
        'Hardship and emergency contracts cannot be released.',
        team: team,
        activeContract: activeContract,
      );
    }

    final futureExtension = career.finances.futureExtensionForPlayer(
      playerId,
      career.currentYear,
    );

    final updatedRoster = team.roster.withoutPlayer(playerId);
    final structureCheck = updatedRoster.validateStructure(phase: career.phase);
    if (!structureCheck.isValid) {
      return reject(
        'minimumRosterViolation',
        structureCheck.issues.first,
        team: team,
        activeContract: activeContract,
        futureExtension: futureExtension,
      );
    }

    if (career.phase != CareerPhase.openingOffseason) {
      if (updatedRoster.standardCount < 5) {
        return reject(
          'minimumRosterViolation',
          'Remaining standard roster must have at least 5 players.',
          team: team,
          activeContract: activeContract,
          futureExtension: futureExtension,
        );
      }
      final positionsPresent = {
        for (final p in updatedRoster.standardPlayers) p.position,
      };
      for (final pos in Position.values) {
        if (!positionsPresent.contains(pos)) {
          return reject(
            'positionCoverageViolation',
            'Releasing ${player.fullName} would leave the roster without a '
                '${pos.name} during the regular season.',
            team: team,
            activeContract: activeContract,
            futureExtension: futureExtension,
          );
        }
      }
    }

    final updatedTeam = team.copyWith(roster: updatedRoster);
    var repairsManualRotation = false;
    if (teamId == career.userFranchiseId && career.userRotation.isManual) {
      final resolution = CareerRotationService.resolve(
        career.userRotation,
        RegularSeasonGameAdapter.standardTeamFor(updatedTeam),
      );
      if (!resolution.isValid) {
        repairsManualRotation = true;
      }
    }

    final built = _buildFinancialDelta(
      career: career,
      teamId: teamId,
      playerId: playerId,
      activeContract: activeContract,
      futureExtension: futureExtension,
    );

    return PlayerReleasePreview(
      isEligible: true,
      reasonCode: 'eligible',
      explanation: 'Player is eligible for release.',
      teamId: teamId,
      playerId: playerId,
      activeContractId: activeContract.id,
      futureExtensionContractId: futureExtension?.id,
      category: activeContract.category,
      terminatedContractIds: built.terminatedContractIds,
      retainedCurrentYearSalary: built.retainedCurrentYearSalary,
      retainedFutureGuaranteedByYear: built.retainedFutureGuaranteedByYear,
      beforeCapPayroll: beforeCap,
      afterCapPayroll: built.proposedFinances.capPayrollFor(
        teamId,
        career.currentYear,
      ),
      beforeCashPayroll: beforeCash,
      afterCashPayroll: built.proposedFinances.cashPayrollFor(
        teamId,
        career.currentYear,
      ),
      beforeStandardCount: team.roster.standardCount,
      afterStandardCount: updatedRoster.standardCount,
      beforeTwoWayCount: team.roster.twoWayCount,
      afterTwoWayCount: updatedRoster.twoWayCount,
      repairsManualRotation: repairsManualRotation,
      entersFreeAgentPool: true,
      sameSeasonResignRestricted: true,
    );
  }

  /// Atomically executes a confirmed player release against live state.
  PlayerReleaseResult submitRelease({
    required GmCareer career,
    required TeamId teamId,
    required PlayerId playerId,
    required String expectedActiveContractId,
    String? expectedFutureExtensionContractId,
    required String submissionId,
  }) {
    final preview = prepareRelease(
      career: career,
      teamId: teamId,
      playerId: playerId,
    );

    PlayerReleaseResult fail(String code, String explanation) =>
        PlayerReleaseResult(
          outcome: PlayerReleaseOutcome.invalidOrStale,
          reasonCode: code,
          explanation: explanation,
          career: career,
          preview: preview,
        );

    if (submissionId.trim().isEmpty) {
      return fail('invalidSubmissionId', 'Submission ID must not be empty.');
    }
    if (career.releaseLedger.hasSubmissionId(submissionId)) {
      return fail(
        'duplicateSubmission',
        'Release submission $submissionId has already been processed.',
      );
    }
    if (!preview.isEligible) {
      return fail(preview.reasonCode, preview.explanation);
    }
    if (preview.activeContractId != expectedActiveContractId) {
      return fail(
        'staleContract',
        'Active contract changed before release confirmation.',
      );
    }
    if ((preview.futureExtensionContractId ?? '') !=
        (expectedFutureExtensionContractId ?? '')) {
      return fail(
        'staleExtension',
        'Future extension state changed before release confirmation.',
      );
    }

    final team = _findTeam(career, teamId)!;
    final player = team.players.firstWhere((p) => p.id == playerId);
    final profile = career.careerProfiles.forPlayer(playerId)!;
    final activeContract = career.finances.contractForPlayer(playerId)!;
    final futureExtension = career.finances.futureExtensionForPlayer(
      playerId,
      career.currentYear,
    );

    final built = _buildFinancialDelta(
      career: career,
      teamId: teamId,
      playerId: playerId,
      activeContract: activeContract,
      futureExtension: futureExtension,
    );

    final updatedRoster = team.roster.withoutPlayer(playerId);
    final updatedTeam = team.copyWith(roster: updatedRoster);
    final updatedLeague = League.create(
      id: career.league.id,
      name: career.league.name,
      config: career.league.config,
      teams: [
        for (final candidate in career.league.teams)
          candidate.id == teamId ? updatedTeam : candidate,
      ],
      enforceRosterSize: false,
      enforcePositionCoverage: career.phase != CareerPhase.openingOffseason,
    );

    final existingPool = career.freeAgentPool;
    final nextEntries = existingPool.contains(playerId)
        ? existingPool.entries
        : [
            ...existingPool.entries,
            FreeAgentEntry(player: player, profile: profile),
          ];
    final releasedIds = {
      for (final record in career.releaseLedger.records)
        if (record.seasonYear == career.currentYear) record.playerId.value,
      playerId.value,
    };
    final updatedPool = FreeAgentPool(
      seasonYear: existingPool.seasonYear,
      entries: nextEntries,
      initialPlayerIds: existingPool.initialPlayerIds,
      acquisitions: existingPool.acquisitions,
      releasedPlayerIds: releasedIds,
    );
    final updatedProfiles = LeagueCareerProfiles(
      schemaVersion: career.careerProfiles.schemaVersion,
      leagueSeed: career.careerProfiles.leagueSeed,
      profiles: {
        for (final entry in career.careerProfiles.profiles.entries)
          if (entry.key != playerId.value) entry.key: entry.value,
      },
    );

    final nextRotation = preview.repairsManualRotation
        ? CareerRotationSettings.auto
        : career.userRotation;

    final completedRounds = career.regularSeasonState?.completedRounds ?? 0;
    final releaseRecord = ReleaseRecord(
      releaseId:
          'release-${career.currentYear}-${teamId.value}-${playerId.value}-${activeContract.id}',
      submissionId: submissionId,
      seasonYear: career.currentYear,
      phase: career.phase,
      completedRounds: completedRounds,
      playerId: playerId,
      teamId: teamId,
      category: activeContract.category,
      terminatedContractIds: built.terminatedContractIds,
      retainedCurrentYearSalary: built.retainedCurrentYearSalary,
      retainedFutureGuaranteedByYear: built.retainedFutureGuaranteedByYear,
      createdLiabilityIds: [for (final l in built.createdLiabilities) l.id],
    );

    final nextCareer = career.copyWith(
      league: updatedLeague,
      careerProfiles: updatedProfiles,
      freeAgentPool: updatedPool,
      finances: built.proposedFinances,
      userRotation: nextRotation,
      releaseLedger: career.releaseLedger.recordRelease(releaseRecord),
    );

    return PlayerReleaseResult(
      outcome: PlayerReleaseOutcome.accepted,
      reasonCode: 'released',
      explanation: 'Player ${player.fullName} released to free agency.',
      career: nextCareer,
      preview: preview,
      releaseRecord: releaseRecord,
      createdLiabilities: built.createdLiabilities,
    );
  }

  _FinancialReleaseDelta _buildFinancialDelta({
    required GmCareer career,
    required TeamId teamId,
    required PlayerId playerId,
    required PlayerContract activeContract,
    required PlayerContract? futureExtension,
  }) {
    final activeSchedule = career.finances.schedules[activeContract.id]!;
    final currentYear = career.currentYear;
    final currentYearIndex = currentYear - activeContract.startYear;
    final currentYearSalary = activeSchedule.annualSalaries[currentYearIndex];

    final retainCurrentYear =
        career.phase == CareerPhase.regularSeason ||
        currentYearIndex < activeSchedule.guaranteedYears;
    final retainedCurrentYearSalary = retainCurrentYear ? currentYearSalary : 0;

    final activeLiabilitySalaries = <int, int>{};
    if (retainedCurrentYearSalary > 0) {
      activeLiabilitySalaries[currentYear] = retainedCurrentYearSalary;
    }
    final retainedFuture = <int, int>{};
    for (
      var i = currentYearIndex + 1;
      i < activeSchedule.guaranteedYears;
      i++
    ) {
      final year = activeContract.startYear + i;
      final amount = activeSchedule.annualSalaries[i];
      if (amount > 0) {
        activeLiabilitySalaries[year] = amount;
        retainedFuture[year] = amount;
      }
    }

    final createdLiabilities = <GuaranteedLiability>[];
    if (activeLiabilitySalaries.isNotEmpty) {
      createdLiabilities.add(
        GuaranteedLiability(
          id: GuaranteedLiability.idFor(activeContract.id),
          originalContractId: activeContract.id,
          playerId: playerId,
          teamId: teamId,
          originalCategory: activeContract.category,
          retirementYear: currentYear,
          origin: LiabilityOrigin.release,
          salariesByYear: activeLiabilitySalaries,
        ),
      );
    }

    final terminatedIds = <String>[activeContract.id];
    if (futureExtension != null) {
      terminatedIds.add(futureExtension.id);
      final extSchedule = career.finances.schedules[futureExtension.id]!;
      final extLiabilitySalaries = <int, int>{};
      for (var i = 0; i < extSchedule.guaranteedYears; i++) {
        final year = futureExtension.startYear + i;
        final amount = extSchedule.annualSalaries[i];
        if (amount > 0) {
          extLiabilitySalaries[year] = amount;
          retainedFuture[year] = (retainedFuture[year] ?? 0) + amount;
        }
      }
      if (extLiabilitySalaries.isNotEmpty) {
        createdLiabilities.add(
          GuaranteedLiability(
            id: GuaranteedLiability.idFor(futureExtension.id),
            originalContractId: futureExtension.id,
            playerId: playerId,
            teamId: teamId,
            originalCategory: futureExtension.category,
            retirementYear: currentYear,
            origin: LiabilityOrigin.release,
            salariesByYear: extLiabilitySalaries,
          ),
        );
      }
    }

    final terminatedSet = terminatedIds.toSet();
    final proposedFinances = CareerFinances(
      contracts: [
        for (final c in career.finances.contracts.values)
          if (!terminatedSet.contains(c.id)) c,
      ],
      schedules: [
        for (final s in career.finances.schedules.values)
          if (!terminatedSet.contains(s.contractId)) s,
      ],
      teamFinances: career.finances.teamFinances.values,
      staffCommitments: career.finances.staffCommitments.values,
      facilities: career.finances.facilities.values,
      guaranteedLiabilities: [
        ...career.finances.guaranteedLiabilities.values,
        ...createdLiabilities,
      ],
      debtByTeam: career.finances.debtByTeam,
    );

    return _FinancialReleaseDelta(
      terminatedContractIds: terminatedIds,
      retainedCurrentYearSalary: retainedCurrentYearSalary,
      retainedFutureGuaranteedByYear: Map.unmodifiable(
        Map.fromEntries(
          retainedFuture.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key)),
        ),
      ),
      createdLiabilities: createdLiabilities,
      proposedFinances: proposedFinances,
    );
  }

  static Team? _findTeam(GmCareer career, TeamId teamId) {
    for (final t in career.league.teams) {
      if (t.id == teamId) return t;
    }
    return null;
  }
}

final class _FinancialReleaseDelta {
  const _FinancialReleaseDelta({
    required this.terminatedContractIds,
    required this.retainedCurrentYearSalary,
    required this.retainedFutureGuaranteedByYear,
    required this.createdLiabilities,
    required this.proposedFinances,
  });

  final List<String> terminatedContractIds;
  final int retainedCurrentYearSalary;
  final Map<int, int> retainedFutureGuaranteedByYear;
  final List<GuaranteedLiability> createdLiabilities;
  final CareerFinances proposedFinances;
}
