import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _marketCareer({
  int seed = 20261028,
  FranchiseSituation situation = FranchiseSituation.tanking,
  int completedRounds = 10,
}) {
  final opening = preFreeAgencyOffseason(seed: seed, situation: situation);
  final scheduled = scheduledSeason(clearOffseason(opening));
  return completedRegularSeasonThrough(
    scheduled,
    completedRounds: completedRounds,
  );
}

String _sha256(Object? value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

void main() {
  group('PERF-01 TradeEvaluationContext & equivalence', () {
    late GmCareer careerR10;
    late GmCareer careerOther;

    setUpAll(() {
      careerR10 = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
        completedRounds: 10,
      );
      careerOther = _marketCareer(
        seed: 20261030,
        situation: FranchiseSituation.playIn,
        completedRounds: 20,
      );
    });

    test(
      '1-5 & 13-15: uncached vs context-optimized equivalence, ordering, valuation parity, repeated stability, no mutation, and budget preservation',
      () {
        final beforeJson = GmCareerCodec.encode(careerR10);
        final market = AutonomousTradeMarketContext(
          seasonYear: careerR10.currentYear,
          completedRound: careerR10.regularSeasonState!.completedRounds,
        );

        final uncachedAssessments =
            TradeFranchiseAssessmentService.assessLeague(careerR10);
        final uncachedGen = AutonomousTradeCandidateGenerator.generate(
          career: careerR10,
          market: market,
          assessments: uncachedAssessments,
          budget: const AutonomousTradeCandidateBudget(),
        );
        final uncachedDecisions = [
          for (final c in uncachedGen.shortlist)
            AutonomousTradeService.evaluate(careerR10, c),
        ];

        final context = TradeEvaluationContext.forCareer(careerR10);
        final optAssessments = TradeFranchiseAssessmentService.assessLeague(
          careerR10,
          context: context,
        );
        final optGen = AutonomousTradeCandidateGenerator.generate(
          career: careerR10,
          market: market,
          assessments: optAssessments,
          budget: const AutonomousTradeCandidateBudget(),
          context: context,
        );
        final optDecisions = [
          for (final c in optGen.shortlist)
            AutonomousTradeService.evaluate(careerR10, c, context: context),
        ];

        // Repeated evaluation on identical state
        final optGen2 = AutonomousTradeCandidateGenerator.generate(
          career: careerR10,
          market: market,
          assessments: optAssessments,
          budget: const AutonomousTradeCandidateBudget(),
          context: context,
        );
        expect(
          [for (final c in optGen2.shortlist) c.canonicalId],
          [for (final c in optGen.shortlist) c.canonicalId],
        );

        // 1-4: Exact equivalence of assessments, candidates, shortlist, valuations
        expect(
          _sha256([for (final a in optAssessments) a.toJson()]),
          _sha256([for (final a in uncachedAssessments) a.toJson()]),
        );
        expect(
          [for (final c in optGen.candidates) c.canonicalId],
          [for (final c in uncachedGen.candidates) c.canonicalId],
        );
        expect(
          [for (final c in optGen.shortlist) c.canonicalId],
          [for (final c in uncachedGen.shortlist) c.canonicalId],
        );
        for (var i = 0; i < uncachedDecisions.length; i++) {
          final u = uncachedDecisions[i];
          final o = optDecisions[i];
          expect(o.candidateId, u.candidateId);
          expect(o.structuralValidationPassed, u.structuralValidationPassed);
          expect(o.structuralRejection, u.structuralRejection);
          expect(o.accepted, u.accepted);
          expect(o.rejection, u.rejection);
          expect(o.proposalDigest, u.proposalDigest);
          expect(
            o.initiatingEvaluation?.valuation.score,
            u.initiatingEvaluation?.valuation.score,
          );
          expect(
            o.initiatingEvaluation?.valuation.threshold,
            u.initiatingEvaluation?.valuation.threshold,
          );
          expect(
            o.initiatingEvaluation?.valuation.reason,
            u.initiatingEvaluation?.valuation.reason,
          );
          expect(
            o.counterpartyEvaluation?.valuation.score,
            u.counterpartyEvaluation?.valuation.score,
          );
          expect(
            o.counterpartyEvaluation?.valuation.threshold,
            u.counterpartyEvaluation?.valuation.threshold,
          );
          expect(
            o.counterpartyEvaluation?.valuation.reason,
            u.counterpartyEvaluation?.valuation.reason,
          );
        }

        // 13: No input-career mutation
        expect(GmCareerCodec.encode(careerR10), beforeJson);

        // 14 & 15: Bounded context & approved work budgets
        expect(context.strategiesByTeam.length, 30);
        expect(optGen.diagnostics.initiatorsConsidered, lessThanOrEqualTo(29));
        expect(
          optGen.diagnostics.packageVariantsAttempted,
          lessThanOrEqualTo(174),
        );
        expect(optGen.shortlist.length, lessThanOrEqualTo(12));
      },
    );

    test(
      '6-9: distinct career isolation, save/reload invalidation, standings/strategy change, and roster/contract change',
      () {
        final context = TradeEvaluationContext.forCareer(careerR10);
        expect(context.isValidFor(careerR10), isTrue);

        // 6: Distinct career isolation
        expect(context.isValidFor(careerOther), isFalse);
        expect(
          () => TradeFranchiseAssessmentService.assessLeague(
            careerOther,
            context: context,
          ),
          throwsStateError,
        );

        // 7: Save/reload boundary
        final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(careerR10));
        expect(context.isValidFor(reloaded), isFalse);
        final genOther = AutonomousTradeCandidateGenerator.generate(
          career: reloaded,
          market: AutonomousTradeMarketContext(
            seasonYear: reloaded.currentYear,
            completedRound: reloaded.regularSeasonState!.completedRounds,
          ),
          assessments: TradeFranchiseAssessmentService.assessLeague(reloaded),
          budget: const AutonomousTradeCandidateBudget(),
        );
        expect(
          () => AutonomousTradeService.evaluate(
            reloaded,
            genOther.shortlist.first,
            context: context,
          ),
          throwsStateError,
        );

        // 8: Changed standings / round progression
        final advanced = completedRegularSeasonThrough(
          careerR10,
          completedRounds: 11,
        );
        expect(context.isValidFor(advanced), isFalse);

        // 9: Changed roster and contract state
        final opening = preFreeAgencyOffseason(
          seed: 41022,
          situation: FranchiseSituation.tanking,
        );
        final openingCtx = TradeEvaluationContext.forCareer(opening);
        final rebuilding = TradeFranchiseAssessmentService.assessLeague(
          opening,
        ).firstWhere((a) => a.strategy == FranchiseTradeStrategy.rebuilding);
        final fa = opening.freeAgentPool.entries.first;
        final acquired = const FreeAgentAcquisitionService().acquire(
          career: opening,
          teamId: rebuilding.teamId,
          freeAgentId: fa.id,
          category: RosterCategory.standard,
          durationYears: 1,
          agreedFirstYearSalary: FinancialRules.minimumSalary,
        );
        expect(openingCtx.isValidFor(acquired), isFalse);
      },
    );

    test(
      '10-12 & 16: positive-control transaction, pick ownership & context invalidation, human trade compatibility, and ROT-01 rotation preservation',
      () {
        final context = TradeEvaluationContext.forCareer(careerR10);
        final market = AutonomousTradeMarketContext(
          seasonYear: careerR10.currentYear,
          completedRound: careerR10.regularSeasonState!.completedRounds,
        );
        final assessments = TradeFranchiseAssessmentService.assessLeague(
          careerR10,
          context: context,
        );
        final generation = AutonomousTradeCandidateGenerator.generate(
          career: careerR10,
          market: market,
          assessments: assessments,
          budget: const AutonomousTradeCandidateBudget(),
          context: context,
        );
        final decisions = [
          for (final c in generation.shortlist)
            AutonomousTradeService.evaluate(careerR10, c, context: context),
        ];
        final accepted = decisions.firstWhere((d) => d.accepted);
        final candidate = generation.shortlist.firstWhere(
          (c) => c.canonicalId == accepted.candidateId,
        );
        expect(
          candidate.canonicalId,
          '39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519',
        );
        expect(accepted.initiatingEvaluation!.valuation.score, 10);
        expect(accepted.initiatingEvaluation!.valuation.threshold, 6);
        expect(accepted.counterpartyEvaluation!.valuation.score, 10);
        expect(accepted.counterpartyEvaluation!.valuation.threshold, 5);

        final beforeJson = GmCareerCodec.encode(careerR10);
        final after = AutonomousTradeService.executeAccepted(
          careerR10,
          candidate,
          accepted,
        );
        expect(GmCareerCodec.encode(careerR10), beforeJson);
        expect(after.tradeHistory.length, careerR10.tradeHistory.length + 1);
        expect(after.tradeHistory.last.origin, TradeRecordOrigin.autonomous);

        // 10 & 11: Pick ownership updated and prior context invalidated
        expect(context.isValidFor(after), isFalse);
        final movedPick = after.futureDraftPicks.pickFor(
          draftYear: 2,
          round: 2,
          originalOwnerTeamId: const TeamId('team-4'),
        );
        expect(movedPick?.currentOwnerTeamId, const TeamId('team-12'));
        expect(
          () => AutonomousTradeService.executeAccepted(
            after,
            candidate,
            accepted,
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.staleProposal,
            ),
          ),
        );

        // Save/reload equivalence
        final afterEncoded = GmCareerCodec.encode(after);
        expect(
          GmCareerCodec.encode(GmCareerCodec.decode(afterEncoded)),
          afterEncoded,
        );

        // 12: Human trade compatibility
        final userTeam = careerR10.userTeam;
        final partnerTeam = careerR10.league.teams.firstWhere(
          (t) => t.id != careerR10.userFranchiseId,
        );
        final userPlayer = userTeam.roster.standardPlayers.last;
        final partnerPlayer = partnerTeam.roster.standardPlayers.last;
        final userContract = careerR10.finances.contractForPlayer(
          userPlayer.id,
        )!;
        final partnerContract = careerR10.finances.contractForPlayer(
          partnerPlayer.id,
        )!;
        final humanProposal = PlayerTradeProposal(
          careerId: careerR10.id,
          seasonYear: careerR10.currentYear,
          expectedTradeCount: careerR10.tradeHistory.length,
          firstTeam: userTeam.id,
          secondTeam: partnerTeam.id,
          fromFirst: [(playerId: userPlayer.id, contractId: userContract.id)],
          fromSecond: [
            (playerId: partnerPlayer.id, contractId: partnerContract.id),
          ],
        );
        final preparedHuman = PlayerTradeService.buildCandidate(
          careerR10,
          humanProposal,
        );
        expect(
          preparedHuman.tradeHistory.length,
          careerR10.tradeHistory.length + 1,
        );

        // 16: Automatic rotation behavior preserved
        final autoDecision = CareerRotationService.autoDecisionFor(
          after,
          RegularSeasonGameAdapter.standardTeamFor(
            after.league.teams.firstWhere(
              (t) => t.id == const TeamId('team-4'),
            ),
          ),
        );
        expect(autoDecision.lineup.playerIds.toSet().length, 5);
        expect(
          autoDecision.plan.targetSeconds.values.fold<int>(0, (s, t) => s + t),
          14400,
        );
      },
    );
  });
}
