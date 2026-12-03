import 'dart:convert';
import 'dart:io';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';
import 'package:test/test.dart';

import '../support/t04b_balancing_helper.dart';
import '../support/valuation_benchmark_suite.dart';

void main() {
  group('ALPHA-02B-T04B-03B consolidated balancing & holdout validation', () {
    test(
      'smooth R1 rank curve removes cliffs, preserves monotonicity & bounds [24, 68], and protects A1',
      () {
        for (var y = 1; y <= 4; y++) {
          for (var r = 1; r <= 30; r++) {
            final res = TradeValuationService.valueFuturePick(
              yearsOut: y,
              round: 1,
              projectedRank: r,
            );
            expect(res.pickPoints, inInclusiveRange(24, 68));
            if (r < 30) {
              final next = TradeValuationService.valueFuturePick(
                yearsOut: y,
                round: 1,
                projectedRank: r + 1,
              );
              expect(next.pickPoints, greaterThanOrEqualTo(res.pickPoints));
              if (y == 1) {
                expect(next.pickPoints - res.pickPoints, lessThanOrEqualTo(3));
              }
            }
          }
        }
      },
    );

    test(
      'consolidated comparison, 4-seed fresh holdout, and multi-season legal sequence pass cleanly',
      () {
        final comp = computeConsolidatedBalancingComparison();
        final jsonText =
            '${const JsonEncoder.withIndent('  ').convert(comp)}\n';
        final outFile = File(
          '../../specs/alpha-02b-future-draft-assets/t04b-balancing-comparison.json',
        );
        if (Platform.environment['BALLGORITHM_WRITE_T04B_03B'] == '1') {
          outFile.writeAsStringSync(jsonText);
        }
        expect(outFile.existsSync(), isTrue);
        expect(
          outFile.readAsStringSync().replaceAll('\r\n', '\n'),
          equals(jsonText.replaceAll('\r\n', '\n')),
        );

        // Standings volatility reductions on 5 baseline seeds and 4 holdout seeds:
        final vol = comp['standingsVolatility']! as Map<String, Object?>;
        final baseAfter = vol['baseline5SeedsAfter']! as Map<String, Object?>;
        final base910 = baseAfter['R9_to_R10']! as Map<String, Object?>;
        expect(base910['maxRankShift'] as int, lessThanOrEqualTo(5));
        expect(base910['maxY1R1Delta'] as int, lessThanOrEqualTo(8));
        expect(base910['projectionOnlyFlips'] as int, lessThanOrEqualTo(5));

        final holdAfter =
            vol['freshHoldout4SeedsAfter']! as Map<String, Object?>;
        final hold910 = holdAfter['R9_to_R10']! as Map<String, Object?>;
        expect(holdAfter['totalTeamsEvaluated'], 120);
        expect(hold910['maxY1R1Delta'] as int, lessThanOrEqualTo(10));

        // Adaptive v2 strategy protects early contender slump while v1 stays static:
        final strat = comp['adaptiveStrategyBehavior']! as Map<String, Object?>;
        final slump =
            strat['contenderSustainedSlumpAdaptation']! as Map<String, Object?>;
        expect(slump['R5_0_5'], FranchiseTradeStrategy.contending.name);
        expect(slump['R40_6_34'], FranchiseTradeStrategy.rebuilding.name);
        final v1Static =
            strat['v1StaticStrategyPreserved']! as Map<String, Object?>;
        expect(
          v1Static['slumpR40Team1V1'],
          FranchiseTradeStrategy.contending.name,
        );
        expect(
          v1Static['surgeR40Team26V1'],
          FranchiseTradeStrategy.rebuilding.name,
        );

        // Multi-season legal rollover/retrade continuity preserves originalOwner & validates:
        final ms =
            comp['multiSeasonLegalSequenceAudit']! as Map<String, Object?>;
        expect(ms['step2Year2CounterpartyAccepted'], isTrue);
        expect(ms['step2PickOriginalOwnerAfterRetrade'], 'team-2');
        expect(ms['step2PickCurrentOwnerAfterRetrade'], 'team-17');

        // A1 safeguard preserved:
        final a1 = evaluateBenchmarkCases()
            .firstWhere((o) => o.spec.caseId == 'A1')
            .engineResult;
        expect(
          (a1['firstTeamEvaluation']! as Map<String, Object?>)['accepted'],
          isTrue,
        );
        expect(
          (a1['secondTeamEvaluation']!
              as Map<String, Object?>)['hardRejectionReasons'],
          equals([TradeEvaluationReason.eliteReplacement.name]),
        );

        // Production TradeValuation v2 (rev 2) is active and matches diagnoseV2, while evaluateLegacyV1 still gates future picks:
        final b2 = evaluateBenchmarkCases().firstWhere(
          (o) => o.spec.caseId == 'B2',
        );
        final cand = PlayerTradeService.buildCandidate(
          b2.spec.before,
          b2.spec.proposal,
        );
        final diagB2 = TradeValuationService.diagnoseV2(
          b2.spec.before,
          b2.spec.proposal,
          cand,
        );
        final prodEval = TradeValuationService.evaluate(
          b2.spec.before,
          b2.spec.proposal,
          cand,
        );
        expect(prodEval.valuationVersion, 2);
        expect(prodEval.balancingRevision, 2);
        expect(prodEval.accepted, diagB2.valuation.accepted);
        expect(prodEval.score, diagB2.valuation.score);
        expect(prodEval.reason, diagB2.valuation.reason);
        final prodQuote = TradeOfferService.evaluate(
          b2.spec.before,
          b2.spec.proposal,
        );
        expect(prodQuote.status, TradeOfferStatus.legalAccepted);
        expect(prodQuote.valuationVersion, 2);
        expect(prodQuote.balancingRevision, 2);
        final a1Quote = TradeOfferService.evaluate(
          evaluateBenchmarkCases()
              .firstWhere((o) => o.spec.caseId == 'A1')
              .spec
              .before,
          evaluateBenchmarkCases()
              .firstWhere((o) => o.spec.caseId == 'A1')
              .spec
              .proposal,
        );
        expect(a1Quote.status, TradeOfferStatus.legalRejected);
        expect(
          () => TradeValuationService.evaluateLegacyV1(
            b2.spec.before,
            b2.spec.proposal,
            cand,
          ),
          throwsUnsupportedError,
        );
      },
    );
  });
}
