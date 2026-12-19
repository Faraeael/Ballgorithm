import 'dart:convert';

import 'dart:math' as math;

import '../draft/ai_rookie_signing_service.dart';
import '../finance/career_finances.dart';
import '../finance/financial_rules.dart';
import '../models/contract_financials.dart';
import '../models/draft_execution_state.dart';
import '../models/draft_order.dart';
import '../models/draft_pick.dart';
import '../models/draft_rights.dart';
import '../models/free_agent_acquisition.dart';
import '../models/future_draft_pick_inventory.dart';
import '../models/ids.dart';
import '../models/league.dart';
import '../models/player.dart';
import '../models/player_contract.dart';
import '../models/roster.dart';
import '../models/roster_category.dart';
import '../models/roster_rules.dart';
import '../models/team.dart';
import '../validation/validation_result.dart';
import 'autonomous_trade_candidate_generator.dart';
import 'autonomous_trade_market.dart';
import 'career_phase.dart';
import 'career_rotation_service.dart';
import 'gm_career.dart';
import 'regular_season_game_adapter.dart';
import 'trade_api.dart';
import 'trade_record.dart';
import 'trade_valuation.dart';
import 'trade_window.dart';
import 'incoming_trade_offer.dart';

part 'autonomous_trade_service.dart';

typedef PlayerTradeAsset = ({PlayerId playerId, String contractId});
typedef DraftPickTradeAsset = ({
  int draftYear,
  int overallPick,
  TeamId expectedOwner,
});
typedef DraftRightsTradeAsset = ({
  PlayerId prospectId,
  int draftYear,
  int overallPick,
  TeamId expectedOwner,
});
typedef FutureDraftPickTradeAsset = ({
  int draftYear,
  int round,
  TeamId originalOwner,
  TeamId expectedOwner,
});

/// Read-only Stepien Rule status across the active four-draft horizon for a team.
typedef TradeStepienStatus = ({
  List<int> horizonYears,
  Map<int, int> round1CountsByYear,
  List<({int firstYear, int secondYear})> violatingPairs,
  bool isCompliant,
});

final class PlayerTradeProposal {
  PlayerTradeProposal({
    required this.careerId,
    required this.seasonYear,
    required this.expectedTradeCount,
    required this.firstTeam,
    required this.secondTeam,
    Iterable<PlayerTradeAsset> fromFirst = const [],
    Iterable<PlayerTradeAsset> fromSecond = const [],
    Iterable<DraftPickTradeAsset> picksFromFirst = const [],
    Iterable<DraftPickTradeAsset> picksFromSecond = const [],
    Iterable<DraftRightsTradeAsset> rightsFromFirst = const [],
    Iterable<DraftRightsTradeAsset> rightsFromSecond = const [],
    Iterable<FutureDraftPickTradeAsset> futurePicksFromFirst = const [],
    Iterable<FutureDraftPickTradeAsset> futurePicksFromSecond = const [],
  }) : fromFirst = _players(fromFirst),
       fromSecond = _players(fromSecond),
       picksFromFirst = _picks(picksFromFirst),
       picksFromSecond = _picks(picksFromSecond),
       rightsFromFirst = _rights(rightsFromFirst),
       rightsFromSecond = _rights(rightsFromSecond),
       futurePicksFromFirst = _futurePicks(futurePicksFromFirst),
       futurePicksFromSecond = _futurePicks(futurePicksFromSecond);

  final String careerId;
  final int seasonYear;
  final int expectedTradeCount;
  final TeamId firstTeam;
  final TeamId secondTeam;
  final List<PlayerTradeAsset> fromFirst;
  final List<PlayerTradeAsset> fromSecond;
  final List<DraftPickTradeAsset> picksFromFirst;
  final List<DraftPickTradeAsset> picksFromSecond;
  final List<DraftRightsTradeAsset> rightsFromFirst;
  final List<DraftRightsTradeAsset> rightsFromSecond;
  final List<FutureDraftPickTradeAsset> futurePicksFromFirst;
  final List<FutureDraftPickTradeAsset> futurePicksFromSecond;

  bool get isEmpty =>
      fromFirst.isEmpty &&
      fromSecond.isEmpty &&
      picksFromFirst.isEmpty &&
      picksFromSecond.isEmpty &&
      rightsFromFirst.isEmpty &&
      rightsFromSecond.isEmpty &&
      futurePicksFromFirst.isEmpty &&
      futurePicksFromSecond.isEmpty;

  static List<PlayerTradeAsset> _players(Iterable<PlayerTradeAsset> values) =>
      List.unmodifiable(
        values.toList()
          ..sort((a, b) => a.playerId.value.compareTo(b.playerId.value)),
      );
  static List<DraftPickTradeAsset> _picks(
    Iterable<DraftPickTradeAsset> values,
  ) => List.unmodifiable(
    values.toList()..sort((a, b) => a.overallPick.compareTo(b.overallPick)),
  );
  static List<DraftRightsTradeAsset> _rights(
    Iterable<DraftRightsTradeAsset> values,
  ) => List.unmodifiable(
    values.toList()
      ..sort((a, b) => a.prospectId.value.compareTo(b.prospectId.value)),
  );
  static List<FutureDraftPickTradeAsset> _futurePicks(
    Iterable<FutureDraftPickTradeAsset> values,
  ) => List.unmodifiable(
    values.toList()..sort((a, b) {
      final byYear = a.draftYear.compareTo(b.draftYear);
      if (byYear != 0) return byYear;
      final byRound = a.round.compareTo(b.round);
      if (byRound != 0) return byRound;
      final byOrigin = a.originalOwner.value.compareTo(b.originalOwner.value);
      return byOrigin != 0
          ? byOrigin
          : a.expectedOwner.value.compareTo(b.expectedOwner.value);
    }),
  );
}

enum PlayerTradeRejection {
  windowClosed,
  invalidFranchises,
  emptySide,
  duplicateAsset,
  staleProposal,
  unavailableAsset,
  staleOwnership,
  staleContract,
  alreadyTraded,
  stepienRule,
  rosterLimit,
  capPayroll,
  futureCapPayroll,
  cashReserve,
  emergencyContractRestricted,
  hardshipAuthorizationBound,
  manualRotationConflict,
  incomingOfferRequiresAcceptance,
  releasedPlayerRestricted,
  invalidCareer,
}

final class PlayerTradeRejected implements Exception {
  const PlayerTradeRejected(
    this.reason, {
    this.teamId,
    this.playerId,
    this.detail,
  });
  final PlayerTradeRejection reason;
  final TeamId? teamId;
  final PlayerId? playerId;
  final Object? detail;
  @override
  String toString() =>
      'Player trade rejected: ${reason.name}'
      '${teamId == null ? '' : ' (${teamId!.value})'}'
      '${playerId == null ? '' : ' [${playerId!.value}]'}'
      '${detail == null ? '' : ': $detail'}';
}

typedef _Move = ({
  Player player,
  PlayerContract contract,
  ContractFinancials schedule,
  TeamId to,
});

sealed class _TradeAuthorization {
  const _TradeAuthorization();

  bool allows(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId first,
    TeamId second,
  );
  TradeRecordOrigin get origin;
  TeamId get initiatingTeamId;
  AutonomousTradeMarketContext? get marketContext;
  IncomingTradeOffer? get incomingOffer => null;
  List<TradeAssetTransfer>? get expectedAssets => null;
  TeamId? get authorizingHumanTeamId => null;
}

final class _HumanTradeAuthorization extends _TradeAuthorization {
  const _HumanTradeAuthorization(this.initiator);

  final TeamId initiator;

  @override
  TradeRecordOrigin get origin => TradeRecordOrigin.human;
  @override
  TeamId get initiatingTeamId => initiator;
  @override
  AutonomousTradeMarketContext? get marketContext => null;
  @override
  bool allows(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId first,
    TeamId second,
  ) =>
      initiator == career.userFranchiseId &&
      (first == initiator || second == initiator);
}

final class _AutonomousTradeAuthorization extends _TradeAuthorization {
  const _AutonomousTradeAuthorization({
    required this.initiator,
    required this.counterparty,
    required this.market,
  });

  final TeamId initiator;
  final TeamId counterparty;
  final AutonomousTradeMarketContext market;

  @override
  TradeRecordOrigin get origin => TradeRecordOrigin.autonomous;
  @override
  TeamId get initiatingTeamId => initiator;
  @override
  AutonomousTradeMarketContext get marketContext => market;
  @override
  bool allows(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId first,
    TeamId second,
  ) {
    final idsMatch =
        (first == initiator && second == counterparty) ||
        (first == counterparty && second == initiator);
    final firstAssets =
        proposal.fromFirst.length + proposal.futurePicksFromFirst.length;
    final secondAssets =
        proposal.fromSecond.length + proposal.futurePicksFromSecond.length;
    final playerCount = proposal.fromFirst.length + proposal.fromSecond.length;
    final pickCount =
        proposal.futurePicksFromFirst.length +
        proposal.futurePicksFromSecond.length;
    final supportedAssets =
        proposal.picksFromFirst.isEmpty &&
        proposal.picksFromSecond.isEmpty &&
        proposal.rightsFromFirst.isEmpty &&
        proposal.rightsFromSecond.isEmpty &&
        firstAssets > 0 &&
        secondAssets > 0 &&
        firstAssets <= 2 &&
        secondAssets <= 2 &&
        playerCount > 0 &&
        playerCount <= 2 &&
        pickCount <= 2 &&
        firstAssets + secondAssets <= 4;
    return idsMatch &&
        first != career.userFranchiseId &&
        second != career.userFranchiseId &&
        proposal.seasonYear == career.currentYear &&
        career.phase == CareerPhase.regularSeason &&
        market.seasonYear == career.currentYear &&
        career.regularSeasonState?.completedRounds == market.completedRound &&
        supportedAssets;
  }
}

final class _IncomingOfferAuthorization extends _TradeAuthorization {
  const _IncomingOfferAuthorization(this.offer);

  final IncomingTradeOffer offer;

  @override
  TradeRecordOrigin get origin => TradeRecordOrigin.aiOfferedHumanAccepted;
  @override
  TeamId get initiatingTeamId => offer.proposingTeamId;
  @override
  AutonomousTradeMarketContext? get marketContext => null;
  @override
  IncomingTradeOffer get incomingOffer => offer;
  @override
  List<TradeAssetTransfer> get expectedAssets => offer.assets;
  @override
  TeamId get authorizingHumanTeamId => offer.recipientTeamId;
  @override
  bool allows(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId first,
    TeamId second,
  ) =>
      offer.isPending &&
      offer.careerId == career.id &&
      offer.recipientTeamId == career.userFranchiseId &&
      offer.proposingTeamId != career.userFranchiseId &&
      proposal.firstTeam == offer.firstTeam &&
      proposal.secondTeam == offer.secondTeam &&
      first == offer.proposingTeamId &&
      second == offer.recipientTeamId;
}

/// Pure candidate construction; public callers must use acceptance validation.
abstract final class PlayerTradeService {
  /// Returns an individual player-asset rejection, excluding package-wide
  /// legality such as salary matching, roster limits, and Stepien compliance.
  static PlayerTradeRejection? playerAssetEligibility(
    GmCareer career, {
    required TeamId fromTeamId,
    required PlayerId playerId,
    String? expectedContractId,
  }) {
    final fromTeam = career.league.teams
        .where((team) => team.id == fromTeamId)
        .firstOrNull;
    if (fromTeam == null) return PlayerTradeRejection.unavailableAsset;
    final contract = career.finances.contractForPlayer(playerId);
    if (contract == null) return PlayerTradeRejection.unavailableAsset;
    final player = fromTeam.players
        .where((candidate) => candidate.id == playerId)
        .firstOrNull;
    if (contract.teamId != fromTeamId || player == null) {
      return PlayerTradeRejection.staleOwnership;
    }
    if (expectedContractId != null && contract.id != expectedContractId) {
      return PlayerTradeRejection.staleContract;
    }
    final schedule = career.finances.scheduleFor(contract.id);
    if (!contract.isActiveIn(career.currentYear) ||
        schedule == null ||
        contract.category == RosterCategory.trainingCamp ||
        contract.category != fromTeam.roster.categoryOf(player.id)) {
      return PlayerTradeRejection.unavailableAsset;
    }
    if (career.emergencySettlement?.offers.any(
          (offer) => offer.playerId == playerId,
        ) ==
        true) {
      return PlayerTradeRejection.emergencyContractRestricted;
    }
    if (career.freeAgentPool.acquisitions.forPlayer(playerId)?.origin ==
        AcquisitionOrigin.hardship) {
      return PlayerTradeRejection.hardshipAuthorizationBound;
    }
    return null;
  }

  static GmCareer buildCandidate(
    GmCareer career,
    PlayerTradeProposal proposal, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) => _buildCandidate(
    career,
    proposal,
    authorization: _HumanTradeAuthorization(career.userFranchiseId),
    commandInProgress: commandInProgress,
    recoveryRequired: recoveryRequired,
    allowDraftDay: allowDraftDay,
  );

  static GmCareer _buildCandidate(
    GmCareer career,
    PlayerTradeProposal proposal, {
    required _TradeAuthorization authorization,
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) {
    if (!CareerTradeWindowPolicy.evaluate(
      career,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: allowDraftDay,
    ).isOpen) {
      throw const PlayerTradeRejected(PlayerTradeRejection.windowClosed);
    }
    if (proposal.careerId != career.id ||
        proposal.seasonYear != career.currentYear ||
        proposal.expectedTradeCount != career.tradeHistory.length) {
      throw const PlayerTradeRejected(PlayerTradeRejection.staleProposal);
    }
    final first = career.league.teams
        .where((t) => t.id == proposal.firstTeam)
        .firstOrNull;
    final second = career.league.teams
        .where((t) => t.id == proposal.secondTeam)
        .firstOrNull;
    if (first == null ||
        second == null ||
        first.id == second.id ||
        !authorization.allows(career, proposal, first.id, second.id)) {
      throw const PlayerTradeRejected(PlayerTradeRejection.invalidFranchises);
    }
    bool hasAssets(
      List<PlayerTradeAsset> players,
      List<DraftPickTradeAsset> picks,
      List<DraftRightsTradeAsset> rights,
      List<FutureDraftPickTradeAsset> futurePicks,
    ) =>
        players.isNotEmpty ||
        picks.isNotEmpty ||
        rights.isNotEmpty ||
        futurePicks.isNotEmpty;
    if (!hasAssets(
          proposal.fromFirst,
          proposal.picksFromFirst,
          proposal.rightsFromFirst,
          proposal.futurePicksFromFirst,
        ) ||
        !hasAssets(
          proposal.fromSecond,
          proposal.picksFromSecond,
          proposal.rightsFromSecond,
          proposal.futurePicksFromSecond,
        )) {
      throw const PlayerTradeRejected(PlayerTradeRejection.emptySide);
    }
    final ids = <PlayerId>{};
    final contractIds = <String>{};
    final assetKeys = <String>{};
    final logicalPickKeys = <String>{};
    for (final asset in [...proposal.fromFirst, ...proposal.fromSecond]) {
      if (!ids.add(asset.playerId) ||
          !contractIds.add(asset.contractId) ||
          !assetKeys.add('player:${asset.playerId.value}')) {
        throw PlayerTradeRejected(
          PlayerTradeRejection.duplicateAsset,
          playerId: asset.playerId,
        );
      }
    }
    for (final asset in [
      ...proposal.picksFromFirst,
      ...proposal.picksFromSecond,
    ]) {
      if (!assetKeys.add('pick:${asset.draftYear}:${asset.overallPick}')) {
        throw const PlayerTradeRejected(PlayerTradeRejection.duplicateAsset);
      }
      if (asset.draftYear == career.currentYear &&
          asset.overallPick >= 1 &&
          asset.overallPick <= career.draftOrder.totalPicks) {
        final pick = career.draftOrder.pickAt(asset.overallPick);
        final logicalId =
            'logicalPick:${asset.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
        if (!logicalPickKeys.add(logicalId)) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.duplicateAsset,
            detail: logicalId,
          );
        }
      }
    }
    for (final asset in [
      ...proposal.futurePicksFromFirst,
      ...proposal.futurePicksFromSecond,
    ]) {
      final canonicalKey =
          'futurePick:${asset.draftYear}:r${asset.round}:${asset.originalOwner.value}';
      final logicalId =
          'logicalPick:${asset.draftYear}:r${asset.round}:${asset.originalOwner.value}';
      if (!assetKeys.add(canonicalKey) || !logicalPickKeys.add(logicalId)) {
        throw PlayerTradeRejected(
          PlayerTradeRejection.duplicateAsset,
          detail: logicalId,
        );
      }
    }
    for (final asset in [
      ...proposal.rightsFromFirst,
      ...proposal.rightsFromSecond,
    ]) {
      if (!ids.add(asset.prospectId) ||
          !assetKeys.add(
            'rights:${asset.draftYear}:${asset.prospectId.value}',
          )) {
        throw PlayerTradeRejected(
          PlayerTradeRejection.duplicateAsset,
          playerId: asset.prospectId,
        );
      }
    }
    final previousKeys = <String>{};
    final previousLogicalIds = <String>{};
    for (final record in career.tradeHistory) {
      if (record.seasonYear != career.currentYear) continue;
      for (final a in record.assets) {
        previousKeys.add(a.canonicalKey);
        if (a.logicalPickId != null) {
          previousLogicalIds.add(a.logicalPickId!);
        }
      }
    }
    if (assetKeys.any(previousKeys.contains) ||
        logicalPickKeys.any(previousLogicalIds.contains)) {
      throw const PlayerTradeRejected(PlayerTradeRejection.alreadyTraded);
    }
    final pickMoves = <int, TeamId>{};
    final rightsMoves = <String, TeamId>{};
    final futurePickMoves =
        <({String logicalId, TeamId fromTeamId, TeamId toTeamId})>[];
    final moves = <String, _Move>{};
    void resolve(Team from, Team to, List<PlayerTradeAsset> assets) {
      for (final asset in assets) {
        Never reject(PlayerTradeRejection reason) => throw PlayerTradeRejected(
          reason,
          teamId: from.id,
          playerId: asset.playerId,
        );
        final eligibility = playerAssetEligibility(
          career,
          fromTeamId: from.id,
          playerId: asset.playerId,
          expectedContractId: asset.contractId,
        );
        if (eligibility != null) reject(eligibility);
        if (career.releaseLedger.isRestrictedFromSigning(
          teamId: to.id,
          playerId: asset.playerId,
          seasonYear: career.currentYear,
        )) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.releasedPlayerRestricted,
            teamId: to.id,
            playerId: asset.playerId,
          );
        }
        final current = career.finances.contractForPlayer(asset.playerId)!;
        final player = from.players
            .where((p) => p.id == asset.playerId)
            .firstOrNull!;
        final schedule = career.finances.scheduleFor(current.id)!;
        moves[current.id] = (
          player: player,
          contract: current,
          schedule: schedule,
          to: to.id,
        );
      }
    }

    resolve(first, second, proposal.fromFirst);
    resolve(second, first, proposal.fromSecond);
    void resolvePicks(Team from, Team to, List<DraftPickTradeAsset> assets) {
      final draft = career.draftExecutionState;
      final currentOverallPick = draft.currentOverallPick;
      for (final asset in assets) {
        if (career.currentYear != asset.draftYear ||
            draft.isCompleted ||
            (draft.isInProgress &&
                (currentOverallPick == null ||
                    asset.overallPick < currentOverallPick)) ||
            asset.overallPick < 1 ||
            asset.overallPick > career.draftOrder.totalPicks) {
          throw const PlayerTradeRejected(
            PlayerTradeRejection.unavailableAsset,
          );
        }
        final pick = career.draftOrder.pickAt(asset.overallPick);
        if (pick.currentOwnerTeamId != asset.expectedOwner ||
            pick.currentOwnerTeamId != from.id) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.staleOwnership,
            teamId: from.id,
          );
        }
        pickMoves[asset.overallPick] = to.id;
      }
    }

    void resolveRights(Team from, Team to, List<DraftRightsTradeAsset> assets) {
      for (final asset in assets) {
        final current = asset.draftYear == career.currentYear
            ? career.draftExecutionState.draftRights[asset.prospectId.value]
            : career.careerDraftRights[asset.prospectId.value];
        if (current == null ||
            career.rookieSigningLedger.isSigned(asset.prospectId) ||
            current.seasonYear != asset.draftYear ||
            current.overallPick != asset.overallPick) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.unavailableAsset,
            teamId: from.id,
            playerId: asset.prospectId,
          );
        }
        if (current.owningTeamId != asset.expectedOwner ||
            current.owningTeamId != from.id) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.staleOwnership,
            teamId: from.id,
            playerId: asset.prospectId,
          );
        }
        if (asset.draftYear == career.currentYear &&
            career.draftExecutionState.isCompleted &&
            const RookieAiSigningService().pendingRights(career).isNotEmpty) {
          throw const PlayerTradeRejected(PlayerTradeRejection.windowClosed);
        }
        rightsMoves[asset.prospectId.value] = to.id;
      }
    }

    void resolveFuturePicks(
      Team from,
      Team to,
      List<FutureDraftPickTradeAsset> assets,
    ) {
      for (final asset in assets) {
        final logicalId =
            'logicalPick:${asset.draftYear}:r${asset.round}:${asset.originalOwner.value}';
        if (asset.draftYear <= career.currentYear ||
            (asset.round != 1 && asset.round != 2)) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.unavailableAsset,
            teamId: from.id,
            detail: logicalId,
          );
        }
        final existing = career.futureDraftPicks.pickFor(
          draftYear: asset.draftYear,
          round: asset.round,
          originalOwnerTeamId: asset.originalOwner,
        );
        if (existing == null) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.unavailableAsset,
            teamId: from.id,
            detail: logicalId,
          );
        }
        if (existing.currentOwnerTeamId != asset.expectedOwner ||
            existing.currentOwnerTeamId != from.id) {
          throw PlayerTradeRejected(
            PlayerTradeRejection.staleOwnership,
            teamId: from.id,
            detail: logicalId,
          );
        }
        futurePickMoves.add((
          logicalId: logicalId,
          fromTeamId: from.id,
          toTeamId: to.id,
        ));
      }
    }

    resolvePicks(first, second, proposal.picksFromFirst);
    resolvePicks(second, first, proposal.picksFromSecond);
    resolveRights(first, second, proposal.rightsFromFirst);
    resolveRights(second, first, proposal.rightsFromSecond);
    resolveFuturePicks(first, second, proposal.futurePicksFromFirst);
    resolveFuturePicks(second, first, proposal.futurePicksFromSecond);
    final nextDraftOrder = pickMoves.isEmpty
        ? career.draftOrder
        : DraftOrder(
            picks: [
              for (final pick in career.draftOrder.picks)
                DraftPick(
                  round: pick.round,
                  pickInRound: pick.pickInRound,
                  overallPick: pick.overallPick,
                  originalOwnerTeamId: pick.originalOwnerTeamId,
                  currentOwnerTeamId:
                      pickMoves[pick.overallPick] ?? pick.currentOwnerTeamId,
                ),
            ],
          );
    final nextFutureDraftPicks = futurePickMoves.isEmpty
        ? career.futureDraftPicks
        : career.futureDraftPicks.transferBatch(futurePickMoves);
    _validateStepienRule(
      career: career,
      firstTeam: first.id,
      secondTeam: second.id,
      nextDraftOrder: nextDraftOrder,
      nextFutureDraftPicks: nextFutureDraftPicks,
    );
    final nextDraftState = rightsMoves.isEmpty
        ? career.draftExecutionState
        : DraftExecutionState(
            status: career.draftExecutionState.status,
            selections: career.draftExecutionState.selections,
            draftRights: {
              for (final entry
                  in career.draftExecutionState.draftRights.entries)
                entry.key: DraftRights(
                  prospectId: entry.value.prospectId,
                  owningTeamId:
                      rightsMoves[entry.key] ?? entry.value.owningTeamId,
                  overallPick: entry.value.overallPick,
                  seasonYear: entry.value.seasonYear,
                ),
            },
          );
    final nextCareerRights = rightsMoves.isEmpty
        ? career.careerDraftRights
        : {
            for (final entry in career.careerDraftRights.entries)
              entry.key: DraftRights(
                prospectId: entry.value.prospectId,
                owningTeamId:
                    rightsMoves[entry.key] ?? entry.value.owningTeamId,
                overallPick: entry.value.overallPick,
                seasonYear: entry.value.seasonYear,
              ),
          };
    final nextFirst = _rosterAfter(first, ids, moves.values, career.phase);
    final nextSecond = _rosterAfter(second, ids, moves.values, career.phase);
    if (career.phase == CareerPhase.regularSeason &&
        career.userRotation.isManual) {
      final userTeam = nextFirst.id == career.userFranchiseId
          ? nextFirst
          : nextSecond;
      final resolution = CareerRotationService.resolve(
        career.userRotation,
        RegularSeasonGameAdapter.standardTeamFor(userTeam),
      );
      if (!resolution.isValid) {
        throw PlayerTradeRejected(
          PlayerTradeRejection.manualRotationConflict,
          teamId: userTeam.id,
          detail: resolution.issues,
        );
      }
    }
    final before = career.finances;
    final movedTeamByPlayerId = <String, TeamId>{
      for (final move in moves.values) move.player.id.value: move.to,
    };
    final after = CareerFinances(
      contracts: [
        for (final c in before.contracts.values)
          if (movedTeamByPlayerId[c.playerId.value] case final toTeam?)
            PlayerContract(
              id: c.id,
              playerId: c.playerId,
              teamId: toTeam,
              category: c.category,
              startYear: c.startYear,
              durationYears: c.durationYears,
              source: c.source,
              rookieContractId: c.rookieContractId,
            )
          else
            c,
      ],
      schedules: [
        for (final s in before.schedules.values)
          if (movedTeamByPlayerId[s.playerId.value] case final toTeam?)
            ContractFinancials(
              contractId: s.contractId,
              playerId: s.playerId,
              teamId: toTeam,
              annualSalaries: s.annualSalaries,
              guaranteedYears: s.guaranteedYears,
              source: s.source,
              signedYear: s.signedYear,
            )
          else
            s,
      ],
      teamFinances: before.teamFinances.values,
      staffCommitments: before.staffCommitments.values,
      facilities: before.facilities.values,
      guaranteedLiabilities: before.guaranteedLiabilities.values,
      debtByTeam: before.debtByTeam,
    );
    final year = career.currentYear;
    final lastYear = moves.values.fold(
      year,
      (last, move) => math.max(
        last,
        move.contract.startYear + move.contract.durationYears - 1,
      ),
    );
    _validateMoney(before, after, nextFirst, year, lastYear, moves.isEmpty);
    _validateMoney(before, after, nextSecond, year, lastYear, moves.isEmpty);
    final league = League.create(
      id: career.league.id,
      name: career.league.name,
      config: career.league.config,
      teams: [
        for (final team in career.league.teams)
          if (team.id == first.id)
            nextFirst
          else if (team.id == second.id)
            nextSecond
          else
            team,
      ],
      enforceRosterSize: false,
      enforcePositionCoverage: false,
    );
    TeamId rightsOriginalOwner(DraftRights asset) {
      for (final selection in career.draftExecutionState.selections) {
        if (selection.prospectId == asset.prospectId &&
            selection.seasonYear == asset.seasonYear) {
          return selection.selectingTeamId;
        }
      }
      for (final record in career.tradeHistory) {
        for (final transfer in record.assets) {
          if (transfer.kind == TradeAssetKind.rights &&
              transfer.playerId == asset.prospectId &&
              transfer.draftYear == asset.seasonYear) {
            return transfer.originalOwner!;
          }
        }
      }
      return asset.owningTeamId;
    }

    final receipt = TradeRecord(
      seasonYear: year,
      sequence: career.tradeHistory.length + 1,
      phase: career.phase,
      completedRounds: career.phase == CareerPhase.regularSeason
          ? career.regularSeasonState!.completedRounds
          : null,
      firstTeam: first.id,
      secondTeam: second.id,
      assets: [
        for (final move in moves.values)
          TradeAssetTransfer.player(
            playerId: move.player.id,
            contractId: move.contract.id,
            from: move.contract.teamId,
            to: move.to,
            startYear: move.contract.startYear,
            endYear: move.contract.startYear + move.contract.durationYears - 1,
            termsDigest: TradeRecord.termsDigest(move.contract, move.schedule),
          ),
        for (final asset in proposal.picksFromFirst)
          TradeAssetTransfer.pick(
            draftYear: asset.draftYear,
            overallPick: asset.overallPick,
            originalOwner: career.draftOrder
                .pickAt(asset.overallPick)
                .originalOwnerTeamId,
            from: first.id,
            to: second.id,
          ),
        for (final asset in proposal.picksFromSecond)
          TradeAssetTransfer.pick(
            draftYear: asset.draftYear,
            overallPick: asset.overallPick,
            originalOwner: career.draftOrder
                .pickAt(asset.overallPick)
                .originalOwnerTeamId,
            from: second.id,
            to: first.id,
          ),
        for (final asset in proposal.rightsFromFirst)
          TradeAssetTransfer.rights(
            prospectId: asset.prospectId,
            draftYear: asset.draftYear,
            overallPick: asset.overallPick,
            originalOwner: rightsOriginalOwner(
              career.draftExecutionState.draftRights[asset.prospectId.value] ??
                  career.careerDraftRights[asset.prospectId.value]!,
            ),
            from: first.id,
            to: second.id,
          ),
        for (final asset in proposal.rightsFromSecond)
          TradeAssetTransfer.rights(
            prospectId: asset.prospectId,
            draftYear: asset.draftYear,
            overallPick: asset.overallPick,
            originalOwner: rightsOriginalOwner(
              career.draftExecutionState.draftRights[asset.prospectId.value] ??
                  career.careerDraftRights[asset.prospectId.value]!,
            ),
            from: second.id,
            to: first.id,
          ),
        for (final asset in proposal.futurePicksFromFirst)
          TradeAssetTransfer.futurePick(
            draftYear: asset.draftYear,
            round: asset.round,
            originalOwner: asset.originalOwner,
            from: first.id,
            to: second.id,
          ),
        for (final asset in proposal.futurePicksFromSecond)
          TradeAssetTransfer.futurePick(
            draftYear: asset.draftYear,
            round: asset.round,
            originalOwner: asset.originalOwner,
            from: second.id,
            to: first.id,
          ),
      ],
      firstTeamImpact: (
        capPayrollDelta:
            after.capPayrollFor(first.id, year) -
            before.capPayrollFor(first.id, year),
        cashPayrollDelta:
            after.cashPayrollFor(first.id, year) -
            before.cashPayrollFor(first.id, year),
      ),
      origin: authorization.origin,
      initiatingTeamId: authorization.initiatingTeamId,
      marketContext: authorization.marketContext,
      incomingOfferId: authorization.incomingOffer?.id,
      incomingOfferMarketContext:
          authorization.incomingOffer?.originatingMarket,
      authorizingHumanTeamId: authorization.authorizingHumanTeamId,
    );
    final expectedAssets = authorization.expectedAssets;
    if (expectedAssets != null &&
        !_sameTradeAssets(receipt.assets, expectedAssets)) {
      throw const PlayerTradeRejected(PlayerTradeRejection.staleContract);
    }
    if (authorization is _HumanTradeAuthorization &&
        _matchesPendingIncomingOffer(career, receipt)) {
      throw const PlayerTradeRejected(
        PlayerTradeRejection.incomingOfferRequiresAcceptance,
      );
    }

    final updatedOffers = _incomingOffersAfterReceipt(
      career,
      receipt,
      authorization.incomingOffer,
    );
    try {
      return career.copyWith(
        league: league,
        finances: after,
        tradeHistory: [...career.tradeHistory, receipt],
        draftOrder: nextDraftOrder,
        draftExecutionState: nextDraftState,
        careerDraftRights: nextCareerRights,
        futureDraftPicks: nextFutureDraftPicks,
        incomingTradeOffers: updatedOffers,
      );
    } on FormatException catch (error) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.invalidCareer,
        detail: error,
      );
    } on DomainValidationException catch (error) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.invalidCareer,
        detail: error,
      );
    }
  }

  /// Validates Ballgorithm's simplified NBA-inspired forward-looking Stepien Rule
  /// (not full NBA CBA compliance; swaps, protections, and 3-team deals are excluded).
  ///
  /// Both participating franchises must hold at least one Round 1 draft pick
  /// (original or acquired) in every adjacent pair of drafts across the active
  /// 4-draft horizon after applying the complete transaction atomically.
  /// Returns the canonical upcoming four-draft horizon `[Y..Y+3]` pre-draft or
  /// `[Y+1..Y+4]` post-draft.
  static List<int> activeStepienHorizonYears(GmCareer career) {
    final isCompleted = career.draftExecutionState.isCompleted;
    return isCompleted
        ? [
            for (var offset = 1; offset <= 4; offset++)
              career.currentYear + offset,
          ]
        : [
            for (var offset = 0; offset <= 3; offset++)
              career.currentYear + offset,
          ];
  }

  /// Evaluates simplified Stepien compliance on [draftOrder] / [futureDraftPicks]
  /// (defaulting to [career]'s current inventories) using the authoritative rule.
  static TradeStepienStatus evaluateStepienStatus({
    required GmCareer career,
    required TeamId teamId,
    DraftOrder? draftOrder,
    FutureDraftPickInventory? futureDraftPicks,
  }) {
    final isCompleted = career.draftExecutionState.isCompleted;
    final horizonYears = activeStepienHorizonYears(career);
    final activeDraftOrder = draftOrder ?? career.draftOrder;
    final activeFuturePicks = futureDraftPicks ?? career.futureDraftPicks;

    int round1Count(int draftYear) {
      if (!isCompleted && draftYear == career.currentYear) {
        return activeDraftOrder.round1Picks
            .where((pick) => pick.currentOwnerTeamId == teamId)
            .length;
      }
      return activeFuturePicks
          .forDraftYear(draftYear)
          .where((pick) => pick.round == 1 && pick.currentOwnerTeamId == teamId)
          .length;
    }

    final counts = <int, int>{for (final y in horizonYears) y: round1Count(y)};
    final violating = <({int firstYear, int secondYear})>[];
    for (var i = 0; i < horizonYears.length - 1; i++) {
      final firstYear = horizonYears[i];
      final secondYear = horizonYears[i + 1];
      if (counts[firstYear] == 0 && counts[secondYear] == 0) {
        violating.add((firstYear: firstYear, secondYear: secondYear));
      }
    }
    return (
      horizonYears: List.unmodifiable(horizonYears),
      round1CountsByYear: Map.unmodifiable(counts),
      violatingPairs: List.unmodifiable(violating),
      isCompliant: violating.isEmpty,
    );
  }

  static void _validateStepienRule({
    required GmCareer career,
    required TeamId firstTeam,
    required TeamId secondTeam,
    required DraftOrder nextDraftOrder,
    required FutureDraftPickInventory nextFutureDraftPicks,
  }) {
    for (final teamId in [firstTeam, secondTeam]) {
      final status = evaluateStepienStatus(
        career: career,
        teamId: teamId,
        draftOrder: nextDraftOrder,
        futureDraftPicks: nextFutureDraftPicks,
      );
      if (!status.isCompliant) {
        final pair = status.violatingPairs.first;
        throw PlayerTradeRejected(
          PlayerTradeRejection.stepienRule,
          teamId: teamId,
          detail:
              'Cannot hold zero first-round picks in consecutive drafts '
              '${pair.firstYear} and ${pair.secondYear}',
        );
      }
    }
  }

  static Team _rosterAfter(
    Team team,
    Set<PlayerId> moved,
    Iterable<_Move> moves,
    CareerPhase phase,
  ) {
    final incoming = moves.where((m) => m.to == team.id).toList()
      ..sort((a, b) => a.player.id.value.compareTo(b.player.id.value));
    final survivors = team.players.where((p) => !moved.contains(p.id));
    final roster = Roster(
      [...survivors, for (final move in incoming) move.player],
      categories: {
        for (final p in survivors) p.id.value: team.roster.categoryOf(p.id),
        for (final move in incoming)
          move.player.id.value: move.contract.category,
      },
    );
    final validation = phase == CareerPhase.regularSeason
        ? RosterRules.validateRegularSeasonReadiness(
            standardCount: roster.standardCount,
            twoWayCount: roster.twoWayCount,
            trainingCampCount: roster.trainingCampCount,
          )
        : roster.validateStructure(phase: phase);
    if (!validation.isValid) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.rosterLimit,
        teamId: team.id,
        detail: validation.issues,
      );
    }
    return team.copyWith(roster: roster);
  }

  static int minimumRosterReserve(int standardPlayers) =>
      FinancialRules.minimumSalary *
      math.max(0, RosterRules.minRegularSeasonStandard - standardPlayers);

  static void _validateMoney(
    CareerFinances before,
    CareerFinances after,
    Team team,
    int year,
    int lastYear,
    bool draftOnly,
  ) {
    final id = team.id;
    const cap = FinancialRules.salaryCap;
    final oldPayroll = before.capPayrollFor(id, year);
    final newPayroll = after.capPayrollFor(id, year);
    final unchangedGrandfatheredDraftOnly =
        draftOnly &&
        before.financesFor(id).capGrandfathered &&
        newPayroll == oldPayroll;
    if (newPayroll > cap &&
        newPayroll >= oldPayroll &&
        !unchangedGrandfatheredDraftOnly) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.capPayroll,
        teamId: id,
        detail: '$oldPayroll -> $newPayroll ($cap standard cap)',
      );
    }
    final reserve = minimumRosterReserve(team.roster.standardCount);
    final netCash =
        after.projectedEndOfSeasonCash(id, year) - after.debtFor(id);
    if (netCash < reserve) {
      throw PlayerTradeRejected(
        PlayerTradeRejection.cashReserve,
        teamId: id,
        detail: '$netCash available, $reserve required',
      );
    }
    final tf = before.financesFor(id);
    var oldGrandfathered = tf.capGrandfathered;
    var newGrandfathered = tf.capGrandfathered;
    final grandfatheredCeiling =
        tf.grandfatheredPayroll + FinancialRules.maximumReliefOverage;
    for (var future = year + 1; future <= lastYear; future++) {
      final old = before.capPayrollFor(id, future);
      final next = after.capPayrollFor(id, future);
      oldGrandfathered &= old > cap;
      newGrandfathered &= next > cap;
      final oldOverage = math.max(
        0,
        old - (oldGrandfathered ? grandfatheredCeiling : cap),
      );
      final newOverage = math.max(
        0,
        next - (newGrandfathered ? grandfatheredCeiling : cap),
      );
      if (newOverage > oldOverage) {
        throw PlayerTradeRejected(
          PlayerTradeRejection.futureCapPayroll,
          teamId: id,
          detail: 'year $future scheduled overage $oldOverage -> $newOverage',
        );
      }
    }
  }

  static bool _matchesPendingIncomingOffer(
    GmCareer career,
    TradeRecord receipt,
  ) {
    return career.incomingTradeOffers.any((offer) {
      if (!offer.isPending) return false;
      final sameTeams =
          offer.firstTeam == receipt.firstTeam &&
              offer.secondTeam == receipt.secondTeam ||
          offer.firstTeam == receipt.secondTeam &&
              offer.secondTeam == receipt.firstTeam;
      return sameTeams &&
          offer.seasonYear == receipt.seasonYear &&
          _sameEconomicPackage(offer.assets, receipt.assets);
    });
  }

  static bool _sameEconomicPackage(
    List<TradeAssetTransfer> first,
    List<TradeAssetTransfer> second,
  ) {
    if (first.length != second.length) return false;
    final firstKeys = {
      for (final asset in first)
        (
          identity: switch (asset.kind) {
            TradeAssetKind.player => 'player:${asset.playerId!.value}',
            TradeAssetKind.pick ||
            TradeAssetKind.futurePick => asset.logicalPickId!,
            TradeAssetKind.rights =>
              'rights:${asset.draftYear}:${asset.playerId!.value}',
          },
          from: asset.from.value,
          to: asset.to.value,
        ),
    };
    if (firstKeys.length != first.length) return false;
    return second.every(
      (asset) => firstKeys.remove((
        identity: switch (asset.kind) {
          TradeAssetKind.player => 'player:${asset.playerId!.value}',
          TradeAssetKind.pick ||
          TradeAssetKind.futurePick => asset.logicalPickId!,
          TradeAssetKind.rights =>
            'rights:${asset.draftYear}:${asset.playerId!.value}',
        },
        from: asset.from.value,
        to: asset.to.value,
      )),
    );
  }

  static bool _sameTradeAssets(
    List<TradeAssetTransfer> first,
    List<TradeAssetTransfer> second,
  ) {
    if (first.length != second.length) return false;
    for (var i = 0; i < first.length; i++) {
      if (jsonEncode(first[i].toJson()) != jsonEncode(second[i].toJson())) {
        return false;
      }
    }
    return true;
  }

  static List<IncomingTradeOffer> _incomingOffersAfterReceipt(
    GmCareer career,
    TradeRecord receipt,
    IncomingTradeOffer? acceptedOffer,
  ) {
    if (career.incomingTradeOffers.isEmpty) {
      return career.incomingTradeOffers;
    }
    return [
      for (final offer in career.incomingTradeOffers)
        if (acceptedOffer?.id == offer.id)
          offer.resolve(
            status: IncomingTradeOfferStatus.accepted,
            seasonYear: career.currentYear,
            completedRound:
                career.regularSeasonState?.completedRounds ??
                offer.createdCompletedRound,
            transactionReceiptId: receipt.id,
          )
        else if (offer.isPending &&
            offer.assets.any(
              (asset) => receipt.assets.any(
                (moved) =>
                    moved.canonicalKey == asset.canonicalKey ||
                    moved.logicalPickId != null &&
                        moved.logicalPickId == asset.logicalPickId,
              ),
            ))
          offer.resolve(
            status: IncomingTradeOfferStatus.invalidated,
            seasonYear: career.currentYear,
            completedRound:
                career.regularSeasonState?.completedRounds ??
                offer.createdCompletedRound,
            reason: IncomingTradeOfferResolutionReason.assetUnavailable,
          )
        else
          offer,
    ];
  }
}
