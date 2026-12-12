part of 'trade_service.dart';

enum AutonomousTradeDecisionRejection {
  candidateNotShortlisted,
  humanFranchiseParticipant,
  ineligibleMarket,
  marketAlreadyProcessed,
  closedTradeWindow,
  staleProposal,
  structuralValidation,
  bilateralAcceptance,
}

/// Read-only result of structural validation and independent v2 evaluations.
final class AutonomousTradeDecision {
  const AutonomousTradeDecision._({
    required this.candidateId,
    required this.market,
    required this.structuralValidationPassed,
    required this.structuralRejection,
    required this.initiatingEvaluation,
    required this.counterpartyEvaluation,
    required this.accepted,
    required this.rejection,
    required this.stateFingerprint,
    required this.proposalDigest,
    required this.valuationVersion,
    required this.balancingRevision,
    required this.structuralValidationCount,
    required this.valuationInvocationCount,
    required this._evaluatedCareer,
    required this._candidate,
    required this.proposal,
    required this.commandInProgress,
    required this.recoveryRequired,
    this._preparedCareer,
  });

  final String candidateId;
  final AutonomousTradeMarketContext market;
  final bool structuralValidationPassed;
  final String? structuralRejection;
  final TradeValuationV2Result? initiatingEvaluation;
  final TradeValuationV2Result? counterpartyEvaluation;
  final bool accepted;
  final AutonomousTradeDecisionRejection? rejection;
  final String stateFingerprint;
  final String proposalDigest;
  final int valuationVersion;
  final int balancingRevision;
  final int structuralValidationCount;
  final int valuationInvocationCount;
  final PlayerTradeProposal proposal;
  final bool commandInProgress;
  final bool recoveryRequired;

  final GmCareer _evaluatedCareer;
  final AutonomousTradeCandidate _candidate;
  final GmCareer? _preparedCareer;

  /// Controlled test double helper; never alters production authorization.
  AutonomousTradeDecision copyWithAcceptedForTesting(bool value) =>
      AutonomousTradeDecision._(
        candidateId: candidateId,
        market: market,
        structuralValidationPassed: structuralValidationPassed,
        structuralRejection: structuralRejection,
        initiatingEvaluation: initiatingEvaluation,
        counterpartyEvaluation: counterpartyEvaluation,
        accepted: value,
        rejection: value
            ? null
            : AutonomousTradeDecisionRejection.bilateralAcceptance,
        stateFingerprint: stateFingerprint,
        proposalDigest: proposalDigest,
        valuationVersion: valuationVersion,
        balancingRevision: balancingRevision,
        structuralValidationCount: structuralValidationCount,
        valuationInvocationCount: valuationInvocationCount,
        evaluatedCareer: _evaluatedCareer,
        candidate: _candidate,
        proposal: proposal,
        commandInProgress: commandInProgress,
        recoveryRequired: recoveryRequired,
        preparedCareer: _preparedCareer,
      );
}

/// Authoritative, read-only bilateral evaluation and controlled domain execution.
abstract final class AutonomousTradeService {
  static AutonomousTradeDecision evaluate(
    GmCareer career,
    AutonomousTradeCandidate candidate, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    TradeEvaluationContext? context,
  }) {
    context?.assertValidFor(career);
    final proposal = candidate.proposal;
    final fingerprint = TradeOfferService.stateFingerprint(
      career,
      proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
    );
    AutonomousTradeDecision rejected(
      AutonomousTradeDecisionRejection reason, {
      String? structuralRejection,
      bool structuralValidationPassed = false,
      int structuralValidationCount = 0,
    }) => AutonomousTradeDecision._(
      candidateId: candidate.canonicalId,
      market: candidate.market,
      structuralValidationPassed: structuralValidationPassed,
      structuralRejection: structuralRejection,
      initiatingEvaluation: null,
      counterpartyEvaluation: null,
      accepted: false,
      rejection: reason,
      stateFingerprint: fingerprint,
      proposalDigest: TradeOfferService.canonicalProposalDigest(proposal),
      valuationVersion: TradeValuationService.currentValuationVersion,
      balancingRevision: TradeValuationService.currentBalancingRevision,
      structuralValidationCount: structuralValidationCount,
      valuationInvocationCount: 0,
      evaluatedCareer: career,
      candidate: candidate,
      proposal: proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
    );

    if (!candidate.isShortlisted) {
      return rejected(AutonomousTradeDecisionRejection.candidateNotShortlisted);
    }
    if (candidate.initiatingTeamId == career.userFranchiseId ||
        candidate.counterpartyTeamId == career.userFranchiseId) {
      return rejected(
        AutonomousTradeDecisionRejection.humanFranchiseParticipant,
      );
    }
    final market = candidate.market;
    try {
      market.validate();
    } on FormatException {
      return rejected(AutonomousTradeDecisionRejection.ineligibleMarket);
    }
    if (!CareerTradeWindowPolicy.evaluate(
      career,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
    ).isOpen) {
      return rejected(AutonomousTradeDecisionRejection.closedTradeWindow);
    }
    if (market.seasonYear != career.currentYear ||
        career.phase != CareerPhase.regularSeason ||
        career.regularSeasonState?.completedRounds != market.completedRound ||
        proposal.careerId != career.id ||
        proposal.seasonYear != career.currentYear ||
        proposal.expectedTradeCount != career.tradeHistory.length) {
      return rejected(AutonomousTradeDecisionRejection.staleProposal);
    }
    if (career.autonomousTradeMarketCheckpoints.any(
      (checkpoint) => checkpoint.key == market.key,
    )) {
      return rejected(AutonomousTradeDecisionRejection.marketAlreadyProcessed);
    }

    final GmCareer prepared;
    try {
      prepared = PlayerTradeService._buildCandidate(
        career,
        proposal,
        authorization: _AutonomousTradeAuthorization(
          initiator: candidate.initiatingTeamId,
          counterparty: candidate.counterpartyTeamId,
          market: market,
        ),
        commandInProgress: commandInProgress,
        recoveryRequired: recoveryRequired,
      );
    } on PlayerTradeRejected catch (error) {
      return rejected(
        AutonomousTradeDecisionRejection.structuralValidation,
        structuralRejection: error.reason.name,
        structuralValidationCount: 1,
      );
    }

    final initiatingEvaluation = TradeValuationService.diagnoseV2(
      career,
      proposal,
      prepared,
      evaluatingTeamId: candidate.initiatingTeamId,
      context: context,
    );
    final counterpartyEvaluation = TradeValuationService.diagnoseV2(
      career,
      proposal,
      prepared,
      evaluatingTeamId: candidate.counterpartyTeamId,
      context: context,
    );
    final accepted =
        initiatingEvaluation.valuation.accepted &&
        counterpartyEvaluation.valuation.accepted;
    return AutonomousTradeDecision._(
      candidateId: candidate.canonicalId,
      market: market,
      structuralValidationPassed: true,
      structuralRejection: null,
      initiatingEvaluation: initiatingEvaluation,
      counterpartyEvaluation: counterpartyEvaluation,
      accepted: accepted,
      rejection: accepted
          ? null
          : AutonomousTradeDecisionRejection.bilateralAcceptance,
      stateFingerprint: fingerprint,
      proposalDigest: TradeOfferService.canonicalProposalDigest(proposal),
      valuationVersion: TradeValuationService.currentValuationVersion,
      balancingRevision: TradeValuationService.currentBalancingRevision,
      structuralValidationCount: 1,
      valuationInvocationCount: 2,
      evaluatedCareer: career,
      candidate: candidate,
      proposal: proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      preparedCareer: prepared,
    );
  }

  /// Revalidates and reevaluates an accepted decision before applying the same
  /// shared transaction path. Persistence and market completion remain external.
  static GmCareer executeAccepted(
    GmCareer currentCareer,
    AutonomousTradeCandidate candidate,
    AutonomousTradeDecision decision,
  ) {
    if (!decision.accepted ||
        !identical(candidate, decision._candidate) ||
        !identical(currentCareer, decision._evaluatedCareer) ||
        !identical(candidate.proposal, decision.proposal) ||
        candidate.canonicalId != decision.candidateId ||
        TradeOfferService.canonicalProposalDigest(candidate.proposal) !=
            decision.proposalDigest ||
        decision.valuationVersion !=
            TradeValuationService.currentValuationVersion ||
        decision.balancingRevision !=
            TradeValuationService.currentBalancingRevision ||
        TradeOfferService.stateFingerprint(
              currentCareer,
              candidate.proposal,
              commandInProgress: decision.commandInProgress,
              recoveryRequired: decision.recoveryRequired,
            ) !=
            decision.stateFingerprint) {
      throw const PlayerTradeRejected(PlayerTradeRejection.staleProposal);
    }
    final refreshed = evaluate(
      currentCareer,
      candidate,
      commandInProgress: decision.commandInProgress,
      recoveryRequired: decision.recoveryRequired,
    );
    if (!refreshed.accepted || refreshed._preparedCareer == null) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.staleProposal,
        detail: refreshed.rejection?.name ?? refreshed.structuralRejection,
      );
    }
    return refreshed._preparedCareer;
  }
}

final class IncomingTradeOfferResolutionResult {
  const IncomingTradeOfferResolutionResult({
    required this.career,
    required this.offerId,
    required this.status,
    this.transactionReceiptId,
  });

  final GmCareer career;
  final String offerId;
  final IncomingTradeOfferStatus status;
  final String? transactionReceiptId;

  bool get transactionExecuted => status == IncomingTradeOfferStatus.accepted;
}

enum IncomingTradeOfferEvaluationRejection {
  wrongParticipants,
  staleCheckpoint,
  transactionLimit,
  structuralValidation,
  proposerValuation,
}

/// Read-only authoritative validation of one AI-to-human offer candidate.
final class IncomingTradeOfferEvaluation {
  IncomingTradeOfferEvaluation({
    required this.candidateId,
    required this.market,
    required this.structuralValidationPassed,
    required this.valuationInvocationCount,
    required Iterable<TradeAssetTransfer> assets,
    this.structuralRejection,
    this.proposerEvaluation,
    this.rejection,
  }) : assets = List.unmodifiable(assets);

  final String candidateId;
  final AutonomousTradeMarketContext market;
  final bool structuralValidationPassed;
  final String? structuralRejection;
  final TradeValuationV2Result? proposerEvaluation;
  bool get accepted => proposerEvaluation?.valuation.accepted ?? false;
  final IncomingTradeOfferEvaluationRejection? rejection;
  final int valuationInvocationCount;
  final List<TradeAssetTransfer> assets;

  bool get isWilling => accepted;
}

abstract final class IncomingTradeOfferService {
  /// Builds only an isolated hypothetical receipt for authoritative valuation.
  /// The preview career never escapes; live career, assets and history stay intact.
  static IncomingTradeOfferEvaluation evaluate(
    GmCareer career,
    IncomingTradeCandidate candidate, {
    TradeEvaluationContext? context,
  }) {
    final offered = candidate.candidate;
    final proposal = offered.proposal;
    final market = offered.market;
    IncomingTradeOfferEvaluation rejected(
      IncomingTradeOfferEvaluationRejection reason, {
      bool structurallyPassed = false,
      String? structuralRejection,
      int valuationCalls = 0,
    }) => IncomingTradeOfferEvaluation(
      candidateId: offered.canonicalId,
      market: market,
      structuralValidationPassed: structurallyPassed,
      structuralRejection: structuralRejection,
      proposerEvaluation: null,
      rejection: reason,
      valuationInvocationCount: valuationCalls,
      assets: const [],
    );

    if (offered.initiatingTeamId == career.userFranchiseId ||
        offered.counterpartyTeamId != career.userFranchiseId ||
        proposal.firstTeam != offered.initiatingTeamId ||
        proposal.secondTeam != career.userFranchiseId) {
      return rejected(IncomingTradeOfferEvaluationRejection.wrongParticipants);
    }
    final evalContext = context ?? TradeEvaluationContext.forCareer(career);
    evalContext.assertValidFor(career);
    if (career.phase != CareerPhase.regularSeason ||
        career.currentYear != market.seasonYear ||
        career.regularSeasonState?.completedRounds != market.completedRound ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen ||
        proposal.careerId != career.id ||
        proposal.seasonYear != career.currentYear ||
        proposal.expectedTradeCount != career.tradeHistory.length ||
        !career.autonomousTradeMarketCheckpoints.any(
          (checkpoint) =>
              checkpoint.key == market.key &&
              checkpoint.disposition ==
                  AutonomousTradeMarketDisposition.completed,
        ) ||
        career.incomingTradeOfferCheckpoints.any(
          (checkpoint) => checkpoint.key == market.key,
        )) {
      return rejected(IncomingTradeOfferEvaluationRejection.staleCheckpoint);
    }
    if (_transactionLimitReached(career, offered.initiatingTeamId, market)) {
      return rejected(IncomingTradeOfferEvaluationRejection.transactionLimit);
    }
    final GmCareer preview;
    try {
      preview = PlayerTradeService.buildCandidate(career, proposal);
    } on PlayerTradeRejected catch (error) {
      return rejected(
        IncomingTradeOfferEvaluationRejection.structuralValidation,
        structuralRejection: error.reason.name,
      );
    }
    final evaluation = TradeValuationService.diagnoseV2(
      career,
      proposal,
      preview,
      evaluatingTeamId: offered.initiatingTeamId,
      context: evalContext,
    );
    return IncomingTradeOfferEvaluation(
      candidateId: offered.canonicalId,
      market: market,
      structuralValidationPassed: true,
      proposerEvaluation: evaluation,
      rejection: evaluation.valuation.accepted
          ? null
          : IncomingTradeOfferEvaluationRejection.proposerValuation,
      valuationInvocationCount: 1,
      assets: preview.tradeHistory.last.assets,
    );
  }

  /// Revalidates the pending source offer without resolving or saving it.
  static void validateForCounteroffer(GmCareer career, String offerId) {
    final offer = _pendingOffer(career, offerId);
    if (offer.careerId != career.id ||
        offer.recipientTeamId != career.userFranchiseId ||
        offer.proposingTeamId == career.userFranchiseId) {
      throw StateError('Incoming offer is not addressed to this human GM');
    }
    _requireNegotiableWindow(career, offer);
    if (_transactionLimitReached(
      career,
      offer.proposingTeamId,
      offer.originatingMarket,
    )) {
      throw StateError('The proposing franchise has no trade capacity left');
    }
    final proposal = _proposalForIncomingOffer(career, offer);
    final candidate = PlayerTradeService._buildCandidate(
      career,
      proposal,
      authorization: _IncomingOfferAuthorization(offer),
    );
    final evaluation = TradeValuationService.diagnoseV2(
      career,
      proposal,
      candidate,
      evaluatingTeamId: offer.proposingTeamId,
      context: TradeEvaluationContext.forCareer(career),
    );
    if (!evaluation.valuation.accepted) {
      throw StateError('The proposing franchise no longer accepts this offer');
    }
  }

  static void _requireNegotiableWindow(
    GmCareer career,
    IncomingTradeOffer offer,
  ) {
    final round = career.regularSeasonState?.completedRounds;
    if (career.phase != CareerPhase.regularSeason ||
        offer.seasonYear != career.currentYear ||
        round == null ||
        round >= offer.expiresAfterCompletedRound ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen) {
      throw StateError('Incoming offer has expired or its trade window closed');
    }
  }

  /// Revalidates and executes one persisted AI offer against current career state.
  static IncomingTradeOfferResolutionResult accept(
    GmCareer career,
    String offerId,
  ) {
    final offer = _pendingOffer(career, offerId);
    offer.validate();
    if (offer.careerId != career.id ||
        offer.recipientTeamId != career.userFranchiseId ||
        offer.proposingTeamId == career.userFranchiseId) {
      throw StateError('Incoming offer is not addressed to this human GM');
    }
    final currentRound = career.regularSeasonState?.completedRounds;
    if (offer.seasonYear == career.currentYear &&
        career.phase == CareerPhase.regularSeason &&
        currentRound != null &&
        currentRound >= offer.expiresAfterCompletedRound) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.expired,
        IncomingTradeOfferResolutionReason.ageBoundaryReached,
      );
    }
    if (offer.seasonYear != career.currentYear ||
        career.phase != CareerPhase.regularSeason ||
        currentRound == null ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.expired,
        IncomingTradeOfferResolutionReason.tradeWindowClosed,
      );
    }
    if (_transactionLimitReached(
      career,
      offer.proposingTeamId,
      offer.originatingMarket,
    )) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.invalidated,
        IncomingTradeOfferResolutionReason.transactionLimitReached,
      );
    }

    final PlayerTradeProposal proposal;
    try {
      proposal = _proposalForIncomingOffer(career, offer);
    } on FormatException {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.invalidated,
        IncomingTradeOfferResolutionReason.structurallyInvalid,
      );
    }

    final GmCareer candidate;
    try {
      candidate = PlayerTradeService._buildCandidate(
        career,
        proposal,
        authorization: _IncomingOfferAuthorization(offer),
      );
    } on PlayerTradeRejected catch (error) {
      final reason = switch (error.reason) {
        PlayerTradeRejection.windowClosed =>
          IncomingTradeOfferResolutionReason.tradeWindowClosed,
        PlayerTradeRejection.unavailableAsset ||
        PlayerTradeRejection.staleOwnership ||
        PlayerTradeRejection.staleContract ||
        PlayerTradeRejection.alreadyTraded =>
          IncomingTradeOfferResolutionReason.assetUnavailable,
        _ => IncomingTradeOfferResolutionReason.structurallyInvalid,
      };
      return _resolveWithoutTrade(
        career,
        offer,
        reason == IncomingTradeOfferResolutionReason.tradeWindowClosed
            ? IncomingTradeOfferStatus.expired
            : IncomingTradeOfferStatus.invalidated,
        reason,
      );
    }

    final context = TradeEvaluationContext.forCareer(career);
    final proposerEvaluation = TradeValuationService.diagnoseV2(
      career,
      proposal,
      candidate,
      evaluatingTeamId: offer.proposingTeamId,
      context: context,
    );
    if (!proposerEvaluation.valuation.accepted) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.invalidated,
        IncomingTradeOfferResolutionReason.proposerNoLongerAccepts,
      );
    }
    final receipt = candidate.tradeHistory.last;
    return IncomingTradeOfferResolutionResult(
      career: candidate,
      offerId: offer.id,
      status: IncomingTradeOfferStatus.accepted,
      transactionReceiptId: receipt.id,
    );
  }

  /// Declines a pending offer without evaluating or changing assets.
  static IncomingTradeOfferResolutionResult decline(
    GmCareer career,
    String offerId,
  ) {
    final offer = _pendingOffer(career, offerId);
    if (offer.careerId != career.id ||
        offer.recipientTeamId != career.userFranchiseId) {
      throw StateError('Incoming offer is not addressed to this human GM');
    }
    final currentRound = career.regularSeasonState?.completedRounds;
    if (offer.seasonYear != career.currentYear ||
        career.phase != CareerPhase.regularSeason ||
        currentRound == null ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.expired,
        IncomingTradeOfferResolutionReason.tradeWindowClosed,
      );
    }
    if (currentRound >= offer.expiresAfterCompletedRound) {
      return _resolveWithoutTrade(
        career,
        offer,
        IncomingTradeOfferStatus.expired,
        IncomingTradeOfferResolutionReason.ageBoundaryReached,
      );
    }
    return _resolveWithoutTrade(
      career,
      offer,
      IncomingTradeOfferStatus.declined,
      IncomingTradeOfferResolutionReason.humanDeclined,
    );
  }

  static IncomingTradeOffer _pendingOffer(GmCareer career, String offerId) {
    final offer = career.incomingTradeOffers
        .where((candidate) => candidate.id == offerId)
        .firstOrNull;
    if (offer == null) throw StateError('Unknown incoming offer $offerId');
    if (!offer.isPending) {
      throw StateError('Incoming offer $offerId is already resolved');
    }
    return offer;
  }

  static bool _transactionLimitReached(
    GmCareer career,
    TeamId proposer,
    AutonomousTradeMarketContext market,
  ) {
    var seasonExecutions = 0;
    var marketExecutions = 0;
    for (final record in career.tradeHistory) {
      if (record.seasonYear != career.currentYear ||
          !record.aiParticipationCountsFor(proposer)) {
        continue;
      }
      seasonExecutions++;
      if (record.aiParticipationCountsForMarket(proposer, market)) {
        marketExecutions++;
      }
    }
    return seasonExecutions >=
            TradeRecord.maxAiInitiatedTransactionsPerFranchisePerSeason ||
        marketExecutions >= 1;
  }

  static PlayerTradeProposal _proposalForIncomingOffer(
    GmCareer career,
    IncomingTradeOffer offer,
  ) {
    final playersFromFirst = <PlayerTradeAsset>[];
    final playersFromSecond = <PlayerTradeAsset>[];
    final picksFromFirst = <DraftPickTradeAsset>[];
    final picksFromSecond = <DraftPickTradeAsset>[];
    final rightsFromFirst = <DraftRightsTradeAsset>[];
    final rightsFromSecond = <DraftRightsTradeAsset>[];
    final futurePicksFromFirst = <FutureDraftPickTradeAsset>[];
    final futurePicksFromSecond = <FutureDraftPickTradeAsset>[];
    for (final asset in offer.assets) {
      final fromFirst =
          asset.from == offer.firstTeam && asset.to == offer.secondTeam;
      final fromSecond =
          asset.from == offer.secondTeam && asset.to == offer.firstTeam;
      if (!fromFirst && !fromSecond) {
        throw const FormatException('Incoming offer asset direction changed');
      }
      switch (asset.kind) {
        case TradeAssetKind.player:
          (fromFirst ? playersFromFirst : playersFromSecond).add((
            playerId: asset.playerId!,
            contractId: asset.contractId!,
          ));
        case TradeAssetKind.pick:
          (fromFirst ? picksFromFirst : picksFromSecond).add((
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: asset.from,
          ));
        case TradeAssetKind.rights:
          (fromFirst ? rightsFromFirst : rightsFromSecond).add((
            prospectId: asset.playerId!,
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: asset.from,
          ));
        case TradeAssetKind.futurePick:
          (fromFirst ? futurePicksFromFirst : futurePicksFromSecond).add((
            draftYear: asset.draftYear!,
            round: asset.round!,
            originalOwner: asset.originalOwner!,
            expectedOwner: asset.from,
          ));
      }
    }
    return PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: offer.firstTeam,
      secondTeam: offer.secondTeam,
      fromFirst: playersFromFirst,
      fromSecond: playersFromSecond,
      picksFromFirst: picksFromFirst,
      picksFromSecond: picksFromSecond,
      rightsFromFirst: rightsFromFirst,
      rightsFromSecond: rightsFromSecond,
      futurePicksFromFirst: futurePicksFromFirst,
      futurePicksFromSecond: futurePicksFromSecond,
    );
  }

  static IncomingTradeOfferResolutionResult _resolveWithoutTrade(
    GmCareer career,
    IncomingTradeOffer offer,
    IncomingTradeOfferStatus status,
    IncomingTradeOfferResolutionReason reason,
  ) {
    final round =
        career.regularSeasonState?.completedRounds ??
        (career.currentYear == offer.seasonYear
            ? offer.createdCompletedRound
            : 0);
    final resolved = offer.resolve(
      status: status,
      seasonYear: career.currentYear,
      completedRound: round,
      reason: reason,
    );
    final next = career.copyWith(
      incomingTradeOffers: [
        for (final current in career.incomingTradeOffers)
          if (current.id == offer.id) resolved else current,
      ],
    );
    return IncomingTradeOfferResolutionResult(
      career: next,
      offerId: offer.id,
      status: status,
    );
  }
}

/// Controlled internal test-double helper executing an explicit
/// [PlayerTradeProposal] through [PlayerTradeService._buildCandidate] without
/// bypassing structural legality, conservation, or receipt provenance.
/// Intentionally excluded from `package:simulation_core/simulation_core.dart`.
GmCareer executeAutonomousTradeForTesting(
  GmCareer career,
  PlayerTradeProposal proposal, {
  required TeamId initiatingTeamId,
  required AutonomousTradeMarketContext market,
}) => PlayerTradeService._buildCandidate(
  career,
  proposal,
  authorization: _AutonomousTradeAuthorization(
    initiator: initiatingTeamId,
    counterparty: proposal.secondTeam == initiatingTeamId
        ? proposal.firstTeam
        : proposal.secondTeam,
    market: market,
  ),
);
