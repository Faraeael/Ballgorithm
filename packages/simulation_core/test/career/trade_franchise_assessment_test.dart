import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import '../support/career_season_fixtures.dart';
import 'package:simulation_core/src/career/trade_record.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

GmCareer _career({required int seed, required FranchiseSituation situation}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: situation,
      seed: seed,
    ),
  );
  return GmCareer.fromSetupResult(
    setup,
    id: 'assessment-$seed-${situation.name}',
  );
}

Team _team(GmCareer career, TeamId teamId) =>
    career.league.teams.firstWhere((team) => team.id == teamId);

GmCareer _withTeamAges(GmCareer career, TeamId teamId, int age) {
  final team = _team(career, teamId);
  final profiles = Map<String, PlayerCareerProfile>.from(
    career.careerProfiles.profiles,
  );
  for (final player in team.roster.standardPlayers) {
    final profile = profiles[player.id.value]!;
    profiles[player.id.value] = PlayerCareerProfile(
      playerId: player.id,
      age: age,
      potential: profile.potential,
      trajectory: profile.trajectory,
    );
  }
  return career.copyWith(
    careerProfiles: LeagueCareerProfiles(
      leagueSeed: career.careerProfiles.leagueSeed,
      profiles: profiles,
    ),
  );
}

GmCareer _lowerPlayerQuality(
  GmCareer career,
  TeamId teamId,
  Set<PlayerId> playerIds,
) {
  final team = _team(career, teamId);
  final players = [
    for (final player in team.roster.players)
      if (playerIds.contains(player.id))
        Player(
          id: player.id,
          firstName: player.firstName,
          lastName: player.lastName,
          position: player.position,
          attributes: PlayerAttributes.fromJson({
            for (final entry in player.attributes.asMap.entries)
              entry.key: (entry.value - 30).clamp(0, 100).toInt(),
          }),
        )
      else
        player,
  ];
  return career.withUpdatedTeam(
    team.copyWith(roster: Roster(players, categories: team.roster.categories)),
  );
}

CareerFinances _financesWithDebtAndLiabilities(
  CareerFinances finances, {
  required TeamId teamId,
  int debt = 0,
  List<GuaranteedLiability> liabilities = const [],
}) {
  final debtByTeam = Map<String, int>.from(finances.debtByTeam);
  if (debt == 0) {
    debtByTeam.remove(teamId.value);
  } else {
    debtByTeam[teamId.value] = debt;
  }
  return CareerFinances(
    contracts: finances.contracts.values,
    schedules: finances.schedules.values,
    teamFinances: [
      for (final team in finances.teamFinances.values)
        if (debt > 0 && team.teamId == teamId)
          TeamFinances(
            teamId: team.teamId,
            operatingBudget: team.operatingBudget,
            cash: 0,
            revenueBaseline: team.revenueBaseline,
            season: team.season,
            capGrandfathered: team.capGrandfathered,
            grandfatheredPayroll: team.grandfatheredPayroll,
            capException: team.capException,
          )
        else
          team,
    ],
    staffCommitments: finances.staffCommitments.values,
    facilities: finances.facilities.values,
    guaranteedLiabilities: [
      ...finances.guaranteedLiabilities.values,
      ...liabilities,
    ],
    debtByTeam: debtByTeam,
  );
}

void main() {
  group('TradeFranchiseAssessmentService', () {
    test('assesses all 29 AI teams deterministically without mutation', () {
      final career = _career(
        seed: 41021,
        situation: FranchiseSituation.contender,
      );
      final before = GmCareerCodec.encode(career);
      final first = TradeFranchiseAssessmentService.assessLeague(career);
      final second = TradeFranchiseAssessmentService.assessLeague(career);
      expect(first, hasLength(29));
      expect(first.map((a) => a.teamId).toSet(), hasLength(29));
      expect(
        first.map((a) => a.teamId),
        isNot(contains(career.userFranchiseId)),
      );
      expect(
        jsonEncode(first.map((a) => a.toJson()).toList()),
        jsonEncode(second.map((a) => a.toJson()).toList()),
      );
      expect(GmCareerCodec.encode(career), before);
      for (final assessment in first) {
        expect(
          assessment.strategy,
          TradeValuationService.strategyV2ForTeam(career, assessment.teamId),
        );
        expect(assessment.players, isNotEmpty);
        expect(assessment.financialYears, hasLength(5));
        expect(
          assessment.positionDepth.values.reduce((a, b) => a + b),
          assessment.players.length,
        );
        if (career.draftExecutionState.isNotStarted) {
          final currentPicks = assessment.draftAssets.where(
            (pick) => pick.draftYear == career.currentYear,
          );
          expect(currentPicks, isNotEmpty);
          expect(
            currentPicks.every((pick) => pick.materializedOverallPick != null),
            isTrue,
          );
        }
      }
    });

    test('supports isolated AI assessment and rejects human assessment', () {
      final career = _career(seed: 41022, situation: FranchiseSituation.playIn);
      final aiTeam = career.league.teams.firstWhere(
        (team) => team.id != career.userFranchiseId,
      );
      expect(
        TradeFranchiseAssessmentService.assessTeam(career, aiTeam.id).teamId,
        aiTeam.id,
      );
      expect(
        () => TradeFranchiseAssessmentService.assessTeam(
          career,
          career.userFranchiseId,
        ),
        throwsArgumentError,
      );
    });

    test('preserves acquired first-round pick origin and identity', () {
      final career = _career(
        seed: 41023,
        situation: FranchiseSituation.tanking,
      );
      final aiTeams = career.league.teams
          .where((team) => team.id != career.userFranchiseId)
          .toList();
      final receivingTeam = aiTeams[0].id;
      final originalOwner = career.userFranchiseId;
      final pick = career.futureDraftPicks.picks.firstWhere(
        (asset) =>
            asset.draftYear == career.currentYear + 1 &&
            asset.round == 1 &&
            asset.originalOwnerTeamId == originalOwner,
      );
      final returnPick = career.futureDraftPicks.picks.firstWhere(
        (asset) =>
            asset.draftYear == career.currentYear + 1 &&
            asset.round == 2 &&
            asset.originalOwnerTeamId == receivingTeam,
      );
      final transferredInventory = career.futureDraftPicks.transferBatch([
        (
          logicalId: pick.logicalId,
          fromTeamId: originalOwner,
          toTeamId: receivingTeam,
        ),
        (
          logicalId: returnPick.logicalId,
          fromTeamId: receivingTeam,
          toTeamId: originalOwner,
        ),
      ]);
      final receipt = TradeRecord(
        seasonYear: career.currentYear,
        sequence: 1,
        firstTeam: receivingTeam,
        secondTeam: originalOwner,
        assets: [
          TradeAssetTransfer.futurePick(
            draftYear: pick.draftYear,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            from: originalOwner,
            to: receivingTeam,
          ),
          TradeAssetTransfer.futurePick(
            draftYear: returnPick.draftYear,
            round: returnPick.round,
            originalOwner: returnPick.originalOwnerTeamId,
            from: receivingTeam,
            to: originalOwner,
          ),
        ],
        firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
      );
      final modified = career.copyWith(
        futureDraftPicks: transferredInventory,
        tradeHistory: [receipt],
      );
      final assessment = TradeFranchiseAssessmentService.assessTeam(
        modified,
        receivingTeam,
      );
      final acquired = assessment.draftAssets.singleWhere(
        (asset) => asset.logicalId == pick.logicalId,
      );
      expect(acquired.acquired, isTrue);
      expect(acquired.originalOwner, originalOwner);
      expect(acquired.currentOwner, receivingTeam);
      expect(acquired.materializedOverallPick, isNull);
      expect(acquired.alreadyTransferredThisSeason, isTrue);
      expect(acquired.assetScreenEligible, isFalse);
    });

    test('reports limited compliant future first-round capital', () {
      final career = _career(
        seed: 41021,
        situation: FranchiseSituation.tanking,
      );
      const rebuildingTeam = TeamId('team-10');
      final counterparty = career.userFranchiseId;
      final outgoingFirsts =
          career.futureDraftPicks.picks
              .where(
                (pick) =>
                    pick.round == 1 &&
                    pick.draftYear > career.currentYear &&
                    pick.currentOwnerTeamId == rebuildingTeam,
              )
              .toList()
            ..sort((a, b) => a.draftYear.compareTo(b.draftYear));
      expect(outgoingFirsts, hasLength(3));
      final transferredFirsts = [outgoingFirsts[0]];
      final returnedSeconds = [
        for (final first in transferredFirsts)
          career.futureDraftPicks.picks.firstWhere(
            (pick) =>
                pick.round == 2 &&
                pick.draftYear == first.draftYear &&
                pick.currentOwnerTeamId == counterparty,
          ),
      ];
      final inventory = career.futureDraftPicks.transferBatch([
        for (var i = 0; i < transferredFirsts.length; i++)
          (
            logicalId: transferredFirsts[i].logicalId,
            fromTeamId: rebuildingTeam,
            toTeamId: counterparty,
          ),
        for (var i = 0; i < returnedSeconds.length; i++)
          (
            logicalId: returnedSeconds[i].logicalId,
            fromTeamId: counterparty,
            toTeamId: rebuildingTeam,
          ),
      ]);
      final record = TradeRecord(
        seasonYear: career.currentYear,
        sequence: career.tradeHistory.length + 1,
        firstTeam: rebuildingTeam,
        secondTeam: counterparty,
        assets: [
          for (final pick in transferredFirsts)
            TradeAssetTransfer.futurePick(
              draftYear: pick.draftYear,
              round: pick.round,
              originalOwner: pick.originalOwnerTeamId,
              from: rebuildingTeam,
              to: counterparty,
            ),
          for (final pick in returnedSeconds)
            TradeAssetTransfer.futurePick(
              draftYear: pick.draftYear,
              round: pick.round,
              originalOwner: pick.originalOwnerTeamId,
              from: counterparty,
              to: rebuildingTeam,
            ),
        ],
        firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
      );
      final limited = career.copyWith(
        futureDraftPicks: inventory,
        tradeHistory: [...career.tradeHistory, record],
      );
      expect(
        PlayerTradeService.evaluateStepienStatus(
          career: limited,
          teamId: rebuildingTeam,
        ).isCompliant,
        isTrue,
      );
      final assessment = TradeFranchiseAssessmentService.assessTeam(
        limited,
        rebuildingTeam,
      );
      expect(
        assessment.draftAssets
            .where(
              (pick) =>
                  pick.round == 1 &&
                  pick.draftYear > limited.currentYear &&
                  pick.currentOwner == rebuildingTeam,
            )
            .length,
        2,
      );
      expect(
        assessment.draftAssets
            .where(
              (pick) => transferredFirsts.any(
                (transferred) => transferred.logicalId == pick.logicalId,
              ),
            )
            .every((pick) => pick.currentOwner == counterparty),
        isTrue,
      );
    });

    test('assesses public draft rights and Stepien state', () {
      final career = _career(
        seed: 41024,
        situation: FranchiseSituation.playoff,
      );
      final assessments = TradeFranchiseAssessmentService.assessLeague(career);
      for (final assessment in assessments) {
        expect(assessment.stepienStatus.isCompliant, isA<bool>());
        expect(
          assessment.draftRights.every(
            (rights) => rights.currentOwner == assessment.teamId,
          ),
          isTrue,
        );
        final future = assessment.draftAssets.where(
          (pick) => pick.draftYear > career.currentYear,
        );
        expect(future, isNotEmpty);
        expect(
          future.every((pick) => pick.materializedOverallPick == null),
          isTrue,
        );
        expect(
          future.every(
            (pick) => pick.logicalId.contains(pick.originalOwner.value),
          ),
          isTrue,
        );
      }
    });

    test(
      'uses actual roster, contracts, age, eligibility and public inputs only',
      () {
        final career = _career(
          seed: 41025,
          situation: FranchiseSituation.playoff,
        );
        final assessment = TradeFranchiseAssessmentService.assessLeague(
          career,
        ).first;
        expect(assessment.players.any((player) => player.age != null), isTrue);
        expect(
          assessment.players.any((player) => player.salary != null),
          isTrue,
        );
        expect(
          assessment.players.any(
            (player) => player.contractYearsRemaining != null,
          ),
          isTrue,
        );
        expect(
          assessment.players.any(
            (player) => player.individualEligibility != null,
          ),
          isFalse,
        );
        expect(
          assessment.players.any((player) => player.rotationContributor),
          isTrue,
        );
        final finances = assessment.financialYears.first;
        expect(
          finances.capPayroll,
          career.finances.capPayrollFor(assessment.teamId, career.currentYear),
        );
        expect(
          finances.guaranteedLiability,
          career.finances.guaranteedLiabilityCashFor(
            assessment.teamId,
            career.currentYear,
          ),
        );
        expect(
          assessment.players.any((player) => player.assetScreenEligible),
          isTrue,
        );
        expect(jsonEncode(assessment.toJson()), isNot(contains('potential')));
        expect(jsonEncode(assessment.toJson()), isNot(contains('trajectory')));
      },
    );

    test(
      'detects a public positional weakness without mutating the career',
      () {
        final career = _career(
          seed: 41029,
          situation: FranchiseSituation.contender,
        );
        final team = career.league.teams.firstWhere(
          (candidate) => candidate.id != career.userFranchiseId,
        );
        final depth = {
          for (final position in Position.values)
            position: team.roster.standardPlayers
                .where((player) => player.position == position)
                .length,
        };
        final weakPosition = Position.values.firstWhere(
          (position) => depth[position] == 2,
        );
        final destination = Position.values.firstWhere(
          (position) => position != weakPosition,
        );
        final moved = team.roster.standardPlayers.firstWhere(
          (player) => player.position == weakPosition,
        );
        final changedPlayers = [
          for (final player in team.roster.players)
            if (player.id == moved.id)
              Player(
                id: player.id,
                firstName: player.firstName,
                lastName: player.lastName,
                position: destination,
                attributes: player.attributes,
              )
            else
              player,
        ];
        final changedTeam = team.copyWith(
          roster: Roster(changedPlayers, categories: team.roster.categories),
        );
        final changedLeague = League.create(
          id: career.league.id,
          name: career.league.name,
          config: career.league.config,
          teams: [
            for (final existing in career.league.teams)
              existing.id == team.id ? changedTeam : existing,
          ],
        );
        final changedCareer = career.copyWith(league: changedLeague);
        final before = GmCareerCodec.encode(changedCareer);
        final assessment = TradeFranchiseAssessmentService.assessTeam(
          changedCareer,
          team.id,
        );
        expect(assessment.positionDepth[weakPosition], 1);
        expect(
          assessment.objectives,
          contains(TradeManagementObjective.improvePositionalCoverage),
        );
        expect(GmCareerCodec.encode(changedCareer), before);
      },
    );

    test('separates natural depth from starting quality', () {
      final career = _career(
        seed: 41030,
        situation: FranchiseSituation.contender,
      );
      final baseline = TradeFranchiseAssessmentService.assessLeague(career)
          .where(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.contending,
          )
          .reduce((a, b) => a.projectedRank < b.projectedRank ? a : b);
      final position = Position.pg;
      final before = baseline.positionQuality[position]!;
      expect(before.startingPlayerId, isNotNull);
      expect(before.startingQualityBelowLeague, isFalse);

      final weakened = _lowerPlayerQuality(career, baseline.teamId, {
        before.startingPlayerId!,
      });
      final after = TradeFranchiseAssessmentService.assessTeam(
        weakened,
        baseline.teamId,
      );
      final weakenedPosition = after.positionQuality[position]!;
      expect(weakenedPosition.naturalDepth, before.naturalDepth);
      expect(after.positionDepth[position], baseline.positionDepth[position]);
      expect(weakenedPosition.startingQualityBelowLeague, isTrue);
      expect(
        after.objectives,
        contains(TradeManagementObjective.improveStartingLineup),
      );
    });

    test('recognizes age without making veterans automatically expendable', () {
      final career = _career(
        seed: 41031,
        situation: FranchiseSituation.contender,
      );
      final contender = TradeFranchiseAssessmentService.assessLeague(career)
          .firstWhere(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.contending,
          );
      final agedCareer = _withTeamAges(career, contender.teamId, 36);
      final aged = TradeFranchiseAssessmentService.assessTeam(
        agedCareer,
        contender.teamId,
      );
      expect(aged.strategy, FranchiseTradeStrategy.contending);
      expect(aged.players.every((player) => player.age == 36), isTrue);
      expect(aged.players.every((player) => player.veteran), isTrue);
      expect(
        aged.players.any(
          (player) =>
              player.salary != null &&
              player.contractYearsRemaining != null &&
              player.significantCommitment,
        ),
        isTrue,
      );
      expect(
        aged.objectives,
        isNot(contains(TradeManagementObjective.considerVeteranDeparture)),
      );

      final rebuilding = TradeFranchiseAssessmentService.assessLeague(career)
          .firstWhere(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.rebuilding,
          );
      final youngCareer = _withTeamAges(career, rebuilding.teamId, 20);
      final young = TradeFranchiseAssessmentService.assessTeam(
        youngCareer,
        rebuilding.teamId,
      );
      expect(young.players.every((player) => player.age == 20), isTrue);
      expect(young.players.any((player) => player.youngProductive), isTrue);
      expect(
        young.players,
        hasLength(
          career.league.teams
              .singleWhere((team) => team.id == rebuilding.teamId)
              .roster
              .standardPlayers
              .length,
        ),
      );
      expect(
        young.players.any((player) => player.overall < young.rosterOverall),
        isTrue,
      );
      expect(jsonEncode(young.toJson()), isNot(contains('potential')));
    });

    test('strategy follows full-season performance with the same roster', () {
      final offseason = clearOffseason(
        preFreeAgencyOffseason(
          seed: 41033,
          situation: FranchiseSituation.contender,
        ),
      );
      final scheduled = scheduledSeason(offseason);
      const teamId = TeamId('team-10');
      final winning = completedRegularSeasonThrough(
        scheduled,
        completedRounds: 82,
        winnerTeamIdFor: (fixture) =>
            fixture.homeTeamId == teamId || fixture.awayTeamId == teamId
            ? teamId
            : fixture.homeTeamId,
      );
      final losing = completedRegularSeasonThrough(
        scheduled,
        completedRounds: 82,
        winnerTeamIdFor: (fixture) {
          if (fixture.homeTeamId == teamId) return fixture.awayTeamId;
          if (fixture.awayTeamId == teamId) return fixture.homeTeamId;
          return fixture.homeTeamId;
        },
      );
      final strong = TradeFranchiseAssessmentService.assessTeam(
        winning,
        teamId,
      );
      final poor = TradeFranchiseAssessmentService.assessTeam(losing, teamId);
      expect(strong.currentRecord!.wins, 82);
      expect(poor.currentRecord!.losses, 82);
      expect(strong.strategy, FranchiseTradeStrategy.contending);
      expect(poor.strategy, FranchiseTradeStrategy.rebuilding);
      expect(
        strong.players.map((player) => player.toJson()).toList(),
        poor.players.map((player) => player.toJson()).toList(),
      );
      expect(
        strong.financialYears.map((year) => year.toJson()).toList(),
        poor.financialYears.map((year) => year.toJson()).toList(),
      );
    });

    test('reports rollover debt and guaranteed liabilities', () {
      var completed = preFreeAgencyOffseason(
        seed: 41032,
        situation: FranchiseSituation.tanking,
      );
      completed = clearOffseason(completed);
      completed = completeSeason(scheduledSeason(completed));
      final career = const SeasonRolloverService()
          .prepareArchiveAndRollover(current: completed)
          .rolloverResult
          .nextCareer;
      final assessments = TradeFranchiseAssessmentService.assessLeague(career);
      expect(assessments, hasLength(29));
      expect(
        assessments.any((assessment) => !assessment.rotationAvailable),
        isTrue,
      );
      expect(
        assessments.any(
          (assessment) =>
              assessment.positionDepth.values.any((count) => count <= 1) &&
              assessment.objectives.contains(
                TradeManagementObjective.improvePositionalCoverage,
              ),
        ),
        isTrue,
      );
      expect(
        assessments.any((assessment) => assessment.draftRights.isNotEmpty),
        isTrue,
      );
      final rightsHolder = assessments.firstWhere(
        (assessment) => assessment.draftRights.isNotEmpty,
      );
      final right = rightsHolder.draftRights.first;
      expect(right.currentOwner, rightsHolder.teamId);
      expect(career.finances.contractForPlayer(right.prospectId), isNull);
      expect(
        rightsHolder.players.any(
          (player) => player.playerId == right.prospectId,
        ),
        isFalse,
      );
      final rebuilding = assessments.firstWhere(
        (assessment) =>
            assessment.strategy == FranchiseTradeStrategy.rebuilding,
      );
      final archivedStanding = career.seasonHistory.last.regularSeasonStandings
          .singleWhere((standing) => standing.teamId == rebuilding.teamId);
      expect(rebuilding.previousRecord, archivedStanding);
      final debtFinances = _financesWithDebtAndLiabilities(
        career.finances,
        teamId: rebuilding.teamId,
        debt: 500,
      );
      final debtCareer = career.copyWith(finances: debtFinances);
      final indebted = TradeFranchiseAssessmentService.assessTeam(
        debtCareer,
        rebuilding.teamId,
      );
      expect(indebted.financialYears.first.debt, 500);
      expect(
        indebted.financialYears.first.capPayroll,
        rebuilding.financialYears.first.capPayroll,
      );
      expect(
        indebted.objectives,
        contains(TradeManagementObjective.improveContractEfficiency),
      );

      final liabilities = [
        for (var index = 0; index < 8; index++)
          GuaranteedLiability(
            id: GuaranteedLiability.idFor('fixture-liability-$index'),
            originalContractId: 'fixture-liability-$index',
            playerId: PlayerId('retired-fixture-$index'),
            teamId: rebuilding.teamId,
            originalCategory: RosterCategory.standard,
            retirementYear: career.currentYear,
            salariesByYear: {career.currentYear + 1: 8000},
          ),
      ];
      final liabilityFinances = _financesWithDebtAndLiabilities(
        career.finances,
        teamId: rebuilding.teamId,
        liabilities: liabilities,
      );
      final liabilityCareer = career.copyWith(finances: liabilityFinances);
      final liabilityAssessment = TradeFranchiseAssessmentService.assessTeam(
        liabilityCareer,
        rebuilding.teamId,
      );
      final nextYear = liabilityAssessment.financialYears[1];
      expect(nextYear.guaranteedLiability, 64000);
      expect(
        nextYear.cashPayroll,
        liabilityFinances.cashPayrollFor(rebuilding.teamId, nextYear.year),
      );
      expect(
        liabilityFinances.activeStandardPayrollFor(
          rebuilding.teamId,
          nextYear.year,
        ),
        career.finances.activeStandardPayrollFor(
          rebuilding.teamId,
          nextYear.year,
        ),
      );
    });

    test('supports a healthy rebuilding franchise with no trade objective', () {
      final career = _career(
        seed: 41021,
        situation: FranchiseSituation.tanking,
      );
      final assessment = TradeFranchiseAssessmentService.assessTeam(
        career,
        const TeamId('team-10'),
      );
      expect(assessment.strategy, FranchiseTradeStrategy.rebuilding);
      expect(assessment.objectives, isEmpty);
      expect(
        assessment.positionQuality.values.every(
          (position) => position.naturalDepth >= 2,
        ),
        isTrue,
      );
      expect(assessment.financialYears.first.debt, 0);
      expect(
        assessment.financialYears.first.projectedEndCash,
        greaterThanOrEqualTo(0),
      );
    });

    test('does not recommend veteran departure without financial strain', () {
      final career = _career(
        seed: 41021,
        situation: FranchiseSituation.tanking,
      );
      final assessment = TradeFranchiseAssessmentService.assessTeam(
        career,
        const TeamId('team-24'),
      );
      expect(assessment.strategy, FranchiseTradeStrategy.rebuilding);
      expect(
        assessment.players.any(
          (player) =>
              player.veteran && !player.starter && player.significantCommitment,
        ),
        isTrue,
      );
      expect(assessment.financialYears.first.debt, 0);
      expect(assessment.financialYears.first.projectedEndCash, greaterThan(0));
      expect(
        assessment.objectives,
        isNot(contains(TradeManagementObjective.considerVeteranDeparture)),
      );
    });

    test('matches assessment after save and reload', () {
      final career = _career(
        seed: 41026,
        situation: FranchiseSituation.tanking,
      );
      final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(career));
      final before = TradeFranchiseAssessmentService.assessLeague(career);
      final after = TradeFranchiseAssessmentService.assessLeague(reloaded);
      expect(
        jsonEncode(before.map((a) => a.toJson()).toList()),
        jsonEncode(after.map((a) => a.toJson()).toList()),
      );
    });

    test('covers all four starting situations', () {
      final examples = <FranchiseTradeStrategy, TradeFranchiseAssessment>{};
      for (final situation in FranchiseSituation.values) {
        final career = _career(seed: 41027, situation: situation);
        final assessed = TradeFranchiseAssessmentService.assessLeague(career);
        expect(assessed, hasLength(29), reason: situation.name);
        expect(
          assessed.every((a) => a.rosterOverall > 0 && a.players.isNotEmpty),
          isTrue,
          reason: situation.name,
        );
        for (final assessment in assessed) {
          examples.putIfAbsent(assessment.strategy, () => assessment);
        }
      }
      for (final strategy in FranchiseTradeStrategy.values) {
        final example = examples[strategy];
        expect(example, isNotNull, reason: strategy.name);
        print(
          'T01 representative ${strategy.name}: team=${example!.teamId.value}, '
          'rank=${example.projectedRank}, roster=${example.rosterOverall}, '
          'starters=${example.starterOverall}, rotation=${example.rotationOverall}, '
          'depth=${example.positionDepth.values.join('/')}, '
          'objectives=${example.objectives.map((objective) => objective.name).join(',')}, '
          'picks=${example.draftAssets.length}, '
          'cap=${example.financialYears.first.capPayroll}, '
          'cashEnd=${example.financialYears.first.projectedEndCash}',
        );
      }
      expect(
        examples.values.any((assessment) => assessment.objectives.isEmpty),
        isTrue,
      );
    });

    test('records corrected objectives across eight seeds and four situations', () {
      final seeds = [41021, 41022, 41023, 41024, 41025, 41026, 41027, 41028];
      final cohorts = <Map<String, Object?>>[];
      final strategyTotals = {
        for (final strategy in FranchiseTradeStrategy.values) strategy.name: 0,
      };
      final strategyObjectives = {
        for (final strategy in FranchiseTradeStrategy.values)
          strategy.name: {
            for (final objective in TradeManagementObjective.values)
              objective.name: 0,
          },
      };
      final distribution = {'zero': 0, 'one': 0, 'multiple': 0};
      final objectiveTotals = {
        for (final objective in TradeManagementObjective.values)
          objective.name: 0,
      };
      Map<String, Object?>? emptyExample;
      Map<String, Object?>? activeExample;

      for (final seed in seeds) {
        for (final situation in FranchiseSituation.values) {
          final career = _career(seed: seed, situation: situation);
          final assessments = TradeFranchiseAssessmentService.assessLeague(
            career,
          );
          expect(assessments, hasLength(29));
          final strategyCounts = {
            for (final strategy in FranchiseTradeStrategy.values)
              strategy.name: 0,
          };
          final strategyObjectiveCounts = {
            for (final strategy in FranchiseTradeStrategy.values)
              strategy.name: {
                for (final objective in TradeManagementObjective.values)
                  objective.name: 0,
              },
          };
          final cohortObjectiveCounts = {
            for (final objective in TradeManagementObjective.values)
              objective.name: 0,
          };
          final cohortDistribution = {'zero': 0, 'one': 0, 'multiple': 0};

          for (final assessment in assessments) {
            final strategy = assessment.strategy.name;
            strategyTotals[strategy] = strategyTotals[strategy]! + 1;
            strategyCounts[strategy] = strategyCounts[strategy]! + 1;
            final objectiveCount = assessment.objectives.length;
            final category = objectiveCount == 0
                ? 'zero'
                : objectiveCount == 1
                ? 'one'
                : 'multiple';
            distribution[category] = distribution[category]! + 1;
            cohortDistribution[category] = cohortDistribution[category]! + 1;
            for (final objective in assessment.objectives) {
              objectiveTotals[objective.name] =
                  objectiveTotals[objective.name]! + 1;
              cohortObjectiveCounts[objective.name] =
                  cohortObjectiveCounts[objective.name]! + 1;
              final counts = strategyObjectives[strategy]!;
              counts[objective.name] = counts[objective.name]! + 1;
              final cohortCounts = strategyObjectiveCounts[strategy]!;
              cohortCounts[objective.name] = cohortCounts[objective.name]! + 1;
            }
            if (assessment.objectives.isEmpty && emptyExample == null ||
                assessment.objectives.isNotEmpty && activeExample == null) {
              final selected = assessment.objectives.isEmpty
                  ? emptyExample
                  : activeExample;
              final example = <String, Object?>{
                'seed': seed,
                'situation': situation.name,
                'team': assessment.teamId.value,
                'strategy': strategy,
                'rank': assessment.projectedRank,
                'rosterOverall': assessment.rosterOverall,
                'starterOverall': assessment.starterOverall,
                'rotationOverall': assessment.rotationOverall,
                'positionDepth': {
                  for (final position in Position.values)
                    position.name: assessment.positionDepth[position],
                },
                'objectives': assessment.objectives
                    .map((objective) => objective.name)
                    .toList(),
                'standardRosterCount': assessment.players.length,
                'lowCoveragePositions': Position.values
                    .where(
                      (position) => assessment.positionDepth[position]! <= 1,
                    )
                    .map((position) => position.name)
                    .toList(),
                'starterBelowRosterAverage':
                    assessment.starterOverall < assessment.rosterOverall,
                'rotationBelowRosterAverage':
                    assessment.rotationOverall < assessment.rosterOverall,
                'hasYoungProductivePlayers': assessment.players.any(
                  (player) => player.youngProductive,
                ),
                'hasOwnedOriginalFirst': assessment.draftAssets.any(
                  (pick) =>
                      pick.round == 1 &&
                      pick.currentOwner == pick.originalOwner &&
                      pick.currentOwner == assessment.teamId,
                ),
                'capPayroll': assessment.financialYears.first.capPayroll,
                'nominalCapDifference':
                    assessment.financialYears.first.nominalCapDifference,
                'debt': assessment.financialYears.first.debt,
                'youngProductivePlayers': assessment.players
                    .where((player) => player.youngProductive)
                    .length,
                'veteranExpensiveNonStarters': assessment.players
                    .where(
                      (player) =>
                          player.veteran &&
                          !player.starter &&
                          player.significantCommitment,
                    )
                    .length,
                'ownedFirstRoundPicks': assessment.draftAssets
                    .where(
                      (pick) =>
                          pick.round == 1 &&
                          pick.currentOwner == assessment.teamId,
                    )
                    .length,
                'cash': assessment.financialYears.first.projectedEndCash,
                'guarantees':
                    assessment.financialYears.first.guaranteedLiability,
              };
              if (assessment.objectives.isEmpty) {
                emptyExample = selected ?? example;
              } else {
                activeExample = selected ?? example;
              }
            }
          }
          cohorts.add({
            'seed': seed,
            'situation': situation.name,
            'franchises': assessments.length,
            'strategyCounts': strategyCounts,
            'zeroOneMultiple': cohortDistribution,
            'objectiveCounts': cohortObjectiveCounts,
            'objectiveCountsByStrategy': strategyObjectiveCounts,
          });
        }
      }

      expect(cohorts, hasLength(32));
      expect(strategyTotals.values.reduce((a, b) => a + b), 928);
      print(
        'T01R after: ${jsonEncode({'franchises': 928, 'byStrategy': strategyTotals, 'zeroOneMultiple': distribution, 'objectiveCounts': objectiveTotals, 'objectiveCountsByStrategy': strategyObjectives, 'cohorts': cohorts, 'emptyExample': emptyExample, 'activeExample': activeExample})}',
      );
      print(
        'T01R examples: ${jsonEncode({'emptyExample': emptyExample, 'activeExample': activeExample})}',
      );
    });

    test('records diagnostic assessment latency and encoded output size', () {
      final career = _career(
        seed: 41028,
        situation: FranchiseSituation.contender,
      );
      final teamId = career.league.teams
          .firstWhere((team) => team.id != career.userFranchiseId)
          .id;
      final coldSingle = Stopwatch()..start();
      final single = TradeFranchiseAssessmentService.assessTeam(career, teamId);
      coldSingle.stop();
      final repeatedSingle = Stopwatch()..start();
      final singleRepeat = TradeFranchiseAssessmentService.assessTeam(
        career,
        teamId,
      );
      repeatedSingle.stop();
      final coldLeague = Stopwatch()..start();
      final league = TradeFranchiseAssessmentService.assessLeague(career);
      coldLeague.stop();
      final repeatedLeague = Stopwatch()..start();
      final leagueRepeat = TradeFranchiseAssessmentService.assessLeague(career);
      repeatedLeague.stop();
      final bytes = utf8
          .encode(jsonEncode(league.map((a) => a.toJson()).toList()))
          .length;
      print(
        'T01 assessment diagnostic: single=${coldSingle.elapsedMicroseconds}us/'
        '${repeatedSingle.elapsedMicroseconds}us, '
        'league29=${coldLeague.elapsedMicroseconds}us/'
        '${repeatedLeague.elapsedMicroseconds}us, output=$bytes bytes',
      );
      expect(single.teamId, teamId);
      expect(singleRepeat.toJson(), single.toJson());
      expect(league, hasLength(29));
      expect(
        jsonEncode(league.map((a) => a.toJson()).toList()),
        jsonEncode(leagueRepeat.map((a) => a.toJson()).toList()),
      );
      expect(bytes, greaterThan(0));
    });
  });
}
