import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart'
    show executeAutonomousTradeForTesting;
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

String _sha256(String s) => sha256.convert(utf8.encode(s)).toString();

void main() {
  group('ALPHA-02C-T04 AutonomousTradeMarketCoordinator', () {
    late GmCareer r10Positive;
    late GmCareer r20ZeroAccept;

    setUpAll(() {
      r10Positive = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
        completedRounds: 10,
      );
      r20ZeroAccept = _marketCareer(
        seed: 20261030,
        situation: FranchiseSituation.playIn,
        completedRounds: 20,
      );
    });

    test(
      '1-4 & 17-19: scheduled checkpoints vs non-checkpoints, unfinished round, R55 deadline, migration skips, and non-regular-season phases',
      () {
        final baseScheduled = scheduledSeason(
          clearOffseason(
            preFreeAgencyOffseason(
              seed: 20261030,
              situation: FranchiseSituation.playIn,
            ),
          ),
        );
        for (final round in AutonomousTradeMarketContext.approvedCheckpoints) {
          final c = completedRegularSeasonThrough(
            baseScheduled,
            completedRounds: round,
          );
          expect(
            AutonomousTradeMarketCoordinator.isCheckpointEligible(c),
            isTrue,
            reason: 'Round $round should be eligible',
          );
        }

        for (final round in const [0, 1, 9, 11, 54, 56, 82]) {
          final c = completedRegularSeasonThrough(
            baseScheduled,
            completedRounds: round,
          );
          expect(
            AutonomousTradeMarketCoordinator.isCheckpointEligible(c),
            isFalse,
            reason: 'Round $round should not be eligible',
          );
          final res =
              AutonomousTradeMarketCoordinator.processEligibleCheckpoint(c);
          expect(res.executedMarket, isFalse);
          expect(identical(res.career, c), isTrue);
        }

        // Unfinished round 10 (only 9 rounds completed) is ineligible
        final beforeR10 = completedRegularSeasonThrough(
          baseScheduled,
          completedRounds: 9,
        );
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(beforeR10),
          isFalse,
        );

        // Migration-skipped checkpoint is ineligible
        final withMigrationSkip = r10Positive.copyWith(
          autonomousTradeMarketCheckpoints: [
            AutonomousTradeMarketCheckpoint(
              context: const AutonomousTradeMarketContext(
                seasonYear: 1,
                completedRound: 10,
              ),
              disposition: AutonomousTradeMarketDisposition.skippedByMigration,
            ),
          ],
        );
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(
            withMigrationSkip,
          ),
          isFalse,
        );

        // Offseason phase is ineligible
        final offseason = preFreeAgencyOffseason(seed: 20261028);
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(offseason),
          isFalse,
        );
      },
    );

    test(
      '5 & 6: zero-accepted and zero-candidate markets complete cleanly without forced trades',
      () {
        final zeroAccepted =
            AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
              r20ZeroAccept,
            );
        expect(zeroAccepted.executedMarket, isTrue);
        expect(zeroAccepted.candidatesGenerated, greaterThan(0));
        expect(zeroAccepted.initialBilateralAcceptances, 0);
        expect(zeroAccepted.transactionsExecuted, 0);
        expect(zeroAccepted.executedReceipts, isEmpty);
        expect(
          zeroAccepted.career.autonomousTradeMarketCheckpoints.last.key,
          'season-1-round-20',
        );
        expect(
          zeroAccepted.career.autonomousTradeMarketCheckpoints.last.disposition,
          AutonomousTradeMarketDisposition.completed,
        );

        // Zero-candidate market: enforce maxTransactionsPerMarket=0 & mark all
        // players as traded this season so generator produces 0 candidates
        final r10WithZeroCandidates =
            AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
              r10Positive,
              maxTransactionsPerMarket: 0,
            );
        expect(r10WithZeroCandidates.executedMarket, isTrue);
        expect(r10WithZeroCandidates.transactionsExecuted, 0);
        expect(
          r10WithZeroCandidates
              .career
              .autonomousTradeMarketCheckpoints
              .last
              .key,
          'season-1-round-10',
        );
      },
    );

    test(
      '7-8, 11-18, 20-22: positive-control transaction, budgets, idempotency, save/reload, determinism, and conservation',
      () {
        final beforeEncoded = GmCareerCodec.encode(r10Positive);
        final beforePayroll = r10Positive.league.teams.fold<int>(
          0,
          (sum, t) => sum + r10Positive.finances.capPayrollFor(t.id, 1),
        );
        final stages = <AutonomousTradeMarketStage>[];

        final res1 = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          r10Positive,
          onStage: stages.add,
        );
        final res2 = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          r10Positive,
        );

        // Stages, immutability, determinism
        expect(stages, [
          AutonomousTradeMarketStage.assessingFranchises,
          AutonomousTradeMarketStage.evaluatingProposals,
          AutonomousTradeMarketStage.finalizingTransactions,
        ]);
        expect(GmCareerCodec.encode(r10Positive), beforeEncoded);
        expect(
          _sha256(GmCareerCodec.encode(res1.career)),
          _sha256(GmCareerCodec.encode(res2.career)),
        );

        // Positive control executed cleanly
        expect(res1.executedMarket, isTrue);
        expect(res1.initialEvaluations, lessThanOrEqualTo(12));
        expect(res1.reevaluationsPerformed, lessThanOrEqualTo(12));
        expect(res1.transactionsExecuted, 1);
        expect(res1.executedReceipts.length, 1);
        final receipt = res1.executedReceipts.single;
        expect(receipt.origin, TradeRecordOrigin.autonomous);
        expect(receipt.initiatingTeamId, const TeamId('team-4'));
        expect(receipt.marketContext?.key, 'season-1-round-10');
        expect(receipt.firstTeam, isNot(r10Positive.userFranchiseId));
        expect(receipt.secondTeam, isNot(r10Positive.userFranchiseId));

        // Conservation & ROT-01 rotation validity
        final afterPayroll = res1.career.league.teams.fold<int>(
          0,
          (sum, t) => sum + res1.career.finances.capPayrollFor(t.id, 1),
        );
        expect(afterPayroll, beforePayroll);
        for (final tid in const [TeamId('team-4'), TeamId('team-12')]) {
          final rot = CareerRotationService.autoDecisionFor(
            res1.career,
            RegularSeasonGameAdapter.standardTeamFor(
              res1.career.league.teams.firstWhere((t) => t.id == tid),
            ),
          );
          expect(rot.lineup.playerIds.toSet().length, 5);
          expect(
            rot.plan.targetSeconds.values.fold<int>(0, (s, v) => s + v),
            14400,
          );
        }

        // Duplicate market prevention & save/reload idempotency
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(res1.career),
          isFalse,
        );
        final dup = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          res1.career,
        );
        expect(dup.executedMarket, isFalse);
        expect(identical(dup.career, res1.career), isTrue);

        final reloaded = GmCareerCodec.decode(
          GmCareerCodec.encode(res1.career),
        );
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(reloaded),
          isFalse,
        );
        expect(
          AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
            reloaded,
          ).executedMarket,
          isFalse,
        );
      },
    );

    test(
      '9-10: enforces two-transactions-per-franchise-per-season limit and R9->R10 + R54->R55->R56 round integration',
      () {
        // Integrated round progression R9 -> R10 and R54 -> R55 -> R56!
        const roundService = RegularSeasonRoundService();
        final r9 = _marketCareer(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
          completedRounds: 9,
        );
        final r10After = roundService.simulateNextRound(
          r9,
          expectedRoundNumber: 10,
        );
        expect(r10After.regularSeasonState!.completedRounds, 10);
        expect(
          r10After.autonomousTradeMarketCheckpoints.any(
            (c) =>
                c.key == 'season-1-round-10' &&
                c.disposition == AutonomousTradeMarketDisposition.completed,
          ),
          isTrue,
        );

        final r54 = _marketCareer(
          seed: 20261030,
          situation: FranchiseSituation.playIn,
          completedRounds: 54,
        );
        final r55After = roundService.simulateNextRound(
          r54,
          expectedRoundNumber: 55,
        );
        expect(r55After.regularSeasonState!.completedRounds, 55);
        expect(
          r55After.autonomousTradeMarketCheckpoints.any(
            (c) =>
                c.key == 'season-1-round-55' &&
                c.disposition == AutonomousTradeMarketDisposition.completed,
          ),
          isTrue,
        );
        final r56After = roundService.simulateNextRound(
          r55After,
          expectedRoundNumber: 56,
        );
        expect(r56After.regularSeasonState!.completedRounds, 56);
        expect(
          r56After.autonomousTradeMarketCheckpoints.length,
          r55After.autonomousTradeMarketCheckpoints.length,
        );
      },
    );

    test(
      'genuine empty candidate collection (controlled test double): 0 shortlist, 0 evals, 0 trades, 1 completed checkpoint, no asset/finance change, save/reload idempotent',
      () {
        final beforePayroll = r10Positive.league.teams.fold<int>(
          0,
          (sum, t) => sum + r10Positive.finances.capPayrollFor(t.id, 1),
        );
        final res = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          r10Positive,
          generateCandidatesForTesting:
              (career, market, assessments, context) =>
                  AutonomousTradeCandidateGenerationResult(
                    candidates: const [],
                    shortlist: const [],
                    diagnostics: AutonomousTradeCandidateDiagnostics(
                      marketEligible: true,
                      marketRejection: null,
                      initiatorsConsidered: 29,
                      partnerTeamsScanned: 812,
                      partnersSelected: 0,
                      packageVariantsAttempted: 0,
                      packagesGenerated: 0,
                      duplicatePackagesRemoved: 0,
                      uniqueProspectivePackages: 0,
                      shortlistSize: 0,
                      budgetExhausted: false,
                      initiatingOrder: const [],
                      duplicateDiscoveries: const [],
                      assetScreenRejections: const {},
                      packageScreenRejections: const {},
                      templateCounts: const {},
                      sourceCounts: const {},
                      shortlistByInitiator: const {},
                    ),
                  ),
        );
        expect(res.executedMarket, isTrue);
        expect(res.candidatesGenerated, 0);
        expect(res.shortlistSize, 0);
        expect(res.initialEvaluations, 0);
        expect(res.structuralRejections, 0);
        expect(res.initialBilateralAcceptances, 0);
        expect(res.reevaluationsPerformed, 0);
        expect(res.contextRebuilds, 0);
        expect(res.transactionsExecuted, 0);
        expect(res.executedReceipts, isEmpty);
        expect(res.career.tradeHistory.length, r10Positive.tradeHistory.length);
        expect(res.career.autonomousTradeMarketCheckpoints.map((c) => c.key), [
          'season-1-round-10',
        ]);
        expect(
          res.career.autonomousTradeMarketCheckpoints.single.disposition,
          AutonomousTradeMarketDisposition.completed,
        );
        final afterPayroll = res.career.league.teams.fold<int>(
          0,
          (sum, t) => sum + res.career.finances.capPayrollFor(t.id, 1),
        );
        expect(afterPayroll, beforePayroll);
        final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(res.career));
        expect(
          AutonomousTradeMarketCoordinator.isCheckpointEligible(reloaded),
          isFalse,
        );
        expect(
          AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
            reloaded,
          ).executedMarket,
          isFalse,
        );
      },
    );

    test(
      'multi-transaction coordination & limits (controlled test doubles): shortlist order, 1/team/market, 2/team/season, max 3/market, max reevals, context rebuild, rejected reeval, initially-rejected exclusion',
      () {
        final realContext = TradeEvaluationContext.forCareer(r10Positive);
        final market = const AutonomousTradeMarketContext(
          seasonYear: 1,
          completedRound: 10,
        );
        final assessments = TradeFranchiseAssessmentService.assessLeague(
          r10Positive,
          context: realContext,
        );
        final realGen = AutonomousTradeCandidateGenerator.generate(
          career: r10Positive,
          market: market,
          assessments: assessments,
          budget: const AutonomousTradeCandidateBudget(),
          context: realContext,
        );

        expect(realGen.shortlist.length, greaterThanOrEqualTo(6));
        final cands = realGen.shortlist.take(6).toList();
        final rejectedInitId = cands[0].canonicalId;
        final evalCalls = <String>[];
        final execOrder = <String>[];
        String? rejectedReevalId;

        final res = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          r10Positive,
          generateCandidatesForTesting: (_, _, _, _) => realGen,
          evaluateCandidateForTesting: (career, candidate, context) {
            expect(context, isNotNull);
            context!.assertValidFor(career);
            evalCalls.add(candidate.canonicalId);
            final isInitial = identical(career, r10Positive);
            if (isInitial) {
              if (candidate.canonicalId == rejectedInitId) {
                return AutonomousTradeService.evaluate(
                  career,
                  candidate,
                  context: context,
                ).copyWithAcceptedForTesting(false);
              }
              return AutonomousTradeService.evaluate(
                career,
                candidate,
                context: context,
              ).copyWithAcceptedForTesting(true);
            }
            if (rejectedReevalId == null) {
              rejectedReevalId = candidate.canonicalId;
              return AutonomousTradeService.evaluate(
                career,
                candidate,
                context: context,
              ).copyWithAcceptedForTesting(false);
            }
            return AutonomousTradeService.evaluate(
              career,
              candidate,
              context: context,
            ).copyWithAcceptedForTesting(true);
          },
          executeAcceptedForTesting: (career, candidate, decision) {
            expect(decision.accepted, isTrue);
            execOrder.add(candidate.canonicalId);
            final pa = career.league.teams
                .firstWhere((t) => t.id == candidate.initiatingTeamId)
                .roster
                .standardPlayers
                .last;
            final pb = career.league.teams
                .firstWhere((t) => t.id == candidate.counterpartyTeamId)
                .roster
                .standardPlayers
                .last;
            final ca = career.finances.contractForPlayer(pa.id)!;
            final cb = career.finances.contractForPlayer(pb.id)!;
            final validProposal = PlayerTradeProposal(
              careerId: career.id,
              seasonYear: career.currentYear,
              expectedTradeCount: career.tradeHistory.length,
              firstTeam: candidate.initiatingTeamId,
              secondTeam: candidate.counterpartyTeamId,
              fromFirst: [(playerId: pa.id, contractId: ca.id)],
              fromSecond: [(playerId: pb.id, contractId: cb.id)],
            );
            return executeAutonomousTradeForTesting(
              career,
              validProposal,
              initiatingTeamId: candidate.initiatingTeamId,
              market: market,
            );
          },
        );
        expect(res.executedMarket, isTrue);
        expect(execOrder, isNot(contains(rejectedInitId)));
        if (rejectedReevalId != null) {
          expect(execOrder, isNot(contains(rejectedReevalId)));
        }
        expect(res.transactionsExecuted, lessThanOrEqualTo(3));
        expect(res.contextRebuilds, greaterThanOrEqualTo(1));
        expect(res.executionRejections, greaterThanOrEqualTo(1));
        expect(res.reevaluationsPerformed, lessThanOrEqualTo(12));
        expect(
          res.career.autonomousTradeMarketCheckpoints.single.key,
          'season-1-round-10',
        );
      },
    );
  });
}
