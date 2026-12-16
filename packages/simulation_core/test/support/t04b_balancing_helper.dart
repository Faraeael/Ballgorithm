import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';

import 'career_season_fixtures.dart';
import 'valuation_benchmark_suite.dart';

const List<int> _baselineFiveSeeds = [
  20261028,
  20261119,
  777001,
  909090,
  271828182,
];

/// Fresh unseen deterministic holdout seeds (never used in calibration or prior diagnostics).
const List<int> freshHoldoutSeeds = [618033, 135791, 246802, 888777];

int _legacyBaseR1(int r) => r >= 26 ? 88 : (r >= 17 ? 60 : 36);

int _legacyFutureR1Points(int r, int y) {
  const sw = [100, 75, 55, 40, 30];
  const td = [100, 88, 76, 65, 55];
  final mr = (_legacyBaseR1(r) * sw[y] + 48 * (100 - sw[y])) ~/ 100;
  return ((mr * td[y]) ~/ 100).clamp(24, 68);
}

int _medianInt(List<int> values) {
  if (values.isEmpty) return 0;
  final s = values.toList()..sort();
  return s[s.length ~/ 2];
}

GmCareer _sliceSeasonThrough(GmCareer full, int completedRounds) {
  final rs = full.regularSeasonState!;
  final schedule = rs.schedule!;
  final keptResults = <String, RegularSeasonGameResult>{};
  final rounds = <RegularSeasonRound>[];
  for (final round in schedule.rounds) {
    final fixtures = <RegularSeasonFixture>[];
    for (final f in round.fixtures) {
      if (f.roundNumber <= completedRounds) {
        final existing = rs.gameResults[f.id];
        if (existing != null) keptResults[f.id] = existing;
        fixtures.add(f);
      } else {
        fixtures.add(
          RegularSeasonFixture(
            id: f.id,
            seasonId: f.seasonId,
            seasonYear: f.seasonYear,
            roundNumber: f.roundNumber,
            fixturePosition: f.fixturePosition,
            homeTeamId: f.homeTeamId,
            awayTeamId: f.awayTeamId,
            gameSeed: f.gameSeed,
            status: RegularSeasonFixtureStatus.scheduled,
          ),
        );
      }
    }
    rounds.add(
      RegularSeasonRound(roundNumber: round.roundNumber, fixtures: fixtures),
    );
  }
  return full.copyWith(
    regularSeasonState: rs.copyWith(
      gameResults: keptResults,
      schedule: RegularSeasonSchedule(
        seasonId: schedule.seasonId,
        seasonYear: schedule.seasonYear,
        scheduleSeed: schedule.scheduleSeed,
        rounds: rounds,
      ),
    ),
  );
}

Map<String, Object?> _standingsVolatilityForSeeds(
  List<int> seeds,
  Map<int, GmCareer> playInLeagueCache,
) {
  final perSeed = <Map<String, Object?>>[];
  final allRk910 = <int>[];
  final allDv910 = <int>[];
  final allRk1011 = <int>[];
  final allDv1011 = <int>[];
  var chg910 = 0;
  var chg1011 = 0;
  var totalTeams = 0;
  var totalTrades = 0;
  var flips910ProjOnly = 0;
  var flips1011ProjOnly = 0;
  var flips910EndToEnd = 0;
  var flips1011EndToEnd = 0;

  const userId = TeamId('team-1');
  for (final seed in seeds) {
    final base = playInLeagueCache[seed] ??= buildBenchLeague(
      seed: seed,
      userSituation: FranchiseSituation.playIn,
    );
    final r11 = completedRegularSeasonThrough(base, completedRounds: 11);
    final r9 = _sliceSeasonThrough(r11, 9);
    final r10 = _sliceSeasonThrough(r11, 10);

    final p9 = TradeValuationService.projectTeamRanks(r9);
    final p10 = TradeValuationService.projectTeamRanks(r10);
    final p11 = TradeValuationService.projectTeamRanks(r11);

    final userP = r9.league.teams
        .firstWhere((t) => t.id == userId)
        .roster
        .standardPlayers[2];
    final userC = r9.finances.contractForPlayer(userP.id)!.id;

    var seedChg910 = 0;
    var seedChg1011 = 0;
    var seedTrades = 0;
    var seedFlips910E2E = 0;
    var seedFlips1011E2E = 0;
    var seedFlips910Proj = 0;
    var seedFlips1011Proj = 0;

    for (final t in r9.league.teams) {
      totalTeams++;
      final id = t.id.value;
      final rk9 = p9.ranks[id]!;
      final rk10 = p10.ranks[id]!;
      final rk11 = p11.ranks[id]!;
      final v9 = TradeValuationService.valueFuturePick(
        yearsOut: 1,
        round: 1,
        projectedRank: rk9,
      ).pickPoints;
      final v10 = TradeValuationService.valueFuturePick(
        yearsOut: 1,
        round: 1,
        projectedRank: rk10,
      ).pickPoints;
      final v11 = TradeValuationService.valueFuturePick(
        yearsOut: 1,
        round: 1,
        projectedRank: rk11,
      ).pickPoints;

      allRk910.add((rk10 - rk9).abs());
      allRk1011.add((rk11 - rk10).abs());
      final dv910 = (v10 - v9).abs();
      final dv1011 = (v11 - v10).abs();
      allDv910.add(dv910);
      allDv1011.add(dv1011);
      if (dv910 > 0) {
        chg910++;
        seedChg910++;
      }
      if (dv1011 > 0) {
        chg1011++;
        seedChg1011++;
      }

      if (t.id != userId) {
        final matchedOppP = t.roster.standardPlayers.firstWhere(
          (p) =>
              p.position == userP.position &&
              r9.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
          orElse: () => t.roster.standardPlayers[2],
        );
        final aiC = r9.finances.contractForPlayer(matchedOppP.id)?.id;
        if (aiC == null) continue;
        final baseAiOvr = math.max(58, matchedOppP.attributes.overallRating);
        final ratings = {userP.id: baseAiOvr + 11, matchedOppP.id: baseAiOvr};
        final ages = {userP.id: 28, matchedOppP.id: 28};

        final c11 = customizeBenchCareer(r11, ratings: ratings, ages: ages);
        final c9 = _sliceSeasonThrough(c11, 9);
        final c10 = _sliceSeasonThrough(c11, 10);

        TradeValuationV2Result? eval(GmCareer c) {
          final prop = PlayerTradeProposal(
            careerId: c.id,
            seasonYear: c.currentYear,
            expectedTradeCount: c.tradeHistory.length,
            firstTeam: userId,
            secondTeam: t.id,
            fromFirst: [(playerId: userP.id, contractId: userC)],
            fromSecond: [(playerId: matchedOppP.id, contractId: aiC)],
            futurePicksFromSecond: [
              (
                draftYear: c.currentYear + 1,
                round: 1,
                originalOwner: t.id,
                expectedOwner: t.id,
              ),
            ],
          );
          try {
            final cand = PlayerTradeService.buildCandidate(c, prop);
            return TradeValuationService.diagnoseV2(c, prop, cand);
          } on PlayerTradeRejected {
            return null;
          }
        }

        final res9 = eval(c9);
        final res10 = eval(c10);
        final res11 = eval(c11);
        if (res9 != null && res10 != null && res11 != null) {
          totalTrades++;
          seedTrades++;
          // End-to-end decision flip (uses adaptive strategy + live projection).
          if (res9.valuation.accepted != res10.valuation.accepted) {
            flips910EndToEnd++;
            seedFlips910E2E++;
          }
          if (res10.valuation.accepted != res11.valuation.accepted) {
            flips1011EndToEnd++;
            seedFlips1011E2E++;
          }
          // Projection-only check: freeze Round 9 strategy, basketball, control, finance,
          // threshold, and only substitute draftPoints from R9 / R10 / R11 rank projections.
          int scoreForDraft(
            FranchiseTradeStrategy strat,
            int b,
            int c,
            int f,
            int d,
          ) => switch (strat) {
            FranchiseTradeStrategy.contending =>
              (13 * b + 5 * c + 10 * f + 7 * d) ~/ 10,
            FranchiseTradeStrategy.middle => b + c + f + d,
            FranchiseTradeStrategy.rebuilding =>
              (8 * b + 15 * c + 10 * f + 15 * d) ~/ 10,
          };
          final frozenB = res9.breakdown.basketball;
          final frozenC = res9.breakdown.control;
          final frozenF = res9.breakdown.finance;
          final frozenStrat = res9.breakdown.evaluatingStrategy;
          final frozenTh = res9.breakdown.threshold;
          final projAcc9 =
              scoreForDraft(
                frozenStrat,
                frozenB,
                frozenC,
                frozenF,
                res9.breakdown.draftPoints,
              ) >
              frozenTh;
          final projAcc10 =
              scoreForDraft(
                frozenStrat,
                frozenB,
                frozenC,
                frozenF,
                res10.breakdown.draftPoints,
              ) >
              frozenTh;
          final projAcc11 =
              scoreForDraft(
                frozenStrat,
                frozenB,
                frozenC,
                frozenF,
                res11.breakdown.draftPoints,
              ) >
              frozenTh;
          if (projAcc9 != projAcc10) {
            flips910ProjOnly++;
            seedFlips910Proj++;
          }
          if (projAcc10 != projAcc11) {
            flips1011ProjOnly++;
            seedFlips1011Proj++;
          }
        }
      }
    }

    perSeed.add({
      'seed': seed,
      'changedY1R1_R9_to_R10': seedChg910,
      'changedY1R1_R10_to_R11': seedChg1011,
      'legalTradesTested': seedTrades,
      'projectionOnlyFlips_R9_to_R10': seedFlips910Proj,
      'projectionOnlyFlips_R10_to_R11': seedFlips1011Proj,
      'endToEndFlips_R9_to_R10': seedFlips910E2E,
      'endToEndFlips_R10_to_R11': seedFlips1011E2E,
    });
  }

  return {
    'seeds': seeds,
    'totalTeamsEvaluated': totalTeams,
    'totalTradesEvaluated': totalTrades,
    'R9_to_R10': {
      'changedY1R1Teams': chg910,
      'maxRankShift': allRk910.reduce(math.max),
      'medianRankShift': _medianInt(allRk910),
      'maxY1R1Delta': allDv910.reduce(math.max),
      'medianY1R1Delta': _medianInt(allDv910),
      'projectionOnlyFlips': flips910ProjOnly,
      'endToEndFlips': flips910EndToEnd,
    },
    'R10_to_R11': {
      'changedY1R1Teams': chg1011,
      'maxRankShift': allRk1011.reduce(math.max),
      'medianRankShift': _medianInt(allRk1011),
      'maxY1R1Delta': allDv1011.reduce(math.max),
      'medianY1R1Delta': _medianInt(allDv1011),
      'projectionOnlyFlips': flips1011ProjOnly,
      'endToEndFlips': flips1011EndToEnd,
    },
    'perSeed': perSeed,
  };
}

/// Executes the full consolidated T04B-03B balancing validation and produces the
/// canonical before-vs-after JSON comparison report.
Map<String, Object?> computeConsolidatedBalancingComparison() {
  // 1. Before/After Rank Table & Metrics
  final rankRows = <Map<String, Object?>>[];
  final afterY1 = <int>[];
  final afterY4 = <int>[];
  var monotonicityViolations = 0;
  var clampCount = 0;

  for (var r = 1; r <= 30; r++) {
    final beforeByYear = <String, int>{};
    final afterByYear = <String, int>{};
    int? afterBase;
    for (var y = 1; y <= 4; y++) {
      beforeByYear['y+$y'] = _legacyFutureR1Points(r, y);
      final res = TradeValuationService.valueFuturePick(
        yearsOut: y,
        round: 1,
        projectedRank: r,
      );
      afterBase ??= res.baseValue;
      afterByYear['y+$y'] = res.pickPoints;
      if (res.timeDiscountedValue != res.pickPoints) clampCount++;
    }
    afterY1.add(afterByYear['y+1']!);
    afterY4.add(afterByYear['y+4']!);
    rankRows.add({
      'projectedRank': r,
      'beforeBase': _legacyBaseR1(r),
      'afterBase': afterBase,
      'before': beforeByYear,
      'after': afterByYear,
    });
  }

  var maxAdjY1After = 0;
  var plateauStepsY1After = 0;
  for (var i = 0; i < 29; i++) {
    final diff = afterY1[i + 1] - afterY1[i];
    if (diff < 0) monotonicityViolations++;
    if (diff > maxAdjY1After) maxAdjY1After = diff;
    if (diff == 0) plateauStepsY1After++;
  }
  for (var y = 2; y <= 4; y++) {
    for (var i = 0; i < 29; i++) {
      final curr = TradeValuationService.valueFuturePick(
        yearsOut: y,
        round: 1,
        projectedRank: i + 1,
      ).pickPoints;
      final next = TradeValuationService.valueFuturePick(
        yearsOut: y,
        round: 1,
        projectedRank: i + 2,
      ).pickPoints;
      if (next < curr) monotonicityViolations++;
    }
  }

  final rankComparison = {
    'candidateCurvesEvaluated': [
      {
        'name': 'Baseline_3Tier_Step',
        'formula': 'r<=16->36; r<=25->60; r>=26->88',
        'maxAdjY1Diff': 18,
        'y1PlateauStepsOutOf29': 27,
        'a1R2Sum': 61,
        'e4ThreeContendersSum': 92,
      },
      {
        'name': 'CandidateA_IntegerLinear_36_to_88',
        'formula': '36 + (52*(r-1)+14)~/29',
        'maxAdjY1Diff': 2,
        'y1PlateauStepsOutOf29': 3,
        'a1R2Sum': 63,
        'e4ThreeContendersSum': 96,
        'rejectionReason':
            'Overvalues top-contender picks (#16 bubble reaches 51 y+1 pts vs median 48) and ties 3 late contender R1s with #1 overall (96 == 96).',
      },
      {
        'name': 'Selected_Piecewise_3Segment_36_48_70_88',
        'formula':
            '1..16: 36+((r-1)*12)~/15; 16..25: 48+((r-16)*22)~/9; 25..30: 70+((r-25)*18)~/5',
        'maxAdjY1Diff': maxAdjY1After,
        'y1PlateauStepsOutOf29': plateauStepsY1After,
        'monotonicityViolations': monotonicityViolations,
        'clampCount': clampCount,
        'nearTermSpread': afterY1.last - afterY1.first,
        'distantSpread': afterY4.last - afterY4.first,
        'a1R2Sum':
            TradeValuationService.valueFuturePick(
              yearsOut: 1,
              round: 1,
              projectedRank: 2,
            ).pickPoints +
            TradeValuationService.valueFuturePick(
              yearsOut: 3,
              round: 1,
              projectedRank: 2,
            ).pickPoints,
        'e4ThreeContendersSum': 92,
      },
    ],
    'fullBeforeAfterTable': rankRows,
  };

  // 2. Standings Volatility: Baseline 5 Seeds & Fresh 4 Holdout Seeds
  final playInCache = <int, GmCareer>{};
  final baseline5SeedsAfter = _standingsVolatilityForSeeds(
    _baselineFiveSeeds,
    playInCache,
  );
  final holdout4Seeds = _standingsVolatilityForSeeds(
    freshHoldoutSeeds,
    playInCache,
  );

  // 3. Projection Timeline Audit (Rounds 0,1,5,9,10,11,20,40,55,82 + PlayIn/Playoffs + Rollover + Trade Sensitivity)
  final y2 = cachedBaseYear2Season();
  final y2R82 = completedRegularSeasonThrough(y2, completedRounds: 82);
  final y2AtRound = <int, GmCareer>{0: y2, 82: y2R82};
  for (final rnd in [1, 5, 9, 10, 11, 20, 40, 55]) {
    y2AtRound[rnd] = _sliceSeasonThrough(y2R82, rnd);
  }
  final timelineSnapshots = <Map<String, Object?>>[];
  for (final rnd in [0, 1, 5, 9, 10, 11, 20, 40, 55, 82]) {
    final c = y2AtRound[rnd]!;
    final proj = TradeValuationService.projectTeamRanks(c);
    timelineSnapshots.add({
      'checkpoint': 'R$rnd',
      'phase': c.phase.name,
      'source': proj.source.name,
      'liveWeightPct': double.parse(
        ((rnd / (rnd + 24)) * 100).toStringAsFixed(1),
      ),
      'team1Rank': proj.ranks['team-1'],
      'team1V2Strategy': TradeValuationService.strategyV2ForTeam(
        c,
        const TeamId('team-1'),
      ).name,
      'team17Rank': proj.ranks['team-17'],
      'team28Rank': proj.ranks['team-28'],
    });
  }
  final y2Full = completeSeason(y2);
  final rolloverNext = const SeasonRolloverService()
      .prepareArchiveAndRollover(current: y2Full, applyPlayerDevelopment: false)
      .rolloverResult
      .nextCareer;
  timelineSnapshots.add({
    'checkpoint': 'Postseason_Playoffs',
    'phase': y2Full.phase.name,
    'source': TradeValuationService.projectTeamRanks(y2Full).source.name,
    'team1Rank': TradeValuationService.projectTeamRanks(y2Full).ranks['team-1'],
    'team1V2Strategy': TradeValuationService.strategyV2ForTeam(
      y2Full,
      const TeamId('team-1'),
    ).name,
  });
  timelineSnapshots.add({
    'checkpoint': 'Rollover_Year3_Offseason',
    'phase': rolloverNext.phase.name,
    'source': TradeValuationService.projectTeamRanks(rolloverNext).source.name,
    'team1Rank': TradeValuationService.projectTeamRanks(
      rolloverNext,
    ).ranks['team-1'],
  });

  // Roster-trade & single-game sensitivity audit:
  final y1Base = buildBenchLeague(
    seed: 20261028,
    userSituation: FranchiseSituation.contender,
  );
  final y1R0Team1 = y1Base.league.teams.firstWhere(
    (t) => t.id == const TeamId('team-1'),
  );
  final y1Swapped = customizeBenchCareer(
    y1Base,
    ratings: {y1R0Team1.roster.standardPlayers.first.id: 50},
  );
  final y1RankBefore = TradeValuationService.projectTeamRanks(
    y1Base,
  ).ranks['team-1']!;
  final y1RankAfter = TradeValuationService.projectTeamRanks(
    y1Swapped,
  ).ranks['team-1']!;

  final y2R0RankBefore = TradeValuationService.projectTeamRanks(
    y2,
  ).ranks['team-1']!;
  final y2Swapped = customizeBenchCareer(
    y2,
    ratings: {
      y2.league.teams
              .firstWhere((t) => t.id == const TeamId('team-1'))
              .roster
              .standardPlayers
              .first
              .id:
          50,
    },
  );
  final y2R0RankAfter = TradeValuationService.projectTeamRanks(
    y2Swapped,
  ).ranks['team-1']!;

  // 4. Adaptive v2 Strategy Volatility & Sustained-Divergence Validation
  // Construct genuine RegularSeasonGameResult outcomes on Y2 Rounds 5, 10, 20, 40 to verify adaptation cleanly.
  GmCareer withTeamRecord(GmCareer base, String teamId, int wins, int losses) {
    final reg = base.regularSeasonState!;
    final updatedResults = Map<String, RegularSeasonGameResult>.from(
      reg.gameResults,
    );
    var winsRemaining = wins;
    for (final round in reg.schedule!.rounds) {
      for (final f in round.fixtures) {
        final orig = updatedResults[f.id];
        if (orig == null) continue;
        if (f.homeTeamId.value != teamId && f.awayTeamId.value != teamId) {
          continue;
        }
        final targetShouldWin = winsRemaining > 0;
        if (targetShouldWin) winsRemaining--;
        final targetTeam = TeamId(teamId);
        final otherTeam = f.homeTeamId == targetTeam
            ? f.awayTeamId
            : f.homeTeamId;
        final winner = targetShouldWin ? targetTeam : otherTeam;
        if (orig.summary.winnerTeamId == winner) continue;
        final homeLines = orig.summary.playerLines.values
            .where((l) => l.teamId == orig.homeTeamId.value)
            .toList();
        final awayLines = orig.summary.playerLines.values
            .where((l) => l.teamId == orig.awayTeamId.value)
            .toList();
        final swappedLines = <String, SeasonPlayerGameLine>{};
        for (var i = 0; i < homeLines.length; i++) {
          final h = homeLines[i];
          final a = awayLines[i];
          swappedLines[h.playerId] = SeasonPlayerGameLine(
            playerId: h.playerId,
            teamId: h.teamId,
            secondsPlayed: a.secondsPlayed,
            points: a.points,
            fgm: a.fgm,
            fga: a.fga,
            threePm: a.threePm,
            threePa: a.threePa,
            ftm: a.ftm,
            fta: a.fta,
            oreb: a.oreb,
            dreb: a.dreb,
            rebounds: a.rebounds,
            assists: a.assists,
            steals: a.steals,
            blocks: a.blocks,
            turnovers: a.turnovers,
            personalFouls: a.personalFouls,
          );
          swappedLines[a.playerId] = SeasonPlayerGameLine(
            playerId: a.playerId,
            teamId: a.teamId,
            secondsPlayed: h.secondsPlayed,
            points: h.points,
            fgm: h.fgm,
            fga: h.fga,
            threePm: h.threePm,
            threePa: h.threePa,
            ftm: h.ftm,
            fta: h.fta,
            oreb: h.oreb,
            dreb: h.dreb,
            rebounds: h.rebounds,
            assists: h.assists,
            steals: h.steals,
            blocks: h.blocks,
            turnovers: h.turnovers,
            personalFouls: h.personalFouls,
          );
        }
        updatedResults[f.id] = RegularSeasonGameResult(
          fixtureId: orig.fixtureId,
          seasonId: orig.seasonId,
          seasonYear: orig.seasonYear,
          homeTeamId: orig.homeTeamId,
          awayTeamId: orig.awayTeamId,
          gameSeed: orig.gameSeed,
          inputFingerprint: orig.inputFingerprint,
          simulationVersion: orig.simulationVersion,
          rulesVersion: orig.rulesVersion,
          eventSchemaVersion: orig.eventSchemaVersion,
          prngImplementationId: orig.prngImplementationId,
          fingerprintVersion: orig.fingerprintVersion,
          coreEngineVersion: orig.coreEngineVersion,
          leagueSchemaVersion: orig.leagueSchemaVersion,
          inputEvidence: orig.inputEvidence,
          periodsPlayed: orig.periodsPlayed,
          summary: SeasonGameSummary(
            homeScore: orig.summary.awayScore,
            awayScore: orig.summary.homeScore,
            winnerTeamId: winner,
            periodScoresHome: orig.summary.periodScoresAway,
            periodScoresAway: orig.summary.periodScoresHome,
            playerLines: swappedLines,
          ),
        );
      }
    }
    return base.copyWith(
      regularSeasonState: reg.copyWith(gameResults: updatedResults),
    );
  }

  final y2R5Ref = y2AtRound[5]!;
  final y2R10Ref = y2AtRound[10]!;
  final y2R20Ref = y2AtRound[20]!;
  final y2R40Ref = y2AtRound[40]!;

  final slumpR5 = withTeamRecord(y2R5Ref, 'team-1', 0, 5);
  final slumpR10 = withTeamRecord(y2R10Ref, 'team-1', 1, 9);
  final slumpR20 = withTeamRecord(y2R20Ref, 'team-1', 3, 17);
  final slumpR40 = withTeamRecord(y2R40Ref, 'team-1', 6, 34);
  final surgeR10 = withTeamRecord(y2R10Ref, 'team-26', 9, 1);
  final surgeR40 = withTeamRecord(y2R40Ref, 'team-26', 34, 6);

  final strategyBehavior = {
    'v1StaticStrategyPreserved': {
      'slumpR40Team1V1': TradeValuationService.strategyForTeam(
        slumpR40,
        const TeamId('team-1'),
      ).name,
      'surgeR40Team26V1': TradeValuationService.strategyForTeam(
        surgeR40,
        const TeamId('team-26'),
      ).name,
    },
    'contenderSustainedSlumpAdaptation': {
      'R0': TradeValuationService.strategyV2ForTeam(
        y2,
        const TeamId('team-1'),
      ).name,
      'R5_0_5': TradeValuationService.strategyV2ForTeam(
        slumpR5,
        const TeamId('team-1'),
      ).name,
      'R10_1_9': TradeValuationService.strategyV2ForTeam(
        slumpR10,
        const TeamId('team-1'),
      ).name,
      'R20_3_17': TradeValuationService.strategyV2ForTeam(
        slumpR20,
        const TeamId('team-1'),
      ).name,
      'R40_6_34': TradeValuationService.strategyV2ForTeam(
        slumpR40,
        const TeamId('team-1'),
      ).name,
    },
    'rebuildingSustainedSurgeAdaptation': {
      'R0': TradeValuationService.strategyV2ForTeam(
        y2,
        const TeamId('team-26'),
      ).name,
      'R10_9_1': TradeValuationService.strategyV2ForTeam(
        surgeR10,
        const TeamId('team-26'),
      ).name,
      'R40_34_6': TradeValuationService.strategyV2ForTeam(
        surgeR40,
        const TeamId('team-26'),
      ).name,
    },
  };

  // 5. Post-Balancing vs Pre-Balancing Benchmark Comparison (All 24 Scenarios + JEV Reconciliation)
  final preFile = File(
    '../../specs/alpha-02b-future-draft-assets/valuation-benchmark-engine-results.json',
  );
  final preJson =
      jsonDecode(preFile.readAsStringSync()) as Map<String, Object?>;
  final preById = <String, Map<String, Object?>>{
    for (final r in (preJson['results']! as List<Object?>))
      (r! as Map<String, Object?>)['caseId']! as String:
          r as Map<String, Object?>,
  };
  final jevFile = File(
    '../../specs/alpha-02b-future-draft-assets/t04b-independent-evaluation-results.json',
  );
  final jevJson =
      jsonDecode(jevFile.readAsStringSync()) as Map<String, Object?>;
  final jevById = <String, Map<String, Object?>>{
    for (final s in (jevJson['scenarios']! as List<Object?>))
      (s! as Map<String, Object?>)['caseId']! as String:
          s as Map<String, Object?>,
  };

  final postOutcomes = {
    for (final o in evaluateBenchmarkCases()) o.spec.caseId: o.engineResult,
  };

  final jevComparison = <Map<String, Object?>>[];
  var preAgree = 0;
  var postAgree = 0;
  for (final id in ['A1', 'A3', 'B3', 'C2', 'D3', 'E1', 'E4', 'F4']) {
    final preR = preById[id]!;
    final postR = postOutcomes[id]!;
    final jevR = jevById[id]!;
    final preF = preR['firstTeamEvaluation']! as Map<String, Object?>;
    final preS = preR['secondTeamEvaluation']! as Map<String, Object?>;
    final postF = postR['firstTeamEvaluation']! as Map<String, Object?>;
    final postS = postR['secondTeamEvaluation']! as Map<String, Object?>;
    final jevF =
        (jevR['firstTeamAcceptance']! as Map<String, Object?>)['verdict']!
            as String;
    final jevS =
        (jevR['secondTeamAcceptance']! as Map<String, Object?>)['verdict']!
            as String;

    bool matches(bool engAcc, String jevV) =>
        (engAcc && jevV == 'ACCEPT') || (!engAcc && jevV == 'REJECT');

    if (matches(preF['accepted']! as bool, jevF)) preAgree++;
    if (matches(preS['accepted']! as bool, jevS)) preAgree++;
    if (matches(postF['accepted']! as bool, jevF)) postAgree++;
    if (matches(postS['accepted']! as bool, jevS)) postAgree++;

    jevComparison.add({
      'caseId': id,
      'firstTeam': {
        'teamId': postF['teamId'],
        'jevVerdict': jevF,
        'preAccepted': preF['accepted'],
        'preScore': preF['finalScore'],
        'preStrategy': preF['strategy'],
        'preReason': preF['decisionReason'],
        'postAccepted': postF['accepted'],
        'postScore': postF['finalScore'],
        'postStrategy': postF['strategy'],
        'postDraft': postF['draftContribution'],
        'postReason': postF['decisionReason'],
      },
      'secondTeam': {
        'teamId': postS['teamId'],
        'jevVerdict': jevS,
        'preAccepted': preS['accepted'],
        'preScore': preS['finalScore'],
        'preStrategy': preS['strategy'],
        'preReason': preS['decisionReason'],
        'postAccepted': postS['accepted'],
        'postScore': postS['finalScore'],
        'postStrategy': postS['strategy'],
        'postDraft': postS['draftContribution'],
        'postReason': postS['decisionReason'],
      },
    });
  }

  final nonTargetedComparison = <Map<String, Object?>>[];
  for (final id in [
    'A2',
    'A4',
    'B1',
    'B2',
    'B4',
    'C1',
    'C3',
    'C4',
    'D1',
    'D2',
    'D4',
    'E2',
    'E3',
    'F1',
    'F2',
    'F3',
  ]) {
    final preR = preById[id]!;
    final postR = postOutcomes[id]!;
    if (postR['isStructurallyLegal'] == false) {
      nonTargetedComparison.add({
        'caseId': id,
        'isStructurallyLegal': false,
        'structuralRejection': postR['structuralRejection'],
      });
      continue;
    }
    final preF = preR['firstTeamEvaluation']! as Map<String, Object?>;
    final preS = preR['secondTeamEvaluation']! as Map<String, Object?>;
    final postF = postR['firstTeamEvaluation']! as Map<String, Object?>;
    final postS = postR['secondTeamEvaluation']! as Map<String, Object?>;
    nonTargetedComparison.add({
      'caseId': id,
      'isStructurallyLegal': true,
      'firstChanged': preF['accepted'] != postF['accepted'],
      'secondChanged': preS['accepted'] != postS['accepted'],
      'firstPre': '${preF['accepted']} (${preF['finalScore']})',
      'firstPost': '${postF['accepted']} (${postF['finalScore']})',
      'secondPre': '${preS['accepted']} (${preS['finalScore']})',
      'secondPost': '${postS['accepted']} (${postS['finalScore']})',
    });
  }

  // 6. Fresh Holdout 4-Situation x 4-Seed Package Cohort
  final holdoutPackages = <Map<String, Object?>>[];
  const userId = TeamId('team-1');
  for (final sit in FranchiseSituation.values) {
    final samples = <Map<String, Object?>>[];
    for (final s in freshHoldoutSeeds) {
      final career = sit == FranchiseSituation.playIn
          ? (playInCache[s] ??= buildBenchLeague(seed: s, userSituation: sit))
          : buildBenchLeague(seed: s, userSituation: sit);
      final uTeam = career.league.teams.firstWhere((t) => t.id == userId);
      final uP = uTeam.roster.standardPlayers[2];
      final uC = career.finances.contractForPlayer(uP.id)!.id;
      for (final opp in career.league.teams.where((t) => t.id != userId)) {
        final oppP = opp.roster.standardPlayers.firstWhere(
          (p) => p.position == uP.position,
          orElse: () => opp.roster.standardPlayers[2],
        );
        final oppC = career.finances.contractForPlayer(oppP.id)?.id;
        if (oppC == null) continue;
        final prop = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: userId,
          secondTeam: opp.id,
          fromFirst: [(playerId: uP.id, contractId: uC)],
          fromSecond: [(playerId: oppP.id, contractId: oppC)],
          futurePicksFromSecond: [
            (
              draftYear: career.currentYear + 1,
              round: 1,
              originalOwner: opp.id,
              expectedOwner: opp.id,
            ),
          ],
        );
        try {
          final cand = PlayerTradeService.buildCandidate(career, prop);
          final res = TradeValuationService.diagnoseV2(
            career,
            prop,
            cand,
            evaluatingTeamId: userId,
          );
          samples.add({
            'seed': s,
            'counterparty': opp.id.value,
            'strategy': res.breakdown.evaluatingStrategy.name,
            'basketball': res.breakdown.basketball,
            'draftPoints': res.breakdown.draftPoints,
            'score': res.breakdown.score,
            'accepted': res.breakdown.accepted,
            'reason': res.breakdown.reason.name,
          });
          break;
        } on PlayerTradeRejected {
          continue;
        }
      }
    }
    holdoutPackages.add({'situation': sit.name, 'samples': samples});
  }

  // 7. Near-Miss Elite Replacement & Low-OVR Boundary + Multi-Season Legal Exploit Sequence
  final baseY2 = cachedBaseYear2Season();
  final rebTeam = teamIdInRankRange(baseY2, 26, 30, exclude: {userId});
  final rebP0 = baseY2.league.teams
      .firstWhere((t) => t.id == rebTeam)
      .roster
      .standardPlayers[0];
  final rebC0 = baseY2.finances.contractForPlayer(rebP0.id)!.id;
  final uMatchP = baseY2.league.teams
      .firstWhere((t) => t.id == userId)
      .roster
      .standardPlayers
      .firstWhere(
        (p) => p.position == rebP0.position,
        orElse: () => baseY2.league.teams
            .firstWhere((t) => t.id == userId)
            .roster
            .standardPlayers[0],
      );
  final uMatchC = baseY2.finances.contractForPlayer(uMatchP.id)!.id;

  // Near-miss 1: Starter OVR 82 replaced by OVR 77 (passes matchElite: 77 >= 82 - 5) vs OVR 76 (blocked!).
  Map<String, Object?> evalReplacementGap(int incomingOvr) {
    final c = customizeBenchCareer(
      baseY2,
      ratings: {rebP0.id: 82, uMatchP.id: incomingOvr},
      ages: {rebP0.id: 27, uMatchP.id: 27},
      salaries: {
        rebC0: [2000, 2000],
        uMatchC: [2000, 2000],
      },
    );
    final prop = PlayerTradeProposal(
      careerId: c.id,
      seasonYear: c.currentYear,
      expectedTradeCount: c.tradeHistory.length,
      firstTeam: userId,
      secondTeam: rebTeam,
      fromFirst: [(playerId: uMatchP.id, contractId: uMatchC)],
      fromSecond: [(playerId: rebP0.id, contractId: rebC0)],
    );
    final cand = PlayerTradeService.buildCandidate(c, prop);
    final res = TradeValuationService.diagnoseV2(c, prop, cand);
    return {
      'outgoingOvr': 82,
      'incomingOvr': incomingOvr,
      'score': res.breakdown.score,
      'threshold': res.breakdown.threshold,
      'accepted': res.breakdown.accepted,
      'reason': res.breakdown.reason.name,
    };
  }

  // Post-balancing low-OVR player vs pick sweep (OVR <= 70 deferral sensitivity).
  final userLowBench = baseY2.league.teams
      .firstWhere((t) => t.id == userId)
      .roster
      .standardPlayers
      .lastWhere(
        (p) =>
            baseY2.finances.contractForPlayer(p.id)?.source ==
            ContractSource.legacy,
      );
  final userLowBenchC = baseY2.finances.contractForPlayer(userLowBench.id)!.id;
  final rebBench = baseY2.league.teams
      .firstWhere((t) => t.id == rebTeam)
      .roster
      .standardPlayers
      .lastWhere(
        (p) =>
            p.position == userLowBench.position &&
            baseY2.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy,
        orElse: () => baseY2.league.teams
            .firstWhere((t) => t.id == rebTeam)
            .roster
            .standardPlayers
            .lastWhere(
              (p) =>
                  baseY2.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
            ),
      );
  final rebBenchC = baseY2.finances.contractForPlayer(rebBench.id)!.id;

  Map<String, Object?> evalLowOvrVsPick(int userOvr) {
    final c = customizeBenchCareer(
      baseY2,
      ratings: {userLowBench.id: userOvr, rebBench.id: 70},
      ages: {userLowBench.id: 24, rebBench.id: 26},
      salaries: {
        userLowBenchC: [2000, 2000],
        rebBenchC: [2000, 2000],
      },
    );
    final prop = PlayerTradeProposal(
      careerId: c.id,
      seasonYear: c.currentYear,
      expectedTradeCount: c.tradeHistory.length,
      firstTeam: userId,
      secondTeam: rebTeam,
      fromFirst: [(playerId: userLowBench.id, contractId: userLowBenchC)],
      fromSecond: [(playerId: rebBench.id, contractId: rebBenchC)],
      futurePicksFromSecond: [
        (
          draftYear: c.currentYear + 1,
          round: 1,
          originalOwner: rebTeam,
          expectedOwner: rebTeam,
        ),
      ],
    );
    final cand = PlayerTradeService.buildCandidate(c, prop);
    final res = TradeValuationService.diagnoseV2(c, prop, cand);
    return {
      'firstTeamSentOvr': userOvr,
      'incomingBaselineOvr': 70,
      'rebuilderDraftCost': res.breakdown.draftPoints,
      'rebuilderScore': res.breakdown.score,
      'threshold': res.breakdown.threshold,
      'accepted': res.breakdown.accepted,
      'reason': res.breakdown.reason.name,
    };
  }

  final exploitProtections = {
    for (final id in ['B1', 'B2', 'E2', 'E4', 'F4'])
      id: {
        'firstTeamAccepted':
            (postOutcomes[id]!['firstTeamEvaluation']!
                as Map<String, Object?>)['accepted'],
        'firstTeamScore':
            (postOutcomes[id]!['firstTeamEvaluation']!
                as Map<String, Object?>)['finalScore'],
        'secondTeamAccepted':
            (postOutcomes[id]!['secondTeamEvaluation']!
                as Map<String, Object?>)['accepted'],
        'secondTeamScore':
            (postOutcomes[id]!['secondTeamEvaluation']!
                as Map<String, Object?>)['finalScore'],
        'secondTeamReason':
            (postOutcomes[id]!['secondTeamEvaluation']!
                as Map<String, Object?>)['decisionReason'],
      },
  };

  // Multi-season lawful pick acquisition -> rollover -> lawful retrade sequence:
  // Year 1 pre-free-agency openingOffseason (Year 1 draft done, future picks [2,3,4,5]):
  final msY1 = preFreeAgencyOffseason(
    seed: 20261028,
    situation: FranchiseSituation.contender,
  );
  final msContOpp = const TeamId('team-2');
  List<Player> sortedLegacy(GmCareer c, TeamId tid, {required bool desc}) {
    final list =
        c.league.teams
            .firstWhere((t) => t.id == tid)
            .roster
            .standardPlayers
            .where(
              (p) =>
                  c.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
            )
            .toList()
          ..sort(
            (a, b) => desc
                ? b.attributes.overallRating.compareTo(
                    a.attributes.overallRating,
                  )
                : a.attributes.overallRating.compareTo(
                    b.attributes.overallRating,
                  ),
          );
    return list;
  }

  PlayerTradeProposal? findAcceptedPickTrade({
    required GmCareer c,
    required TeamId oppId,
    required List<
      ({int draftYear, int round, TeamId originalOwner, TeamId expectedOwner})
    >
    fromFirstPicks,
    required List<
      ({int draftYear, int round, TeamId originalOwner, TeamId expectedOwner})
    >
    fromSecondPicks,
  }) {
    final uList = sortedLegacy(c, userId, desc: true);
    final oList = sortedLegacy(c, oppId, desc: false);
    for (final u in uList) {
      final uc = c.finances.contractForPlayer(u.id)!.id;
      for (final o in oList) {
        final oc = c.finances.contractForPlayer(o.id)!.id;
        final prop = PlayerTradeProposal(
          careerId: c.id,
          seasonYear: c.currentYear,
          expectedTradeCount: c.tradeHistory.length,
          firstTeam: userId,
          secondTeam: oppId,
          fromFirst: [(playerId: u.id, contractId: uc)],
          fromSecond: [(playerId: o.id, contractId: oc)],
          futurePicksFromFirst: fromFirstPicks,
          futurePicksFromSecond: fromSecondPicks,
        );
        try {
          final cand = PlayerTradeService.buildCandidate(c, prop);
          final diag = TradeValuationService.diagnoseV2(c, prop, cand);
          if (diag.valuation.accepted) return prop;
        } on PlayerTradeRejected {
          continue;
        }
      }
    }
    return null;
  }

  // Step 1 (Year 1): user acquires team-2 Year-3 R1 (and gives 1 future R2 + player package).
  final step1Prop = findAcceptedPickTrade(
    c: msY1,
    oppId: msContOpp,
    fromFirstPicks: [
      (
        draftYear: msY1.currentYear + 2,
        round: 2,
        originalOwner: userId,
        expectedOwner: userId,
      ),
    ],
    fromSecondPicks: [
      (
        draftYear: msY1.currentYear + 2,
        round: 1,
        originalOwner: msContOpp,
        expectedOwner: msContOpp,
      ),
    ],
  )!;
  final step1Cand = PlayerTradeService.buildCandidate(msY1, step1Prop);
  final step1Diag = TradeValuationService.diagnoseV2(
    msY1,
    step1Prop,
    step1Cand,
  );
  final afterStep1 = step1Cand;
  // Advance Year 1 through rollover into Year 2!
  final existingKeys = {
    for (final c in afterStep1.aiContractCheckpoints) c.key,
  };
  final y1RegDone = completeSeason(
    scheduledSeason(
      clearOffseason(
        afterStep1.copyWith(
          aiContractCheckpoints: [
            ...afterStep1.aiContractCheckpoints,
            for (final kind in AiContractCheckpointKind.values)
              if (!existingKeys.contains(
                '${afterStep1.currentYear}:${kind.jsonValue}',
              ))
                AiContractCheckpoint(
                  seasonYear: afterStep1.currentYear,
                  kind: kind,
                  disposition:
                      AiContractCheckpointDisposition.skippedByMigration,
                ),
          ],
        ),
      ),
    ),
  );
  final y2AfterRollover = const SeasonRolloverService()
      .prepareArchiveAndRollover(
        current: y1RegDone,
        applyPlayerDevelopment: false,
      )
      .rolloverResult
      .nextCareer;
  // Verify same-pick acquired Year-3 R1 (now owned by userId, originalOwner: team-2) can be lawfully traded to team-17 in Year 2!
  const thirdParty = TeamId('team-17');
  final step2Prop = findAcceptedPickTrade(
    c: y2AfterRollover,
    oppId: thirdParty,
    fromFirstPicks: [
      (draftYear: 3, round: 1, originalOwner: msContOpp, expectedOwner: userId),
    ],
    fromSecondPicks: const [],
  )!;
  final step2Cand = PlayerTradeService.buildCandidate(
    y2AfterRollover,
    step2Prop,
  );
  final step2Diag = TradeValuationService.diagnoseV2(
    y2AfterRollover,
    step2Prop,
    step2Cand,
  );
  final afterStep2 = step2Cand;
  final step2Pick = afterStep2.futureDraftPicks.pickFor(
    draftYear: 3,
    round: 1,
    originalOwnerTeamId: msContOpp,
  )!;

  return {
    'comparisonVersion': 'alpha-02b-t04b-03b-v1',
    'balancingRevision': TradeValuationService.candidateV2BalancingRevision,
    'rankSensitivity': rankComparison,
    'standingsVolatility': {
      'baseline5SeedsAfter': baseline5SeedsAfter,
      'freshHoldout4SeedsAfter': holdout4Seeds,
    },
    'projectionTimelineAudit': {
      'checkpoints': timelineSnapshots,
      'rosterSwap20OvrRankShift': {
        'year1Round0RankShift': '$y1RankBefore -> $y1RankAfter',
        'year2Round0RankShift': '$y2R0RankBefore -> $y2R0RankAfter',
      },
    },
    'adaptiveStrategyBehavior': strategyBehavior,
    'jevBenchmarkComparison': {
      'preBalancingAgreementOutOf16': preAgree,
      'postBalancingAgreementOutOf16': postAgree,
      'cases': jevComparison,
    },
    'nonTargetedBenchmarkComparison': nonTargetedComparison,
    'freshHoldoutPackageCohort': holdoutPackages,
    'safeguardsAndNearMissAudit': {
      'nearMiss_OVR77_passesGate': evalReplacementGap(77),
      'nearMiss_OVR76_blockedByGate': evalReplacementGap(76),
      'lowOvrDeferralSweep': [
        for (final ovr in [65, 68, 70, 72]) evalLowOvrVsPick(ovr),
      ],
      'exploitProtections': exploitProtections,
    },
    'multiSeasonLegalSequenceAudit': {
      'step1Year1CounterpartyAccepted': step1Diag.valuation.accepted,
      'step1Year1CounterpartyScore': step1Diag.valuation.score,
      'step1Year1CounterpartyReason': step1Diag.valuation.reason.name,
      'step2Year2CounterpartyAccepted': step2Diag.valuation.accepted,
      'step2Year2CounterpartyScore': step2Diag.valuation.score,
      'step2PickOriginalOwnerAfterRetrade': step2Pick.originalOwnerTeamId.value,
      'step2PickCurrentOwnerAfterRetrade': step2Pick.currentOwnerTeamId.value,
    },
  };
}
