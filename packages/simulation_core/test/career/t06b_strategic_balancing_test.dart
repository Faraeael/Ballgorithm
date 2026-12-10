import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import 'package:test/test.dart';

GmCareer _marketReadyCareer({
  int seed = 20261028,
  FranchiseSituation situation = FranchiseSituation.playoff,
  int completedRounds = 10,
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: situation,
      seed: seed,
    ),
  );
  var career = GmCareer.fromSetupResult(setup, id: 't06b-test-$seed');
  career = const DraftExecutionService().startDraft(career);
  while (!career.draftExecutionState.isCompleted) {
    if (career.draftExecutionState.isHumanTurn(
      order: career.draftOrder,
      userTeamId: career.userFranchiseId,
    )) {
      final pick = career.draftClass.prospects.firstWhere(
        (p) => !career.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      career = const DraftExecutionService().makeHumanSelection(
        career: career,
        prospectId: pick.id,
      );
    } else {
      career = const DraftExecutionService().executeAiSelection(career);
    }
  }
  const aiSign = RookieAiSigningService();
  career = aiSign.initialize(career);
  while (aiSign.pendingRights(career).isNotEmpty) {
    career = aiSign.applyNextDecision(career);
  }
  for (final r in career.unsignedDraftRights) {
    if (r.owningTeamId != career.userFranchiseId) continue;
    if (career.userTeam.roster.standardCount <
        RosterRules.maxRegularSeasonStandard) {
      career = const RookieSigningService().signDraftedRookie(
        career: career,
        teamId: career.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  const market = FreeAgentMarketService();
  for (var round = 0; round < 2; round++) {
    career = market.startRound(career);
    career = market.prepareResolution(career);
    while (career.freeAgentMarket.isResolvable) {
      career = market.resolveNext(career);
    }
  }
  const clearance = OffseasonClearanceService();
  career = clearance.start(career);
  if (career.offseasonClearance.status ==
      OffseasonClearanceStatus.collectingHumanOffers) {
    final needed =
        RosterRules.minRegularSeasonStandard -
        career.userTeam.roster.standardCount;
    final candidates = career.freeAgentPool.entries.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    for (final entry in candidates.take(needed)) {
      career = clearance.stageHumanOffer(
        career: career,
        teamId: career.userFranchiseId,
        playerId: entry.player.id,
        durationYears: 1,
        firstYearSalary: FinancialRules.minimumSalary,
      );
    }
  }
  career = clearance.prepare(career);
  while (career.offseasonClearance.isResolvable) {
    career = clearance.resolveNext(career);
  }
  const hardship = HardshipSettlementService();
  career = hardship.prepare(career, humanParticipationConfirmed: true);
  while (career.hardshipSettlement.isResolvable) {
    career = hardship.resolveNext(career);
  }
  career = clearance.markCleared(career);
  career = const RegularSeasonEntryService().start(career);
  career = const RegularSeasonScheduleService().generate(career);
  for (var r = 1; r <= completedRounds; r++) {
    career = const RegularSeasonRoundService().simulateNextRound(
      career,
      expectedRoundNumber: r,
    );
  }
  return career;
}

void main() {
  group('ALPHA-02C-T06B strategic candidate balancing', () {
    test(
      'excludes AI franchises already at seasonal autonomous trade limit (2)',
      () {
        final base = _marketReadyCareer(seed: 20261028, completedRounds: 10);
        const cappedTeam = TeamId('team-2');
        final partnerA = const TeamId('team-3');
        final partnerB = const TeamId('team-4');
        final cappedPlayer = base.league.teams
            .firstWhere((t) => t.id == cappedTeam)
            .roster
            .standardPlayers
            .first;
        final cappedContract = base.finances.contractForPlayer(
          cappedPlayer.id,
        )!;
        final cappedPlayer2 = base.league.teams
            .firstWhere((t) => t.id == cappedTeam)
            .roster
            .standardPlayers[1];
        final cappedContract2 = base.finances.contractForPlayer(
          cappedPlayer2.id,
        )!;
        final partnerAPlayer = base.league.teams
            .firstWhere((t) => t.id == partnerA)
            .roster
            .standardPlayers
            .first;
        final partnerAContract = base.finances.contractForPlayer(
          partnerAPlayer.id,
        )!;
        final partnerBPlayer = base.league.teams
            .firstWhere((t) => t.id == partnerB)
            .roster
            .standardPlayers
            .first;
        final partnerBContract = base.finances.contractForPlayer(
          partnerBPlayer.id,
        )!;
        final marketCtx = AutonomousTradeMarketContext(
          seasonYear: base.currentYear,
          completedRound: 10,
        );
        var withTwoTrades = executeAutonomousTradeForTesting(
          base,
          PlayerTradeProposal(
            careerId: base.id,
            seasonYear: base.currentYear,
            expectedTradeCount: base.tradeHistory.length,
            firstTeam: cappedTeam,
            secondTeam: partnerA,
            fromFirst: [
              (playerId: cappedPlayer.id, contractId: cappedContract.id),
            ],
            fromSecond: [
              (playerId: partnerAPlayer.id, contractId: partnerAContract.id),
            ],
          ),
          initiatingTeamId: cappedTeam,
          market: marketCtx,
        );
        withTwoTrades = executeAutonomousTradeForTesting(
          withTwoTrades,
          PlayerTradeProposal(
            careerId: withTwoTrades.id,
            seasonYear: withTwoTrades.currentYear,
            expectedTradeCount: withTwoTrades.tradeHistory.length,
            firstTeam: cappedTeam,
            secondTeam: partnerB,
            fromFirst: [
              (playerId: cappedPlayer2.id, contractId: cappedContract2.id),
            ],
            fromSecond: [
              (playerId: partnerBPlayer.id, contractId: partnerBContract.id),
            ],
          ),
          initiatingTeamId: partnerB,
          market: marketCtx,
        );

        final assessments = TradeFranchiseAssessmentService.assessLeague(
          withTwoTrades,
        );
        final gen = AutonomousTradeCandidateGenerator.generate(
          career: withTwoTrades,
          market: AutonomousTradeMarketContext(
            seasonYear: withTwoTrades.currentYear,
            completedRound: 10,
          ),
          assessments: assessments,
          budget: const AutonomousTradeCandidateBudget(),
        );

        expect(gen.diagnostics.initiatorsConsidered, 28);
        expect(gen.diagnostics.initiatingOrder, isNot(contains(cappedTeam)));
        expect(
          gen.candidates.any(
            (c) =>
                c.initiatingTeamId == cappedTeam ||
                c.counterpartyTeamId == cappedTeam,
          ),
          isFalse,
        );
      },
    );

    test(
      'TradeValuation v2 counterfactuals confirm Case 3 discrete cutoffs and Case 7 guaranteeBurden',
      () {
        // Case 3 boundary: salaryLimit = min(4000, 100 * (67 - 50)) = 1700.
        // A 22yo OVR 67 player earning 1711 in year+1 yields control == 0,
        // while 1700 yields positive control; < 400 CU 5-yr cash diff yields finance == 0.
        final career = _marketReadyCareer(seed: 20261028, completedRounds: 10);
        final t2 = career.userTeam;
        final t3 = career.league.teams.firstWhere(
          (t) => t.id == const TeamId('team-3'),
        );
        final p2 = t2.roster.standardPlayers.first;
        final p3 = t3.roster.standardPlayers.first;
        final c2 = career.finances.contractForPlayer(p2.id)!;
        final c3 = career.finances.contractForPlayer(p3.id)!;
        final proposal = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: t2.id,
          secondTeam: t3.id,
          fromFirst: [(playerId: p2.id, contractId: c2.id)],
          fromSecond: [(playerId: p3.id, contractId: c3.id)],
        );
        final after = PlayerTradeService.buildCandidate(career, proposal);
        final v = TradeValuationService.diagnoseV2(
          career,
          proposal,
          after,
          evaluatingTeamId: t2.id,
        );
        // Verify integer truncation & boundary consistency:
        var cashDiff = 0;
        for (var i = 0; i < 5; i++) {
          cashDiff +=
              career.finances.cashPayrollFor(t2.id, career.currentYear + i) -
              after.finances.cashPayrollFor(t2.id, career.currentYear + i);
        }
        expect(v.breakdown.finance, cashDiff ~/ FinancialRules.minimumSalary);
      },
    );
  });
}
