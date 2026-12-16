import '../finance/financial_rules.dart';
import '../models/ai_contract_checkpoint.dart';
import '../models/extension_offer_ledger.dart';
import '../models/free_agent.dart';
import '../models/ids.dart';
import '../models/player.dart';
import '../models/position.dart';
import '../models/roster_category.dart';
import '../models/roster_rules.dart';
import 'career_phase.dart';
import 'contract_extension_service.dart';
import 'free_agent_market_value_service.dart';
import 'gm_career.dart';
import 'player_release_service.dart';

/// Diagnostic summary of one AI contract-management checkpoint execution.
final class AiContractManagementResult {
  const AiContractManagementResult({
    required this.career,
    required this.checkpointProcessed,
    this.checkpoint,
    this.franchisesEvaluated = 0,
    this.extensionCandidatesEvaluated = 0,
    this.extensionSubmissions = 0,
    this.extensionsAccepted = 0,
    this.extensionsRejected = 0,
    this.releasesAccepted = 0,
    this.zeroTransactionFranchises = 0,
  });

  final GmCareer career;
  final bool checkpointProcessed;
  final AiContractCheckpoint? checkpoint;
  final int franchisesEvaluated;
  final int extensionCandidatesEvaluated;
  final int extensionSubmissions;
  final int extensionsAccepted;
  final int extensionsRejected;
  final int releasesAccepted;
  final int zeroTransactionFranchises;
}

/// Deterministic autonomous AI contract extension and release coordinator (T03).
abstract final class AiContractManagementService {
  static const int maxExtensionsPerCheckpoint = 2;
  static const int maxReleasesPerCheckpoint = 1;
  static const int maxExtensionsPerSeason = 4;
  static const int maxReleasesPerSeason = 2;
  static const List<int> regularSeasonCheckpointRounds = [30, 50];

  static const ContractExtensionService _extensionService =
      ContractExtensionService();
  static const PlayerReleaseService _releaseService = PlayerReleaseService();
  static const FreeAgentMarketValueService _marketService =
      FreeAgentMarketValueService();

  /// Executes the opening-offseason AI contract checkpoint once per season.
  static AiContractManagementResult processOpeningOffseasonCheckpoint(
    GmCareer career,
  ) {
    if (career.phase != CareerPhase.openingOffseason) {
      return AiContractManagementResult(
        career: career,
        checkpointProcessed: false,
      );
    }
    return _processCheckpoint(
      career: career,
      kind: AiContractCheckpointKind.openingOffseason,
    );
  }

  /// Executes Round 30 / Round 50 AI contract checkpoints once per season.
  static AiContractManagementResult processRegularSeasonCheckpoint(
    GmCareer career,
  ) {
    if (career.phase != CareerPhase.regularSeason) {
      return AiContractManagementResult(
        career: career,
        checkpointProcessed: false,
      );
    }
    final completedRounds = career.regularSeasonState?.completedRounds ?? 0;
    final AiContractCheckpointKind? kind;
    if (completedRounds == 30) {
      kind = AiContractCheckpointKind.round30;
    } else if (completedRounds == 50) {
      kind = AiContractCheckpointKind.round50;
    } else {
      kind = null;
    }
    if (kind == null) {
      return AiContractManagementResult(
        career: career,
        checkpointProcessed: false,
      );
    }
    return _processCheckpoint(career: career, kind: kind);
  }

  static AiContractManagementResult _processCheckpoint({
    required GmCareer career,
    required AiContractCheckpointKind kind,
  }) {
    final key = '${career.currentYear}:${kind.jsonValue}';
    if (career.aiContractCheckpoints.any((c) => c.key == key)) {
      return AiContractManagementResult(
        career: career,
        checkpointProcessed: false,
      );
    }

    var working = career;
    var franchisesEvaluated = 0;
    var candidatesEvaluated = 0;
    var extensionSubmissions = 0;
    var extensionsAccepted = 0;
    var extensionsRejected = 0;
    var releasesAccepted = 0;
    var zeroTransactionFranchises = 0;

    final aiTeamIds = [
      for (final team in working.league.teams)
        if (team.id != working.userFranchiseId) team.id,
    ]..sort((a, b) => a.value.compareTo(b.value));

    for (final teamId in aiTeamIds) {
      franchisesEvaluated++;
      var teamExtsAccepted = 0;
      var teamRelsAccepted = 0;

      // 1. Evaluate extensions (highest OVR first, deterministic playerId tie-break).
      final extRes = _evaluateTeamExtensions(
        career: working,
        teamId: teamId,
        kind: kind,
      );
      working = extRes.career;
      candidatesEvaluated += extRes.candidatesEvaluated;
      extensionSubmissions += extRes.submissions;
      extensionsAccepted += extRes.accepted;
      extensionsRejected += extRes.rejected;
      teamExtsAccepted = extRes.accepted;

      // 2. Evaluate conservative releases (slot relief or unguaranteed savings).
      final relRes = _evaluateTeamReleases(
        career: working,
        teamId: teamId,
        kind: kind,
      );
      working = relRes.career;
      releasesAccepted += relRes.accepted;
      teamRelsAccepted = relRes.accepted;

      if (teamExtsAccepted == 0 && teamRelsAccepted == 0) {
        zeroTransactionFranchises++;
      }
    }

    final checkpoint = AiContractCheckpoint(
      seasonYear: working.currentYear,
      kind: kind,
      disposition: AiContractCheckpointDisposition.completed,
      extensionsAccepted: extensionsAccepted,
      releasesAccepted: releasesAccepted,
    );
    working = working.copyWith(
      aiContractCheckpoints: [...working.aiContractCheckpoints, checkpoint],
    );

    return AiContractManagementResult(
      career: working,
      checkpointProcessed: true,
      checkpoint: checkpoint,
      franchisesEvaluated: franchisesEvaluated,
      extensionCandidatesEvaluated: candidatesEvaluated,
      extensionSubmissions: extensionSubmissions,
      extensionsAccepted: extensionsAccepted,
      extensionsRejected: extensionsRejected,
      releasesAccepted: releasesAccepted,
      zeroTransactionFranchises: zeroTransactionFranchises,
    );
  }

  static ({
    GmCareer career,
    int candidatesEvaluated,
    int submissions,
    int accepted,
    int rejected,
  })
  _evaluateTeamExtensions({
    required GmCareer career,
    required TeamId teamId,
    required AiContractCheckpointKind kind,
  }) {
    var working = career;
    final usedSeasonExts = working.extensionOfferLedger.attempts
        .where(
          (a) =>
              a.seasonYear == working.currentYear &&
              a.offeringTeamId == teamId &&
              a.outcome == ExtensionAttemptOutcome.accepted,
        )
        .length;
    var remainingSeason = maxExtensionsPerSeason - usedSeasonExts;
    var remainingCheckpoint = maxExtensionsPerCheckpoint;
    if (remainingSeason <= 0 || remainingCheckpoint <= 0) {
      return (
        career: working,
        candidatesEvaluated: 0,
        submissions: 0,
        accepted: 0,
        rejected: 0,
      );
    }

    final team = working.league.teams.firstWhere((t) => t.id == teamId);
    final candidates = [...team.players]
      ..sort((a, b) {
        final byOvr = b.attributes.overallRating.compareTo(
          a.attributes.overallRating,
        );
        if (byOvr != 0) return byOvr;
        return a.id.value.compareTo(b.id.value);
      });

    var evaluated = 0;
    var submissions = 0;
    var accepted = 0;
    var rejected = 0;

    for (final player in candidates) {
      if (remainingCheckpoint <= 0 || remainingSeason <= 0) break;
      final contract = working.finances.contractForPlayer(player.id);
      if (contract == null || contract.teamId != teamId) continue;
      if (contract.startYear + contract.durationYears - 1 !=
          working.currentYear) {
        continue;
      }
      if (working.finances.futureExtensionForPlayer(
            player.id,
            working.currentYear,
          ) !=
          null) {
        continue;
      }
      if (working.extensionOfferLedger.remainingAttempts(
            player.id,
            working.currentYear,
          ) <=
          0) {
        continue;
      }

      final profile = working.careerProfiles.forPlayer(player.id);
      if (profile == null) continue;
      final ovr = player.attributes.overallRating;

      // Meaningful retention value filter: do not extend low-impact fillers.
      final worthwhile = contract.category == RosterCategory.twoWay
          ? (ovr >= 56 && profile.age <= 25)
          : (ovr >= 64 || (profile.age <= 24 && ovr >= 58));
      if (!worthwhile) continue;

      evaluated++;
      final view = PublicFreeAgentView(
        id: player.id,
        firstName: player.firstName,
        lastName: player.lastName,
        position: player.position,
        age: profile.age,
        attributes: player.attributes,
        overallRating: ovr,
      );
      final proposals = _buildExtensionProposals(
        category: contract.category,
        view: view,
      );

      for (final proposal in proposals) {
        final alreadyTriedIdentical = working.extensionOfferLedger.attempts.any(
          (a) =>
              a.seasonYear == working.currentYear &&
              a.playerId == player.id &&
              a.offeringTeamId == teamId &&
              a.additionalYears == proposal.years &&
              a.firstYearSalary == proposal.salary,
        );
        if (alreadyTriedIdentical) continue;

        final preview = _extensionService.prepareOffer(
          career: working,
          teamId: teamId,
          playerId: player.id,
          additionalYears: proposal.years,
          firstYearSalary: proposal.salary,
        );
        if (!preview.isEligible || !preview.isFinanciallyLegal) {
          continue;
        }

        final attemptNum =
            ExtensionOfferLedger.maxAttemptsPerPlayerPerSeason -
            working.extensionOfferLedger.remainingAttempts(
              player.id,
              working.currentYear,
            ) +
            1;
        final res = _extensionService.submitOffer(
          career: working,
          teamId: teamId,
          playerId: player.id,
          additionalYears: proposal.years,
          firstYearSalary: proposal.salary,
          expectedActiveContractId: contract.id,
          submissionId:
              'ai-ext-${working.currentYear}-${kind.jsonValue}-${teamId.value}-${player.id.value}-$attemptNum',
        );
        submissions++;
        working = res.career;
        if (res.outcome == ExtensionSubmissionOutcome.accepted) {
          accepted++;
          remainingCheckpoint--;
          remainingSeason--;
          break;
        } else if (res.outcome == ExtensionSubmissionOutcome.rejectedByPlayer) {
          rejected++;
          break;
        }
      }
    }

    return (
      career: working,
      candidatesEvaluated: evaluated,
      submissions: submissions,
      accepted: accepted,
      rejected: rejected,
    );
  }

  static List<({int years, int salary})> _buildExtensionProposals({
    required RosterCategory category,
    required PublicFreeAgentView view,
  }) {
    if (category == RosterCategory.twoWay) {
      final years = view.age <= 22 ? 2 : 1;
      return [(years: years, salary: FinancialRules.twoWaySalary)];
    }
    final valuation = _marketService.estimate(view);
    final preferred = valuation.preferredDurationYears;
    final list = <({int years, int salary})>[
      (years: preferred, salary: valuation.estimatedAnnualSalary),
    ];
    if (valuation.acceptableMinimum >= FinancialRules.minimumSalary &&
        valuation.acceptableMinimum < valuation.estimatedAnnualSalary) {
      list.add((years: preferred, salary: valuation.acceptableMinimum));
    }
    return list;
  }

  static ({GmCareer career, int accepted}) _evaluateTeamReleases({
    required GmCareer career,
    required TeamId teamId,
    required AiContractCheckpointKind kind,
  }) {
    var working = career;
    final usedSeasonRels = working.releaseLedger.records
        .where((r) => r.seasonYear == working.currentYear && r.teamId == teamId)
        .length;
    if (usedSeasonRels >= maxReleasesPerSeason ||
        maxReleasesPerCheckpoint <= 0) {
      return (career: working, accepted: 0);
    }

    final team = working.league.teams.firstWhere((t) => t.id == teamId);
    final posCounts = <Position, int>{};
    for (final p in team.roster.standardPlayers) {
      posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
    }

    final candidates = <_ReleaseCandidate>[];
    for (final player in team.players) {
      final contract = working.finances.contractForPlayer(player.id);
      if (contract == null || contract.teamId != teamId) continue;
      final ovr = player.attributes.overallRating;

      final bool hasConcreteBenefit;
      if (contract.category == RosterCategory.standard) {
        final atFullCap =
            team.roster.standardCount >= RosterRules.maxRegularSeasonStandard;
        final isOffseasonSurplus =
            working.phase == CareerPhase.openingOffseason &&
            team.roster.standardCount > RosterRules.minRegularSeasonStandard &&
            ovr <= 56 &&
            (posCounts[player.position] ?? 0) >= 2;
        final isRegularSeasonSurplus =
            working.phase == CareerPhase.regularSeason &&
            atFullCap &&
            ovr <= 58 &&
            (posCounts[player.position] ?? 0) >= 2;
        hasConcreteBenefit = isOffseasonSurplus || isRegularSeasonSurplus;
      } else {
        final atTwoWayCap =
            team.roster.twoWayCount >= RosterRules.maxRegularSeasonTwoWay;
        final schedule = working.finances.schedules[contract.id];
        final isUnguaranteedOffseasonSavings =
            working.phase == CareerPhase.openingOffseason &&
            schedule != null &&
            schedule.guaranteedYears == 0 &&
            ovr <= 54;
        hasConcreteBenefit =
            (atTwoWayCap && ovr <= 55) || isUnguaranteedOffseasonSavings;
      }
      if (!hasConcreteBenefit) continue;

      final preview = _releaseService.prepareRelease(
        career: working,
        teamId: teamId,
        playerId: player.id,
      );
      if (!preview.isEligible) continue;

      final futureCost = preview.retainedFutureGuaranteedByYear.values.fold(
        0,
        (a, b) => a + b,
      );
      candidates.add(
        _ReleaseCandidate(
          player: player,
          contractId: contract.id,
          futureExtensionId: preview.futureExtensionContractId,
          ovr: ovr,
          futureCost: futureCost,
        ),
      );
    }

    if (candidates.isEmpty) {
      return (career: working, accepted: 0);
    }

    candidates.sort((a, b) {
      final byOvr = a.ovr.compareTo(b.ovr);
      if (byOvr != 0) return byOvr;
      final byCost = a.futureCost.compareTo(b.futureCost);
      if (byCost != 0) return byCost;
      return a.player.id.value.compareTo(b.player.id.value);
    });

    final chosen = candidates.first;
    final res = _releaseService.submitRelease(
      career: working,
      teamId: teamId,
      playerId: chosen.player.id,
      expectedActiveContractId: chosen.contractId,
      expectedFutureExtensionContractId: chosen.futureExtensionId,
      submissionId:
          'ai-rel-${working.currentYear}-${kind.jsonValue}-${teamId.value}-${chosen.player.id.value}',
    );
    if (res.outcome == PlayerReleaseOutcome.accepted) {
      return (career: res.career, accepted: 1);
    }
    return (career: working, accepted: 0);
  }
}

final class _ReleaseCandidate {
  const _ReleaseCandidate({
    required this.player,
    required this.contractId,
    required this.futureExtensionId,
    required this.ovr,
    required this.futureCost,
  });

  final Player player;
  final String contractId;
  final String? futureExtensionId;
  final int ovr;
  final int futureCost;
}
