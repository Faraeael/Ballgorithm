import 'dart:convert';

import '../models/ids.dart';
import 'autonomous_trade_candidate_generator.dart';
import 'autonomous_trade_market.dart';
import 'career_phase.dart';
import 'gm_career.dart';
import 'incoming_trade_offer.dart';
import 'regular_season_schedule.dart';
import 'trade_franchise_assessment.dart';
import 'trade_record.dart';
import 'trade_service.dart';
import 'trade_valuation.dart';
import 'trade_window.dart';

final class IncomingTradeOfferMarketResult {
  IncomingTradeOfferMarketResult({
    required this.career,
    required this.market,
    required this.checkpointProcessed,
    required this.expirations,
    required this.candidatesEvaluated,
    required this.authoritativeAiEvaluations,
    required this.structuralRejections,
    required this.proposerRejections,
    required this.offersCreated,
    required this.candidateGenerationUs,
    required this.authoritativeEvaluationUs,
    required this.totalProcessingUs,
    this.generation,
  });

  final GmCareer career;
  final AutonomousTradeMarketContext? market;
  final bool checkpointProcessed;
  final int expirations;
  final int candidatesEvaluated;
  final int authoritativeAiEvaluations;
  final int structuralRejections;
  final int proposerRejections;
  final int offersCreated;
  final int candidateGenerationUs;
  final int authoritativeEvaluationUs;
  final int totalProcessingUs;
  final IncomingTradeCandidateGenerationResult? generation;
}

/// Applies expiration and generates offers after authoritative AI market work.
abstract final class IncomingTradeOfferCoordinator {
  static const int maxOffersPerCheckpoint = 3;
  static const int maxAuthoritativeEvaluationsPerCheckpoint = 6;

  static IncomingTradeOfferMarketResult processCompletedRound(
    GmCareer career,
  ) => _processCompletedRound(career);

  static IncomingTradeOfferMarketResult _processCompletedRound(
    GmCareer career, {
    bool skipCandidateGenerationForTesting = false,
  }) {
    final totalWatch = Stopwatch()..start();
    career.validate();
    final state = career.regularSeasonState;
    final schedule = state?.schedule;
    if (career.phase != CareerPhase.regularSeason ||
        state == null ||
        schedule == null ||
        state.completedRounds < 1) {
      throw StateError(
        'Incoming offers require a completed regular-season round',
      );
    }
    final completedRound = state.completedRounds;
    final fixtures = schedule.fixturesForRound(completedRound);
    if (fixtures.any(
      (fixture) =>
          fixture.status != RegularSeasonFixtureStatus.completed ||
          !state.gameResults.containsKey(fixture.id),
    )) {
      throw StateError(
        'Incoming offers require complete authoritative round results',
      );
    }

    final tradeWindow = CareerTradeWindowPolicy.evaluate(career);
    var expirations = 0;
    final offersAfterExpiration = <IncomingTradeOffer>[];
    for (final offer in career.incomingTradeOffers) {
      if (!offer.isPending) {
        offersAfterExpiration.add(offer);
        continue;
      }
      final reason =
          offer.seasonYear != career.currentYear || !tradeWindow.isOpen
          ? IncomingTradeOfferResolutionReason.tradeWindowClosed
          : completedRound >= offer.expiresAfterCompletedRound
          ? IncomingTradeOfferResolutionReason.ageBoundaryReached
          : null;
      if (reason == null) {
        offersAfterExpiration.add(offer);
      } else {
        expirations++;
        offersAfterExpiration.add(
          offer.resolve(
            status: IncomingTradeOfferStatus.expired,
            seasonYear: career.currentYear,
            completedRound: completedRound,
            reason: reason,
          ),
        );
      }
    }
    var working = expirations == 0
        ? career
        : career.copyWith(incomingTradeOffers: offersAfterExpiration);

    final market =
        AutonomousTradeMarketContext.approvedCheckpoints.contains(
          completedRound,
        )
        ? AutonomousTradeMarketContext(
            seasonYear: career.currentYear,
            completedRound: completedRound,
          )
        : null;
    if (market == null ||
        working.incomingTradeOfferCheckpoints.any(
          (checkpoint) => checkpoint.key == market.key,
        )) {
      working.validate();
      return IncomingTradeOfferMarketResult(
        career: working,
        market: market,
        checkpointProcessed: market != null,
        expirations: expirations,
        candidatesEvaluated: 0,
        authoritativeAiEvaluations: 0,
        structuralRejections: 0,
        proposerRejections: 0,
        offersCreated: 0,
        candidateGenerationUs: 0,
        authoritativeEvaluationUs: 0,
        totalProcessingUs: totalWatch.elapsedMicroseconds,
      );
    }
    if (!working.autonomousTradeMarketCheckpoints.any(
      (checkpoint) =>
          checkpoint.key == market.key &&
          checkpoint.disposition == AutonomousTradeMarketDisposition.completed,
    )) {
      throw StateError('AI-to-AI market must finish before incoming offers');
    }
    if (!tradeWindow.isOpen) {
      throw StateError(
        'Incoming checkpoint occurred after trade-window closure',
      );
    }

    final contextWatch = Stopwatch()..start();
    final context = TradeEvaluationContext.forCareer(working);
    final assessments = TradeFranchiseAssessmentService.assessLeague(
      working,
      context: context,
    );
    final recipientAssessment =
        TradeFranchiseAssessmentService.assessIncomingRecipient(
          working,
          context,
        );
    contextWatch.stop();

    final generationWatch = Stopwatch()..start();
    final generation = skipCandidateGenerationForTesting
        ? null
        : IncomingTradeCandidateGenerator.generate(
            career: working,
            market: market,
            assessments: assessments,
            recipientAssessment: recipientAssessment,
            budget: const IncomingTradeCandidateBudget(),
            context: context,
          );
    generationWatch.stop();
    if (generation != null &&
        generation.ineligibleReason != null &&
        generation.ineligibleReason != 'pendingCapacityFull') {
      throw StateError(
        'Incoming market rejected authoritative checkpoint: '
        '${generation.ineligibleReason}',
      );
    }

    final assessmentsByTeam = {
      for (final assessment in assessments) assessment.teamId: assessment,
      recipientAssessment.teamId: recipientAssessment,
    };
    final evaluationWatch = Stopwatch()..start();
    var candidatesEvaluated = 0;
    var authoritativeAiEvaluations = 0;
    var structuralRejections = 0;
    var proposerRejections = 0;
    final pendingCount = working.incomingTradeOffers
        .where((offer) => offer.isPending)
        .length;
    final availableSlots =
        (IncomingTradeOffer.maximumPendingOffers - pendingCount).clamp(
          0,
          IncomingTradeOffer.maximumPendingOffers,
        );
    final acceptedOffers = <IncomingTradeOffer>[];
    final seenProposers = <String>{};
    for (final candidate
        in (generation?.shortlist ?? const <IncomingTradeCandidate>[]).take(
          maxAuthoritativeEvaluationsPerCheckpoint,
        )) {
      candidatesEvaluated++;
      final evaluation = IncomingTradeOfferService.evaluate(
        working,
        candidate,
        context: context,
      );
      authoritativeAiEvaluations += evaluation.valuationInvocationCount;
      if (!evaluation.structuralValidationPassed) {
        structuralRejections++;
        continue;
      }
      if (!evaluation.accepted) {
        proposerRejections++;
        continue;
      }
      final proposerId = candidate.candidate.initiatingTeamId.value;
      if (!seenProposers.add(proposerId) ||
          acceptedOffers.length >= maxOffersPerCheckpoint ||
          acceptedOffers.length >= availableSlots) {
        continue;
      }
      final snapshots = [
        for (final asset in evaluation.assets)
          _historicalSnapshot(working, assessmentsByTeam, asset),
      ];
      acceptedOffers.add(
        IncomingTradeOffer.pending(
          careerId: working.id,
          proposingTeamId: candidate.candidate.initiatingTeamId,
          recipientTeamId: working.userFranchiseId,
          seasonYear: working.currentYear,
          createdCompletedRound: completedRound,
          assets: evaluation.assets,
          historicalAssets: snapshots,
        ),
      );
    }
    evaluationWatch.stop();

    acceptedOffers.sort(
      (a, b) => a.proposingTeamId.value.compareTo(b.proposingTeamId.value),
    );
    final checkpoints =
        [
          ...working.incomingTradeOfferCheckpoints,
          IncomingTradeOfferCheckpoint(
            context: market,
            disposition: IncomingTradeOfferCheckpointDisposition.processed,
          ),
        ]..sort((a, b) {
          final byYear = a.context.seasonYear.compareTo(b.context.seasonYear);
          return byYear != 0
              ? byYear
              : a.context.checkpointOrdinal.compareTo(
                  b.context.checkpointOrdinal,
                );
        });
    working = working.copyWith(
      incomingTradeOffers: [...working.incomingTradeOffers, ...acceptedOffers],
      incomingTradeOfferCheckpoints: checkpoints,
    );
    working.validate();
    return IncomingTradeOfferMarketResult(
      career: working,
      market: market,
      checkpointProcessed: true,
      expirations: expirations,
      candidatesEvaluated: candidatesEvaluated,
      authoritativeAiEvaluations: authoritativeAiEvaluations,
      structuralRejections: structuralRejections,
      proposerRejections: proposerRejections,
      offersCreated: acceptedOffers.length,
      candidateGenerationUs:
          contextWatch.elapsedMicroseconds +
          generationWatch.elapsedMicroseconds,
      authoritativeEvaluationUs: evaluationWatch.elapsedMicroseconds,
      totalProcessingUs: totalWatch.elapsedMicroseconds,
      generation: generation,
    );
  }

  static IncomingTradeAssetSnapshot _historicalSnapshot(
    GmCareer career,
    Map<TeamId, TradeFranchiseAssessment> assessments,
    TradeAssetTransfer asset,
  ) {
    final details = <String, Object?>{
      'from': asset.from.value,
      'to': asset.to.value,
      'kind': asset.kind.name,
    };
    late final String displayName;
    switch (asset.kind) {
      case TradeAssetKind.player:
        final player = career.league.teams
            .expand((team) => team.players)
            .firstWhere((player) => player.id == asset.playerId);
        final assessment = assessments[asset.from]?.players
            .where((entry) => entry.playerId == asset.playerId)
            .firstOrNull;
        final contract = career.finances.contracts[asset.contractId];
        final schedule = career.finances.schedules[asset.contractId];
        if (contract == null || schedule == null || assessment == null) {
          throw StateError(
            'Player offer snapshot lacks authoritative contract data',
          );
        }
        displayName = player.fullName;
        details.addAll({
          'playerId': player.id.value,
          'position': player.position.shortName,
          'age': assessment.age,
          'overall': player.attributes.overallRating,
          'contractId': contract.id,
          'startYear': contract.startYear,
          'endYear': contract.startYear + contract.durationYears - 1,
          'currentSalary': schedule.salaryForYear(career.currentYear),
          'guaranteedYears': schedule.guaranteedYears,
        });
      case TradeAssetKind.pick:
        final round = asset.overallPick! <= 30 ? 1 : 2;
        displayName = '${asset.draftYear} Round $round pick';
        details.addAll({
          'draftYear': asset.draftYear,
          'round': round,
          'overallPick': asset.overallPick,
          'originalFranchiseId': asset.originalOwner!.value,
        });
      case TradeAssetKind.futurePick:
        displayName = '${asset.draftYear} Round ${asset.round} pick';
        details.addAll({
          'draftYear': asset.draftYear,
          'round': asset.round,
          'originalFranchiseId': asset.originalOwner!.value,
        });
      case TradeAssetKind.rights:
        displayName = 'Draft rights ${asset.playerId!.value}';
        details.addAll({
          'prospectId': asset.playerId!.value,
          'draftYear': asset.draftYear,
          'overallPick': asset.overallPick,
          'originalFranchiseId': asset.originalOwner!.value,
        });
    }
    return IncomingTradeAssetSnapshot(
      assetKey: asset.canonicalKey,
      displayName: displayName,
      details: jsonEncode(details),
    );
  }
}

/// Exercises first-time zero-candidate checkpoint completion in package tests.
/// Not exported by `simulation_core.dart` and carries no trade authorization.
IncomingTradeOfferMarketResult
processIncomingTradeCheckpointWithNoCandidatesForTesting(GmCareer career) =>
    IncomingTradeOfferCoordinator._processCompletedRound(
      career,
      skipCandidateGenerationForTesting: true,
    );
