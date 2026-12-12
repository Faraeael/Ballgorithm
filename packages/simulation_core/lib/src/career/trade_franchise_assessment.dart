import '../models/ids.dart';
import '../models/draft_rights.dart';
import '../models/player.dart';
import '../models/position.dart';
import '../models/team.dart';
import '../season/season_standing.dart';
import 'season_history_record.dart';
import 'career_rotation_service.dart';
import 'gm_career.dart';
import '../finance/financial_rules.dart';
import 'regular_season_game_adapter.dart';
import 'trade_record.dart';
import 'trade_window.dart';
import 'trade_service.dart';
import 'trade_valuation.dart';

/// A read-only, deterministic snapshot used to prioritize later trade search.
final class TradeFranchiseAssessment {
  const TradeFranchiseAssessment({
    required this.teamId,
    required this.strategy,
    required this.projectedRank,
    required this.rosterOverall,
    required this.starterOverall,
    required this.positionDepth,
    required this.positionQuality,
    required this.rotationOverall,
    required this.rotationAvailable,
    required this.players,
    required this.financialYears,
    required this.draftAssets,
    required this.currentRecord,
    required this.previousRecord,
    required this.stepienStatus,
    required this.objectives,
    required this.tradeWindow,
    required this.draftRights,
  });

  final TeamId teamId;
  final FranchiseTradeStrategy strategy;
  final int projectedRank;
  final int rosterOverall;
  final int starterOverall;
  final Map<Position, int> positionDepth;
  final bool rotationAvailable;
  final int rotationOverall;
  final Map<Position, TradePositionQualityAssessment> positionQuality;
  final List<TradePlayerAssessment> players;
  final List<TradeFinancialYearAssessment> financialYears;
  final List<TradeDraftAssetAssessment> draftAssets;
  final List<TradeDraftRightsAssessment> draftRights;
  final SeasonStanding? currentRecord;
  final SeasonStandingSummary? previousRecord;
  final ({
    List<int> horizonYears,
    bool isCompliant,
    Map<int, int> round1CountsByYear,
    List<({int firstYear, int secondYear})> violatingPairs,
  })
  stepienStatus;
  final TradeWindowStatus tradeWindow;
  final List<TradeManagementObjective> objectives;

  Map<String, Object?> toJson() => {
    'teamId': teamId.value,
    'strategy': strategy.name,
    'projectedRank': projectedRank,
    'rosterOverall': rosterOverall,
    'starterOverall': starterOverall,
    'positionDepth': {
      for (final position in Position.values)
        position.shortName: positionDepth[position] ?? 0,
    },
    'positionQuality': {
      for (final position in Position.values)
        position.shortName: positionQuality[position]!.toJson(),
    },
    'rotationAvailable': rotationAvailable,
    'rotationOverall': rotationOverall,
    'players': players.map((player) => player.toJson()).toList(),
    'financialYears': financialYears.map((year) => year.toJson()).toList(),
    'draftAssets': draftAssets.map((asset) => asset.toJson()).toList(),
    'currentRecord': currentRecord?.toJson(),
    'previousRecord': previousRecord?.toJson(),
    'stepienStatus': {
      'horizonYears': stepienStatus.horizonYears,
      'round1CountsByYear': {
        for (final entry in stepienStatus.round1CountsByYear.entries)
          entry.key.toString(): entry.value,
      },
      'violatingPairs': [
        for (final pair in stepienStatus.violatingPairs)
          {'firstYear': pair.firstYear, 'secondYear': pair.secondYear},
      ],
    },
    'draftRights': draftRights.map((rights) => rights.toJson()).toList(),
    'tradeWindow': {
      'isOpen': tradeWindow.isOpen,
      'reason': tradeWindow.reason?.name,
      'completedRounds': tradeWindow.completedRounds,
      'roundsRemaining': tradeWindow.roundsRemaining,
    },
  };
}

final class TradePlayerAssessment {
  const TradePlayerAssessment({
    required this.playerId,
    required this.position,
    required this.age,
    required this.starterSlot,
    required this.overall,
    required this.salary,
    required this.contractYearsRemaining,
    required this.starter,
    required this.rotationContributor,
    required this.youngProductive,
    required this.veteran,
    required this.positionalSurplus,
    required this.significantCommitment,
    required this.individualEligibility,
    required this.assetScreenEligible,
    required this.alreadyTransferredThisSeason,
  });

  final PlayerId playerId;
  final Position position;
  final Position? starterSlot;
  final int overall;
  final int? age;
  final int? salary;
  final int? contractYearsRemaining;
  final bool starter;
  final bool rotationContributor;
  final bool youngProductive;
  final bool veteran;
  final bool positionalSurplus;
  final bool significantCommitment;
  final PlayerTradeRejection? individualEligibility;
  final bool assetScreenEligible;
  final bool alreadyTransferredThisSeason;

  Map<String, Object?> toJson() => {
    'playerId': playerId.value,
    'position': position.shortName,
    'starterSlot': starterSlot?.shortName,
    'overall': overall,
    'salary': salary,
    'contractYearsRemaining': contractYearsRemaining,
    'starter': starter,
    'rotationContributor': rotationContributor,
    'youngProductive': youngProductive,
    'veteran': veteran,
    'positionalSurplus': positionalSurplus,
    'significantCommitment': significantCommitment,
    'individualEligibility': individualEligibility?.name,
    'assetScreenEligible': assetScreenEligible,
    'alreadyTransferredThisSeason': alreadyTransferredThisSeason,
  };
}

final class TradeFinancialYearAssessment {
  const TradeFinancialYearAssessment({
    required this.year,
    required this.capPayroll,
    required this.cashPayroll,
    required this.guaranteedLiability,
    required this.projectedEndCash,
    required this.debt,
    required this.nominalCapDifference,
  });

  final int year;
  final int capPayroll;
  final int cashPayroll;
  final int guaranteedLiability;
  final int projectedEndCash;
  final int debt;

  final int nominalCapDifference;
  Map<String, Object?> toJson() => {
    'year': year,
    'capPayroll': capPayroll,
    'cashPayroll': cashPayroll,
    'guaranteedLiability': guaranteedLiability,
    'projectedEndCash': projectedEndCash,
    'debt': debt,
    'nominalCapDifference': nominalCapDifference,
  };
}

final class TradePositionQualityAssessment {
  const TradePositionQualityAssessment({
    required this.naturalDepth,
    required this.startingPlayerId,
    required this.startingOverall,
    required this.bestNaturalOverall,
    required this.leagueMedianOverall,
    required this.rotationOverall,
  });

  final int naturalDepth;
  final PlayerId? startingPlayerId;
  final int? startingOverall;
  final int? bestNaturalOverall;
  final int? leagueMedianOverall;
  final int? rotationOverall;

  bool get missingCoverage => naturalDepth == 0;
  bool get limitedCoverage => naturalDepth == 1;
  bool get startingQualityBelowLeague =>
      startingOverall != null &&
      leagueMedianOverall != null &&
      startingOverall! <= leagueMedianOverall! - 5;

  Map<String, Object?> toJson() => {
    'naturalDepth': naturalDepth,
    'startingPlayerId': startingPlayerId?.value,
    'startingOverall': startingOverall,
    'bestNaturalOverall': bestNaturalOverall,
    'leagueMedianOverall': leagueMedianOverall,
    'rotationOverall': rotationOverall,
    'missingCoverage': missingCoverage,
    'limitedCoverage': limitedCoverage,
    'startingQualityBelowLeague': startingQualityBelowLeague,
  };
}

final class TradeDraftAssetAssessment {
  const TradeDraftAssetAssessment({
    required this.logicalId,
    required this.draftYear,
    required this.round,
    required this.originalOwner,
    required this.currentOwner,
    required this.materializedOverallPick,
    required this.qualityBand,
    required this.acquired,
    required this.assetScreenEligible,
    required this.alreadyTransferredThisSeason,
  });

  final String logicalId;
  final int draftYear;
  final int round;
  final TeamId originalOwner;
  final TeamId currentOwner;
  final int? materializedOverallPick;
  final TradePickQualityBand? qualityBand;
  final bool assetScreenEligible;
  final bool alreadyTransferredThisSeason;
  final bool acquired;

  Map<String, Object?> toJson() => {
    'logicalId': logicalId,
    'draftYear': draftYear,
    'round': round,
    'originalOwner': originalOwner.value,
    'currentOwner': currentOwner.value,
    'materializedOverallPick': materializedOverallPick,
    'qualityBand': qualityBand?.name,
    'acquired': acquired,
    'assetScreenEligible': assetScreenEligible,
    'alreadyTransferredThisSeason': alreadyTransferredThisSeason,
  };
}

final class TradeDraftRightsAssessment {
  const TradeDraftRightsAssessment({
    required this.prospectId,
    required this.draftYear,
    required this.overallPick,
    required this.currentOwner,
  });

  final PlayerId prospectId;
  final int draftYear;
  final int overallPick;
  final TeamId currentOwner;

  Map<String, Object?> toJson() => {
    'prospectId': prospectId.value,
    'draftYear': draftYear,
    'overallPick': overallPick,
    'currentOwner': currentOwner.value,
  };
}

enum TradeManagementObjective {
  improveStartingLineup,
  improvePositionalCoverage,
  improveRotation,
  acquireYoungProduction,
  improveContractEfficiency,
  acquireFirstRoundCapital,
  preserveFutureFlexibility,
  considerVeteranDeparture,
  protectPlayableRosterDepth,
}

/// Builds stable public-state assessments; never creates proposals or mutates career.
abstract final class TradeFranchiseAssessmentService {
  static List<TradeFranchiseAssessment> assessLeague(
    GmCareer career, {
    TradeEvaluationContext? context,
  }) {
    context?.assertValidFor(career);
    final teams = career.league.teams.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    final projections =
        context?.rankSnapshot ?? TradeValuationService.projectTeamRanks(career);
    final strategies =
        context?.strategiesByTeam ??
        TradeValuationService.strategyV2ForTeams(
          career,
          rankSnapshot: projections,
        );
    final leaguePositionMedians = _leaguePositionMedians(career);
    final leagueAgeMedian = _leagueAgeMedian(career);
    final assessments = <TradeFranchiseAssessment>[];
    for (final team in teams) {
      if (team.id == career.userFranchiseId) continue;
      assessments.add(
        _assess(
          career,
          team,
          projections.ranks,
          strategies[team.id]!,
          leaguePositionMedians,
          leagueAgeMedian,
        ),
      );
    }
    return List.unmodifiable(assessments);
  }

  static TradeFranchiseAssessment assessTeam(GmCareer career, TeamId teamId) {
    if (teamId == career.userFranchiseId) {
      throw ArgumentError.value(
        teamId.value,
        'teamId',
        'Human franchise excluded',
      );
    }
    final team = career.league.teams.firstWhere((team) => team.id == teamId);
    final projections = TradeValuationService.projectTeamRanks(career);
    final strategies = TradeValuationService.strategyV2ForTeams(
      career,
      rankSnapshot: projections,
    );
    return _assess(
      career,
      team,
      projections.ranks,
      strategies[teamId]!,
      _leaguePositionMedians(career),
      _leagueAgeMedian(career),
    );
  }

  /// Builds presentation and roster-fit evidence for an incoming-offer
  /// recipient. This estimate never authorizes or rejects human acceptance.
  static TradeFranchiseAssessment assessIncomingRecipient(
    GmCareer career,
    TradeEvaluationContext context,
  ) {
    context.assertValidFor(career);
    final team = career.league.teams.firstWhere(
      (team) => team.id == career.userFranchiseId,
    );
    final projections = context.rankSnapshot;
    final strategy = context.strategiesByTeam[team.id]!;
    return _assess(
      career,
      team,
      projections.ranks,
      strategy,
      _leaguePositionMedians(career),
      _leagueAgeMedian(career),
    );
  }

  static TradeFranchiseAssessment _assess(
    GmCareer career,
    Team team,
    Map<String, int> projectedRanks,
    FranchiseTradeStrategy strategy,
    Map<Position, int?> leaguePositionMedians,
    int? leagueAgeMedian,
  ) {
    final standardTeam = RegularSeasonGameAdapter.standardTeamFor(team);
    final tradeWindow = CareerTradeWindowPolicy.evaluate(career);
    final hasPositionCoverage = Position.values.every(
      (position) =>
          standardTeam.players.any((player) => player.position == position),
    );
    final decision = hasPositionCoverage
        ? CareerRotationService.autoDecisionFor(career, standardTeam)
        : null;
    final starterIds = decision == null
        ? <PlayerId>{}
        : {for (final slot in decision.lineup.slots) slot.playerId};
    final starterSlotById = decision == null
        ? <PlayerId, Position>{}
        : {for (final slot in decision.lineup.slots) slot.playerId: slot.slot};
    final seconds = decision?.plan.targetSeconds ?? const <PlayerId, int>{};
    final alreadyMovedPicks = {
      for (final record in career.tradeHistory)
        if (record.seasonYear == career.currentYear)
          for (final asset in record.assets)
            if (asset.logicalPickId != null) asset.logicalPickId!,
    };
    final alreadyMovedPlayers = {
      for (final record in career.tradeHistory)
        if (record.seasonYear == career.currentYear)
          for (final asset in record.assets)
            if (asset.kind == TradeAssetKind.player) asset.canonicalKey,
    };
    final roster = team.roster.standardPlayers.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    final averageOverall = roster.isEmpty
        ? 0
        : roster.fold<int>(
                0,
                (sum, player) => sum + player.attributes.overallRating,
              ) ~/
              roster.length;
    final counts = {
      for (final position in Position.values)
        position: roster.where((player) => player.position == position).length,
    };
    final rotationSeconds = seconds.values.fold<int>(0, (a, b) => a + b);
    final rotationOverall = rotationSeconds == 0
        ? 0
        : roster.fold<int>(
                0,
                (sum, player) =>
                    sum +
                    player.attributes.overallRating * (seconds[player.id] ?? 0),
              ) ~/
              rotationSeconds;
    final startingPlayerByPosition = decision == null
        ? <Position, PlayerId>{}
        : {for (final slot in decision.lineup.slots) slot.slot: slot.playerId};
    final positionQuality = {
      for (final position in Position.values)
        position: _positionQuality(
          position: position,
          roster: roster,
          startingPlayerId: startingPlayerByPosition[position],
          seconds: seconds,
          leagueMedian: leaguePositionMedians[position],
        ),
    };
    final commitments = <PlayerId, int>{};
    final remainingYears = <PlayerId, int>{};
    final salaries = <int>[];
    for (final player in roster) {
      final contract = career.finances.contractForPlayer(player.id);
      if (contract == null) continue;
      final schedule = career.finances.scheduleFor(contract.id);
      if (schedule == null) continue;
      final salary = schedule.salaryForYear(career.currentYear);
      if (salary != null) salaries.add(salary);
      commitments[player.id] = salary ?? 0;
      remainingYears[player.id] =
          contract.startYear + contract.durationYears - career.currentYear;
    }
    salaries.sort();
    final significantSalary = salaries.length < 3
        ? null
        : salaries[salaries.length - 3];
    final players = <TradePlayerAssessment>[];
    for (final player in roster) {
      final profile = career.careerProfiles.forPlayer(player.id);
      final contract = career.finances.contractForPlayer(player.id);
      final age = profile?.age;
      final salary = commitments[player.id];
      final eligible = PlayerTradeService.playerAssetEligibility(
        career,
        fromTeamId: team.id,
        playerId: player.id,
        expectedContractId: contract?.id,
      );
      players.add(
        TradePlayerAssessment(
          playerId: player.id,
          position: player.position,
          starterSlot: starterSlotById[player.id],
          overall: player.attributes.overallRating,
          age: age,
          salary: salary,
          contractYearsRemaining: remainingYears[player.id],
          starter: starterIds.contains(player.id),
          rotationContributor: (seconds[player.id] ?? 0) > 0,
          youngProductive:
              age != null &&
              leagueAgeMedian != null &&
              age < leagueAgeMedian &&
              player.attributes.overallRating >= averageOverall,
          veteran:
              age != null && leagueAgeMedian != null && age > leagueAgeMedian,
          positionalSurplus:
              counts[player.position]! >= 4 &&
              !starterIds.contains(player.id) &&
              (seconds[player.id] ?? 0) == 0 &&
              !(age != null &&
                  leagueAgeMedian != null &&
                  age < leagueAgeMedian &&
                  player.attributes.overallRating >= averageOverall),
          significantCommitment:
              salary != null &&
              significantSalary != null &&
              salary >= significantSalary,
          individualEligibility: eligible,
          assetScreenEligible:
              eligible == null &&
              tradeWindow.isOpen &&
              !alreadyMovedPlayers.contains('player:${player.id.value}'),
          alreadyTransferredThisSeason: alreadyMovedPlayers.contains(
            'player:${player.id.value}',
          ),
        ),
      );
    }
    final financialYears = [
      for (var offset = 0; offset < 5; offset++)
        _financialYear(career, team.id, career.currentYear + offset),
    ];
    final picks = <TradeDraftAssetAssessment>[];
    final ownedIds = <String>{};
    for (final pick in career.futureDraftPicks.picks) {
      if (pick.currentOwnerTeamId != team.id &&
          pick.originalOwnerTeamId != team.id) {
        continue;
      }
      ownedIds.add(pick.logicalId);
      final rank = projectedRanks[pick.originalOwnerTeamId.value]!;
      picks.add(
        TradeDraftAssetAssessment(
          logicalId: pick.logicalId,
          draftYear: pick.draftYear,
          round: pick.round,
          originalOwner: pick.originalOwnerTeamId,
          currentOwner: pick.currentOwnerTeamId,
          assetScreenEligible:
              tradeWindow.isOpen &&
              pick.currentOwnerTeamId == team.id &&
              !alreadyMovedPicks.contains(pick.logicalId),
          alreadyTransferredThisSeason: alreadyMovedPicks.contains(
            pick.logicalId,
          ),
          materializedOverallPick: null,
          qualityBand: TradeValuationService.qualityBandForFuturePick(
            round: pick.round,
            projectedRank: rank,
          ),
          acquired:
              pick.currentOwnerTeamId == team.id &&
              pick.originalOwnerTeamId != team.id,
        ),
      );
    }
    if (career.draftExecutionState.isNotStarted) {
      for (final pick in career.draftOrder.picks) {
        if (pick.currentOwnerTeamId != team.id &&
            pick.originalOwnerTeamId != team.id) {
          continue;
        }
        final id =
            'logicalPick:${career.currentYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
        if (!ownedIds.add(id)) continue;
        picks.add(
          TradeDraftAssetAssessment(
            logicalId: id,
            draftYear: career.currentYear,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            currentOwner: pick.currentOwnerTeamId,
            materializedOverallPick: pick.overallPick,
            qualityBand: null,
            acquired:
                pick.currentOwnerTeamId == team.id &&
                pick.originalOwnerTeamId != team.id,
            assetScreenEligible:
                tradeWindow.isOpen &&
                pick.currentOwnerTeamId == team.id &&
                !alreadyMovedPicks.contains(id),
            alreadyTransferredThisSeason: alreadyMovedPicks.contains(id),
          ),
        );
      }
    }
    picks.sort((a, b) {
      final year = a.draftYear.compareTo(b.draftYear);
      if (year != 0) return year;
      final round = a.round.compareTo(b.round);
      return round != 0 ? round : a.logicalId.compareTo(b.logicalId);
    });
    final rightsByProspectId = <String, DraftRights>{
      for (final rights in career.unsignedDraftRights)
        rights.prospectId.value: rights,
      for (final rights in career.careerDraftRights.values)
        rights.prospectId.value: rights,
    };
    final draftRights =
        rightsByProspectId.values
            .where((rights) => rights.owningTeamId == team.id)
            .toList()
          ..sort((a, b) {
            final year = a.seasonYear.compareTo(b.seasonYear);
            if (year != 0) return year;
            final pick = a.overallPick.compareTo(b.overallPick);
            return pick != 0
                ? pick
                : a.prospectId.value.compareTo(b.prospectId.value);
          });
    final current = career.regularSeasonState?.standings.table[team.id.value];
    final previous = career.seasonHistory.isEmpty
        ? null
        : career.seasonHistory.last.regularSeasonStandings
              .where((standing) => standing.teamId == team.id)
              .firstOrNull;
    final objectives = _objectives(
      teamId: team.id,
      strategy: strategy,
      roster: roster,
      counts: counts,
      positionQuality: positionQuality,
      rotationAvailable: decision != null,
      starterOverall: _starterOverall(roster, starterIds),
      rotationOverall: rotationOverall,
      averageOverall: averageOverall,
      picks: picks,
      finances: financialYears.first,
      players: players,
      currentYear: career.currentYear,
    );
    return TradeFranchiseAssessment(
      teamId: team.id,
      strategy: strategy,
      projectedRank: projectedRanks[team.id.value]!,
      rosterOverall: averageOverall,
      starterOverall: _starterOverall(roster, starterIds),
      positionDepth: Map.unmodifiable(counts),
      positionQuality: Map.unmodifiable(positionQuality),
      rotationAvailable: decision != null,
      rotationOverall: rotationOverall,
      players: List.unmodifiable(players),
      financialYears: List.unmodifiable(financialYears),
      draftAssets: List.unmodifiable(picks),
      draftRights: List.unmodifiable([
        for (final rights in draftRights)
          TradeDraftRightsAssessment(
            prospectId: rights.prospectId,
            draftYear: rights.seasonYear,
            overallPick: rights.overallPick,
            currentOwner: rights.owningTeamId,
          ),
      ]),
      currentRecord: current,
      previousRecord: previous,
      stepienStatus: PlayerTradeService.evaluateStepienStatus(
        career: career,
        teamId: team.id,
      ),
      tradeWindow: tradeWindow,
      objectives: List.unmodifiable(objectives),
    );
  }

  static TradeFinancialYearAssessment _financialYear(
    GmCareer career,
    TeamId id,
    int year,
  ) => TradeFinancialYearAssessment(
    year: year,
    capPayroll: career.finances.capPayrollFor(id, year),
    cashPayroll: career.finances.cashPayrollFor(id, year),
    guaranteedLiability: career.finances.guaranteedLiabilityCashFor(id, year),
    projectedEndCash: career.finances.projectedEndOfSeasonCash(id, year),
    debt: career.finances.debtFor(id),
    nominalCapDifference:
        FinancialRules.salaryCap - career.finances.capPayrollFor(id, year),
  );

  static List<TradeManagementObjective> _objectives({
    required TeamId teamId,
    required FranchiseTradeStrategy strategy,
    required List<Player> roster,
    required Map<Position, int> counts,
    required Map<Position, TradePositionQualityAssessment> positionQuality,
    required bool rotationAvailable,
    required int starterOverall,
    required int rotationOverall,
    required int averageOverall,
    required List<TradeDraftAssetAssessment> picks,
    required TradeFinancialYearAssessment finances,
    required List<TradePlayerAssessment> players,
    required int currentYear,
  }) {
    final result = <TradeManagementObjective>[];
    final weakPositions = Position.values
        .where((position) => counts[position]! <= 1)
        .toList();
    final weakStartingQuality = positionQuality.values.any(
      (quality) => quality.startingQualityBelowLeague,
    );
    final financiallyConstrained =
        finances.projectedEndCash < 0 ||
        finances.debt > 0 ||
        finances.nominalCapDifference < FinancialRules.minimumSalary;
    final hasYoungProduction = players.any((player) => player.youngProductive);
    if (strategy == FranchiseTradeStrategy.contending) {
      if (rotationAvailable &&
          (starterOverall < averageOverall || weakStartingQuality)) {
        result.add(TradeManagementObjective.improveStartingLineup);
      }
      if (weakPositions.isNotEmpty) {
        result.add(TradeManagementObjective.improvePositionalCoverage);
      }
      if (rotationAvailable && rotationOverall <= starterOverall - 5) {
        result.add(TradeManagementObjective.improveRotation);
      }
      if (financiallyConstrained) {
        result.add(TradeManagementObjective.improveContractEfficiency);
      }
    } else if (strategy == FranchiseTradeStrategy.middle) {
      if (weakPositions.isNotEmpty) {
        result.add(TradeManagementObjective.improvePositionalCoverage);
      }
      if (rotationAvailable &&
          (starterOverall < averageOverall || weakStartingQuality)) {
        result.add(TradeManagementObjective.improveStartingLineup);
      }
      if (!hasYoungProduction) {
        result.add(TradeManagementObjective.acquireYoungProduction);
      }
      if (financiallyConstrained) {
        result.add(TradeManagementObjective.improveContractEfficiency);
      }
    } else {
      if (weakPositions.isNotEmpty) {
        result.add(TradeManagementObjective.improvePositionalCoverage);
      }
      if (!hasYoungProduction) {
        result.add(TradeManagementObjective.acquireYoungProduction);
      }
      if (!picks.any(
        (pick) =>
            pick.round == 1 &&
            pick.draftYear > currentYear &&
            pick.currentOwner == teamId,
      )) {
        result.add(TradeManagementObjective.acquireFirstRoundCapital);
      }
      if (financiallyConstrained) {
        result.add(TradeManagementObjective.improveContractEfficiency);
      }
      if (financiallyConstrained &&
          players.any(
            (player) =>
                player.veteran &&
                !player.starter &&
                player.significantCommitment,
          )) {
        result.add(TradeManagementObjective.considerVeteranDeparture);
      }
      if (roster.length <= 8) {
        result.add(TradeManagementObjective.protectPlayableRosterDepth);
      }
    }
    return result;
  }

  static TradePositionQualityAssessment _positionQuality({
    required Position position,
    required List<Player> roster,
    required PlayerId? startingPlayerId,
    required Map<PlayerId, int> seconds,
    required int? leagueMedian,
  }) {
    final players =
        roster.where((player) => player.position == position).toList()
          ..sort((a, b) {
            final overall = b.attributes.overallRating.compareTo(
              a.attributes.overallRating,
            );
            return overall != 0 ? overall : a.id.value.compareTo(b.id.value);
          });
    final starter = startingPlayerId == null
        ? null
        : roster.where((player) => player.id == startingPlayerId).firstOrNull;
    var rotationSeconds = 0;
    var rotationRatingSeconds = 0;
    for (final player in players) {
      final playerSeconds = seconds[player.id] ?? 0;
      rotationSeconds += playerSeconds;
      rotationRatingSeconds += player.attributes.overallRating * playerSeconds;
    }
    return TradePositionQualityAssessment(
      naturalDepth: players.length,
      startingPlayerId: startingPlayerId,
      startingOverall: starter?.attributes.overallRating,
      bestNaturalOverall: players.firstOrNull?.attributes.overallRating,
      leagueMedianOverall: leagueMedian,
      rotationOverall: rotationSeconds == 0
          ? null
          : rotationRatingSeconds ~/ rotationSeconds,
    );
  }

  static Map<Position, int?> _leaguePositionMedians(GmCareer career) => {
    for (final position in Position.values)
      position: _median(
        [
          for (final team in career.league.teams)
            for (final player in team.roster.standardPlayers)
              if (player.position == position) player.attributes.overallRating,
        ]..sort(),
      ),
  };

  static int? _leagueAgeMedian(GmCareer career) => _median(
    [
      for (final team in career.league.teams)
        for (final player in team.roster.standardPlayers)
          if (career.careerProfiles.forPlayer(player.id) case final profile?)
            profile.age,
    ]..sort(),
  );

  static int _starterOverall(List<Player> players, Set<PlayerId> starterIds) {
    final starters = players
        .where((player) => starterIds.contains(player.id))
        .toList();
    return starters.isEmpty
        ? 0
        : starters.fold<int>(
                0,
                (sum, player) => sum + player.attributes.overallRating,
              ) ~/
              starters.length;
  }

  static int? _median(List<int> sorted) =>
      sorted.isEmpty ? null : sorted[(sorted.length - 1) ~/ 2];
}
