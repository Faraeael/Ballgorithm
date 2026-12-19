import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../draft/ai_rookie_signing_service.dart';
import '../models/free_agent_acquisition.dart';
import '../models/ids.dart';
import 'career_phase.dart';
import 'gm_career.dart';
import 'incoming_trade_offer.dart';
import 'trade_record.dart';
import 'trade_service.dart';
import 'trade_valuation.dart';
import 'trade_window.dart';

/// Public-safe trade decision; never exposes a candidate career.
enum TradeOfferStatus { illegal, legalRejected, legalAccepted }

/// Machine-readable reason why [TradeOfferService.executeAccepted] rejected a quote.
enum TradeQuoteRejectionReason {
  unsupportedValuationVersion,
  outdatedBalancingRevision,
  forgedOrUnverifiedQuote,
  quoteNotAccepted,
  proposalMismatch,
  franchiseMismatch,
  careerMismatch,
  staleStateFingerprint,
  liveValidationRejected,
}

typedef TradeQuoteCareerContext = ({
  String careerId,
  int seasonYear,
  CareerPhase phase,
  int expectedTradeCount,
});

typedef TradePayrollYearPreview = ({
  int year,
  int capBefore,
  int capAfter,
  int cashBefore,
  int cashAfter,
});

final class TradeTeamPreview {
  const TradeTeamPreview({
    required this.teamId,
    required this.capPayrollBefore,
    required this.capPayrollAfter,
    required this.cashPayrollBefore,
    required this.cashPayrollAfter,
    required this.projectedCashAfterDebtBefore,
    required this.projectedCashAfterDebtAfter,
    required this.standardPlayersBefore,
    required this.standardPlayersAfter,
    required this.twoWayPlayersBefore,
    required this.twoWayPlayersAfter,
    required this.minimumRosterReserveBefore,
    required this.minimumRosterReserveAfter,
    required this.payrollByYear,
  });
  final TeamId teamId;
  final int capPayrollBefore;
  final int capPayrollAfter;
  final int cashPayrollBefore;
  final int cashPayrollAfter;
  final int projectedCashAfterDebtBefore;
  final int projectedCashAfterDebtAfter;
  final int standardPlayersBefore;
  final int standardPlayersAfter;
  final int twoWayPlayersBefore;
  final int twoWayPlayersAfter;
  final int minimumRosterReserveBefore;
  final int minimumRosterReserveAfter;
  final List<TradePayrollYearPreview> payrollByYear;
}

/// Ephemeral, read-only league-wide public rank & quality-tier projection for UI
/// presentation. Computed once per career state without RNG or hidden inputs.
final class TradeDraftCapitalProjection {
  const TradeDraftCapitalProjection._(this.rankSource, this._ranksByTeamId);

  final TradeProjectionRankSource rankSource;
  final Map<String, int> _ranksByTeamId;

  /// Public projected team strength rank (`1..30`, `1` strongest) for
  /// [originalOwner].
  int projectedRankFor(TeamId originalOwner) =>
      _ranksByTeamId[originalOwner.value] ??
      (throw ArgumentError.value(
        originalOwner.value,
        'originalOwner',
        'Unknown franchise id in career projection',
      ));

  /// Public quality classification for a future pick originating from
  /// [originalOwner].
  TradePickQualityBand qualityBandFor({
    required int round,
    required TeamId originalOwner,
  }) => TradeValuationService.qualityBandForFuturePick(
    round: round,
    projectedRank: projectedRankFor(originalOwner),
  );
}

/// Ephemeral, read-only trade evaluation quote bound to a canonical proposal and
/// authoritative pre-trade state fingerprint. Never serialized into career JSON.
final class TradeOfferQuote {
  const TradeOfferQuote._(
    this.status,
    this.legalReason,
    this.valuation,
    this.teamPreviews,
    this.valuationVersion,
    this.balancingRevision,
    this.proposalId,
    this.initiatingFranchiseId,
    this.counterpartyFranchiseId,
    this.careerContext,
    this.stateFingerprint,
    this._career,
    this._proposal,
    this._authenticProductionQuote, {
    this.legalRejectionTeamId,
    this.legalRejectionDetail,
    this.counterofferOfferId,
  });

  /// Test-only factory used to construct modified or unverified quotes so tests
  /// can assert [TradeOfferService.executeAccepted] rejects tampered metadata.
  factory TradeOfferQuote.forTesting({
    required TradeOfferStatus status,
    PlayerTradeRejection? legalReason,
    TeamId? legalRejectionTeamId,
    Object? legalRejectionDetail,
    TradeValuation? valuation,
    Map<TeamId, TradeTeamPreview> teamPreviews = const {},
    int valuationVersion = TradeValuationService.currentValuationVersion,
    int balancingRevision = TradeValuationService.currentBalancingRevision,
    required String proposalId,
    required TeamId initiatingFranchiseId,
    required TeamId counterpartyFranchiseId,
    required TradeQuoteCareerContext careerContext,
    required String stateFingerprint,
    required GmCareer career,
    required PlayerTradeProposal proposal,
    bool authenticProductionQuote = false,
    String? counterofferOfferId,
  }) => TradeOfferQuote._(
    status,
    legalReason,
    valuation,
    teamPreviews,
    valuationVersion,
    balancingRevision,
    proposalId,
    initiatingFranchiseId,
    counterpartyFranchiseId,
    careerContext,
    stateFingerprint,
    career,
    proposal,
    authenticProductionQuote,
    legalRejectionTeamId: legalRejectionTeamId,
    legalRejectionDetail: legalRejectionDetail,
    counterofferOfferId: counterofferOfferId,
  );

  final TradeOfferStatus status;
  final PlayerTradeRejection? legalReason;
  final TeamId? legalRejectionTeamId;
  final Object? legalRejectionDetail;
  final TradeValuation? valuation;
  final Map<TeamId, TradeTeamPreview> teamPreviews;
  final int valuationVersion;
  final int balancingRevision;
  final String proposalId;
  final TeamId initiatingFranchiseId;
  final TeamId counterpartyFranchiseId;
  final TradeQuoteCareerContext careerContext;
  final String stateFingerprint;
  final GmCareer _career;
  final PlayerTradeProposal _proposal;
  final bool _authenticProductionQuote;
  final String? counterofferOfferId;
}

final class TradeQuoteRejected implements Exception {
  const TradeQuoteRejected(
    this.status, {
    this.reason,
    this.quoteRejectionReason,
  });
  final TradeOfferStatus status;
  final Object? reason;
  final TradeQuoteRejectionReason? quoteRejectionReason;

  @override
  String toString() =>
      'TradeQuoteRejected(${status.name}'
      '${quoteRejectionReason == null ? '' : ', quoteReason=${quoteRejectionReason!.name}'}'
      '${reason == null ? '' : ', detail=$reason'})';
}

/// Evaluation is read-only. Execution accepts only an unchanged, freshly
/// revalidated production quote.
abstract final class TradeOfferService {
  /// Returns the canonical counterparty team ID for [proposal] relative to
  /// [career.userFranchiseId].
  static TeamId counterpartyFor(
    GmCareer career,
    PlayerTradeProposal proposal,
  ) => proposal.firstTeam == career.userFranchiseId
      ? proposal.secondTeam
      : proposal.firstTeam;

  /// Canonical SHA-256 identity digest for [proposal].
  static String canonicalProposalDigest(PlayerTradeProposal proposal) {
    final payload = {
      'careerId': proposal.careerId,
      'seasonYear': proposal.seasonYear,
      'expectedTradeCount': proposal.expectedTradeCount,
      'firstTeam': proposal.firstTeam.value,
      'secondTeam': proposal.secondTeam.value,
      'fromFirst': [
        for (final a in proposal.fromFirst)
          {'p': a.playerId.value, 'c': a.contractId},
      ],
      'fromSecond': [
        for (final a in proposal.fromSecond)
          {'p': a.playerId.value, 'c': a.contractId},
      ],
      'picksFromFirst': [
        for (final a in proposal.picksFromFirst)
          {'y': a.draftYear, 'o': a.overallPick, 'e': a.expectedOwner.value},
      ],
      'picksFromSecond': [
        for (final a in proposal.picksFromSecond)
          {'y': a.draftYear, 'o': a.overallPick, 'e': a.expectedOwner.value},
      ],
      'rightsFromFirst': [
        for (final a in proposal.rightsFromFirst)
          {
            'p': a.prospectId.value,
            'y': a.draftYear,
            'o': a.overallPick,
            'e': a.expectedOwner.value,
          },
      ],
      'rightsFromSecond': [
        for (final a in proposal.rightsFromSecond)
          {
            'p': a.prospectId.value,
            'y': a.draftYear,
            'o': a.overallPick,
            'e': a.expectedOwner.value,
          },
      ],
      'futurePicksFromFirst': [
        for (final a in proposal.futurePicksFromFirst)
          {
            'y': a.draftYear,
            'r': a.round,
            'o': a.originalOwner.value,
            'e': a.expectedOwner.value,
          },
      ],
      'futurePicksFromSecond': [
        for (final a in proposal.futurePicksFromSecond)
          {
            'y': a.draftYear,
            'r': a.round,
            'o': a.originalOwner.value,
            'e': a.expectedOwner.value,
          },
      ],
    };
    return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  }

  /// Deterministic SHA-256 fingerprint covering every material dependency for
  /// structural legality, valuation v2, competitive ranking, and execution.
  static String stateFingerprint(
    GmCareer career,
    PlayerTradeProposal proposal, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) {
    final window = CareerTradeWindowPolicy.evaluate(
      career,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: allowDraftDay,
    );
    final currentYearKeys = <String>{};
    for (final record in career.tradeHistory) {
      if (record.seasonYear != career.currentYear) continue;
      for (final asset in record.assets) {
        currentYearKeys.add(asset.canonicalKey);
        if (asset.logicalPickId != null) {
          currentYearKeys.add(asset.logicalPickId!);
        }
      }
    }
    final sortedTradedKeys = currentYearTradedKeys(currentYearKeys);
    final signedRookies = career.rookieSigningLedger.contracts.keys.toList()
      ..sort();
    final pendingAiRights =
        const RookieAiSigningService()
            .pendingRights(career)
            .map((r) => r.prospectId.value)
            .toList()
          ..sort();
    final emergencyOffers =
        (career.emergencySettlement?.offers ?? const [])
            .map((o) => '${o.teamId.value}:${o.playerId.value}')
            .toList()
          ..sort();
    final hardshipPlayerIds = [
      for (final acq in career.freeAgentPool.acquisitions.entries.values)
        if (acq.origin == AcquisitionOrigin.hardship) acq.playerId.value,
    ]..sort();

    final relevantRightIds = <String>{
      for (final r in proposal.rightsFromFirst) r.prospectId.value,
      for (final r in proposal.rightsFromSecond) r.prospectId.value,
    };
    for (final entry in career.draftExecutionState.draftRights.entries) {
      if (entry.value.owningTeamId == proposal.firstTeam ||
          entry.value.owningTeamId == proposal.secondTeam) {
        relevantRightIds.add(entry.key);
      }
    }
    for (final entry in career.careerDraftRights.entries) {
      if (entry.value.owningTeamId == proposal.firstTeam ||
          entry.value.owningTeamId == proposal.secondTeam) {
        relevantRightIds.add(entry.key);
      }
    }
    final sortedRightIds = relevantRightIds.toList()..sort();

    final teamsById = {for (final t in career.league.teams) t.id: t};
    Map<String, Object?>? teamSnapshot(TeamId teamId) {
      final team = teamsById[teamId];
      if (team == null) return null;
      final contracts =
          career.finances.contracts.values
              .where((c) => c.teamId == teamId)
              .toList()
            ..sort((a, b) => a.id.compareTo(b.id));
      final schedules = [
        for (final c in contracts) career.finances.scheduleFor(c.id),
      ];
      final liabilities = [
        for (final l in career.finances.guaranteedLiabilities.values)
          if (l.teamId == teamId)
            '${l.id}:${l.playerId.value}:${l.retirementYear}:${[for (final e in l.salariesByYear.entries) '${e.key}=${e.value}'].join(',')}',
      ]..sort();
      return {
        'teamId': teamId.value,
        'standardPlayers': [
          for (final p in team.roster.standardPlayers)
            '${p.id.value}:${p.position.name}:${p.attributes.overallRating}:age=${career.careerProfiles.forPlayer(p.id)?.age ?? -1}',
        ],
        'twoWayPlayers': [
          for (final p in team.roster.twoWayPlayers)
            '${p.id.value}:${p.position.name}:${p.attributes.overallRating}:age=${career.careerProfiles.forPlayer(p.id)?.age ?? -1}',
        ],
        'contracts': [
          for (var i = 0; i < contracts.length; i++)
            {
              'id': contracts[i].id,
              'p': contracts[i].playerId.value,
              'cat': contracts[i].category.name,
              'sy': contracts[i].startYear,
              'dur': contracts[i].durationYears,
              'src': contracts[i].source.name,
              'rc': contracts[i].rookieContractId,
              'sal': schedules[i]?.annualSalaries,
              'guar': schedules[i]?.guaranteedYears,
              'signed': schedules[i]?.signedYear,
            },
        ],
        'debt': career.finances.debtFor(teamId),
        'liabilities': liabilities,
        'payrolls': [
          for (var y = career.currentYear; y <= career.currentYear + 4; y++)
            {
              'y': y,
              'cap': career.finances.capPayrollFor(teamId, y),
              'cash': career.finances.cashPayrollFor(teamId, y),
              'proj': career.finances.projectedEndOfSeasonCash(teamId, y),
              'gl': career.finances.guaranteedLiabilityCashFor(teamId, y),
            },
        ],
      };
    }

    final sortedLeagueTeams = career.league.teams.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    final rankSnapshot = TradeValuationService.projectTeamRanks(career);
    final strategies = {
      for (final tid in [proposal.firstTeam, proposal.secondTeam])
        if (teamsById.containsKey(tid))
          tid.value: TradeValuationService.strategyV2ForTeam(career, tid).name,
    };

    final payload = {
      'valuationVersion': TradeValuationService.currentValuationVersion,
      'balancingRevision': TradeValuationService.currentBalancingRevision,
      'proposalId': canonicalProposalDigest(proposal),
      'career': {
        'id': career.id,
        'schemaVersion': career.schemaVersion,
        'currentYear': career.currentYear,
        'phase': career.phase.name,
        'userFranchiseId': career.userFranchiseId.value,
        'tradeHistoryCount': career.tradeHistory.length,
        'tradeHistory': [
          for (final record in career.tradeHistory)
            {
              'id': record.id,
              'origin': record.origin.name,
              'initiator': record.initiatingTeamId?.value,
              'market': record.marketContext?.key,
              'assets': [for (final asset in record.assets) asset.canonicalKey],
            },
        ],
        'autonomousTradeMarketCheckpoints': [
          for (final checkpoint in career.autonomousTradeMarketCheckpoints)
            '${checkpoint.key}:${checkpoint.disposition.name}',
        ],
        'currentYearTradedKeys': sortedTradedKeys,
        'window': {
          'isOpen': window.isOpen,
          'reason': window.reason?.name,
          'completedRounds': window.completedRounds,
          'roundsRemaining': window.roundsRemaining,
        },
        'draftStatus': career.draftExecutionState.status.name,
        'draftSelections': career.draftExecutionState.selections.length,
        'signedRookies': signedRookies,
        'pendingAiRights': pendingAiRights,
        'freeAgentMarketStatus': career.freeAgentMarket.status.name,
        'clearanceStatus': career.offseasonClearance.status.name,
        'hardshipStatus': career.hardshipSettlement.status.name,
        'emergencyOffers': emergencyOffers,
        'hardshipPlayers': hardshipPlayerIds,
        'userRotation': career.userRotation.toJson(),
      },
      'draftAndFuturePicks': {
        'futureDraftYears': career.futureDraftPicks.draftYears,
        'futurePicks': [
          for (final p in career.futureDraftPicks.picks)
            '${p.draftYear}:r${p.round}:${p.originalOwnerTeamId.value}->${p.currentOwnerTeamId.value}',
        ],
        'draftOrderPicks': [
          for (final p in career.draftOrder.picks)
            '${p.overallPick}:r${p.round}:${p.originalOwnerTeamId.value}->${p.currentOwnerTeamId.value}',
        ],
        'relevantDraftRights': [
          for (final id in sortedRightIds)
            () {
              final dr =
                  career.draftExecutionState.draftRights[id] ??
                  career.careerDraftRights[id];
              final current = career.draftClass.byId(PlayerId(id));
              final carried = career.carriedUnsignedProspects[id];
              return {
                'id': id,
                'owner': dr?.owningTeamId.value,
                'year': dr?.seasonYear,
                'pick': dr?.overallPick,
                'grade':
                    current?.estimatedPotentialGrade ??
                    carried?.estimatedPotentialGrade,
                'age': current?.age ?? carried?.age,
              };
            }(),
        ],
      },
      'transactingTeams': [
        teamSnapshot(proposal.firstTeam),
        teamSnapshot(proposal.secondTeam),
      ],
      'leagueCompetitiveContext': {
        'priorStandings': career.seasonHistory.isEmpty
            ? null
            : [
                for (final s
                    in (career.seasonHistory.last.regularSeasonStandings
                        .toList()
                      ..sort((a, b) => a.rank.compareTo(b.rank))))
                  '${s.teamId.value}:${s.rank}',
              ],
        'liveCompletedRounds': career.regularSeasonState?.completedRounds,
        'liveStandings': career.regularSeasonState == null
            ? null
            : [
                for (final row in career.regularSeasonState!.standings.ranked)
                  '${row.teamId.value}:${row.wins}-${row.losses}:${row.pointDifferential}:${row.pointsFor}',
              ],
        'teamRostersPublicStrength': [
          for (final t in sortedLeagueTeams)
            {
              'id': t.id.value,
              'std': [
                for (final p in t.roster.standardPlayers)
                  '${p.id.value}:${p.position.name}:${p.attributes.overallRating}',
              ],
              'tw': [
                for (final p in t.roster.twoWayPlayers)
                  '${p.id.value}:${p.attributes.overallRating}',
              ],
            },
        ],
        'projectedRankSource': rankSnapshot.source.name,
        'projectedRanks': [
          for (final t in sortedLeagueTeams)
            '${t.id.value}:${rankSnapshot.ranks[t.id.value]}',
        ],
        'strategies': strategies,
      },
    };
    return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
  }

  static List<String> currentYearTradedKeys(Set<String> keys) =>
      keys.toList()..sort();

  /// Computes read-only public team rank projections once per [career] state for
  /// UI quality labels without exposing internal valuation points.
  static TradeDraftCapitalProjection projectDraftCapital(GmCareer career) {
    final snapshot = TradeValuationService.projectTeamRanks(career);
    return TradeDraftCapitalProjection._(snapshot.source, snapshot.ranks);
  }

  /// Evaluates current simplified Stepien Rule inventory compliance for [teamId]
  /// using the authoritative [PlayerTradeService] rule.
  static TradeStepienStatus stepienStatus(GmCareer career, TeamId teamId) =>
      PlayerTradeService.evaluateStepienStatus(career: career, teamId: teamId);

  static TradeOfferQuote evaluate(
    GmCareer career,
    PlayerTradeProposal proposal, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    String? counterofferOfferId,
    bool allowDraftDay = false,
  }) {
    if (counterofferOfferId != null) {
      IncomingTradeOfferService.validateForCounteroffer(
        career,
        counterofferOfferId,
      );
    }
    final proposalId = canonicalProposalDigest(proposal);
    final draftDayAllowed = allowDraftDay && counterofferOfferId == null;
    final fingerprint = stateFingerprint(
      career,
      proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: draftDayAllowed,
    );
    final counterparty = counterpartyFor(career, proposal);
    final context = (
      careerId: career.id,
      seasonYear: career.currentYear,
      phase: career.phase,
      expectedTradeCount: career.tradeHistory.length,
    );
    try {
      final candidate = PlayerTradeService.buildCandidate(
        career,
        proposal,
        commandInProgress: commandInProgress,
        recoveryRequired: recoveryRequired,
        allowDraftDay: draftDayAllowed,
      );
      final valuation = TradeValuationService.evaluate(
        career,
        proposal,
        candidate,
      );
      return TradeOfferQuote._(
        valuation.accepted
            ? TradeOfferStatus.legalAccepted
            : TradeOfferStatus.legalRejected,
        null,
        valuation,
        _previews(career, candidate, proposal),
        TradeValuationService.currentValuationVersion,
        TradeValuationService.currentBalancingRevision,
        proposalId,
        career.userFranchiseId,
        counterparty,
        context,
        fingerprint,
        career,
        proposal,
        true,
        counterofferOfferId: counterofferOfferId,
      );
    } on PlayerTradeRejected catch (error) {
      return TradeOfferQuote._(
        TradeOfferStatus.illegal,
        error.reason,
        null,
        const {},
        TradeValuationService.currentValuationVersion,
        TradeValuationService.currentBalancingRevision,
        proposalId,
        career.userFranchiseId,
        counterparty,
        context,
        fingerprint,
        career,
        proposal,
        true,
        legalRejectionTeamId: error.teamId,
        counterofferOfferId: counterofferOfferId,
        legalRejectionDetail: error.detail,
      );
    }
  }

  static Map<TeamId, TradeTeamPreview> _previews(
    GmCareer before,
    GmCareer after,
    PlayerTradeProposal proposal,
  ) {
    var lastYear = before.currentYear;
    for (final asset in [...proposal.fromFirst, ...proposal.fromSecond]) {
      final contract = before.finances.contracts[asset.contractId];
      final endYear = contract == null
          ? before.currentYear
          : contract.startYear + contract.durationYears - 1;
      if (endYear > lastYear) lastYear = endYear;
    }
    return Map.unmodifiable({
      for (final id in [proposal.firstTeam, proposal.secondTeam])
        id: TradeTeamPreview(
          teamId: id,
          capPayrollBefore: before.finances.capPayrollFor(
            id,
            before.currentYear,
          ),
          capPayrollAfter: after.finances.capPayrollFor(id, after.currentYear),
          cashPayrollBefore: before.finances.cashPayrollFor(
            id,
            before.currentYear,
          ),
          cashPayrollAfter: after.finances.cashPayrollFor(
            id,
            after.currentYear,
          ),
          projectedCashAfterDebtBefore:
              before.finances.projectedEndOfSeasonCash(id, before.currentYear) -
              before.finances.debtFor(id),
          projectedCashAfterDebtAfter:
              after.finances.projectedEndOfSeasonCash(id, after.currentYear) -
              after.finances.debtFor(id),
          minimumRosterReserveBefore: PlayerTradeService.minimumRosterReserve(
            before.league.teams
                .firstWhere((team) => team.id == id)
                .roster
                .standardCount,
          ),
          minimumRosterReserveAfter: PlayerTradeService.minimumRosterReserve(
            after.league.teams
                .firstWhere((team) => team.id == id)
                .roster
                .standardCount,
          ),
          standardPlayersBefore: before.league.teams
              .firstWhere((team) => team.id == id)
              .roster
              .standardCount,
          standardPlayersAfter: after.league.teams
              .firstWhere((team) => team.id == id)
              .roster
              .standardCount,
          twoWayPlayersBefore: before.league.teams
              .firstWhere((team) => team.id == id)
              .roster
              .twoWayCount,
          twoWayPlayersAfter: after.league.teams
              .firstWhere((team) => team.id == id)
              .roster
              .twoWayCount,
          payrollByYear: [
            for (var year = before.currentYear; year <= lastYear; year++)
              (
                year: year,
                capBefore: before.finances.capPayrollFor(id, year),
                capAfter: after.finances.capPayrollFor(id, year),
                cashBefore: before.finances.cashPayrollFor(id, year),
                cashAfter: after.finances.cashPayrollFor(id, year),
              ),
          ],
        ),
    });
  }

  /// Executes a modified human package and supersedes its source offer in the
  /// same immutable career result. The source ID is not quote authorization.
  static GmCareer executeAcceptedCounteroffer(
    GmCareer current,
    PlayerTradeProposal proposal,
    TradeOfferQuote quote,
    String offerId, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
  }) {
    if (quote.counterofferOfferId != offerId) {
      throw const TradeQuoteRejected(
        TradeOfferStatus.illegal,
        quoteRejectionReason: TradeQuoteRejectionReason.proposalMismatch,
      );
    }
    IncomingTradeOfferService.validateForCounteroffer(current, offerId);
    final executed = _executeAccepted(
      current,
      proposal,
      quote,
      expectedCounterofferOfferId: offerId,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
    );
    return _supersedeCounteroffer(current, executed, offerId);
  }

  static GmCareer _supersedeCounteroffer(
    GmCareer career,
    GmCareer executedCareer,
    String offerId,
  ) {
    IncomingTradeOfferService.validateForCounteroffer(career, offerId);
    final offer = career.incomingTradeOffers
        .where((candidate) => candidate.id == offerId)
        .firstOrNull;
    if (offer == null || !offer.isPending) {
      throw StateError('Counteroffer source is no longer pending');
    }
    if (executedCareer.id != career.id ||
        executedCareer.tradeHistory.length != career.tradeHistory.length + 1) {
      throw StateError('Counteroffer result is not one fresh trade');
    }
    final receipt = executedCareer.tradeHistory.last;
    final sameTeams =
        receipt.firstTeam == offer.proposingTeamId &&
            receipt.secondTeam == offer.recipientTeamId ||
        receipt.secondTeam == offer.proposingTeamId &&
            receipt.firstTeam == offer.recipientTeamId;
    if (receipt.origin != TradeRecordOrigin.human ||
        receipt.initiatingTeamId != career.userFranchiseId ||
        !sameTeams) {
      throw const PlayerTradeRejected(
        PlayerTradeRejection.incomingOfferRequiresAcceptance,
      );
    }
    final round = career.regularSeasonState?.completedRounds;
    if (round == null) {
      throw StateError('Counteroffer requires an active regular season');
    }
    final superseded = offer.resolve(
      status: IncomingTradeOfferStatus.superseded,
      seasonYear: career.currentYear,
      completedRound: round,
      reason: IncomingTradeOfferResolutionReason.counterofferExecuted,
      transactionReceiptId: receipt.id,
    );
    final executedOffers = {
      for (final current in executedCareer.incomingTradeOffers)
        current.id: current,
    };
    return career.copyWith(
      league: executedCareer.league,
      finances: executedCareer.finances,
      tradeHistory: executedCareer.tradeHistory,
      draftOrder: executedCareer.draftOrder,
      draftExecutionState: executedCareer.draftExecutionState,
      careerDraftRights: executedCareer.careerDraftRights,
      futureDraftPicks: executedCareer.futureDraftPicks,
      incomingTradeOffers: [
        for (final current in career.incomingTradeOffers)
          if (current.id == offer.id)
            superseded
          else
            executedOffers[current.id] ?? current,
      ],
    );
  }

  static GmCareer executeAccepted(
    GmCareer current,
    PlayerTradeProposal proposal,
    TradeOfferQuote quote, {
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) {
    if (quote.counterofferOfferId != null) {
      throw const TradeQuoteRejected(
        TradeOfferStatus.illegal,
        quoteRejectionReason: TradeQuoteRejectionReason.proposalMismatch,
      );
    }
    return _executeAccepted(
      current,
      proposal,
      quote,
      expectedCounterofferOfferId: null,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: allowDraftDay,
    );
  }

  static GmCareer _executeAccepted(
    GmCareer current,
    PlayerTradeProposal proposal,
    TradeOfferQuote quote, {
    required String? expectedCounterofferOfferId,
    bool commandInProgress = false,
    bool recoveryRequired = false,
    bool allowDraftDay = false,
  }) {
    Never reject(
      TradeOfferStatus status,
      TradeQuoteRejectionReason quoteReason, [
      Object? detail,
    ]) => throw TradeQuoteRejected(
      status,
      reason: detail ?? quoteReason,
      quoteRejectionReason: quoteReason,
    );

    if (quote.valuationVersion !=
        TradeValuationService.currentValuationVersion) {
      reject(
        quote.status,
        TradeQuoteRejectionReason.unsupportedValuationVersion,
      );
    }
    if (quote.balancingRevision !=
        TradeValuationService.currentBalancingRevision) {
      reject(quote.status, TradeQuoteRejectionReason.outdatedBalancingRevision);
    }
    if (!quote._authenticProductionQuote) {
      reject(quote.status, TradeQuoteRejectionReason.forgedOrUnverifiedQuote);
    }
    if (quote.counterofferOfferId != expectedCounterofferOfferId) {
      reject(quote.status, TradeQuoteRejectionReason.proposalMismatch);
    }
    final quotedValuation = quote.valuation;
    if (quote.status != TradeOfferStatus.legalAccepted ||
        quotedValuation == null ||
        !quotedValuation.accepted ||
        quotedValuation.valuationVersion !=
            TradeValuationService.currentValuationVersion ||
        quotedValuation.balancingRevision !=
            TradeValuationService.currentBalancingRevision) {
      reject(quote.status, TradeQuoteRejectionReason.quoteNotAccepted);
    }
    final proposalDigest = canonicalProposalDigest(proposal);
    if (quote.proposalId != proposalDigest ||
        !identical(proposal, quote._proposal)) {
      reject(quote.status, TradeQuoteRejectionReason.proposalMismatch);
    }
    final expectedCounterparty = counterpartyFor(current, proposal);
    if ((proposal.firstTeam != current.userFranchiseId &&
            proposal.secondTeam != current.userFranchiseId) ||
        proposal.firstTeam == proposal.secondTeam ||
        quote.initiatingFranchiseId != current.userFranchiseId ||
        quote.counterpartyFranchiseId != expectedCounterparty) {
      reject(quote.status, TradeQuoteRejectionReason.franchiseMismatch);
    }
    if (quote.careerContext.careerId != current.id) {
      reject(quote.status, TradeQuoteRejectionReason.careerMismatch);
    }
    final draftDayAllowed =
        allowDraftDay && expectedCounterofferOfferId == null;
    final currentFingerprint = stateFingerprint(
      current,
      proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: draftDayAllowed,
    );
    if (quote.stateFingerprint != currentFingerprint) {
      reject(quote.status, TradeQuoteRejectionReason.staleStateFingerprint);
    }
    if (quote.careerContext.seasonYear != current.currentYear ||
        quote.careerContext.phase != current.phase ||
        quote.careerContext.expectedTradeCount != current.tradeHistory.length ||
        !identical(current, quote._career)) {
      reject(quote.status, TradeQuoteRejectionReason.careerMismatch);
    }

    final live = evaluate(
      current,
      proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: draftDayAllowed,
    );
    if (live.status != TradeOfferStatus.legalAccepted ||
        live.stateFingerprint != quote.stateFingerprint ||
        live.proposalId != quote.proposalId ||
        live.valuationVersion !=
            TradeValuationService.currentValuationVersion ||
        live.balancingRevision !=
            TradeValuationService.currentBalancingRevision) {
      reject(
        live.status,
        TradeQuoteRejectionReason.liveValidationRejected,
        live.legalReason ?? live.valuation?.reason,
      );
    }
    return PlayerTradeService.buildCandidate(
      current,
      proposal,
      commandInProgress: commandInProgress,
      recoveryRequired: recoveryRequired,
      allowDraftDay: draftDayAllowed,
    );
  }
}
