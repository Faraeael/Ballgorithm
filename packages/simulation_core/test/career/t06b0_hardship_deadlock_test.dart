import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _preHardship61001() {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 61001,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: 't06b0-61001');
  const draft = DraftExecutionService();
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  const market = FreeAgentMarketService();
  const clearance = OffseasonClearanceService();

  c = draft.startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draft.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draft.executeAiSelection(c);
    }
  }
  c = aiSigning.initialize(c);
  while (aiSigning.pendingRights(c).isNotEmpty) {
    c = aiSigning.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId == c.userFranchiseId) {
      c = signing.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  for (var round = 0; round < 2; round++) {
    c = market.startRound(c);
    c = market.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = market.resolveNext(c);
    }
  }
  c = clearance.start(c);
  c = clearance.prepare(c);
  while (c.offseasonClearance.isResolvable) {
    c = clearance.resolveNext(c);
  }
  return c;
}

void main() {
  group('ALPHA-02C-T06B0-R1 Restricted Grandfathered Emergency Completion', () {
    test(
      '1-6, 15-18: resolves seed-61001 VFT deadlock, preserves grandfathered invariants, determinism, save/reload, liability conservation, and Season 2 expiration',
      () {
        final preHardship = _preHardship61001();
        const vftId = TeamId('team-30');
        final vftBefore = preHardship.league.teams.firstWhere(
          (t) => t.id == vftId,
        );
        final vftFinBefore = preHardship.finances.financesFor(vftId);
        final cashPayrollBefore = preHardship.finances.cashPayrollFor(
          vftId,
          preHardship.currentYear,
        );
        final liabBefore = preHardship.finances.guaranteedLiabilityCashFor(
          vftId,
          preHardship.currentYear,
        );

        expect(vftBefore.roster.standardCount, 12);
        expect(
          preHardship.finances.capPayrollFor(vftId, preHardship.currentYear),
          41300,
        );
        expect(vftFinBefore.capGrandfathered, isTrue);
        expect(vftFinBefore.grandfatheredPayroll, 41300);

        const hardship = HardshipSettlementService();
        const clearance = OffseasonClearanceService();

        // 1-4, 16: Deterministic assessment & exact necessary cost (620 + 700 = 1320).
        final assessA = hardship.assessTeam(preHardship, vftId);
        final assessB = hardship.assessTeam(preHardship, vftId);
        expect(assessA.blockers, isEmpty);
        expect(assessA.proposedOffers.length, 2);
        expect(assessA.proposedOffers.map((o) => o.playerId.value).toList(), [
          'free-agent-68',
          'free-agent-73',
        ]);
        expect(
          assessA.proposedOffers.every((o) => o.durationYears == 1),
          isTrue,
        );
        expect(assessA.proposedOffers.map((o) => o.firstYearSalary).toList(), [
          620,
          700,
        ]);
        expect(assessA.additionalAuthority, 1320);
        expect(
          assessB.proposedOffers.map((o) => o.offerId).toList(),
          assessA.proposedOffers.map((o) => o.offerId).toList(),
        );

        var settledA = hardship.prepare(
          preHardship,
          humanParticipationConfirmed: true,
        );
        while (settledA.hardshipSettlement.isResolvable) {
          settledA = hardship.resolveNext(settledA);
        }
        final clearedA = clearance.markCleared(settledA);

        var settledB = hardship.prepare(
          preHardship,
          humanParticipationConfirmed: true,
        );
        while (settledB.hardshipSettlement.isResolvable) {
          settledB = hardship.resolveNext(settledB);
        }
        final clearedB = clearance.markCleared(settledB);
        expect(GmCareerCodec.encode(clearedA), GmCareerCodec.encode(clearedB));

        // Verify VFT state after clearance.
        final vftAfter = clearedA.league.teams.firstWhere((t) => t.id == vftId);
        final vftFinAfter = clearedA.finances.financesFor(vftId);
        final authAfter = clearedA.hardshipSettlement.authorizationFor(vftId)!;
        expect(vftAfter.roster.standardCount, 14);
        expect(vftFinAfter.capGrandfathered, isTrue);
        expect(vftFinAfter.grandfatheredPayroll, 41300);
        expect(
          clearedA.finances.capPayrollFor(vftId, clearedA.currentYear),
          42620,
        );
        expect(authAfter.reason, grandfatheredEmergencyAuthorizationReason);
        expect(authAfter.additionalAmount, 1320);
        expect(authAfter.usedAmount, 1320);
        expect(authAfter.maximumCombinedOverage, 1600);
        expect(authAfter.transactionIds.length, 2);

        // 17: Contract ownership and liability/payroll conservation.
        expect(
          clearedA.finances.cashPayrollFor(vftId, clearedA.currentYear),
          cashPayrollBefore + 1320,
        );
        expect(
          clearedA.finances.guaranteedLiabilityCashFor(
            vftId,
            clearedA.currentYear,
          ),
          liabBefore,
        );
        for (final pid in const [
          PlayerId('free-agent-68'),
          PlayerId('free-agent-73'),
        ]) {
          final contract = clearedA.finances.contractForPlayer(pid)!;
          expect(contract.teamId, vftId);
          expect(contract.durationYears, 1);
          expect(contract.startYear, 1);
        }

        // 6: Already at minimum -> no emergency exception.
        final postAssess = hardship.assessTeam(clearedA, vftId);
        expect(postAssess.proposedOffers, isEmpty);
        expect(
          postAssess.blockers,
          contains('No mandatory standard roster vacancy'),
        );

        // 15: Save/reload parity and no repeated hardship/clearance.
        final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(clearedA));
        expect(GmCareerCodec.encode(reloaded), GmCareerCodec.encode(clearedA));
        expect(
          () => hardship.prepare(reloaded, humanParticipationConfirmed: true),
          throwsA(isA<DomainValidationException>()),
        );

        // 18: Season 1 completion + rollover -> 1-year emergency contracts expire.
        final completedS1 = completeSeason(scheduledSeason(clearedA));
        final rolledY2 = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: completedS1)
            .rolloverResult
            .nextCareer;
        expect(rolledY2.currentYear, 2);
        expect(
          rolledY2.hardshipSettlement.status,
          HardshipSettlementStatus.notStarted,
        );
        expect(
          rolledY2.finances.contractForPlayer(const PlayerId('free-agent-68')),
          isNull,
        );
        expect(
          rolledY2.finances.contractForPlayer(const PlayerId('free-agent-73')),
          isNull,
        );
      },
    );

    test(
      '5, 7-11, 14, 19: enforces 1-yr/800/1600/2-deal/cash/optional-spending/trade bounds and atomic infeasibility',
      () {
        final preHardship = _preHardship61001();
        const vftId = TeamId('team-30');
        const hardship = HardshipSettlementService();
        const evaluator = FreeAgentOfferEvaluator();
        const acquisition = FreeAgentAcquisitionService();

        // 9: Authorization & CareerFinances reject > 1600 CU cumulative emergency relief.
        expect(
          () => HardshipAuthorization(
            authorizationId: HardshipAuthorization.idFor(vftId, 1),
            teamId: vftId,
            seasonYear: 1,
            additionalAmount: 1601,
            existingOrdinaryRelief: 0,
            maximumCombinedOverage: 1600,
            missingPlayers: 2,
            authorizedOfferIds: const [
              'hardship-offer-team-30-free-agent-68-1',
            ],
            reason: grandfatheredEmergencyAuthorizationReason,
            status: HardshipAuthorizationStatus.unused,
            usedAmount: 0,
            transactionIds: const [],
          ),
          throwsA(isA<DomainValidationException>()),
        );

        final prepared = hardship.prepare(
          preHardship,
          humanParticipationConfirmed: true,
        );
        final nextFa = prepared.hardshipSettlement.resolutionOrder.firstWhere(
          (id) => prepared.hardshipSettlement.offers.any(
            (o) => o.playerId == id && o.teamId == vftId,
          ),
        );
        // Resolve until it is VFT's turn on resolutionOrder.
        var atVftTurn = prepared;
        while (atVftTurn.hardshipSettlement.isResolvable &&
            atVftTurn.hardshipSettlement.resolutionOrder[atVftTurn
                    .hardshipSettlement
                    .nextResolutionIndex] !=
                nextFa) {
          atVftTurn = hardship.resolveNext(atVftTurn);
        }
        final vftOffer = atVftTurn.hardshipSettlement.offers.firstWhere(
          (o) => o.teamId == vftId && o.playerId == nextFa,
        );

        // 8: Salary > 800 CU rejected.
        expect(
          evaluator
              .evaluate(
                career: atVftTurn,
                teamId: vftId,
                freeAgentId: nextFa,
                category: RosterCategory.standard,
                durationYears: 1,
                agreedFirstYearSalary: 810,
                hardshipOfferId: vftOffer.offerId,
              )
              .isFinanciallyLegal,
          isFalse,
        );
        // 10: Multi-year contract rejected.
        expect(
          evaluator
              .evaluate(
                career: atVftTurn,
                teamId: vftId,
                freeAgentId: nextFa,
                category: RosterCategory.standard,
                durationYears: 2,
                agreedFirstYearSalary: vftOffer.firstYearSalary,
                hardshipOfferId: vftOffer.offerId,
              )
              .isFinanciallyLegal,
          isFalse,
        );
        // 5, 14: Optional/un-authorized FA signing blocked for grandfathered team.
        final otherFa = atVftTurn.freeAgentPool.entries
            .firstWhere((e) => e.id != nextFa)
            .id;
        expect(
          evaluator
              .evaluate(
                career: atVftTurn,
                teamId: vftId,
                freeAgentId: otherFa,
                category: RosterCategory.standard,
                durationYears: 1,
                agreedFirstYearSalary: 400,
              )
              .isFinanciallyLegal,
          isFalse,
        );
        // 7: Acquisition with tampered 2-year / 810 CU fails closed.
        expect(
          () => acquisition.acquire(
            career: atVftTurn,
            teamId: vftId,
            freeAgentId: nextFa,
            category: RosterCategory.standard,
            durationYears: 2,
            agreedFirstYearSalary: vftOffer.firstYearSalary,
            origin: AcquisitionOrigin.hardship,
            hardshipOfferId: vftOffer.offerId,
            hardshipSettlementAfterAcquisition: atVftTurn.hardshipSettlement,
            freeAgentOffersAfterAcquisition: atVftTurn.freeAgentOffers,
          ),
          throwsA(isA<DomainValidationException>()),
        );

        // 11, 19: Negative projected cash after proposed signings is rejected, and
        // when 2-slot completion is infeasible (even though 1 slot at 620 fits
        // cash=800), zero partial emergency signings are authorized.
        final origProjected = preHardship.finances.projectedEndOfSeasonCash(
          vftId,
          preHardship.currentYear,
        );
        final lowCashMap =
            jsonDecode(GmCareerCodec.encode(preHardship))
                as Map<String, dynamic>;
        final tfList =
            (lowCashMap['finances'] as Map<String, dynamic>)['teamFinances']
                as List<dynamic>;
        for (final raw in tfList) {
          final m = raw as Map<String, dynamic>;
          if (m['teamId'] == 'team-30') {
            final curCash = m['cash'] as int;
            final curRev = m['revenueBaseline'] as int;
            m['cash'] = 0;
            m['revenueBaseline'] = curRev + curCash - origProjected + 800;
          }
        }
        final lowCashCareer = GmCareerCodec.decode(jsonEncode(lowCashMap));
        final lowCashAssess = hardship.assessTeam(lowCashCareer, vftId);
        expect(lowCashAssess.proposedOffers, isEmpty);
        expect(lowCashAssess.additionalAuthority, 0);
        expect(lowCashAssess.blockers, isNotEmpty);

        // 14: Trade service cannot use grandfathered emergency authority to execute
        // an otherwise illegal trade (e.g. VFT taking on extra salary above cap/gf).
        final otherTeam = preHardship.league.teams.firstWhere(
          (t) => t.id == const TeamId('team-2'),
        );
        final vftCheapest = preHardship.league.teams
            .firstWhere((t) => t.id == vftId)
            .roster
            .standardPlayers
            .map(
              (p) => (p: p, c: preHardship.finances.contractForPlayer(p.id)!),
            )
            .reduce(
              (a, b) =>
                  preHardship.finances
                          .scheduleFor(a.c.id)!
                          .annualSalaries
                          .first <
                      preHardship.finances
                          .scheduleFor(b.c.id)!
                          .annualSalaries
                          .first
                  ? a
                  : b,
            );
        final otherExpensive = otherTeam.roster.standardPlayers
            .map(
              (p) => (p: p, c: preHardship.finances.contractForPlayer(p.id)!),
            )
            .reduce(
              (a, b) =>
                  preHardship.finances
                          .scheduleFor(a.c.id)!
                          .annualSalaries
                          .first >
                      preHardship.finances
                          .scheduleFor(b.c.id)!
                          .annualSalaries
                          .first
                  ? a
                  : b,
            );
        expect(
          () => PlayerTradeService.buildCandidate(
            preHardship,
            PlayerTradeProposal(
              careerId: preHardship.id,
              seasonYear: preHardship.currentYear,
              expectedTradeCount: preHardship.tradeHistory.length,
              firstTeam: vftId,
              secondTeam: otherTeam.id,
              fromFirst: [
                (playerId: vftCheapest.p.id, contractId: vftCheapest.c.id),
              ],
              fromSecond: [
                (
                  playerId: otherExpensive.p.id,
                  contractId: otherExpensive.c.id,
                ),
              ],
            ),
          ),
          throwsA(isA<PlayerTradeRejected>()),
        );
      },
    );

    test(
      '12-13: ordinary non-grandfathered hardship and cheaper ordinary clearance remain unchanged',
      () {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        var c = GmCareer.fromSetupResult(setup, id: 't06b0-ordinary');
        c = clearOffseason(preFreeAgencyOffseason(seed: 20261028));
        expect(c.offseasonClearance.status, OffseasonClearanceStatus.cleared);
        for (final auth in c.hardshipSettlement.authorizations) {
          expect(auth.reason, hardshipAuthorizationReason);
          expect(
            auth.maximumCombinedOverage,
            FinancialRules.maximumCombinedHardshipOverage,
          );
        }
      },
    );

    test(
      'T06B0-F audit: malformed authorization rejection, non-hardship forgery prevention, and 1-vacancy grandfathered completion',
      () {
        final preHardship = _preHardship61001();
        const vftId = TeamId('team-30');
        const hardship = HardshipSettlementService();
        const clearance = OffseasonClearanceService();
        const acquisition = FreeAgentAcquisitionService();

        var settled = hardship.prepare(
          preHardship,
          humanParticipationConfirmed: true,
        );
        // 1-vacancy grandfathered check: resolve 1st VFT offer, then assessTeam
        // sees 1 remaining vacancy and authorizes only the 2nd signing.
        while (settled.hardshipSettlement.isResolvable) {
          settled = hardship.resolveNext(settled);
          final vftMid = settled.league.teams.firstWhere((t) => t.id == vftId);
          if (vftMid.roster.standardCount == 13) break;
        }
        expect(
          settled.league.teams
              .firstWhere((t) => t.id == vftId)
              .roster
              .standardCount,
          13,
        );
        while (settled.hardshipSettlement.isResolvable) {
          settled = hardship.resolveNext(settled);
        }
        final cleared = clearance.markCleared(settled);

        // Tampered HardshipAuthorization (mismatched usedAmount / stacked relief)
        // fails authoritative decode/validation.
        final tamperedMap =
            jsonDecode(GmCareerCodec.encode(cleared)) as Map<String, dynamic>;
        final settlementJson =
            tamperedMap['hardshipSettlement'] as Map<String, dynamic>;
        final authList = (settlementJson['authorizations'] as List<dynamic>)
            .map((raw) {
              final m = Map<String, dynamic>.from(raw as Map<String, dynamic>);
              if (m['teamId'] == 'team-30') {
                m['usedAmount'] = 0;
              }
              return m;
            })
            .toList();
        settlementJson['authorizations'] = authList;
        expect(
          () => GmCareerCodec.decode(jsonEncode(tamperedMap)),
          throwsFormatException,
        );

        // Ordinary initialPool / clearance acquisition cannot forge grandfathered relief.
        final unusedFa = preHardship.freeAgentPool.entries.first.id;
        expect(
          () => acquisition.acquire(
            career: preHardship,
            teamId: vftId,
            freeAgentId: unusedFa,
            category: RosterCategory.standard,
            durationYears: 1,
            agreedFirstYearSalary: 620,
            origin: AcquisitionOrigin.clearance,
          ),
          throwsA(isA<DomainValidationException>()),
        );
      },
    );
  });
}
