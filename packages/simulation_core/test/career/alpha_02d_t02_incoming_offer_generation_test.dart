import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _marketCareer({
  required int seed,
  required FranchiseSituation situation,
  required int completedRounds,
}) {
  final opening = preFreeAgencyOffseason(seed: seed, situation: situation);
  return completedRegularSeasonThrough(
    scheduledSeason(clearOffseason(opening)),
    completedRounds: completedRounds,
  );
}

void main() {
  test('production incoming generation retains genuine AI willingness', () {
    final career = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 10,
    );
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          career,
          maxTransactionsPerMarket: 0,
        ).career;
    final context = TradeEvaluationContext.forCareer(afterAiMarket);
    final assessments = TradeFranchiseAssessmentService.assessLeague(
      afterAiMarket,
      context: context,
    );
    final recipient = TradeFranchiseAssessmentService.assessIncomingRecipient(
      afterAiMarket,
      context,
    );
    const market = AutonomousTradeMarketContext(
      seasonYear: 1,
      completedRound: 10,
    );

    final generated = IncomingTradeCandidateGenerator.generate(
      career: afterAiMarket,
      market: market,
      assessments: assessments,
      recipientAssessment: recipient,
      budget: const IncomingTradeCandidateBudget(),
      context: context,
    );
    expect(generated.diagnostics.proposersAssessed, 29);
    expect(
      generated.diagnostics.variantsConsidered,
      lessThanOrEqualTo(29 * 16),
    );
    expect(
      generated.diagnostics.variantsConsideredByProposer.values.every(
        (count) => count <= 16,
      ),
      isTrue,
    );
    expect(generated.diagnostics.candidateAttempts, lessThanOrEqualTo(58));
    expect(generated.shortlist.length, lessThanOrEqualTo(6));
    expect(
      generated.diagnostics.templateCounts.values.fold(0, (a, b) => a + b),
      generated.diagnostics.variantsConsidered,
    );
    expect(
      generated.diagnostics.strategyCandidateCounts.values.fold(
        0,
        (a, b) => a + b,
      ),
      generated.diagnostics.candidatesGenerated,
    );
    final zeroShortlist = IncomingTradeCandidateGenerator.generate(
      career: afterAiMarket,
      market: market,
      assessments: assessments,
      recipientAssessment: recipient,
      budget: const IncomingTradeCandidateBudget(maxShortlist: 0),
      context: context,
    );
    expect(zeroShortlist.shortlist, isEmpty);
    expect(
      generated.shortlist
          .map((candidate) => candidate.candidate.initiatingTeamId)
          .toSet(),
      hasLength(generated.shortlist.length),
    );

    final marketResult = IncomingTradeOfferCoordinator.processCompletedRound(
      afterAiMarket,
    );
    expect(marketResult.checkpointProcessed, isTrue);
    expect(marketResult.offersCreated, greaterThan(0));
    expect(marketResult.offersCreated, lessThanOrEqualTo(3));
    expect(marketResult.candidatesEvaluated, lessThanOrEqualTo(6));
    expect(
      marketResult.authoritativeAiEvaluations,
      lessThanOrEqualTo(marketResult.candidatesEvaluated),
    );
    expect(marketResult.authoritativeAiEvaluations, greaterThan(0));
    expect(marketResult.career.incomingTradeOffers, isNotEmpty);
    expect(
      marketResult.generation!.candidates.map(
        (candidate) => candidate.candidate.canonicalId,
      ),
      generated.candidates.map((candidate) => candidate.candidate.canonicalId),
    );
    expect(
      marketResult.generation!.shortlist.map(
        (candidate) => candidate.candidate.canonicalId,
      ),
      generated.shortlist.map((candidate) => candidate.candidate.canonicalId),
    );
    expect(
      marketResult.career.tradeHistory.length,
      afterAiMarket.tradeHistory.length,
    );
    expect(
      marketResult.career.tradeHistory.any(
        (record) => record.origin == TradeRecordOrigin.aiOfferedHumanAccepted,
      ),
      isFalse,
    );
    expect(marketResult.career.league, same(afterAiMarket.league));
    expect(marketResult.career.finances, same(afterAiMarket.finances));
    expect(
      marketResult.career.regularSeasonState,
      same(afterAiMarket.regularSeasonState),
    );
    expect(marketResult.career.tradeHistory, same(afterAiMarket.tradeHistory));
    expect(
      marketResult.career.futureDraftPicks,
      same(afterAiMarket.futureDraftPicks),
    );

    for (final offer in marketResult.career.incomingTradeOffers) {
      expect(offer.isPending, isTrue);
      expect(offer.recipientTeamId, marketResult.career.userFranchiseId);
      expect(offer.proposingTeamId, isNot(marketResult.career.userFranchiseId));
      expect(offer.originatingMarket, market);
      expect(offer.assets, isNotEmpty);
      final proposerCandidate = generated.shortlist.singleWhere(
        (candidate) =>
            candidate.candidate.initiatingTeamId == offer.proposingTeamId,
      );
      expect(
        IncomingTradeOfferService.evaluate(
          afterAiMarket,
          proposerCandidate,
          context: context,
        ).accepted,
        isTrue,
      );
      expect(offer.historicalAssets.length, offer.assets.length);
      for (final asset in offer.assets) {
        expect(
          {asset.from, asset.to},
          {offer.proposingTeamId, offer.recipientTeamId},
        );
      }
      expect(
        offer.assets.any((asset) => asset.from == offer.proposingTeamId),
        isTrue,
      );
      expect(
        offer.assets.any((asset) => asset.from == offer.recipientTeamId),
        isTrue,
      );
    }
    final reloaded = GmCareerCodec.decode(
      GmCareerCodec.encode(marketResult.career),
    );
    final replay = IncomingTradeOfferCoordinator.processCompletedRound(
      reloaded,
    );
    expect(GmCareerCodec.encode(replay.career), GmCareerCodec.encode(reloaded));
    expect(replay.offersCreated, 0);
  });

  test('offer expiry follows age boundary and deadline transition', () {
    final atRound10 = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 10,
    );
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          atRound10,
          maxTransactionsPerMarket: 0,
        ).career;
    final round10 = IncomingTradeOfferCoordinator.processCompletedRound(
      afterAiMarket,
    ).career;
    final createdOffer = round10.incomingTradeOffers.first;
    var throughRound15 = round10;
    for (var round = 11; round <= 15; round++) {
      throughRound15 = const RegularSeasonRoundService().simulateNextRound(
        throughRound15,
        expectedRoundNumber: round,
      );
    }
    final agedOffer = throughRound15.incomingTradeOffers.singleWhere(
      (offer) => offer.id == createdOffer.id,
    );
    expect(agedOffer.status, IncomingTradeOfferStatus.expired);
    expect(
      agedOffer.resolutionReason,
      IncomingTradeOfferResolutionReason.ageBoundaryReached,
    );
    expect(agedOffer.resolvedCompletedRound, 15);

    final atRound54 = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 54,
    );
    final round55 = const RegularSeasonRoundService().simulateNextRound(
      atRound54,
      expectedRoundNumber: 55,
    );
    final deadlineOffer = round55.incomingTradeOffers
        .where((offer) => offer.isPending && offer.createdCompletedRound == 55)
        .firstOrNull;
    expect(deadlineOffer, isNotNull);
    final liveDeadlineOffer = deadlineOffer!;
    final round56 = const RegularSeasonRoundService().simulateNextRound(
      round55,
      expectedRoundNumber: 56,
    );
    final closedOffer = round56.incomingTradeOffers.singleWhere(
      (offer) => offer.id == liveDeadlineOffer.id,
    );
    expect(closedOffer.status, IncomingTradeOfferStatus.expired);
    expect(
      closedOffer.resolutionReason,
      IncomingTradeOfferResolutionReason.tradeWindowClosed,
    );
    expect(closedOffer.resolvedCompletedRound, 56);
    expect(
      () => IncomingTradeOfferService.accept(round56, liveDeadlineOffer.id),
      throwsA(isA<StateError>()),
    );
    final acceptedAt55 = IncomingTradeOfferService.accept(
      round55,
      liveDeadlineOffer.id,
    );
    expect(acceptedAt55.status, IncomingTradeOfferStatus.accepted);
    expect(acceptedAt55.career.tradeHistory.last.completedRounds, 55);
  });

  test('migration-skipped checkpoint cannot generate retroactive offers', () {
    final career = _marketCareer(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
      completedRounds: 10,
    );
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          career,
          maxTransactionsPerMarket: 0,
        ).career;
    const market = AutonomousTradeMarketContext(
      seasonYear: 1,
      completedRound: 10,
    );
    final skipped = afterAiMarket.copyWith(
      incomingTradeOfferCheckpoints: const [
        IncomingTradeOfferCheckpoint(
          context: market,
          disposition:
              IncomingTradeOfferCheckpointDisposition.skippedByMigration,
        ),
      ],
    );
    final result = IncomingTradeOfferCoordinator.processCompletedRound(skipped);
    expect(result.checkpointProcessed, isTrue);
    expect(result.offersCreated, 0);
    expect(result.career.incomingTradeOffers, isEmpty);
    expect(
      result.career.incomingTradeOfferCheckpoints.single.disposition,
      IncomingTradeOfferCheckpointDisposition.skippedByMigration,
    );
  });

  test('authoritative round progression reaches incoming checkpoint once', () {
    final scheduled = scheduledSeason(
      clearOffseason(
        preFreeAgencyOffseason(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        ),
      ),
    );
    final beforeRound = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 9,
    );
    final beforeResults = beforeRound.regularSeasonState!.gameResults.length;
    final career = const RegularSeasonRoundService().simulateNextRound(
      beforeRound,
      expectedRoundNumber: 10,
    );

    expect(career.regularSeasonState!.gameResults.length - beforeResults, 15);
    expect(
      career.autonomousTradeMarketCheckpoints.any(
        (checkpoint) => checkpoint.key == 'season-1-round-10',
      ),
      isTrue,
    );
    expect(
      career.incomingTradeOfferCheckpoints
          .singleWhere((checkpoint) => checkpoint.key == 'season-1-round-10')
          .disposition,
      IncomingTradeOfferCheckpointDisposition.processed,
    );
    expect(
      career.tradeHistory.any(
        (record) => record.origin == TradeRecordOrigin.aiOfferedHumanAccepted,
      ),
      isFalse,
    );
  });
}
