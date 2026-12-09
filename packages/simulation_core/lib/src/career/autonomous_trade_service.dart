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
