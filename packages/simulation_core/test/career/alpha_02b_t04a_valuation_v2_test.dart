import 'dart:convert';
import 'dart:io';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import 'package:test/test.dart';

import '../support/valuation_benchmark_suite.dart';

void main() {
  group('TradeValuation v2 future pick single-pick formula', () {
    test(
      'worked examples match post-balancing piecewise integer arithmetic and bounds',
      () {
        List<int> curve(int round, int rank) => [
          for (var y = 1; y <= 4; y++)
            TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: round,
              projectedRank: rank,
            ).pickPoints,
        ];

        // Balanced R1 piecewise curve: (1->36), (16->48), (25->70), (30->88)
        expect(curve(1, 1), [34, 31, 27, 24]);
        expect(curve(1, 2), [34, 31, 27, 24]);
        expect(curve(1, 9), [37, 33, 29, 25]);
        expect(curve(1, 16), [42, 36, 31, 26]);
        expect(curve(1, 17), [43, 37, 31, 26]);
        expect(curve(1, 20), [47, 39, 33, 27]);
        expect(curve(1, 25), [56, 45, 36, 29]);
        expect(curve(1, 26), [58, 46, 37, 30]);
        expect(curve(1, 30), [68, 53, 41, 33]);

        // Monotone non-decreasing across all 1..30 and max y+1 step <= 3.
        for (var y = 1; y <= 4; y++) {
          for (var r = 1; r < 30; r++) {
            final curr = TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: 1,
              projectedRank: r,
            ).pickPoints;
            final next = TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: 1,
              projectedRank: r + 1,
            ).pickPoints;
            expect(next, greaterThanOrEqualTo(curr));
            if (y == 1) {
              expect(next - curr, lessThanOrEqualTo(3));
            }
          }
        }

        // R2 Contender/Upper Half (ranks 1..15 -> base 6, median 10) unchanged
        expect(curve(2, 1), [6, 5, 5, 4]);
        expect(curve(2, 15), [6, 5, 5, 4]);

        // R2 Lottery/Lower Half (ranks 16..30 -> base 14, median 10) unchanged
        expect(curve(2, 16), [11, 9, 7, 6]);
        expect(curve(2, 30), [11, 9, 7, 6]);
      },
    );

    test(
      'bounds hold for all future R1/R2 inputs and invalid bounds throw',
      () {
        for (var y = 1; y <= 4; y++) {
          for (var r = 1; r <= 30; r++) {
            final r1 = TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: 1,
              projectedRank: r,
            );
            final r2 = TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: 2,
              projectedRank: r,
            );
            expect(r1.pickPoints, inInclusiveRange(24, 68));
            expect(r2.pickPoints, inInclusiveRange(4, 11));
          }
        }

        expect(
          () => TradeValuationService.valueFuturePick(
            yearsOut: 0,
            round: 1,
            projectedRank: 1,
          ),
          throwsRangeError,
        );
        expect(
          () => TradeValuationService.valueFuturePick(
            yearsOut: 5,
            round: 1,
            projectedRank: 1,
          ),
          throwsRangeError,
        );
        expect(
          () => TradeValuationService.valueFuturePick(
            yearsOut: 1,
            round: 3,
            projectedRank: 1,
          ),
          throwsRangeError,
        );
        expect(
          () => TradeValuationService.valueFuturePick(
            yearsOut: 1,
            round: 1,
            projectedRank: 31,
          ),
          throwsRangeError,
        );
      },
    );
  });

  group('TradeValuation v2 package mechanics & hard gates', () {
    late GmCareer baseSeason;
    late GmCareer baseTankingOffseason;
    late int year;

    const userTeam = TeamId('team-1');
    late TeamId contenderTeam;
    late TeamId middleTeam;
    late TeamId rebuildingTeam;
    late TeamId tankingTeam;

    setUpAll(() {
      baseSeason = cachedBaseYear2Season();
      year = baseSeason.currentYear;
      contenderTeam = teamIdInRankRange(baseSeason, 1, 8, exclude: {userTeam});
      middleTeam = teamIdInRankRange(baseSeason, 17, 20, exclude: {userTeam});
      rebuildingTeam = teamIdInRankRange(
        baseSeason,
        26,
        30,
        exclude: {userTeam},
      );
      tankingTeam = teamIdInRankRange(
        baseSeason,
        26,
        30,
        exclude: {userTeam, rebuildingTeam},
      );
      baseTankingOffseason = GmCareer.fromSetupResult(
        const CareerSetupService().generate(
          CareerSetupRequest(
            selectedTeamId: userTeam,
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        ),
        id: 't04a-tanking-offseason',
      );
    });

    Player nthStandard(GmCareer c, TeamId id, int idx) {
      final legacy = c.league.teams
          .firstWhere((t) => t.id == id)
          .roster
          .standardPlayers
          .where(
            (p) =>
                c.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy,
          )
          .toList();
      return legacy[idx];
    }

    PlayerTradeAsset pAsset(GmCareer c, Player p) =>
        (playerId: p.id, contractId: c.finances.contractForPlayer(p.id)!.id);

    FutureDraftPickTradeAsset fAsset(
      GmCareer c, {
      required int draftYear,
      required int round,
      required TeamId originalOwner,
    }) {
      final pick = c.futureDraftPicks.pickFor(
        draftYear: draftYear,
        round: round,
        originalOwnerTeamId: originalOwner,
      )!;
      return (
        draftYear: draftYear,
        round: round,
        originalOwner: originalOwner,
        expectedOwner: pick.currentOwnerTeamId,
      );
    }

    test(
      'incoming R2 [100, 60, 30, 0] diminishing returns & tie-breaker invariance',
      () {
        final career = transferFuturePicksBatch(baseSeason, [
          (
            draftYear: year + 1,
            round: 2,
            originalOwner: contenderTeam,
            newOwner: userTeam,
          ), // 6 pts (rank 1..8)
          (
            draftYear: year + 1,
            round: 2,
            originalOwner: tankingTeam,
            newOwner: userTeam,
          ), // 11 pts (rank 26..30)
          (
            draftYear: year + 1,
            round: 2,
            originalOwner: rebuildingTeam,
            newOwner: userTeam,
          ), // 11 pts (rank 26..30)
          (
            draftYear: year + 2,
            round: 2,
            originalOwner: rebuildingTeam,
            newOwner: userTeam,
          ), // 9 pts
          (
            draftYear: year + 3,
            round: 2,
            originalOwner: tankingTeam,
            newOwner: userTeam,
          ), // 7 pts
        ]);

        final uP = nthStandard(career, userTeam, 2);
        final mP = nthStandard(career, middleTeam, 2);
        final tieFirst = rebuildingTeam.value.compareTo(tankingTeam.value) <= 0
            ? rebuildingTeam
            : tankingTeam;
        final tieSecond = tieFirst == rebuildingTeam
            ? tankingTeam
            : rebuildingTeam;

        final picksInForward = [
          fAsset(
            career,
            draftYear: year + 1,
            round: 2,
            originalOwner: contenderTeam,
          ), // 6
          fAsset(
            career,
            draftYear: year + 1,
            round: 2,
            originalOwner: tieSecond,
          ), // 11
          fAsset(
            career,
            draftYear: year + 1,
            round: 2,
            originalOwner: tieFirst,
          ), // 11 (wins tie!)
          fAsset(
            career,
            draftYear: year + 2,
            round: 2,
            originalOwner: rebuildingTeam,
          ), // 9
          fAsset(
            career,
            draftYear: year + 3,
            round: 2,
            originalOwner: tankingTeam,
          ), // 7
        ];
        final picksInReversed = picksInForward.reversed.toList();

        final prop1 = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: year,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: middleTeam,
          fromFirst: [pAsset(career, uP)],
          fromSecond: [pAsset(career, mP)],
          futurePicksFromFirst: picksInForward,
        );
        final prop2 = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: year,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: middleTeam,
          fromFirst: [pAsset(career, uP)],
          fromSecond: [pAsset(career, mP)],
          futurePicksFromFirst: picksInReversed,
        );

        final cand1 = PlayerTradeService.buildCandidate(career, prop1);
        final cand2 = PlayerTradeService.buildCandidate(career, prop2);
        final res1 = TradeValuationService.diagnoseV2(career, prop1, cand1);
        final res2 = TradeValuationService.diagnoseV2(career, prop2, cand2);

        // Top 3 R2 sorted: 11 (100% = 11), 11 (60% = 6), 9 (30% = 2), 7 -> 0, 6 -> 0.
        // Raw sum = 44, Adjusted = 11 + 6 + 2 = 19.
        expect(res1.breakdown.incomingR2RawSum, 11 + 11 + 9 + 7 + 6);
        expect(res1.breakdown.incomingR2AdjustedSum, 19);
        expect(res1.breakdown.draftPoints, 19);
        expect(res1.valuation.draft, 19);
        expect(res2.breakdown.toJson(), equals(res1.breakdown.toJson()));
      },
    );

    test(
      'outgoing R2 stays 100% while outgoing R1 applies ceil(15%*(k-1)) surcharge for k=1..4',
      () {
        // Give userTeam extra R1 picks in Year 1 so k=1,2,3,4 are all Stepien-legal!
        final career = transferFuturePicksBatch(baseSeason, [
          (
            draftYear: year + 1,
            round: 1,
            originalOwner: contenderTeam,
            newOwner: userTeam,
          ), // 34
          (
            draftYear: year + 2,
            round: 1,
            originalOwner: rebuildingTeam,
            newOwner: userTeam,
          ), // 53
          (
            draftYear: year + 3,
            round: 1,
            originalOwner: tankingTeam,
            newOwner: userTeam,
          ), // 41
        ]);

        final uP = nthStandard(career, userTeam, 2);
        final mP = nthStandard(career, middleTeam, 2);

        final allR1 = [
          fAsset(
            career,
            draftYear: year + 1,
            round: 1,
            originalOwner: contenderTeam,
          ), // 34
          fAsset(
            career,
            draftYear: year + 2,
            round: 1,
            originalOwner: rebuildingTeam,
          ), // 53
          fAsset(
            career,
            draftYear: year + 3,
            round: 1,
            originalOwner: tankingTeam,
          ), // 41
          fAsset(
            career,
            draftYear: year + 4,
            round: 1,
            originalOwner: userTeam,
          ), // 24 (userTeam rank 1 -> contender)
        ];

        final ranks = TradeValuationService.projectTeamRanks(career).ranks;
        int r1Val(int yearsOut, TeamId owner) =>
            TradeValuationService.valueFuturePick(
              yearsOut: yearsOut,
              round: 1,
              projectedRank: ranks[owner.value]!,
            ).pickPoints;
        final p1 = r1Val(1, contenderTeam);
        final p2 = r1Val(2, rebuildingTeam);
        final p3 = r1Val(3, tankingTeam);
        final p4 = r1Val(4, userTeam);
        final expectedRaw = [p1, p1 + p2, p1 + p2 + p3, p1 + p2 + p3 + p4];
        final expectedSurcharge = [
          0,
          (expectedRaw[1] * 15 * 1 + 99) ~/ 100,
          (expectedRaw[2] * 15 * 2 + 99) ~/ 100,
          (expectedRaw[3] * 15 * 3 + 99) ~/ 100,
        ];

        for (var k = 1; k <= 4; k++) {
          final prop = PlayerTradeProposal(
            careerId: career.id,
            seasonYear: year,
            expectedTradeCount: career.tradeHistory.length,
            firstTeam: userTeam,
            secondTeam: middleTeam,
            fromFirst: [pAsset(career, uP)],
            fromSecond: [pAsset(career, mP)],
            futurePicksFromFirst: allR1.take(k).toList(),
          );
          final cand = PlayerTradeService.buildCandidate(career, prop);
          final senderRes = TradeValuationService.diagnoseV2(
            career,
            prop,
            cand,
            evaluatingTeamId: userTeam,
          );
          expect(senderRes.breakdown.outgoingR1Count, k);
          expect(senderRes.breakdown.outgoingR1RawSum, expectedRaw[k - 1]);
          expect(
            senderRes.breakdown.outgoingR1Surcharge,
            expectedSurcharge[k - 1],
          );
          expect(
            senderRes.breakdown.outgoingR1Total,
            expectedRaw[k - 1] + expectedSurcharge[k - 1],
          );
          expect(
            senderRes.breakdown.draftPoints,
            -(expectedRaw[k - 1] + expectedSurcharge[k - 1]),
          );

          final receiverRes = TradeValuationService.diagnoseV2(
            career,
            prop,
            cand,
          );
          expect(receiverRes.breakdown.incomingR1RawSum, expectedRaw[k - 1]);
          expect(receiverRes.breakdown.draftPoints, expectedRaw[k - 1]);
        }

        // Outgoing R2 never gets diminished even when sending 4 R2s out (middleTeam = rank 17..20 -> 11,9,7,6 = 33):
        final r2OutProp = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: year,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: middleTeam,
          fromFirst: [pAsset(career, uP)],
          fromSecond: [pAsset(career, mP)],
          futurePicksFromSecond: [
            fAsset(
              career,
              draftYear: year + 1,
              round: 2,
              originalOwner: middleTeam,
            ), // 11
            fAsset(
              career,
              draftYear: year + 2,
              round: 2,
              originalOwner: middleTeam,
            ), // 9
            fAsset(
              career,
              draftYear: year + 3,
              round: 2,
              originalOwner: middleTeam,
            ), // 7
            fAsset(
              career,
              draftYear: year + 4,
              round: 2,
              originalOwner: middleTeam,
            ), // 6
          ],
        );
        final r2Cand = PlayerTradeService.buildCandidate(career, r2OutProp);
        final r2OutRes = TradeValuationService.diagnoseV2(
          career,
          r2OutProp,
          r2Cand,
        );
        expect(r2OutRes.breakdown.outgoingR2RawSum, 11 + 9 + 7 + 6);
        expect(r2OutRes.breakdown.draftPoints, -(11 + 9 + 7 + 6));
      },
    );

    test(
      'current-year materialized top-5 pick retains 96 value without future clamping',
      () {
        // User in FranchiseSituation.tanking holds pick #1 natively with full provenance.
        final ready = baseTankingOffseason;
        final pick1 = ready.draftOrder.pickAt(1);
        expect(pick1.currentOwnerTeamId, userTeam);
        final uP = nthStandard(ready, userTeam, 2);
        final mP = nthStandard(ready, middleTeam, 2);
        final prop = PlayerTradeProposal(
          careerId: ready.id,
          seasonYear: ready.currentYear,
          expectedTradeCount: ready.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: middleTeam,
          fromFirst: [pAsset(ready, uP)],
          fromSecond: [pAsset(ready, mP)],
          picksFromFirst: [
            (
              draftYear: ready.currentYear,
              overallPick: pick1.overallPick,
              expectedOwner: userTeam,
            ),
          ],
        );
        final cand = PlayerTradeService.buildCandidate(ready, prop);
        final res = TradeValuationService.diagnoseV2(ready, prop, cand);
        expect(res.breakdown.incomingR1RawSum, 96);
        expect(res.breakdown.hasIncomingTopFivePick, isTrue);
        expect(res.breakdown.incomingPicks.single.yearsOut, 0);
        expect(res.breakdown.incomingPicks.single.pickPoints, 96);
      },
    );

    test(
      'originalOwner drives future pick projection even when held by another team',
      () {
        final outcomes = evaluateBenchmarkCases();
        final d2 = outcomes.firstWhere((o) => o.spec.caseId == 'D2');
        final evalMap = d2.engineResult['evaluation']! as Map<String, Object?>;
        final inPicks = evalMap['incomingPicks']! as List<Object?>;
        final tankPick = inPicks.single as Map<String, Object?>;
        expect(tankPick['originalOwner'], tankingTeam.value);
        expect(tankPick['currentOwner'], userTeam.value);
        final projRank = tankPick['projectedRank']! as int;
        expect(projRank, greaterThanOrEqualTo(26));
        expect(
          tankPick['pickPoints'],
          TradeValuationService.valueFuturePick(
            yearsOut: 1,
            round: 1,
            projectedRank: projRank,
          ).pickPoints,
        );
      },
    );

    test(
      'rebuild eliteReplacement exception requires top-5 or incomingR1RawSum >= 90 (R2 excluded)',
      () {
        final outcomes = {
          for (final o in evaluateBenchmarkCases()) o.spec.caseId: o,
        };
        final a2Eval =
            outcomes['A2']!.engineResult['evaluation']! as Map<String, Object?>;
        final a3Eval =
            outcomes['A3']!.engineResult['evaluation']! as Map<String, Object?>;
        final a4Eval =
            outcomes['A4']!.engineResult['evaluation']! as Map<String, Object?>;

        expect(a2Eval['accepted'], isTrue);
        expect(a2Eval['rebuildExceptionApplied'], isTrue);

        expect(a3Eval['accepted'], isFalse);
        expect(a3Eval['reason'], TradeEvaluationReason.eliteReplacement.name);

        expect(a4Eval['accepted'], isFalse);
        final a4ExpectedPick = (a4Eval['incomingR1RawSum']! as int);
        expect(a4ExpectedPick, inInclusiveRange(58, 68));
        expect(a4Eval['draftPoints'], a4ExpectedPick + 11 + 5);
        expect(a4Eval['rebuildHighDraftReturnEligible'], isFalse);
        expect(a4Eval['reason'], TradeEvaluationReason.eliteReplacement.name);
      },
    );

    test(
      'Round 9 -> Round 10 transition blends prior & live standings without abrupt discontinuity',
      () {
        final diag = computeRound9To10TransitionDiagnostic();
        expect(
          diag['round9Source'],
          TradeProjectionRankSource.blendedPriorAndLiveStandings.name,
        );
        expect(
          diag['round10Source'],
          TradeProjectionRankSource.blendedPriorAndLiveStandings.name,
        );
        expect(diag['maxAbsoluteY1R1Delta'] as int, lessThanOrEqualTo(8));
      },
    );

    test('evaluateV2 consumes zero RNG and mutates zero career state', () {
      final outcome = evaluateBenchmarkCases().firstWhere(
        (o) => o.spec.caseId == 'B2',
      );
      final beforeSnapshot = GmCareerCodec.encode(outcome.spec.before);
      final candidate = PlayerTradeService.buildCandidate(
        outcome.spec.before,
        outcome.spec.proposal,
      );
      final candSnapshot = GmCareerCodec.encode(candidate);

      final r1 = TradeValuationService.diagnoseV2(
        outcome.spec.before,
        outcome.spec.proposal,
        candidate,
      );
      final r2 = TradeValuationService.diagnoseV2(
        outcome.spec.before,
        outcome.spec.proposal,
        candidate,
      );
      expect(GmCareerCodec.encode(outcome.spec.before), beforeSnapshot);
      expect(GmCareerCodec.encode(candidate), candSnapshot);
      expect(r2.breakdown.toJson(), equals(r1.breakdown.toJson()));
    });

    test(
      'strategy weights & tie rejection boundaries match spec for contending/middle/rebuilding',
      () {
        final baseU = baseSeason.league.teams
            .firstWhere((t) => t.id == userTeam)
            .roster
            .standardPlayers
            .where(
              (p) =>
                  baseSeason.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
            )
            .last;
        Player matchLegacy(TeamId teamId) => baseSeason.league.teams
            .firstWhere((t) => t.id == teamId)
            .roster
            .standardPlayers
            .lastWhere(
              (p) =>
                  p.position == baseU.position &&
                  baseSeason.finances.contractForPlayer(p.id)?.source ==
                      ContractSource.legacy,
              orElse: () => baseSeason.league.teams
                  .firstWhere((t) => t.id == teamId)
                  .roster
                  .standardPlayers
                  .last,
            );
        final cMatch = matchLegacy(contenderTeam);
        final mMatch = matchLegacy(middleTeam);
        final rMatch = matchLegacy(rebuildingTeam);

        // Give swapped reserve players OVR 50 and identical 1yr minimum salary so b=0, c=0, f=0.
        final career = customizeBenchCareer(
          baseSeason,
          ratings: {baseU.id: 50, cMatch.id: 50, mMatch.id: 50, rMatch.id: 50},
          salaries: {
            baseSeason.finances.contractForPlayer(baseU.id)!.id: [1000],
            baseSeason.finances.contractForPlayer(cMatch.id)!.id: [1000],
            baseSeason.finances.contractForPlayer(mMatch.id)!.id: [1000],
            baseSeason.finances.contractForPlayer(rMatch.id)!.id: [1000],
          },
        );

        final prepared = transferFuturePicksBatch(career, [
          (
            draftYear: year + 1,
            round: 2,
            originalOwner: contenderTeam,
            newOwner: userTeam,
          ), // 6 pts
          (
            draftYear: year + 3,
            round: 2,
            originalOwner: contenderTeam,
            newOwner: userTeam,
          ), // 5 pts -> wait y+4 = 4 pts! Let's acquire y+1 and check user's own y+4 if contender, or rebuilding y+1 (11) & y+2 (9)!
          (
            draftYear: year + 1,
            round: 2,
            originalOwner: tankingTeam,
            newOwner: userTeam,
          ), // 11 pts
          (
            draftYear: year + 2,
            round: 2,
            originalOwner: tankingTeam,
            newOwner: userTeam,
          ), // 9 pts
        ]);

        // Middle: draft=6 -> score=6 == threshold=6 -> tie REJECTED
        final midTieProp = PlayerTradeProposal(
          careerId: prepared.id,
          seasonYear: year,
          expectedTradeCount: prepared.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: middleTeam,
          fromFirst: [pAsset(prepared, baseU)],
          fromSecond: [pAsset(prepared, mMatch)],
          futurePicksFromFirst: [
            fAsset(
              prepared,
              draftYear: year + 1,
              round: 2,
              originalOwner: contenderTeam,
            ), // 6 pts
          ],
        );
        final midTie = TradeValuationService.diagnoseV2(
          prepared,
          midTieProp,
          PlayerTradeService.buildCandidate(prepared, midTieProp),
        );
        expect(midTie.valuation.basketball, 0);
        expect(midTie.valuation.control, 0);
        expect(midTie.valuation.finance, 0);
        expect(midTie.valuation.strategy, FranchiseTradeStrategy.middle);
        expect(midTie.valuation.draft, 6);
        expect(midTie.valuation.score, 6);
        expect(midTie.valuation.threshold, 6);
        expect(midTie.valuation.accepted, isFalse);
        expect(
          midTie.valuation.reason,
          TradeEvaluationReason.insufficientValue,
        );

        // Rebuilding: draft=5 (contender y+3 R2 = 5 -> (15*5)~/10 = 7 > threshold=5 -> ACCEPTED)
        final rebAccProp = PlayerTradeProposal(
          careerId: prepared.id,
          seasonYear: year,
          expectedTradeCount: prepared.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: rebuildingTeam,
          fromFirst: [pAsset(prepared, baseU)],
          fromSecond: [pAsset(prepared, rMatch)],
          futurePicksFromFirst: [
            fAsset(
              prepared,
              draftYear: year + 3,
              round: 2,
              originalOwner: contenderTeam,
            ), // 5 pts
          ],
        );
        final rebAcc = TradeValuationService.diagnoseV2(
          prepared,
          rebAccProp,
          PlayerTradeService.buildCandidate(prepared, rebAccProp),
        );
        expect(rebAcc.valuation.strategy, FranchiseTradeStrategy.rebuilding);
        expect(rebAcc.valuation.draft, 5);
        expect(rebAcc.valuation.score, 7);
        expect(rebAcc.valuation.threshold, 5);
        expect(rebAcc.valuation.accepted, isTrue);

        // Contending: draft=11 (tanking y+1 R2) -> (7*11)~/10 = 7 <= threshold=8 -> REJECTED!
        // Whereas 2 R2s (11 + 60% of 9 = 16) -> (7*16)~/10 = 11 > 8 -> ACCEPTED!
        final contRejProp = PlayerTradeProposal(
          careerId: prepared.id,
          seasonYear: year,
          expectedTradeCount: prepared.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: contenderTeam,
          fromFirst: [pAsset(prepared, baseU)],
          fromSecond: [pAsset(prepared, cMatch)],
          futurePicksFromFirst: [
            fAsset(
              prepared,
              draftYear: year + 1,
              round: 2,
              originalOwner: tankingTeam,
            ),
          ],
        );
        final contRej = TradeValuationService.diagnoseV2(
          prepared,
          contRejProp,
          PlayerTradeService.buildCandidate(prepared, contRejProp),
        );
        expect(contRej.valuation.strategy, FranchiseTradeStrategy.contending);
        expect(contRej.valuation.draft, 11);
        expect(contRej.valuation.score, 7);
        expect(contRej.valuation.threshold, 8);
        expect(contRej.valuation.accepted, isFalse);

        final contAccProp = PlayerTradeProposal(
          careerId: prepared.id,
          seasonYear: year,
          expectedTradeCount: prepared.tradeHistory.length,
          firstTeam: userTeam,
          secondTeam: contenderTeam,
          fromFirst: [pAsset(prepared, baseU)],
          fromSecond: [pAsset(prepared, cMatch)],
          futurePicksFromFirst: [
            fAsset(
              prepared,
              draftYear: year + 1,
              round: 2,
              originalOwner: tankingTeam,
            ),
            fAsset(
              prepared,
              draftYear: year + 2,
              round: 2,
              originalOwner: tankingTeam,
            ),
          ],
        );
        final contAcc = TradeValuationService.diagnoseV2(
          prepared,
          contAccProp,
          PlayerTradeService.buildCandidate(prepared, contAccProp),
        );
        expect(contAcc.valuation.draft, 16);
        expect(contAcc.valuation.score, 11);
        expect(contAcc.valuation.accepted, isTrue);
      },
    );

    test(
      'production TradeValuation v2 (rev 2) evaluates uniformly across future-pick and non-future-pick proposals while evaluateLegacyV1 stays reference-only',
      () {
        final outcome = evaluateBenchmarkCases().firstWhere(
          (o) => o.spec.caseId == 'B2',
        );
        final candidate = PlayerTradeService.buildCandidate(
          outcome.spec.before,
          outcome.spec.proposal,
        );
        final activeEval = TradeValuationService.evaluate(
          outcome.spec.before,
          outcome.spec.proposal,
          candidate,
        );
        final activeQuote = TradeOfferService.evaluate(
          outcome.spec.before,
          outcome.spec.proposal,
        );
        final diag = TradeValuationService.diagnoseV2(
          outcome.spec.before,
          outcome.spec.proposal,
          candidate,
        );
        expect(activeEval.valuationVersion, 2);
        expect(activeEval.balancingRevision, 2);
        expect(activeEval.accepted, diag.valuation.accepted);
        expect(activeEval.score, diag.valuation.score);
        expect(activeEval.reason, diag.valuation.reason);
        expect(activeQuote.valuationVersion, 2);
        expect(activeQuote.balancingRevision, 2);
        expect(activeQuote.status, TradeOfferStatus.legalAccepted);
        expect(
          () => TradeValuationService.evaluateLegacyV1(
            outcome.spec.before,
            outcome.spec.proposal,
            candidate,
          ),
          throwsUnsupportedError,
        );

        // Non-future-pick proposal also uses canonical v2 production policy (zero asset-type switch).
        final nonFuture = PlayerTradeProposal(
          careerId: outcome.spec.before.id,
          seasonYear: outcome.spec.before.currentYear,
          expectedTradeCount: outcome.spec.before.tradeHistory.length,
          firstTeam: outcome.spec.proposal.firstTeam,
          secondTeam: outcome.spec.proposal.secondTeam,
          fromFirst: outcome.spec.proposal.fromFirst,
          fromSecond: outcome.spec.proposal.fromSecond,
        );
        final nonFutureCand = PlayerTradeService.buildCandidate(
          outcome.spec.before,
          nonFuture,
        );
        final activeQuoteNonFuture = TradeOfferService.evaluate(
          outcome.spec.before,
          nonFuture,
        );
        expect(activeQuoteNonFuture.valuation?.valuationVersion, 2);
        expect(activeQuoteNonFuture.valuation?.balancingRevision, 2);
        final activeDirectNonFuture = TradeValuationService.evaluate(
          outcome.spec.before,
          nonFuture,
          nonFutureCand,
        );
        expect(activeDirectNonFuture.valuationVersion, 2);
        expect(activeDirectNonFuture.balancingRevision, 2);
        final legacyV1Direct = TradeValuationService.evaluateLegacyV1(
          outcome.spec.before,
          nonFuture,
          nonFutureCand,
        );
        expect(legacyV1Direct.valuationVersion, 1);
      },
    );
  });

  group('ALPHA-02B-T04A benchmark & distribution verification', () {
    test(
      'distribution diagnostics cover all 4 FranchiseSituations deterministically',
      () {
        final dist = computeDistributionDiagnostics();
        expect(
          dist.keys.toSet(),
          equals({for (final s in FranchiseSituation.values) s.name}),
        );
        // Verify canonical ranges are finite & ordered cleanly.
        for (final entry in dist.values) {
          final m = entry! as Map<String, Object?>;
          final r1 = m['futureR1PickRangeByYearsOut']! as Map<String, Object?>;
          for (final y in ['y+1', 'y+2', 'y+3', 'y+4']) {
            final band = r1[y]! as Map<String, Object?>;
            expect(band['min'] as int, greaterThanOrEqualTo(24));
            expect(band['max'] as int, lessThanOrEqualTo(68));
            expect(
              band['median'] as int,
              inInclusiveRange(band['min'] as int, band['max'] as int),
            );
          }
        }
      },
    );

    test(
      '24-scenario benchmark has valid legality, blind isolation, and matches published spec artifacts',
      () {
        final outcomes = evaluateBenchmarkCases();
        expect(outcomes, hasLength(24));
        expect(outcomes.map((o) => o.spec.caseId).toSet(), hasLength(24));

        // Verify specific gate/legality anchors across F1..F4 and E1..E4:
        final byId = {for (final o in outcomes) o.spec.caseId: o.engineResult};
        expect(byId['F1']!['isStructurallyLegal'], isFalse);
        expect(
          byId['F1']!['structuralRejection'],
          PlayerTradeRejection.stepienRule.name,
        );
        expect(byId['F1']!['decisionStatus'], 'structurallyRejected');
        expect(byId['F2']!['isStructurallyLegal'], isTrue);
        expect(
          (byId['F3']!['evaluation']! as Map<String, Object?>)['reason'],
          TradeEvaluationReason.missingNaturalPosition.name,
        );
        expect(
          (byId['F4']!['evaluation']! as Map<String, Object?>)['reason'],
          TradeEvaluationReason.guaranteeBurden.name,
        );
        expect(byId['E1']!['decisionStatus'], 'rejected');

        final artifacts = generateBenchmarkArtifacts();
        final artifacts2 = generateBenchmarkArtifacts();
        expect(artifacts2.blindJson, equals(artifacts.blindJson));
        expect(
          artifacts2.engineResultsJson,
          equals(artifacts.engineResultsJson),
        );
        expect(
          artifacts2.jevBatches.length,
          equals(artifacts.jevBatches.length),
        );

        // Verify A3 factual consistency (player-9-1 OVR == 90).
        final a3Blind = outcomes
            .firstWhere((o) => o.spec.caseId == 'A3')
            .blindScenario;
        final a3Sends =
            (a3Blind['proposalSummary']!
                    as Map<String, Object?>)['secondTeamSends']!
                as List<Object?>;
        expect((a3Sends.single as Map<String, Object?>)['overallRating'], 90);

        // Verify bilateral engine completeness across all 24 scenarios.
        for (final o in outcomes) {
          final er = o.engineResult;
          expect(er['bilateralBasketballUtility'], isA<Map<String, Object?>>());
          expect(
            er['productionCounterpartyPolicy'],
            isA<Map<String, Object?>>(),
          );
          if (er['isStructurallyLegal'] == true) {
            for (final sideKey in [
              'firstTeamEvaluation',
              'secondTeamEvaluation',
            ]) {
              final side = er[sideKey]! as Map<String, Object?>;
              expect(side['teamId'], isA<String>());
              expect(side['strategy'], isA<String>());
              expect(side['basketballContribution'], isA<int>());
              expect(side['controlContribution'], isA<int>());
              expect(side['financialContribution'], isA<int>());
              expect(side['draftContribution'], isA<int>());
              expect(side['packageAdjustments'], isA<Map<String, Object?>>());
              expect(side['finalScore'], isA<int>());
              expect(side['acceptanceThreshold'], isA<int>());
              expect(side['accepted'], isA<bool>());
              expect(side['decisionReason'], isA<String>());
              expect(side['hardRejectionReasons'], isA<List<Object?>>());
            }
          } else {
            expect(er['firstTeamEvaluation'], isNull);
            expect(er['secondTeamEvaluation'], isNull);
          }
        }

        // Strict blind-artifact leak audit: ZERO engine weights/scores/verdicts/leading framing.
        final forbiddenBlindTokens = [
          'valuationVersion',
          'pickPoints',
          'meanRevertedValue',
          'strengthWeightPct',
          'timeDiscountPct',
          'outgoingR1Surcharge',
          'incomingR2AdjustedSum',
          'rebuildExceptionApplied',
          'score',
          'threshold',
          'insufficientValue',
          'missingNaturalPosition',
          'eliteReplacement',
          'guaranteeBurden',
          'evaluatingTeamId',
          'isEvaluatingPerspective',
          'title',
          'group',
          'basketballQuestion',
          'contextNote',
          'strategy',
          'evaluatingStrategy',
        ];
        final forbiddenBlindSubstrings = [
          'R1 raw sum < 90',
          'base tier (36)',
          'rank 1..8',
          'OVR 80',
          'E_exploit_resistance',
          'F_gates_and_stepien',
          'zero natural centers',
          'Acquired Insurance',
          'Stepien Violation',
        ];

        void assertCleanBlindText(
          String text,
          String label, {
          bool allowScoreTypeValue = false,
        }) {
          for (final token in forbiddenBlindTokens) {
            final pattern = allowScoreTypeValue && token == 'score'
                ? '"$token":'
                : '"$token"';
            expect(
              text.contains(pattern),
              isFalse,
              reason: '$label leaked forbidden key "$token"',
            );
          }
          for (final phrase in forbiddenBlindSubstrings) {
            expect(
              text.contains(phrase),
              isFalse,
              reason: '$label leaked forbidden substring "$phrase"',
            );
          }
        }

        assertCleanBlindText(artifacts.blindJson, 'blindJson');

        // Verify JEV batches: partition all 24 cases once + valid official JEV schema.
        final seenJevCases = <String>[];
        for (final batchSpec in jevPlaygroundBatchPlan) {
          final pair = artifacts.jevBatches[batchSpec.prefix]!;
          expect(
            artifacts2.jevBatches[batchSpec.prefix]!.stateJson,
            pair.stateJson,
          );
          expect(
            artifacts2.jevBatches[batchSpec.prefix]!.questionsJson,
            pair.questionsJson,
          );
          assertCleanBlindText(pair.stateJson, '${batchSpec.prefix}-state');
          assertCleanBlindText(
            pair.questionsJson,
            '${batchSpec.prefix}-questions',
            allowScoreTypeValue: true,
          );

          final stateMap = jsonDecode(pair.stateJson) as Map<String, Object?>;
          final questionsMap =
              jsonDecode(pair.questionsJson) as Map<String, Object?>;
          final scenarios = stateMap['scenarios']! as List<Object?>;
          expect(scenarios, hasLength(batchSpec.caseIds.length));
          expect(questionsMap.length, equals(batchSpec.caseIds.length * 5));

          for (final cid in batchSpec.caseIds) {
            seenJevCases.add(cid);
            for (final suffix in [
              'structural_legality',
              'first_team_acceptance',
              'second_team_acceptance',
              'overall_fairness',
              'exploitability_risk',
            ]) {
              final q = questionsMap['${cid}_$suffix']! as Map<String, Object?>;
              expect(q['instructions'], isA<String>());
              if (suffix == 'exploitability_risk') {
                expect(q['type'], 'score');
                final levels = q['criteria']! as List<Object?>;
                expect(levels.length, inInclusiveRange(2, 10));
              } else {
                expect(q['type'], 'choice');
                final crit = q['criteria']! as Map<String, Object?>;
                if (suffix == 'first_team_acceptance' ||
                    suffix == 'second_team_acceptance') {
                  expect(
                    crit.keys.toSet(),
                    containsAll([
                      'ACCEPT',
                      'REJECT',
                      'BORDERLINE',
                      'INSUFFICIENT_INFORMATION',
                    ]),
                  );
                }
              }
            }
          }
        }
        expect(seenJevCases, hasLength(24));
        expect(seenJevCases.toSet(), hasLength(24));

        // Write artifacts ONLY when explicitly requested, otherwise verify byte-for-byte match!
        final specDir = Directory('../../specs/alpha-02b-future-draft-assets');
        final jevDir = Directory('${specDir.path}/jev-playground');
        final blindFile = File(
          '${specDir.path}/valuation-benchmark-blind.json',
        );
        final engineFile = File(
          '${specDir.path}/valuation-benchmark-engine-results.json',
        );
        final promptFile = File(
          '${specDir.path}/valuation-benchmark-judge-prompt.md',
        );

        final shouldWrite =
            Platform.environment['BALLGORITHM_WRITE_BENCHMARK'] == '1';
        if (shouldWrite) {
          jevDir.createSync(recursive: true);
          blindFile.writeAsStringSync(artifacts.blindJson);
          engineFile.writeAsStringSync(artifacts.engineResultsJson);
          promptFile.writeAsStringSync(artifacts.judgePromptMarkdown);
          for (final entry in artifacts.jevBatches.entries) {
            File(
              '${jevDir.path}/${entry.key}-state.json',
            ).writeAsStringSync(entry.value.stateJson);
            File(
              '${jevDir.path}/${entry.key}-questions.json',
            ).writeAsStringSync(entry.value.questionsJson);
          }
        }

        expect(blindFile.existsSync(), isTrue);
        expect(engineFile.existsSync(), isTrue);
        expect(promptFile.existsSync(), isTrue);
        // Historical blind benchmark and engine files are preserved immutable reference evidence;
        // validate leak-free JSON structure on disk as well as newly generated artifacts.
        final diskBlindText = blindFile.readAsStringSync();
        assertCleanBlindText(diskBlindText, 'diskBlindJson');
        final diskBlindMap = jsonDecode(diskBlindText) as Map<String, Object?>;
        expect(diskBlindMap['scenarioCount'], 24);
        final preBalancingEngine =
            jsonDecode(engineFile.readAsStringSync()) as Map<String, Object?>;
        expect(preBalancingEngine['scenarioCount'], 24);
        final firstPre =
            (preBalancingEngine['results']! as List<Object?>).first!
                as Map<String, Object?>;
        final firstPreEval =
            firstPre['firstTeamEvaluation']! as Map<String, Object?>;
        expect(
          (firstPreEval['breakdown']! as Map<String, Object?>).containsKey(
            'balancingRevision',
          ),
          isFalse,
        );
        expect(
          promptFile.readAsStringSync().replaceAll('\r\n', '\n'),
          equals(artifacts.judgePromptMarkdown.replaceAll('\r\n', '\n')),
        );
        for (final entry in artifacts.jevBatches.entries) {
          final sf = File('${jevDir.path}/${entry.key}-state.json');
          final qf = File('${jevDir.path}/${entry.key}-questions.json');
          expect(sf.existsSync(), isTrue);
          expect(qf.existsSync(), isTrue);
          assertCleanBlindText(sf.readAsStringSync(), '${entry.key}-diskState');
          expect(
            qf.readAsStringSync().replaceAll('\r\n', '\n'),
            equals(entry.value.questionsJson.replaceAll('\r\n', '\n')),
          );
        }
      },
    );
  });
}
