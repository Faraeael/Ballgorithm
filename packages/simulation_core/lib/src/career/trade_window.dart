import '../draft/ai_rookie_signing_service.dart';
import '../models/free_agent_market.dart';
import '../models/hardship_settlement.dart';
import '../models/offseason_clearance.dart';
import 'career_phase.dart';
import 'gm_career.dart';
import 'trade_record.dart';

/// Why an otherwise valid career cannot transact now.
enum TradeWindowClosureReason {
  commandInProgress,
  recoveryRequired,
  draftInProgress,
  rookieDecisionsPending,
  freeAgencyInProgress,
  clearanceStarted,
  hardshipStarted,
  emergencySettlement,
  missingRegularSeasonSchedule,
  deadlinePassed,
  outsideEligiblePhase,
}

/// One policy result shared by transaction validation and presentation.
final class TradeWindowStatus {
  const TradeWindowStatus({
    required this.isOpen,
    this.reason,
    this.completedRounds,
    this.roundsRemaining,
  });

  final bool isOpen;
  final TradeWindowClosureReason? reason;
  final int? completedRounds;
  final int? roundsRemaining;
}

abstract final class CareerTradeWindowPolicy {
  static const int lastTradeRound = TradeRecord.lastRegularSeasonTradeRound;

  static TradeWindowStatus evaluate(
    GmCareer career, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) {
    final regularSeason = career.phase == CareerPhase.regularSeason;
    final rounds = regularSeason
        ? career.regularSeasonState?.completedRounds ?? 0
        : null;
    final remaining = rounds == null
        ? null
        : (lastTradeRound - rounds).clamp(0, lastTradeRound);

    TradeWindowClosureReason? reason;
    if (recoveryRequired) {
      reason = TradeWindowClosureReason.recoveryRequired;
    } else if (commandInProgress) {
      reason = TradeWindowClosureReason.commandInProgress;
    } else if (regularSeason) {
      if (career.regularSeasonState == null ||
          (career.regularSeasonState!.schedule == null && rounds! > 0)) {
        reason = TradeWindowClosureReason.missingRegularSeasonSchedule;
      } else if (rounds! > lastTradeRound) {
        reason = TradeWindowClosureReason.deadlinePassed;
      }
    } else if (career.phase == CareerPhase.openingOffseason &&
        career.regularSeasonState == null) {
      final draft = career.draftExecutionState;
      if (!allowDraftDay && !draft.isNotStarted && !draft.isCompleted) {
        reason = TradeWindowClosureReason.draftInProgress;
      } else if (draft.isCompleted &&
          const RookieAiSigningService().pendingRights(career).isNotEmpty) {
        reason = TradeWindowClosureReason.rookieDecisionsPending;
      } else if (career.freeAgentMarket.status !=
              FreeAgentMarketStatus.notStarted &&
          career.freeAgentMarket.status !=
              FreeAgentMarketStatus.marketComplete) {
        reason = TradeWindowClosureReason.freeAgencyInProgress;
      } else if (career.offseasonClearance.status !=
          OffseasonClearanceStatus.notStarted) {
        reason = TradeWindowClosureReason.clearanceStarted;
      } else if (career.hardshipSettlement.status !=
          HardshipSettlementStatus.notStarted) {
        reason = TradeWindowClosureReason.hardshipStarted;
      } else if (career.emergencySettlement != null) {
        reason = TradeWindowClosureReason.emergencySettlement;
      }
    } else {
      reason = TradeWindowClosureReason.outsideEligiblePhase;
    }

    return TradeWindowStatus(
      isOpen: reason == null,
      reason: reason,
      completedRounds: rounds,
      roundsRemaining: remaining,
    );
  }
}
