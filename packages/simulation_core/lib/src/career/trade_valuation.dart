import 'dart:math' as math;

import '../finance/financial_rules.dart';
import '../models/ids.dart';
import '../models/player.dart';
import '../models/position.dart';
import '../models/team.dart';
import 'gm_career.dart';
import 'trade_service.dart';

enum TradeEvaluationReason {
  accepted,
  missingNaturalPosition,
  eliteReplacement,
  guaranteeBurden,
  insufficientValue,
}

enum TradeProjectionRankSource {
  blendedPriorAndLiveStandings,
  currentRegularSeasonStandings,
  priorSeasonStandings,
  preSeasonStarterStrength,
}

/// Public-facing projected quality tier for an unmaterialized future pick.
enum TradePickQualityBand {
  projectedEarlyFirst,
  projectedMidFirst,
  projectedLateFirst,
  futureSecondRound,
}

final class TradePickValuationBreakdown {
  const TradePickValuationBreakdown({
    required this.logicalId,
    required this.isIncoming,
    required this.isFuturePick,
    required this.originalOwner,
    required this.currentOwner,
    required this.draftYear,
    required this.yearsOut,
    required this.round,
    required this.overallPick,
    required this.projectedRank,
    required this.rankSource,
    required this.baseValue,
    required this.strengthWeightPct,
    required this.medianValue,
    required this.meanRevertedValue,
    required this.timeDiscountPct,
    required this.timeDiscountedValue,
    required this.pickPoints,
    required this.packageMultiplierPct,
    required this.packageAdjustedValue,
  });

  final String logicalId;
  final bool isIncoming;
  final bool isFuturePick;
  final TeamId originalOwner;
  final TeamId currentOwner;
  final int draftYear;
  final int yearsOut;
  final int round;
  final int? overallPick;
  final int projectedRank;
  final TradeProjectionRankSource rankSource;
  final int baseValue;
  final int strengthWeightPct;
  final int medianValue;
  final int meanRevertedValue;
  final int timeDiscountPct;
  final int timeDiscountedValue;
  final int pickPoints;
  final int packageMultiplierPct;
  final int packageAdjustedValue;

  Map<String, Object?> toJson() => {
    'logicalId': logicalId,
    'isIncoming': isIncoming,
    'isFuturePick': isFuturePick,
    'originalOwner': originalOwner.value,
    'currentOwner': currentOwner.value,
    'draftYear': draftYear,
    'yearsOut': yearsOut,
    'round': round,
    'overallPick': overallPick,
    'projectedRank': projectedRank,
    'rankSource': rankSource.name,
    'baseValue': baseValue,
    'strengthWeightPct': strengthWeightPct,
    'medianValue': medianValue,
    'meanRevertedValue': meanRevertedValue,
    'timeDiscountPct': timeDiscountPct,
    'timeDiscountedValue': timeDiscountedValue,
    'pickPoints': pickPoints,
    'packageMultiplierPct': packageMultiplierPct,
    'packageAdjustedValue': packageAdjustedValue,
  };
}

final class TradeValuationV2Breakdown {
  const TradeValuationV2Breakdown({
    required this.valuationVersion,
    this.balancingRevision = TradeValuationService.candidateV2BalancingRevision,
    required this.evaluatingTeam,
    required this.opponentTeam,
    required this.evaluatingStrategy,
    required this.rankSource,
    required this.teamRanks,
    required this.incomingPicks,
    required this.outgoingPicks,
    required this.incomingR1RawSum,
    required this.incomingR2RawSum,
    required this.incomingR2AdjustedSum,
    required this.outgoingR1Count,
    required this.outgoingR1RawSum,
    required this.outgoingR1Surcharge,
    required this.outgoingR1Total,
    required this.outgoingR2RawSum,
    required this.incomingRightsTotal,
    required this.outgoingRightsTotal,
    required this.draftPoints,
    required this.hasIncomingTopFivePick,
    required this.rebuildHighDraftReturnEligible,
    required this.rebuildExceptionApplied,
    required this.basketball,
    required this.control,
    required this.finance,
    required this.score,
    required this.threshold,
    required this.accepted,
    required this.reason,
  });

  final int valuationVersion;
  final int balancingRevision;
  final TeamId evaluatingTeam;
  final TeamId opponentTeam;
  final FranchiseTradeStrategy evaluatingStrategy;
  final TradeProjectionRankSource rankSource;
  final Map<String, int> teamRanks;
  final List<TradePickValuationBreakdown> incomingPicks;
  final List<TradePickValuationBreakdown> outgoingPicks;
  final int incomingR1RawSum;
  final int incomingR2RawSum;
  final int incomingR2AdjustedSum;
  final int outgoingR1Count;
  final int outgoingR1RawSum;
  final int outgoingR1Surcharge;
  final int outgoingR1Total;
  final int outgoingR2RawSum;
  final int incomingRightsTotal;
  final int outgoingRightsTotal;
  final int draftPoints;
  final bool hasIncomingTopFivePick;
  final bool rebuildHighDraftReturnEligible;
  final bool rebuildExceptionApplied;
  final int basketball;
  final int control;
  final int finance;
  final int score;
  final int threshold;
  final bool accepted;
  final TradeEvaluationReason reason;

  Map<String, Object?> toJson() => {
    'valuationVersion': valuationVersion,
    'balancingRevision': balancingRevision,
    'evaluatingTeam': evaluatingTeam.value,
    'opponentTeam': opponentTeam.value,
    'evaluatingStrategy': evaluatingStrategy.name,
    'rankSource': rankSource.name,
    'teamRanks': teamRanks,
    'incomingPicks': [for (final p in incomingPicks) p.toJson()],
    'outgoingPicks': [for (final p in outgoingPicks) p.toJson()],
    'incomingR1RawSum': incomingR1RawSum,
    'incomingR2RawSum': incomingR2RawSum,
    'incomingR2AdjustedSum': incomingR2AdjustedSum,
    'outgoingR1Count': outgoingR1Count,
    'outgoingR1RawSum': outgoingR1RawSum,
    'outgoingR1Surcharge': outgoingR1Surcharge,
    'outgoingR1Total': outgoingR1Total,
    'outgoingR2RawSum': outgoingR2RawSum,
    'incomingRightsTotal': incomingRightsTotal,
    'outgoingRightsTotal': outgoingRightsTotal,
    'draftPoints': draftPoints,
    'hasIncomingTopFivePick': hasIncomingTopFivePick,
    'rebuildHighDraftReturnEligible': rebuildHighDraftReturnEligible,
    'rebuildExceptionApplied': rebuildExceptionApplied,
    'basketball': basketball,
    'control': control,
    'finance': finance,
    'score': score,
    'threshold': threshold,
    'accepted': accepted,
    'reason': reason.name,
  };
}

final class TradeValuationV2Result {
  const TradeValuationV2Result({
    required this.valuation,
    required this.breakdown,
  });

  final TradeValuation valuation;
  final TradeValuationV2Breakdown breakdown;
}

final class TradeValuation {
  const TradeValuation({
    required this.accepted,
    required this.reason,
    required this.strategy,
    required this.basketball,
    required this.control,
    required this.finance,
    required this.draft,
    required this.score,
    required this.threshold,
    this.valuationVersion = 1,
    this.balancingRevision = 0,
  });

  final bool accepted;
  final TradeEvaluationReason reason;
  final FranchiseTradeStrategy strategy;
  final int basketball;
  final int control;
  final int finance;
  final int draft;
  final int score;
  final int threshold;
  final int valuationVersion;
  final int balancingRevision;
}

enum FranchiseTradeStrategy { contending, middle, rebuilding }

/// Deterministic, public-input AI trade evaluation. No random state consumed.
abstract final class TradeValuationService {
  static const int legacyV1ValuationVersion = 1;
  static const int candidateV2ValuationVersion = 2;
  static const int candidateV2BalancingRevision = 2;
  static const int currentValuationVersion = candidateV2ValuationVersion;
  static const int currentBalancingRevision = candidateV2BalancingRevision;
  static const int _standingsBlendPriorRounds = 24;
  static const List<int> _strengthWeightPct = [100, 75, 55, 40, 30];
  static const List<int> _timeDiscountPct = [100, 88, 76, 65, 55];
  static const List<int> _incomingR2MultipliersPct = [100, 60, 30];

  /// Canonical production trade valuation (`valuationVersion = 2`,
  /// `balancingRevision = 2`), evaluating only the non-user AI counterparty.
  static TradeValuation evaluate(
    GmCareer before,
    PlayerTradeProposal proposal,
    GmCareer after,
  ) {
    final aiId = proposal.firstTeam == before.userFranchiseId
        ? proposal.secondTeam
        : proposal.firstTeam;
    return diagnoseV2(
      before,
      proposal,
      after,
      evaluatingTeamId: aiId,
    ).valuation;
  }

  /// Historical v1 trade valuation retained solely as a diagnostic/regression
  /// reference; still rejects future-pick proposals.
  static TradeValuation evaluateLegacyV1(
    GmCareer before,
    PlayerTradeProposal proposal,
    GmCareer after,
  ) {
    if (proposal.futurePicksFromFirst.isNotEmpty ||
        proposal.futurePicksFromSecond.isNotEmpty) {
      throw UnsupportedError(
        'Future-pick trade valuation requires TradeValuation v2 (ALPHA-02B-T04)',
      );
    }
    final aiId = proposal.firstTeam == before.userFranchiseId
        ? proposal.secondTeam
        : proposal.firstTeam;
    final teamBefore = before.league.teams.firstWhere((t) => t.id == aiId);
    final teamAfter = after.league.teams.firstWhere((t) => t.id == aiId);
    final strategy = _strategy(before, teamBefore);
    final beforePlayers = _rotation(teamBefore);
    final afterPlayers = _rotation(teamAfter);
    final basketball = _basketball(afterPlayers) - _basketball(beforePlayers);
    final control =
        _control(afterPlayers, after, aiId) -
        _control(beforePlayers, before, aiId);
    final finance = _finance(before, after, aiId);
    final draft = _draftValue(before, proposal, aiId);
    final score = _score(strategy, basketball, control, finance, draft);
    final threshold = switch (strategy) {
      FranchiseTradeStrategy.contending => 8,
      FranchiseTradeStrategy.middle => 6,
      FranchiseTradeStrategy.rebuilding => 5,
    };
    final beforePositions = _positionCounts(teamBefore.roster.standardPlayers);
    final afterPositions = _positionCounts(teamAfter.roster.standardPlayers);
    if (Position.values.any(
      (p) => beforePositions[p]! > 0 && afterPositions[p] == 0,
    )) {
      return _result(
        false,
        TradeEvaluationReason.missingNaturalPosition,
        strategy,
        basketball,
        control,
        finance,
        draft,
        score,
        threshold,
      );
    }
    final outgoing = _departedTopTwo(beforePlayers, teamBefore, teamAfter);
    if (outgoing.isNotEmpty) {
      final incoming = _incomingStarters(teamBefore, teamAfter);
      final covered = _matchElite(outgoing, incoming);
      final pickFour = _hasIncomingTopFivePick(proposal, aiId);
      final rebuildException =
          strategy == FranchiseTradeStrategy.rebuilding &&
          outgoing.length == 1 &&
          pickFour &&
          draft >= 80 &&
          before.finances.capPayrollFor(aiId, before.currentYear) -
                  after.finances.capPayrollFor(aiId, before.currentYear) >=
              800;
      if (!covered && !rebuildException) {
        return _result(
          false,
          TradeEvaluationReason.eliteReplacement,
          strategy,
          basketball,
          control,
          finance,
          draft,
          score,
          threshold,
        );
      }
    }
    final guaranteeIncrease =
        _guaranteedCash(after, aiId) - _guaranteedCash(before, aiId);
    final nonFinancial = _score(strategy, basketball, control, 0, draft);
    if (guaranteeIncrease > 0 &&
        nonFinancial <= guaranteeIncrease ~/ FinancialRules.minimumSalary) {
      return _result(
        false,
        TradeEvaluationReason.guaranteeBurden,
        strategy,
        basketball,
        control,
        finance,
        draft,
        score,
        threshold,
      );
    }
    return _result(
      score > threshold,
      score > threshold
          ? TradeEvaluationReason.accepted
          : TradeEvaluationReason.insufficientValue,
      strategy,
      basketball,
      control,
      finance,
      draft,
      score,
      threshold,
    );
  }

  /// Evaluates [proposal] using deterministic TradeValuation v2 (canonical
  /// production policy).
  static TradeValuation evaluateV2(
    GmCareer before,
    PlayerTradeProposal proposal,
    GmCareer after, {
    TeamId? evaluatingTeamId,
  }) => diagnoseV2(
    before,
    proposal,
    after,
    evaluatingTeamId: evaluatingTeamId,
  ).valuation;

  /// Evaluates [proposal] under TradeValuation v2 and returns both the summary
  /// [TradeValuation] (`valuationVersion = 2`) and the full pick/package audit.
  static TradeValuationV2Result diagnoseV2(
    GmCareer before,
    PlayerTradeProposal proposal,
    GmCareer after, {
    TeamId? evaluatingTeamId,
  }) {
    final evaluatingTeam =
        evaluatingTeamId ??
        (proposal.firstTeam == before.userFranchiseId
            ? proposal.secondTeam
            : proposal.firstTeam);
    if (evaluatingTeam != proposal.firstTeam &&
        evaluatingTeam != proposal.secondTeam) {
      throw ArgumentError(
        'Evaluating team ${evaluatingTeam.value} is not part of proposal',
      );
    }
    final opponentTeam = evaluatingTeam == proposal.firstTeam
        ? proposal.secondTeam
        : proposal.firstTeam;

    final rankSnapshot = projectTeamRanks(before);
    final teamBefore = before.league.teams.firstWhere(
      (t) => t.id == evaluatingTeam,
    );
    final teamAfter = after.league.teams.firstWhere(
      (t) => t.id == evaluatingTeam,
    );
    final strategy = _v2Strategy(before, teamBefore, rankSnapshot);
    final beforePlayers = _rotation(teamBefore);
    final afterPlayers = _rotation(teamAfter);
    final basketball = _basketball(afterPlayers) - _basketball(beforePlayers);
    final control =
        _control(afterPlayers, after, evaluatingTeam) -
        _control(beforePlayers, before, evaluatingTeam);
    final finance = _finance(before, after, evaluatingTeam);

    final draftPackage = _evaluateV2DraftPackage(
      before,
      proposal,
      evaluatingTeam,
      rankSnapshot,
    );
    final draft = draftPackage.draftPoints;
    final score = _score(strategy, basketball, control, finance, draft);
    final threshold = _thresholdFor(strategy);

    TradeValuationV2Result buildResult(
      bool accepted,
      TradeEvaluationReason reason, {
      bool rebuildExceptionApplied = false,
    }) {
      final valuation = TradeValuation(
        accepted: accepted,
        reason: reason,
        strategy: strategy,
        basketball: basketball,
        control: control,
        finance: finance,
        draft: draft,
        score: score,
        threshold: threshold,
        valuationVersion: candidateV2ValuationVersion,
        balancingRevision: candidateV2BalancingRevision,
      );
      final breakdown = TradeValuationV2Breakdown(
        valuationVersion: candidateV2ValuationVersion,
        evaluatingTeam: evaluatingTeam,
        opponentTeam: opponentTeam,
        evaluatingStrategy: strategy,
        rankSource: rankSnapshot.source,
        teamRanks: rankSnapshot.ranks,
        incomingPicks: draftPackage.incomingPicks,
        outgoingPicks: draftPackage.outgoingPicks,
        incomingR1RawSum: draftPackage.incomingR1RawSum,
        incomingR2RawSum: draftPackage.incomingR2RawSum,
        incomingR2AdjustedSum: draftPackage.incomingR2AdjustedSum,
        outgoingR1Count: draftPackage.outgoingR1Count,
        outgoingR1RawSum: draftPackage.outgoingR1RawSum,
        outgoingR1Surcharge: draftPackage.outgoingR1Surcharge,
        outgoingR1Total: draftPackage.outgoingR1Total,
        outgoingR2RawSum: draftPackage.outgoingR2RawSum,
        incomingRightsTotal: draftPackage.incomingRightsTotal,
        outgoingRightsTotal: draftPackage.outgoingRightsTotal,
        draftPoints: draft,
        hasIncomingTopFivePick: draftPackage.hasIncomingTopFivePick,
        rebuildHighDraftReturnEligible:
            draftPackage.hasIncomingTopFivePick ||
            draftPackage.incomingR1RawSum >= 90,
        rebuildExceptionApplied: rebuildExceptionApplied,
        basketball: basketball,
        control: control,
        finance: finance,
        score: score,
        threshold: threshold,
        accepted: accepted,
        reason: reason,
      );
      return TradeValuationV2Result(valuation: valuation, breakdown: breakdown);
    }

    final beforePositions = _positionCounts(teamBefore.roster.standardPlayers);
    final afterPositions = _positionCounts(teamAfter.roster.standardPlayers);
    if (Position.values.any(
      (p) => beforePositions[p]! > 0 && afterPositions[p] == 0,
    )) {
      return buildResult(false, TradeEvaluationReason.missingNaturalPosition);
    }

    var rebuildExceptionApplied = false;
    final outgoing = _departedTopTwo(beforePlayers, teamBefore, teamAfter);
    if (outgoing.isNotEmpty) {
      final incoming = _incomingStarters(teamBefore, teamAfter);
      final covered = _matchElite(outgoing, incoming);
      final capRelief =
          before.finances.capPayrollFor(evaluatingTeam, before.currentYear) -
          after.finances.capPayrollFor(evaluatingTeam, before.currentYear);
      final rebuildHighDraftReturn =
          draftPackage.hasIncomingTopFivePick ||
          draftPackage.incomingR1RawSum >= 90;
      final rebuildException =
          strategy == FranchiseTradeStrategy.rebuilding &&
          outgoing.length == 1 &&
          rebuildHighDraftReturn &&
          draft >= 80 &&
          capRelief >= 800;
      if (!covered && !rebuildException) {
        return buildResult(false, TradeEvaluationReason.eliteReplacement);
      }
      rebuildExceptionApplied = !covered && rebuildException;
    }

    final guaranteeIncrease =
        _guaranteedCash(after, evaluatingTeam) -
        _guaranteedCash(before, evaluatingTeam);
    final nonFinancial = _score(strategy, basketball, control, 0, draft);
    if (guaranteeIncrease > 0 &&
        nonFinancial <= guaranteeIncrease ~/ FinancialRules.minimumSalary) {
      return buildResult(
        false,
        TradeEvaluationReason.guaranteeBurden,
        rebuildExceptionApplied: rebuildExceptionApplied,
      );
    }

    final accepted = score > threshold;
    return buildResult(
      accepted,
      accepted
          ? TradeEvaluationReason.accepted
          : TradeEvaluationReason.insufficientValue,
      rebuildExceptionApplied: rebuildExceptionApplied,
    );
  }

  /// Projects 1..30 strength rankings (`1` = strongest) purely from public pre-trade
  /// state on [career], gradually blending prior expectations with live regular-season
  /// win percentage (`liveWeight = completedRounds / (completedRounds + 24)`).
  static ({TradeProjectionRankSource source, Map<String, int> ranks})
  projectTeamRanks(GmCareer career) {
    final prior = _priorTeamRanks(career);
    final regularSeason = career.regularSeasonState;
    if (regularSeason != null && regularSeason.completedRounds > 0) {
      final rnd = regularSeason.completedRounds;
      final entries =
          [
            for (final team in career.league.teams)
              () {
                final id = team.id.value;
                final priorRk = prior.ranks[id]!;
                final priorWinPct = 750 - ((priorRk - 1) * 500) ~/ 29;
                final standing = regularSeason.standings.table[id];
                final gp = standing?.gamesPlayed ?? 0;
                final liveWinPct = gp > 0
                    ? (standing!.wins * 1000) ~/ gp
                    : priorWinPct;
                final blendedScore =
                    priorWinPct * _standingsBlendPriorRounds + liveWinPct * rnd;
                return (
                  id: id,
                  score: blendedScore,
                  pointDifferential: standing?.pointDifferential ?? 0,
                  wins: standing?.wins ?? 0,
                  priorRank: priorRk,
                );
              }(),
          ]..sort((a, b) {
            final byScore = b.score.compareTo(a.score);
            if (byScore != 0) return byScore;
            final byPd = b.pointDifferential.compareTo(a.pointDifferential);
            if (byPd != 0) return byPd;
            final byWins = b.wins.compareTo(a.wins);
            if (byWins != 0) return byWins;
            final byPrior = a.priorRank.compareTo(b.priorRank);
            if (byPrior != 0) return byPrior;
            return a.id.compareTo(b.id);
          });
      return (
        source: TradeProjectionRankSource.blendedPriorAndLiveStandings,
        ranks: Map.unmodifiable({
          for (var i = 0; i < entries.length; i++) entries[i].id: i + 1,
        }),
      );
    }
    return prior;
  }

  static ({TradeProjectionRankSource source, Map<String, int> ranks})
  _priorTeamRanks(GmCareer career) {
    if (career.seasonHistory.isNotEmpty) {
      final standings = career.seasonHistory.last.regularSeasonStandings;
      final sorted = standings.toList()
        ..sort((a, b) => a.rank.compareTo(b.rank));
      return (
        source: TradeProjectionRankSource.priorSeasonStandings,
        ranks: Map.unmodifiable({
          for (final entry in sorted) entry.teamId.value: entry.rank,
        }),
      );
    }
    final ordered = _teamsRankedByStarterOverall(career);
    return (
      source: TradeProjectionRankSource.preSeasonStarterStrength,
      ranks: Map.unmodifiable({
        for (var i = 0; i < ordered.length; i++) ordered[i].id.value: i + 1,
      }),
    );
  }

  /// Adaptive public trade strategy used exclusively by TradeValuation v2.
  static FranchiseTradeStrategy strategyV2ForTeam(
    GmCareer career,
    TeamId teamId,
  ) {
    final team = career.league.teams.firstWhere((t) => t.id == teamId);
    return _v2Strategy(career, team, projectTeamRanks(career));
  }

  /// Computes v2 strategies for the league using one caller-supplied shared
  /// public rank projection.
  static Map<TeamId, FranchiseTradeStrategy> strategyV2ForTeams(
    GmCareer career, {
    required ({TradeProjectionRankSource source, Map<String, int> ranks})
    rankSnapshot,
  }) {
    final priorRanks = _priorTeamRanks(career).ranks;
    final teams = career.league.teams.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    return Map.unmodifiable({
      for (final team in teams)
        team.id: _strategyV2ForRanks(
          career,
          priorRank: priorRanks[team.id.value]!,
          blendedRank: rankSnapshot.ranks[team.id.value]!,
        ),
    });
  }

  static FranchiseTradeStrategy _v2Strategy(
    GmCareer career,
    Team team,
    ({TradeProjectionRankSource source, Map<String, int> ranks}) rankSnapshot,
  ) => _strategyV2ForRanks(
    career,
    priorRank: _priorTeamRanks(career).ranks[team.id.value]!,
    blendedRank: rankSnapshot.ranks[team.id.value]!,
  );

  static FranchiseTradeStrategy _strategyV2ForRanks(
    GmCareer career, {
    required int priorRank,
    required int blendedRank,
  }) {
    final completedRounds = career.regularSeasonState?.completedRounds ?? 0;
    final priorTier = _strategyTierForRank(priorRank);
    final blendedTier = _strategyTierForRank(blendedRank);
    if (completedRounds < 20) {
      if (priorTier == FranchiseTradeStrategy.contending &&
          blendedTier == FranchiseTradeStrategy.rebuilding) {
        return FranchiseTradeStrategy.middle;
      }
      if (priorTier == FranchiseTradeStrategy.rebuilding &&
          blendedTier == FranchiseTradeStrategy.contending) {
        return FranchiseTradeStrategy.middle;
      }
    }
    return blendedTier;
  }

  static FranchiseTradeStrategy _strategyTierForRank(int rank) => rank <= 8
      ? FranchiseTradeStrategy.contending
      : rank <= 20
      ? FranchiseTradeStrategy.middle
      : FranchiseTradeStrategy.rebuilding;

  static int _thresholdFor(FranchiseTradeStrategy strategy) =>
      switch (strategy) {
        FranchiseTradeStrategy.contending => 8,
        FranchiseTradeStrategy.middle => 6,
        FranchiseTradeStrategy.rebuilding => 5,
      };

  static List<Team> _teamsRankedByStarterOverall(GmCareer career) {
    final ordered = career.league.teams.toList()
      ..sort((a, b) {
        final difference =
            _rotation(b).starters.fold<int>(
              0,
              (sum, p) => sum + p.attributes.overallRating,
            ) -
            _rotation(a).starters.fold<int>(
              0,
              (sum, p) => sum + p.attributes.overallRating,
            );
        return difference != 0 ? difference : a.id.value.compareTo(b.id.value);
      });
    return ordered;
  }

  static TradeValuation _result(
    bool accepted,
    TradeEvaluationReason reason,
    FranchiseTradeStrategy strategy,
    int basketball,
    int control,
    int finance,
    int draft,
    int score,
    int threshold,
  ) => TradeValuation(
    accepted: accepted,
    reason: reason,
    strategy: strategy,
    basketball: basketball,
    control: control,
    finance: finance,
    draft: draft,
    score: score,
    threshold: threshold,
  );

  /// Returns the existing public trade strategy classification for [teamId].
  static FranchiseTradeStrategy strategyForTeam(
    GmCareer career,
    TeamId teamId,
  ) {
    final team = career.league.teams.firstWhere((t) => t.id == teamId);
    return _strategy(career, team);
  }

  static FranchiseTradeStrategy _strategy(GmCareer career, Team team) {
    final history = career.seasonHistory.reversed.firstOrNull;
    if (history != null) {
      final standing = history.regularSeasonStandings
          .where((s) => s.teamId == team.id)
          .firstOrNull;
      if (standing != null) {
        return standing.rank <= 8
            ? FranchiseTradeStrategy.contending
            : standing.rank <= 20
            ? FranchiseTradeStrategy.middle
            : FranchiseTradeStrategy.rebuilding;
      }
    }
    final ordered = _teamsRankedByStarterOverall(career);
    final rank = ordered.indexWhere((t) => t.id == team.id) + 1;
    return rank <= 8
        ? FranchiseTradeStrategy.contending
        : rank <= 20
        ? FranchiseTradeStrategy.middle
        : FranchiseTradeStrategy.rebuilding;
  }

  /// Deterministic OVR-ranked rotation used by TradeValuation v2 (five starters
  /// by natural position then OVR, plus up to five reserves).
  static ({List<Player> starters, List<Player> reserves}) authoritativeRotation(
    Team team,
  ) {
    final rot = _rotation(team);
    return (starters: rot.starters, reserves: rot.reserves);
  }

  /// Lightweight read-only bilateral screening helper reusing authoritative v2
  /// rotation, control, finance, draft, and safeguard rules without cloning
  /// [GmCareer] or executing [PlayerTradeService.buildCandidate].
  static ({
    bool passedSafeguards,
    TradeEvaluationReason reason,
    int score,
    int threshold,
    int margin,
    FranchiseTradeStrategy strategy,
  })
  screenPackageSide({
    required GmCareer career,
    required Team teamBefore,
    required PlayerTradeProposal proposal,
    required List<Player> outgoingPlayers,
    required List<Player> incomingPlayers,
    required ({TradeProjectionRankSource source, Map<String, int> ranks})
    rankSnapshot,
  }) {
    final teamId = teamBefore.id;
    final strategy = _v2Strategy(career, teamBefore, rankSnapshot);
    final beforeRot = _rotation(teamBefore);

    final outgoingIds = {for (final p in outgoingPlayers) p.id};
    final afterStandard = [
      for (final p in teamBefore.roster.standardPlayers)
        if (!outgoingIds.contains(p.id)) p,
      ...incomingPlayers,
    ];
    final order = <PlayerId, int>{
      for (var i = 0; i < teamBefore.players.length; i++)
        teamBefore.players[i].id: i,
      for (var i = 0; i < incomingPlayers.length; i++)
        incomingPlayers[i].id: teamBefore.players.length + i,
    };
    int comparePlayers(Player a, Player b) {
      final rating = b.attributes.overallRating.compareTo(
        a.attributes.overallRating,
      );
      if (rating != 0) return rating;
      final roster = (order[a.id] ?? 999).compareTo(order[b.id] ?? 999);
      return roster != 0 ? roster : a.id.value.compareTo(b.id.value);
    }

    final remaining = afterStandard.toList();
    final afterStarters = <Player>[];
    for (final position in Position.values) {
      final same = remaining.where((p) => p.position == position).toList()
        ..sort(comparePlayers);
      if (same.isNotEmpty) {
        afterStarters.add(same.first);
        remaining.remove(same.first);
      }
    }
    remaining.sort(comparePlayers);
    while (afterStarters.length < 5 && remaining.isNotEmpty) {
      afterStarters.add(remaining.removeAt(0));
    }
    remaining.sort(comparePlayers);
    final afterRot = _Rotation(
      afterStarters,
      remaining.take(5).toList(),
      _positionCounts(afterStandard).values.where((c) => c >= 2).length,
      beforeRot.twoWayValue,
    );

    final basketball = _basketball(afterRot) - _basketball(beforeRot);

    int controlFor(_Rotation rot) {
      var s = 0;
      for (final player in [...rot.starters, ...rot.reserves]) {
        final age = career.careerProfiles.forPlayer(player.id)?.age;
        final contract = career.finances.contractForPlayer(player.id);
        final schedule = contract == null
            ? null
            : career.finances.scheduleFor(contract.id);
        if (age == null || contract == null || schedule == null) continue;
        final q = math.max(0, player.attributes.overallRating - 50);
        final salaryLimit = math.min(4000, 100 * q);
        final ageFactor = math.min(6, math.max(0, 27 - age));
        final last = contract.startYear + contract.durationYears - 1;
        for (var year = career.currentYear + 1; year <= last; year++) {
          if ((schedule.salaryForYear(year) ?? 0) <= salaryLimit) {
            s += ageFactor;
          }
        }
      }
      return s;
    }

    final control = controlFor(afterRot) - controlFor(beforeRot);

    int fiveYearSalary(Player p) {
      final contract = career.finances.contractForPlayer(p.id);
      final schedule = contract == null
          ? null
          : career.finances.scheduleFor(contract.id);
      if (schedule == null) return 0;
      var sum = 0;
      for (
        var year = career.currentYear;
        year <= career.currentYear + 4;
        year++
      ) {
        sum += schedule.salaryForYear(year) ?? 0;
      }
      return sum;
    }

    final outSal = outgoingPlayers.fold<int>(
      0,
      (s, p) => s + fiveYearSalary(p),
    );
    final inSal = incomingPlayers.fold<int>(0, (s, p) => s + fiveYearSalary(p));
    final beforeCount = teamBefore.roster.standardCount;
    final afterCount = afterStandard.length;
    final reserveDelta =
        FinancialRules.minimumSalary *
        (math.max(0, 14 - beforeCount) - math.max(0, 14 - afterCount));
    final finance =
        (outSal - inSal + reserveDelta) ~/ FinancialRules.minimumSalary;

    final draftPackage = _evaluateV2DraftPackage(
      career,
      proposal,
      teamId,
      rankSnapshot,
    );
    final draft = draftPackage.draftPoints;
    final score = _score(strategy, basketball, control, finance, draft);
    final threshold = _thresholdFor(strategy);
    final margin = score - threshold;

    final beforePos = _positionCounts(teamBefore.roster.standardPlayers);
    final afterPos = _positionCounts(afterStandard);
    if (Position.values.any((p) => beforePos[p]! > 0 && afterPos[p] == 0)) {
      return (
        passedSafeguards: false,
        reason: TradeEvaluationReason.missingNaturalPosition,
        score: score,
        threshold: threshold,
        margin: margin,
        strategy: strategy,
      );
    }

    final departedTopTwo = [
      for (final p in beforeRot.starters.take(2))
        if (outgoingIds.contains(p.id)) p,
    ];
    if (departedTopTwo.isNotEmpty) {
      final incomingIds = {for (final p in incomingPlayers) p.id};
      final incomingStarters = [
        for (final p in afterRot.starters)
          if (incomingIds.contains(p.id)) p,
      ];
      final covered = _matchElite(departedTopTwo, incomingStarters);
      int currentYearSalary(Player p) {
        final contract = career.finances.contractForPlayer(p.id);
        final schedule = contract == null
            ? null
            : career.finances.scheduleFor(contract.id);
        return schedule?.salaryForYear(career.currentYear) ?? 0;
      }

      final capRelief =
          outgoingPlayers.fold<int>(0, (s, p) => s + currentYearSalary(p)) -
          incomingPlayers.fold<int>(0, (s, p) => s + currentYearSalary(p));
      final rebuildHighDraftReturn =
          draftPackage.hasIncomingTopFivePick ||
          draftPackage.incomingR1RawSum >= 90;
      final rebuildException =
          strategy == FranchiseTradeStrategy.rebuilding &&
          departedTopTwo.length == 1 &&
          rebuildHighDraftReturn &&
          draft >= 80 &&
          capRelief >= 800;
      if (!covered && !rebuildException) {
        return (
          passedSafeguards: false,
          reason: TradeEvaluationReason.eliteReplacement,
          score: score,
          threshold: threshold,
          margin: margin,
          strategy: strategy,
        );
      }
    }

    int fiveYearGuaranteed(Player p) {
      final contract = career.finances.contractForPlayer(p.id);
      final schedule = contract == null
          ? null
          : career.finances.scheduleFor(contract.id);
      if (schedule == null) return 0;
      var total = 0;
      for (
        var year = career.currentYear;
        year <= career.currentYear + 4;
        year++
      ) {
        if (year >= schedule.signedYear &&
            year < schedule.signedYear + schedule.guaranteedYears) {
          total += schedule.salaryForYear(year) ?? 0;
        }
      }
      return total;
    }

    final gIn = incomingPlayers.fold<int>(
      0,
      (s, p) => s + fiveYearGuaranteed(p),
    );
    final gOut = outgoingPlayers.fold<int>(
      0,
      (s, p) => s + fiveYearGuaranteed(p),
    );
    final guaranteeIncrease = (gIn - gOut) - reserveDelta;
    final nonFinancial = _score(strategy, basketball, control, 0, draft);
    if (guaranteeIncrease > 0 &&
        nonFinancial <= guaranteeIncrease ~/ FinancialRules.minimumSalary) {
      return (
        passedSafeguards: false,
        reason: TradeEvaluationReason.guaranteeBurden,
        score: score,
        threshold: threshold,
        margin: margin,
        strategy: strategy,
      );
    }

    return (
      passedSafeguards: score > threshold,
      reason: score > threshold
          ? TradeEvaluationReason.accepted
          : TradeEvaluationReason.insufficientValue,
      score: score,
      threshold: threshold,
      margin: margin,
      strategy: strategy,
    );
  }

  static _Rotation _rotation(Team team) {
    final remaining = team.roster.standardPlayers.toList();
    final starters = <Player>[];
    for (final position in Position.values) {
      final same = remaining.where((p) => p.position == position).toList()
        ..sort(_playerOrder(team));
      if (same.isNotEmpty) {
        starters.add(same.first);
        remaining.remove(same.first);
      }
    }
    remaining.sort(_playerOrder(team));
    while (starters.length < 5 && remaining.isNotEmpty) {
      starters.add(remaining.removeAt(0));
    }
    remaining.sort(_playerOrder(team));
    final twoWay = team.roster.twoWayPlayers.toList()..sort(_playerOrder(team));
    final twoWayValue = twoWay
        .take(2)
        .fold<int>(
          0,
          (sum, p) => sum + math.max(0, p.attributes.overallRating - 50) ~/ 4,
        );
    return _Rotation(
      starters,
      remaining.take(5).toList(),
      _positionCounts(
        team.roster.standardPlayers,
      ).values.where((count) => count >= 2).length,
      twoWayValue,
    );
  }

  static int Function(Player, Player) _playerOrder(Team team) {
    final order = {
      for (var i = 0; i < team.players.length; i++) team.players[i].id: i,
    };
    return (a, b) {
      final rating = b.attributes.overallRating.compareTo(
        a.attributes.overallRating,
      );
      if (rating != 0) return rating;
      final roster = order[a.id]!.compareTo(order[b.id]!);
      return roster != 0 ? roster : a.id.value.compareTo(b.id.value);
    };
  }

  static int _basketball(_Rotation rotation) {
    int value(Player p, int weight) =>
        weight * math.max(0, p.attributes.overallRating - 50).toInt();
    return rotation.starters.fold<int>(0, (sum, p) => sum + value(p, 4)) +
        rotation.reserves.fold<int>(0, (sum, p) => sum + value(p, 2)) +
        6 * rotation.coveredPositions +
        rotation.twoWayValue;
  }

  static Map<Position, int> _positionCounts(Iterable<Player> players) {
    final counts = {for (final p in Position.values) p: 0};
    for (final player in players) {
      counts[player.position] = counts[player.position]! + 1;
    }
    return counts;
  }

  static int _control(_Rotation rotation, GmCareer career, TeamId teamId) {
    var score = 0;
    for (final player in [...rotation.starters, ...rotation.reserves]) {
      final age = career.careerProfiles.forPlayer(player.id)?.age;
      final contract = career.finances.contractForPlayer(player.id);
      final schedule = contract == null
          ? null
          : career.finances.scheduleFor(contract.id);
      if (age == null ||
          contract == null ||
          schedule == null ||
          contract.teamId != teamId) {
        continue;
      }
      final q = math.max(0, player.attributes.overallRating - 50);
      final salaryLimit = math.min(4000, 100 * q);
      final ageFactor = math.min(6, math.max(0, 27 - age));
      final last = contract.startYear + contract.durationYears - 1;
      for (var year = career.currentYear + 1; year <= last; year++) {
        if ((schedule.salaryForYear(year) ?? 0) <= salaryLimit) {
          score += ageFactor;
        }
      }
    }
    return score;
  }

  static int _finance(GmCareer before, GmCareer after, TeamId teamId) {
    var difference = 0;
    for (
      var year = before.currentYear;
      year <= before.currentYear + 4;
      year++
    ) {
      difference +=
          before.finances.cashPayrollFor(teamId, year) -
          after.finances.cashPayrollFor(teamId, year);
    }
    final beforeCount = before.league.teams
        .firstWhere((t) => t.id == teamId)
        .roster
        .standardCount;
    final afterCount = after.league.teams
        .firstWhere((t) => t.id == teamId)
        .roster
        .standardCount;
    difference +=
        FinancialRules.minimumSalary *
        (math.max(0, 14 - beforeCount) - math.max(0, 14 - afterCount));
    return difference ~/ FinancialRules.minimumSalary;
  }

  static int _guaranteedCash(GmCareer career, TeamId teamId) {
    var total = 0;
    for (
      var year = career.currentYear;
      year <= career.currentYear + 4;
      year++
    ) {
      total += career.finances.guaranteedLiabilityCashFor(teamId, year);
      for (final schedule in career.finances.schedulesForTeam(teamId)) {
        if (year >= schedule.signedYear &&
            year < schedule.signedYear + schedule.guaranteedYears) {
          total += schedule.salaryForYear(year) ?? 0;
        }
      }
    }
    final count = career.league.teams
        .firstWhere((t) => t.id == teamId)
        .roster
        .standardCount;
    return total +
        FinancialRules.minimumSalary * math.max(0, 14 - count).toInt();
  }

  static int _score(
    FranchiseTradeStrategy strategy,
    int b,
    int c,
    int f,
    int d,
  ) => switch (strategy) {
    FranchiseTradeStrategy.contending =>
      (13 * b + 5 * c + 10 * f + 7 * d) ~/ 10,
    FranchiseTradeStrategy.middle => b + c + f + d,
    FranchiseTradeStrategy.rebuilding =>
      (8 * b + 15 * c + 10 * f + 15 * d) ~/ 10,
  };

  static int _pickValue(int slot) => switch (slot) {
    <= 5 => 96,
    <= 14 => 64,
    <= 30 => 36,
    <= 45 => 14,
    _ => 5,
  };

  static int _draftValue(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId ai,
  ) {
    final incomingPicks = ai == proposal.firstTeam
        ? proposal.picksFromSecond
        : proposal.picksFromFirst;
    final outgoingPicks = ai == proposal.firstTeam
        ? proposal.picksFromFirst
        : proposal.picksFromSecond;
    final incomingRights = ai == proposal.firstTeam
        ? proposal.rightsFromSecond
        : proposal.rightsFromFirst;
    final outgoingRights = ai == proposal.firstTeam
        ? proposal.rightsFromFirst
        : proposal.rightsFromSecond;
    var total =
        incomingPicks.fold<int>(0, (s, a) => s + _pickValue(a.overallPick)) -
        outgoingPicks.fold<int>(0, (s, a) => s + _pickValue(a.overallPick));
    for (final a in incomingRights) {
      total += _rightValue(career, a.prospectId, a.overallPick);
    }
    for (final a in outgoingRights) {
      total -= _rightValue(career, a.prospectId, a.overallPick);
    }
    return total;
  }

  static int _rightValue(GmCareer career, PlayerId id, int slot) {
    final current = career.draftClass.byId(id);
    final carried = career.carriedUnsignedProspects[id.value];
    final age = current?.age ?? carried?.age ?? 23;
    final grade =
        current?.estimatedPotentialGrade ??
        carried?.estimatedPotentialGrade ??
        '';
    const points = {
      'A+': 18,
      'A': 15,
      'A-': 12,
      'B+': 9,
      'B': 6,
      'B-': 4,
      'C+': 2,
      'C': 0,
    };
    return _pickValue(slot) ~/ 4 +
        math.min(5, math.max(0, 23 - age)).toInt() +
        (points[grade] ?? 0);
  }

  static List<Player> _departedTopTwo(
    _Rotation before,
    Team beforeTeam,
    Team after,
  ) {
    final top = before.starters.toList()..sort(_playerOrder(beforeTeam));
    return [
      for (final p in top.take(2))
        if (!after.players.any((x) => x.id == p.id)) p,
    ];
  }

  static List<Player> _incomingStarters(Team before, Team after) => [
    for (final p in after.roster.standardPlayers)
      if (!before.players.any((old) => old.id == p.id) &&
          _rotation(after).starters.any((s) => s.id == p.id))
        p,
  ]..sort(_playerOrder(after));

  static bool _matchElite(List<Player> outgoing, List<Player> incoming) {
    final used = <PlayerId>{};
    for (final lost in outgoing) {
      final match = incoming
          .where(
            (player) =>
                !used.contains(player.id) &&
                player.attributes.overallRating >=
                    lost.attributes.overallRating - 5,
          )
          .firstOrNull;
      if (match == null) return false;
      used.add(match.id);
    }
    return true;
  }

  static bool _hasIncomingTopFivePick(PlayerTradeProposal p, TeamId ai) =>
      (ai == p.firstTeam ? p.picksFromSecond : p.picksFromFirst).any(
        (pick) => pick.overallPick <= 5,
      );

  /// Classifies a future draft pick into a public-safe quality band based on
  /// its round and the original franchise's public projected team rank (`1..30`,
  /// `1` strongest).
  static TradePickQualityBand qualityBandForFuturePick({
    required int round,
    required int projectedRank,
  }) {
    if (round == 2) return TradePickQualityBand.futureSecondRound;
    RangeError.checkValueInInterval(projectedRank, 1, 30, 'projectedRank');
    if (projectedRank >= 21) return TradePickQualityBand.projectedEarlyFirst;
    if (projectedRank >= 11) return TradePickQualityBand.projectedMidFirst;
    return TradePickQualityBand.projectedLateFirst;
  }

  /// Pure deterministic valuation calculation for a single unmaterialized future
  /// pick (`yearsOut` in 1..4) given original-owner projected rank `1..30`.
  static ({
    int baseValue,
    int strengthWeightPct,
    int medianValue,
    int meanRevertedValue,
    int timeDiscountPct,
    int timeDiscountedValue,
    int pickPoints,
  })
  valueFuturePick({
    required int yearsOut,
    required int round,
    required int projectedRank,
  }) {
    RangeError.checkValueInInterval(yearsOut, 1, 4, 'yearsOut');
    if (round != 1 && round != 2) {
      throw RangeError.value(round, 'round', 'Round must be 1 or 2');
    }
    RangeError.checkValueInInterval(projectedRank, 1, 30, 'projectedRank');
    final baseValue = round == 1
        ? (projectedRank <= 16
              ? 36 + ((projectedRank - 1) * 12) ~/ 15
              : projectedRank <= 25
              ? 48 + ((projectedRank - 16) * 22) ~/ 9
              : 70 + ((projectedRank - 25) * 18) ~/ 5)
        : (projectedRank >= 16 ? 14 : 6);
    final medianValue = round == 1 ? 48 : 10;
    final weightPct = _strengthWeightPct[yearsOut];
    final discountPct = _timeDiscountPct[yearsOut];
    final meanReverted =
        (baseValue * weightPct + medianValue * (100 - weightPct)) ~/ 100;
    final timeDiscounted = (meanReverted * discountPct) ~/ 100;
    final pickPoints = round == 1
        ? timeDiscounted.clamp(24, 68)
        : timeDiscounted.clamp(4, 11);
    return (
      baseValue: baseValue,
      strengthWeightPct: weightPct,
      medianValue: medianValue,
      meanRevertedValue: meanReverted,
      timeDiscountPct: discountPct,
      timeDiscountedValue: timeDiscounted,
      pickPoints: pickPoints,
    );
  }

  static _V2DraftPackageBreakdown _evaluateV2DraftPackage(
    GmCareer career,
    PlayerTradeProposal proposal,
    TeamId evaluatingTeam,
    ({TradeProjectionRankSource source, Map<String, int> ranks}) rankSnapshot,
  ) {
    final incomingMaterialized = evaluatingTeam == proposal.firstTeam
        ? proposal.picksFromSecond
        : proposal.picksFromFirst;
    final outgoingMaterialized = evaluatingTeam == proposal.firstTeam
        ? proposal.picksFromFirst
        : proposal.picksFromSecond;
    final incomingFuture = evaluatingTeam == proposal.firstTeam
        ? proposal.futurePicksFromSecond
        : proposal.futurePicksFromFirst;
    final outgoingFuture = evaluatingTeam == proposal.firstTeam
        ? proposal.futurePicksFromFirst
        : proposal.futurePicksFromSecond;
    final incomingRights = evaluatingTeam == proposal.firstTeam
        ? proposal.rightsFromSecond
        : proposal.rightsFromFirst;
    final outgoingRights = evaluatingTeam == proposal.firstTeam
        ? proposal.rightsFromFirst
        : proposal.rightsFromSecond;

    final rawIncoming = [
      for (final asset in incomingMaterialized)
        _buildMaterializedPickItem(
          career,
          asset,
          rankSnapshot,
          isIncoming: true,
        ),
      for (final asset in incomingFuture)
        _buildFuturePickItem(career, asset, rankSnapshot, isIncoming: true),
    ];
    final rawOutgoing = [
      for (final asset in outgoingMaterialized)
        _buildMaterializedPickItem(
          career,
          asset,
          rankSnapshot,
          isIncoming: false,
        ),
      for (final asset in outgoingFuture)
        _buildFuturePickItem(career, asset, rankSnapshot, isIncoming: false),
    ];

    final incomingR1 = rawIncoming.where((p) => p.round == 1).toList()
      ..sort(_compareCanonicalPickBreakdown);
    final incomingR2Sorted = rawIncoming.where((p) => p.round == 2).toList()
      ..sort((a, b) {
        final byValue = b.pickPoints.compareTo(a.pickPoints);
        if (byValue != 0) return byValue;
        final byYear = a.draftYear.compareTo(b.draftYear);
        if (byYear != 0) return byYear;
        return a.originalOwner.value.compareTo(b.originalOwner.value);
      });

    final adjustedIncomingR2 = <TradePickValuationBreakdown>[];
    for (var i = 0; i < incomingR2Sorted.length; i++) {
      final item = incomingR2Sorted[i];
      final multiplierPct = i < _incomingR2MultipliersPct.length
          ? _incomingR2MultipliersPct[i]
          : 0;
      adjustedIncomingR2.add(item.withPackageMultiplier(multiplierPct));
    }

    final adjustedIncoming = [
      ...incomingR1,
      ...(adjustedIncomingR2..sort(_compareCanonicalPickBreakdown)),
    ];
    final outgoingSorted = rawOutgoing.toList()
      ..sort(_compareCanonicalPickBreakdown);

    final incomingR1RawSum = incomingR1.fold<int>(
      0,
      (sum, item) => sum + item.pickPoints,
    );
    final incomingR2RawSum = incomingR2Sorted.fold<int>(
      0,
      (sum, item) => sum + item.pickPoints,
    );
    final incomingR2AdjustedSum = adjustedIncomingR2.fold<int>(
      0,
      (sum, item) => sum + item.packageAdjustedValue,
    );

    final outgoingR1 = outgoingSorted.where((p) => p.round == 1).toList();
    final outgoingR1Count = outgoingR1.length;
    final outgoingR1RawSum = outgoingR1.fold<int>(
      0,
      (sum, item) => sum + item.pickPoints,
    );
    final outgoingR1Surcharge = outgoingR1Count >= 2
        ? (outgoingR1RawSum * 15 * (outgoingR1Count - 1) + 99) ~/ 100
        : 0;
    final outgoingR1Total = outgoingR1RawSum + outgoingR1Surcharge;
    final outgoingR2RawSum = outgoingSorted
        .where((p) => p.round == 2)
        .fold<int>(0, (sum, item) => sum + item.pickPoints);

    final incomingRightsTotal = incomingRights.fold<int>(
      0,
      (sum, a) => sum + _rightValue(career, a.prospectId, a.overallPick),
    );
    final outgoingRightsTotal = outgoingRights.fold<int>(
      0,
      (sum, a) => sum + _rightValue(career, a.prospectId, a.overallPick),
    );

    final draftPoints =
        incomingR1RawSum +
        incomingR2AdjustedSum +
        incomingRightsTotal -
        outgoingR1Total -
        outgoingR2RawSum -
        outgoingRightsTotal;

    return _V2DraftPackageBreakdown(
      incomingPicks: List.unmodifiable(adjustedIncoming),
      outgoingPicks: List.unmodifiable(outgoingSorted),
      incomingR1RawSum: incomingR1RawSum,
      incomingR2RawSum: incomingR2RawSum,
      incomingR2AdjustedSum: incomingR2AdjustedSum,
      outgoingR1Count: outgoingR1Count,
      outgoingR1RawSum: outgoingR1RawSum,
      outgoingR1Surcharge: outgoingR1Surcharge,
      outgoingR1Total: outgoingR1Total,
      outgoingR2RawSum: outgoingR2RawSum,
      incomingRightsTotal: incomingRightsTotal,
      outgoingRightsTotal: outgoingRightsTotal,
      draftPoints: draftPoints,
      hasIncomingTopFivePick: _hasIncomingTopFivePick(proposal, evaluatingTeam),
    );
  }

  static TradePickValuationBreakdown _buildMaterializedPickItem(
    GmCareer career,
    DraftPickTradeAsset asset,
    ({TradeProjectionRankSource source, Map<String, int> ranks}) rankSnapshot, {
    required bool isIncoming,
  }) {
    final draftPick = career.draftOrder.pickAt(asset.overallPick);
    final baseValue = _pickValue(asset.overallPick);
    final projectedRank =
        rankSnapshot.ranks[draftPick.originalOwnerTeamId.value]!;
    final yearsOut = asset.draftYear - career.currentYear;
    if (yearsOut != 0) {
      throw RangeError.value(
        yearsOut,
        'yearsOut',
        'Materialized DraftPickTradeAsset must match career.currentYear',
      );
    }
    return TradePickValuationBreakdown(
      logicalId:
          'logicalPick:${asset.draftYear}:r${draftPick.round}:${draftPick.originalOwnerTeamId.value}',
      isIncoming: isIncoming,
      isFuturePick: false,
      originalOwner: draftPick.originalOwnerTeamId,
      currentOwner: asset.expectedOwner,
      draftYear: asset.draftYear,
      yearsOut: yearsOut,
      round: draftPick.round,
      overallPick: asset.overallPick,
      projectedRank: projectedRank,
      rankSource: rankSnapshot.source,
      baseValue: baseValue,
      strengthWeightPct: 100,
      medianValue: baseValue,
      meanRevertedValue: baseValue,
      timeDiscountPct: 100,
      timeDiscountedValue: baseValue,
      pickPoints: baseValue,
      packageMultiplierPct: 100,
      packageAdjustedValue: baseValue,
    );
  }

  static TradePickValuationBreakdown _buildFuturePickItem(
    GmCareer career,
    FutureDraftPickTradeAsset asset,
    ({TradeProjectionRankSource source, Map<String, int> ranks}) rankSnapshot, {
    required bool isIncoming,
  }) {
    final yearsOut = asset.draftYear - career.currentYear;
    final projectedRank = rankSnapshot.ranks[asset.originalOwner.value]!;
    final calc = valueFuturePick(
      yearsOut: yearsOut,
      round: asset.round,
      projectedRank: projectedRank,
    );
    return TradePickValuationBreakdown(
      logicalId:
          'logicalPick:${asset.draftYear}:r${asset.round}:${asset.originalOwner.value}',
      isIncoming: isIncoming,
      isFuturePick: true,
      originalOwner: asset.originalOwner,
      currentOwner: asset.expectedOwner,
      draftYear: asset.draftYear,
      yearsOut: yearsOut,
      round: asset.round,
      overallPick: null,
      projectedRank: projectedRank,
      rankSource: rankSnapshot.source,
      baseValue: calc.baseValue,
      strengthWeightPct: calc.strengthWeightPct,
      medianValue: calc.medianValue,
      meanRevertedValue: calc.meanRevertedValue,
      timeDiscountPct: calc.timeDiscountPct,
      timeDiscountedValue: calc.timeDiscountedValue,
      pickPoints: calc.pickPoints,
      packageMultiplierPct: 100,
      packageAdjustedValue: calc.pickPoints,
    );
  }

  static int _compareCanonicalPickBreakdown(
    TradePickValuationBreakdown a,
    TradePickValuationBreakdown b,
  ) {
    final byRound = a.round.compareTo(b.round);
    if (byRound != 0) return byRound;
    final byYear = a.draftYear.compareTo(b.draftYear);
    if (byYear != 0) return byYear;
    return a.originalOwner.value.compareTo(b.originalOwner.value);
  }
}

extension on TradePickValuationBreakdown {
  TradePickValuationBreakdown withPackageMultiplier(int multiplierPct) =>
      TradePickValuationBreakdown(
        logicalId: logicalId,
        isIncoming: isIncoming,
        isFuturePick: isFuturePick,
        originalOwner: originalOwner,
        currentOwner: currentOwner,
        draftYear: draftYear,
        yearsOut: yearsOut,
        round: round,
        overallPick: overallPick,
        projectedRank: projectedRank,
        rankSource: rankSource,
        baseValue: baseValue,
        strengthWeightPct: strengthWeightPct,
        medianValue: medianValue,
        meanRevertedValue: meanRevertedValue,
        timeDiscountPct: timeDiscountPct,
        timeDiscountedValue: timeDiscountedValue,
        pickPoints: pickPoints,
        packageMultiplierPct: multiplierPct,
        packageAdjustedValue: (pickPoints * multiplierPct) ~/ 100,
      );
}

final class _V2DraftPackageBreakdown {
  const _V2DraftPackageBreakdown({
    required this.incomingPicks,
    required this.outgoingPicks,
    required this.incomingR1RawSum,
    required this.incomingR2RawSum,
    required this.incomingR2AdjustedSum,
    required this.outgoingR1Count,
    required this.outgoingR1RawSum,
    required this.outgoingR1Surcharge,
    required this.outgoingR1Total,
    required this.outgoingR2RawSum,
    required this.incomingRightsTotal,
    required this.outgoingRightsTotal,
    required this.draftPoints,
    required this.hasIncomingTopFivePick,
  });

  final List<TradePickValuationBreakdown> incomingPicks;
  final List<TradePickValuationBreakdown> outgoingPicks;
  final int incomingR1RawSum;
  final int incomingR2RawSum;
  final int incomingR2AdjustedSum;
  final int outgoingR1Count;
  final int outgoingR1RawSum;
  final int outgoingR1Surcharge;
  final int outgoingR1Total;
  final int outgoingR2RawSum;
  final int incomingRightsTotal;
  final int outgoingRightsTotal;
  final int draftPoints;
  final bool hasIncomingTopFivePick;
}

final class _Rotation {
  const _Rotation(
    this.starters,
    this.reserves,
    this.coveredPositions,
    this.twoWayValue,
  );
  final List<Player> starters;
  final List<Player> reserves;
  final int coveredPositions;
  final int twoWayValue;
}
