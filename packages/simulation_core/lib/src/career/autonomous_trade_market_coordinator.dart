import '../models/ids.dart';
import 'autonomous_trade_candidate_generator.dart';
import 'autonomous_trade_market.dart';
import 'career_phase.dart';
import 'gm_career.dart';
import 'trade_franchise_assessment.dart';
import 'trade_record.dart';
import 'trade_service.dart';
import 'trade_valuation.dart';
import 'trade_window.dart';

/// Observable processing stages for autonomous regular-season trade markets.
enum AutonomousTradeMarketStage {
  assessingFranchises('Assessing franchises.'),
  evaluatingProposals('Evaluating trade proposals.'),
  finalizingTransactions('Finalizing league transactions.'),
  savingCareer('Saving career.');

  const AutonomousTradeMarketStage(this.label);

  final String label;
}

/// Deterministic summary of one autonomous trade market evaluation pass.
final class AutonomousTradeMarketRunResult {
  AutonomousTradeMarketRunResult({
    required this.career,
    required this.market,
    required this.executedMarket,
    required this.candidatesGenerated,
    required this.shortlistSize,
    required this.initialEvaluations,
    required this.structuralRejections,
    required this.initialBilateralAcceptances,
    required this.reevaluationsPerformed,
    required this.contextRebuilds,
    required this.transactionsExecuted,
    required this.executionRejections,
    Iterable<TradeRecord> executedReceipts = const [],
    Map<String, int> stageTimingsUs = const {},
  }) : executedReceipts = List.unmodifiable(executedReceipts),
       stageTimingsUs = Map.unmodifiable(stageTimingsUs);

  final GmCareer career;
  final AutonomousTradeMarketContext? market;
  final bool executedMarket;
  final int candidatesGenerated;
  final int shortlistSize;
  final int initialEvaluations;
  final int structuralRejections;
  final int initialBilateralAcceptances;
  final int reevaluationsPerformed;
  final int contextRebuilds;
  final int transactionsExecuted;
  final int executionRejections;
  final List<TradeRecord> executedReceipts;
  final Map<String, int> stageTimingsUs;
}

/// Coordinates deterministic regular-season autonomous trade market execution.
abstract final class AutonomousTradeMarketCoordinator {
  static const int architecturalMaxTransactionsPerMarket = 6;
  static const int provisionalMaxTransactionsPerMarket = 3;
  static const int maxTransactionsPerFranchisePerMarket = 1;
  static const int maxTransactionsPerFranchisePerSeason = 2;
  static const int maxShortlistEvaluations = 12;
  static const int maxReevaluationsPerMarket = 12;

  /// Returns `true` only when [career] has finalized an eligible scheduled
  /// regular-season checkpoint (`10, 20, 30, 40, 50, 55`) that has neither
  /// completed nor been skipped by migration and whose trade window is open.
  static bool isCheckpointEligible(GmCareer career) {
    if (career.phase != CareerPhase.regularSeason) return false;
    final state = career.regularSeasonState;
    if (state == null || state.schedule == null) return false;
    final completedRound = state.completedRounds;
    if (!AutonomousTradeMarketContext.approvedCheckpoints.contains(
      completedRound,
    )) {
      return false;
    }
    final round = state.schedule!.rounds[completedRound - 1];
    if (round.fixtures.any(
      (fixture) => !state.gameResults.containsKey(fixture.id),
    )) {
      return false;
    }
    final market = AutonomousTradeMarketContext(
      seasonYear: career.currentYear,
      completedRound: completedRound,
    );
    if (career.autonomousTradeMarketCheckpoints.any(
      (entry) => entry.key == market.key,
    )) {
      return false;
    }
    return CareerTradeWindowPolicy.evaluate(career).isOpen;
  }

  /// Processes an eligible checkpoint deterministically, or returns [career]
  /// unchanged (`executedMarket: false`) when no eligible checkpoint is active.
  static AutonomousTradeMarketRunResult processEligibleCheckpoint(
    GmCareer career, {
    int maxTransactionsPerMarket = provisionalMaxTransactionsPerMarket,
    int maxReevaluationsPerMarket =
        AutonomousTradeMarketCoordinator.maxReevaluationsPerMarket,
    void Function(AutonomousTradeMarketStage stage)? onStage,
    AutonomousTradeCandidateGenerationResult Function(
      GmCareer career,
      AutonomousTradeMarketContext market,
      List<TradeFranchiseAssessment> assessments,
      TradeEvaluationContext context,
    )?
    generateCandidatesForTesting,
    AutonomousTradeDecision Function(
      GmCareer career,
      AutonomousTradeCandidate candidate,
      TradeEvaluationContext? context,
    )?
    evaluateCandidateForTesting,
    GmCareer Function(
      GmCareer career,
      AutonomousTradeCandidate candidate,
      AutonomousTradeDecision decision,
    )?
    executeAcceptedForTesting,
  }) {
    if (maxTransactionsPerMarket < 0 ||
        maxTransactionsPerMarket > architecturalMaxTransactionsPerMarket) {
      throw RangeError.range(
        maxTransactionsPerMarket,
        0,
        architecturalMaxTransactionsPerMarket,
        'maxTransactionsPerMarket',
      );
    }
    if (maxReevaluationsPerMarket < 0 ||
        maxReevaluationsPerMarket >
            AutonomousTradeMarketCoordinator.maxReevaluationsPerMarket) {
      throw RangeError.range(
        maxReevaluationsPerMarket,
        0,
        AutonomousTradeMarketCoordinator.maxReevaluationsPerMarket,
        'maxReevaluationsPerMarket',
      );
    }
    if (!isCheckpointEligible(career)) {
      return AutonomousTradeMarketRunResult(
        career: career,
        market: null,
        executedMarket: false,
        candidatesGenerated: 0,
        shortlistSize: 0,
        initialEvaluations: 0,
        structuralRejections: 0,
        initialBilateralAcceptances: 0,
        reevaluationsPerformed: 0,
        contextRebuilds: 0,
        transactionsExecuted: 0,
        executionRejections: 0,
      );
    }

    final completedRound = career.regularSeasonState!.completedRounds;
    final market = AutonomousTradeMarketContext(
      seasonYear: career.currentYear,
      completedRound: completedRound,
    );
    final timingsUs = <String, int>{};
    final sw = Stopwatch()..start();

    onStage?.call(AutonomousTradeMarketStage.assessingFranchises);
    final initialContext = TradeEvaluationContext.forCareer(career);
    timingsUs['contextBuild'] = sw.elapsedMicroseconds;

    sw
      ..reset()
      ..start();
    final assessments = TradeFranchiseAssessmentService.assessLeague(
      career,
      context: initialContext,
    );
    timingsUs['assessLeague'] = sw.elapsedMicroseconds;

    sw
      ..reset()
      ..start();
    final generation = generateCandidatesForTesting != null
        ? generateCandidatesForTesting(
            career,
            market,
            assessments,
            initialContext,
          )
        : AutonomousTradeCandidateGenerator.generate(
            career: career,
            market: market,
            assessments: assessments,
            budget: const AutonomousTradeCandidateBudget(),
            context: initialContext,
          );
    timingsUs['generateCandidates'] = sw.elapsedMicroseconds;

    onStage?.call(AutonomousTradeMarketStage.evaluatingProposals);
    sw
      ..reset()
      ..start();
    var initialEvaluations = 0;
    var structuralRejections = 0;
    final approved =
        <
          ({
            AutonomousTradeCandidate candidate,
            AutonomousTradeDecision decision,
          })
        >[];
    for (final candidate in generation.shortlist.take(
      maxShortlistEvaluations,
    )) {
      initialEvaluations++;
      final decision = evaluateCandidateForTesting != null
          ? evaluateCandidateForTesting(career, candidate, initialContext)
          : AutonomousTradeService.evaluate(
              career,
              candidate,
              context: initialContext,
            );
      if (!decision.structuralValidationPassed) {
        structuralRejections++;
      } else if (decision.accepted) {
        approved.add((candidate: candidate, decision: decision));
      }
    }
    timingsUs['initialEvaluation'] = sw.elapsedMicroseconds;

    onStage?.call(AutonomousTradeMarketStage.finalizingTransactions);
    sw
      ..reset()
      ..start();
    var working = career;
    TradeEvaluationContext? activeContext = initialContext;
    var reevaluationsPerformed = 0;
    var contextRebuilds = 0;
    var transactionsExecuted = 0;
    var executionRejections = 0;
    final executedReceipts = <TradeRecord>[];
    final marketTeamsUsed = <TeamId>{};

    int seasonTradeCountFor(GmCareer current, TeamId teamId) {
      var count = 0;
      for (final record in current.tradeHistory) {
        if (record.seasonYear == current.currentYear &&
            record.origin == TradeRecordOrigin.autonomous &&
            (record.firstTeam == teamId || record.secondTeam == teamId)) {
          count++;
        }
      }
      return count;
    }

    for (final item in approved) {
      if (transactionsExecuted >= maxTransactionsPerMarket) break;
      final candidate = item.candidate;
      final initiator = candidate.initiatingTeamId;
      final counterparty = candidate.counterpartyTeamId;
      if (initiator == working.userFranchiseId ||
          counterparty == working.userFranchiseId) {
        executionRejections++;
        continue;
      }
      if (marketTeamsUsed.contains(initiator) ||
          marketTeamsUsed.contains(counterparty)) {
        continue;
      }
      if (seasonTradeCountFor(working, initiator) >=
              maxTransactionsPerFranchisePerSeason ||
          seasonTradeCountFor(working, counterparty) >=
              maxTransactionsPerFranchisePerSeason) {
        continue;
      }

      var decision = item.decision;
      if (!identical(working, career)) {
        if (reevaluationsPerformed >= maxReevaluationsPerMarket) break;
        if (activeContext == null || !activeContext.isValidFor(working)) {
          activeContext = TradeEvaluationContext.forCareer(working);
          contextRebuilds++;
        }
        reevaluationsPerformed++;
        decision = evaluateCandidateForTesting != null
            ? evaluateCandidateForTesting(working, candidate, activeContext)
            : AutonomousTradeService.evaluate(
                working,
                candidate,
                context: activeContext,
              );
        if (!decision.accepted) {
          executionRejections++;
          continue;
        }
      }

      try {
        working = executeAcceptedForTesting != null
            ? executeAcceptedForTesting(working, candidate, decision)
            : AutonomousTradeService.executeAccepted(
                working,
                candidate,
                decision,
              );
        activeContext = null;
        transactionsExecuted++;
        marketTeamsUsed
          ..add(initiator)
          ..add(counterparty);
        executedReceipts.add(working.tradeHistory.last);
      } on PlayerTradeRejected {
        executionRejections++;
      }
    }
    timingsUs['executionAndRevalidation'] = sw.elapsedMicroseconds;

    working = working.completeAutonomousTradeMarket(market);
    working.validate();

    return AutonomousTradeMarketRunResult(
      career: working,
      market: market,
      executedMarket: true,
      candidatesGenerated: generation.candidates.length,
      shortlistSize: generation.shortlist.length,
      initialEvaluations: initialEvaluations,
      structuralRejections: structuralRejections,
      initialBilateralAcceptances: approved.length,
      reevaluationsPerformed: reevaluationsPerformed,
      contextRebuilds: contextRebuilds,
      transactionsExecuted: transactionsExecuted,
      executionRejections: executionRejections,
      executedReceipts: executedReceipts,
      stageTimingsUs: timingsUs,
    );
  }
}
