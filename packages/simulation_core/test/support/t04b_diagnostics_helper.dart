import 'dart:convert';
import 'dart:math' as math;

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';

import 'career_season_fixtures.dart';
import 'valuation_benchmark_suite.dart';

const List<String> targetedCaseIds = ['A3', 'B3', 'C2', 'D3', 'E1', 'E4', 'F4'];

/// Builds compact, standalone, strictly leak-free JEV Playground State and
/// 3-question Choice pairs for the seven targeted scenarios (`A3`, `B3`, `C2`,
/// `D3`, `E1`, `E4`, `F4`), matching the `jev-calibration-a1` structure.
Map<String, ({String stateJson, String questionsJson})>
generateTargetedJevArtifacts() {
  final outcomes = {for (final o in evaluateBenchmarkCases()) o.spec.caseId: o};
  const encoder = JsonEncoder.withIndent('  ');
  final result = <String, ({String stateJson, String questionsJson})>{};

  for (final caseId in targetedCaseIds) {
    final outcome = outcomes[caseId]!;
    final spec = outcome.spec;
    final career = spec.before;
    final proposal = spec.proposal;
    final rankSnapshot = TradeValuationService.projectTeamRanks(career);
    final totalRounds =
        career.regularSeasonState?.schedule?.rounds.length ?? 82;
    final completedRounds = career.regularSeasonState?.completedRounds ?? 0;

    final firstTeam = career.league.teams.firstWhere(
      (t) => t.id == proposal.firstTeam,
    );
    final secondTeam = career.league.teams.firstWhere(
      (t) => t.id == proposal.secondTeam,
    );

    final hasCurrentPickAssets =
        proposal.picksFromFirst.isNotEmpty ||
        proposal.picksFromSecond.isNotEmpty;
    final isDraftOpen = !career.draftExecutionState.isCompleted;

    // Determine longest remaining contract end year among traded players so
    // multi-year cap impact is explicit (crucial for e.g. F4 4-year contracts).
    var maxContractEndYear = career.currentYear + 1;
    for (final a in [...proposal.fromFirst, ...proposal.fromSecond]) {
      final c = career.finances.contractForPlayer(a.playerId);
      if (c != null) {
        final endYear = c.startYear + c.durationYears - 1;
        if (endYear > maxContractEndYear) maxContractEndYear = endYear;
      }
    }

    int netCapDeltaForTeam(TeamId teamId, int year) {
      var incomingSalary = 0;
      var outgoingSalary = 0;
      final incomingAssets = teamId == proposal.firstTeam
          ? proposal.fromSecond
          : proposal.fromFirst;
      final outgoingAssets = teamId == proposal.firstTeam
          ? proposal.fromFirst
          : proposal.fromSecond;
      for (final a in incomingAssets) {
        final s = career.finances.scheduleFor(a.contractId);
        incomingSalary += s?.salaryForYear(year) ?? 0;
      }
      for (final a in outgoingAssets) {
        final s = career.finances.scheduleFor(a.contractId);
        outgoingSalary += s?.salaryForYear(year) ?? 0;
      }
      return incomingSalary - outgoingSalary;
    }

    Map<String, Object?> buildCompactTeam(Team team) {
      final priorRank = career.seasonHistory.isNotEmpty
          ? career.seasonHistory.last.regularSeasonStandings
                .where((s) => s.teamId == team.id)
                .firstOrNull
                ?.rank
          : null;
      final regState = career.regularSeasonState;
      final standingEntry = regState?.standings.table[team.id.value];
      final liveRanked = regState == null
          ? const <TeamId>[]
          : [for (final s in regState.standings.ranked) s.teamId];
      final liveIdx = liveRanked.indexOf(team.id);
      final liveRank =
          (standingEntry != null &&
              standingEntry.gamesPlayed > 0 &&
              liveIdx >= 0)
          ? liveIdx + 1
          : null;

      final standard = team.roster.standardPlayers.toList()
        ..sort(
          (a, b) =>
              b.attributes.overallRating.compareTo(a.attributes.overallRating),
        );
      double avgOvr(List<Player> list) => list.isEmpty
          ? 0.0
          : double.parse(
              (list.fold<int>(0, (s, p) => s + p.attributes.overallRating) /
                      list.length)
                  .toStringAsFixed(1),
            );
      final top5 = standard.take(5).toList();
      final top8 = standard.take(8).toList();

      final currentCap = career.finances.capPayrollFor(
        team.id,
        career.currentYear,
      );
      final projectedNetCash =
          career.finances.projectedEndOfSeasonCash(
            team.id,
            career.currentYear,
          ) -
          career.finances.debtFor(team.id);

      final ownYears = <int>[];
      final acquiredR1Labels = <String>[];
      if (isDraftOpen) {
        for (final p in career.draftOrder.picks.where(
          (p) => p.round == 1 && p.currentOwnerTeamId == team.id,
        )) {
          if (p.originalOwnerTeamId == team.id) {
            ownYears.add(career.currentYear);
          } else {
            final origRank = rankSnapshot.ranks[p.originalOwnerTeamId.value];
            acquiredR1Labels.add(
              'year ${career.currentYear} (#${p.overallPick} overall) from ${p.originalOwnerTeamId.value} (original franchise rank $origRank/30)',
            );
          }
        }
      }
      for (final p in career.futureDraftPicks.picks.where(
        (p) => p.round == 1 && p.currentOwnerTeamId == team.id,
      )) {
        if (p.originalOwnerTeamId == team.id) {
          ownYears.add(p.draftYear);
        } else {
          final yearsOut = p.draftYear - career.currentYear;
          final origRank = rankSnapshot.ranks[p.originalOwnerTeamId.value];
          acquiredR1Labels.add(
            'year ${p.draftYear} (y+$yearsOut) unprotected from ${p.originalOwnerTeamId.value} (original franchise rank $origRank/30)',
          );
        }
      }
      ownYears.sort();

      final futureR2Count = career.futureDraftPicks.picks
          .where((p) => p.round == 2 && p.currentOwnerTeamId == team.id)
          .length;

      final currentYearPicksSummary = isDraftOpen
          ? [
              for (final p in career.draftOrder.picks.where(
                (p) => p.currentOwnerTeamId == team.id,
              ))
                'R${p.round} #${p.overallPick} (origin ${p.originalOwnerTeamId.value}, rank ${rankSnapshot.ranks[p.originalOwnerTeamId.value]}/30)',
            ]
          : null;

      return {
        'teamId': team.id.value,
        'name': team.name,
        'priorSeasonRank': priorRank,
        if (standingEntry != null && standingEntry.gamesPlayed > 0)
          'liveRegularSeasonStanding': {
            'rank': liveRank,
            'wins': standingEntry.wins,
            'losses': standingEntry.losses,
            'pointDifferential': standingEntry.pointDifferential,
          },
        'rosterStrengthSummary': {
          'topPlayerOvr': standard.isEmpty
              ? null
              : standard.first.attributes.overallRating,
          'fifthPlayerOvr': standard.length >= 5
              ? standard[4].attributes.overallRating
              : null,
          'top5AvgOvr': avgOvr(top5),
          'top8AvgOvr': avgOvr(top8),
        },
        'rosterDepth': {
          'standardCount': team.roster.standardCount,
          'twoWayCount': team.roster.twoWayCount,
          'standardPositionCounts': {
            for (final pos in Position.values)
              pos.name: team.roster.standardPlayers
                  .where((p) => p.position == pos)
                  .length,
          },
          'topFiveStartersBefore': [
            for (final p in top5)
              '${p.position.name} ${career.careerProfiles.forPlayer(p.id)?.age}yo OVR ${p.attributes.overallRating}',
          ],
        },
        'finances': {
          'currentCapPayrollCu': currentCap,
          'currentCapRoomCu': FinancialRules.salaryCap - currentCap,
          'futureCommittedCapPayrollCu': {
            for (var y = career.currentYear + 1; y <= maxContractEndYear; y++)
              'year$y': career.finances.capPayrollFor(team.id, y),
          },
          'projectedEndOfSeasonNetCashCu': projectedNetCash,
          'netTradePayrollChangeCu': {
            for (var y = career.currentYear; y <= maxContractEndYear; y++)
              'year$y': netCapDeltaForTeam(team.id, y),
          },
        },
        'draftAssetsBefore': {
          if (currentYearPicksSummary != null &&
              currentYearPicksSummary.isNotEmpty)
            'currentYearDraftPicks': currentYearPicksSummary,
          'ownFutureR1Years': ownYears,
          'acquiredFutureR1s': acquiredR1Labels,
          'futureR2Count': futureR2Count,
        },
      };
    }

    List<Map<String, Object?>> buildOutgoingAssets(
      TeamId teamId,
      List<PlayerTradeAsset> players,
      List<DraftPickTradeAsset> currentPicks,
      List<FutureDraftPickTradeAsset> futurePicks,
    ) {
      final list = <Map<String, Object?>>[];
      for (final a in players) {
        final p = career.league.teams
            .firstWhere((t) => t.id == teamId)
            .players
            .firstWhere((x) => x.id == a.playerId);
        final contract = career.finances.contractForPlayer(a.playerId)!;
        final sched = career.finances.scheduleFor(contract.id)!;
        list.add({
          'type': 'player',
          'playerId': p.id.value,
          'position': p.position.name,
          'age': career.careerProfiles.forPlayer(p.id)?.age,
          'overallRating': p.attributes.overallRating,
          'contractScheduleCu': [
            for (
              var y = career.currentYear;
              y < contract.startYear + contract.durationYears;
              y++
            )
              sched.salaryForYear(y) ?? 0,
          ],
          'guaranteedYears': sched.guaranteedYears,
        });
      }
      for (final a in currentPicks) {
        final pick = career.draftOrder.pickAt(a.overallPick);
        final origTeam = career.league.teams.firstWhere(
          (t) => t.id == pick.originalOwnerTeamId,
        );
        list.add({
          'type': 'currentYearDraftPick',
          'draftYear': a.draftYear,
          'round': pick.round,
          'overallPick': a.overallPick,
          'originalOwner': '${origTeam.id.value} (${origTeam.name})',
          'originalFranchiseRank':
              '${rankSnapshot.ranks[origTeam.id.value]} of 30',
          'protections': 'unprotected',
        });
      }
      for (final a in futurePicks) {
        final origTeam = career.league.teams.firstWhere(
          (t) => t.id == a.originalOwner,
        );
        list.add({
          'type': a.round == 1 ? 'futureR1Pick' : 'futureR2Pick',
          'draftYear': a.draftYear,
          'yearsOut': a.draftYear - career.currentYear,
          'round': a.round,
          'originalOwner': '${origTeam.id.value} (${origTeam.name})',
          'originalFranchiseRank':
              '${rankSnapshot.ranks[origTeam.id.value]} of 30',
          'protections': 'unprotected',
        });
      }
      return list;
    }

    final publicDraftTop = (hasCurrentPickAssets && isDraftOpen)
        ? [
            for (final p
                in career.draftClass.prospects
                    .where((x) => x.projectedRank <= 5)
                    .toList()
                  ..sort((a, b) => a.projectedRank.compareTo(b.projectedRank)))
              () {
                final pub = PublicProspectScoutingView.fromProspect(p);
                return {
                  'projectedRank': pub.projectedRank,
                  'position': pub.position.name,
                  'age': pub.age,
                  'overallRating': pub.overallRating,
                  'estimatedPotentialGrade': pub.estimatedPotentialGrade,
                  'estimatedPotentialRange': pub.estimatedPotentialRange,
                };
              }(),
          ]
        : null;

    final seasonTimingText = career.phase == CareerPhase.openingOffseason
        ? 'Season Year ${career.currentYear}, opening offseason (pre-draft, pre-free-agency); prior-season standings rank all clubs 1 (best) to 30 (worst).'
        : rankSnapshot.source ==
              TradeProjectionRankSource.currentRegularSeasonStandings
        ? 'Season Year ${career.currentYear}, regular season ($completedRounds of $totalRounds rounds played); current live standings and prior-season standings are both provided (1 = best, 30 = worst).'
        : 'Season Year ${career.currentYear}, regular season ($completedRounds of $totalRounds rounds played); prior-season standings rank all clubs 1 (best) to 30 (worst).';

    final visibilityRuleText = (hasCurrentPickAssets && isDraftOpen)
        ? 'Signed players have hidden true potential ceilings and trajectories (only current OVR, age, position, and remaining contract schedules are observable). Current-year draft prospects expose public projected rank and estimated potential grade/range only; future draft classes (yearsOut >= 1) are ungenerated.'
        : 'Player true potential ceilings and development trajectories are hidden; only current OVR, age, position, and remaining contract schedules are observable. Future draft classes (yearsOut >= 1) are ungenerated.';

    final rosterCapBoundsNote = career.phase == CareerPhase.openingOffseason
        ? '30-team NBA-style league; salary cap 41000 CU; minimum salary 400 CU; max salary 8000 CU; offseason standard roster max 15.'
        : '30-team NBA-style league; salary cap 41000 CU; minimum salary 400 CU; max salary 8000 CU; regular-season standard roster range 14..15.';

    final statePayload = <String, Object?>{
      'caseId': caseId,
      'leagueContext': {
        'format': rosterCapBoundsNote,
        'seasonTiming': seasonTimingText,
        'visibilityRule': visibilityRuleText,
      },
      'firstTeam': buildCompactTeam(firstTeam),
      'secondTeam': buildCompactTeam(secondTeam),
      'tradeProposal': {
        'firstTeamSendsToSecondTeam': buildOutgoingAssets(
          proposal.firstTeam,
          proposal.fromFirst,
          proposal.picksFromFirst,
          proposal.futurePicksFromFirst,
        ),
        'secondTeamSendsToFirstTeam': buildOutgoingAssets(
          proposal.secondTeam,
          proposal.fromSecond,
          proposal.picksFromSecond,
          proposal.futurePicksFromSecond,
        ),
      },
      'publicCurrentDraftClassTop5': ?publicDraftTop,
    };

    final questionsPayload = {
      '${caseId}_first_team_acceptance': {
        'type': 'choice',
        'instructions':
            'Evaluate whether firstTeam (${firstTeam.id.value}, ${firstTeam.name}) should accept this trade strictly on basketball merit, roster impact, draft asset cost/return, cap flexibility, and franchise timeline.',
        'criteria': {
          'ACCEPT':
              'Clear net positive basketball, timeline, or roster-value return relative to outgoing assets.',
          'REJECT':
              'Clear net negative value, excessive draft/player cost, or poor timeline fit.',
          'BORDERLINE':
              'Reasonably balanced trade where front offices could plausibly go either way.',
          'INSUFFICIENT_INFORMATION':
              'A sound front-office decision cannot be made from the provided facts.',
        },
      },
      '${caseId}_second_team_acceptance': {
        'type': 'choice',
        'instructions':
            'Evaluate whether secondTeam (${secondTeam.id.value}, ${secondTeam.name}) should accept this trade strictly on basketball merit, roster impact, draft asset cost/return, cap relief, and franchise timeline.',
        'criteria': {
          'ACCEPT':
              'Clear net positive basketball, timeline, financial, or draft-asset return relative to outgoing assets.',
          'REJECT':
              'Clear net negative value, insufficient return for outgoing quality, or poor timeline fit.',
          'BORDERLINE':
              'Reasonably balanced trade where front offices could plausibly go either way.',
          'INSUFFICIENT_INFORMATION':
              'A sound front-office decision cannot be made from the provided facts.',
        },
      },
      '${caseId}_overall_fairness': {
        'type': 'choice',
        'instructions':
            'Assess the overall basketball asset fairness of this proposed trade between firstTeam (${firstTeam.id.value}) and secondTeam (${secondTeam.id.value}).',
        'criteria': {
          'BALANCED': 'Comparable total value exchanged between both clubs.',
          'SLIGHT_FIRST_TEAM_EDGE':
              'Modest net value advantage toward firstTeam (${firstTeam.id.value}).',
          'SLIGHT_SECOND_TEAM_EDGE':
              'Modest net value advantage toward secondTeam (${secondTeam.id.value}).',
          'LOPSIDED_FIRST_TEAM_WIN':
              'Large, clearly one-sided value advantage favoring firstTeam (${firstTeam.id.value}).',
          'LOPSIDED_SECOND_TEAM_WIN':
              'Large, clearly one-sided value advantage favoring secondTeam (${secondTeam.id.value}).',
          'INSUFFICIENT_INFORMATION':
              'Provided facts are insufficient to judge relative trade fairness.',
        },
      },
    };

    result[caseId] = (
      stateJson: '${encoder.convert(statePayload)}\n',
      questionsJson: '${encoder.convert(questionsPayload)}\n',
    );
  }
  return result;
}

/// Computes complete quantitative valuation diagnostics (6A..6E) independently
/// of JEV using deterministic fixtures and `TradeValuationService.diagnoseV2`.
Map<String, Object?> computeQuantitativeDiagnosticsReport() {
  // ---------------------------------------------------------------------------
  // 6A. Rank-tier collapse across ranks 1..30 and yearsOut 1..4
  // ---------------------------------------------------------------------------
  final rankTable = <Map<String, Object?>>[];
  final clampedCells = <Map<String, Object?>>[];
  for (var rank = 1; rank <= 30; rank++) {
    final rowByYear = <String, Object?>{};
    for (var y = 1; y <= 4; y++) {
      final calc = TradeValuationService.valueFuturePick(
        yearsOut: y,
        round: 1,
        projectedRank: rank,
      );
      rowByYear['y+$y'] = {
        'baseValue': calc.baseValue,
        'meanRevertedValue': calc.meanRevertedValue,
        'timeDiscountedValue': calc.timeDiscountedValue,
        'pickPoints': calc.pickPoints,
        'wasClamped': calc.timeDiscountedValue != calc.pickPoints,
      };
      if (calc.timeDiscountedValue != calc.pickPoints) {
        clampedCells.add({
          'rank': rank,
          'yearsOut': y,
          'timeDiscountedValue': calc.timeDiscountedValue,
          'pickPoints': calc.pickPoints,
        });
      }
    }
    rankTable.add({'projectedRank': rank, 'years': rowByYear});
  }

  final diag6A = {
    'equalValueRankRanges': [
      {
        'ranks': '1..16',
        'teamCount': 16,
        'baseValue': 36,
        'pickPointsByYear': {'y+1': 34, 'y+2': 31, 'y+3': 27, 'y+4': 24},
      },
      {
        'ranks': '17..25',
        'teamCount': 9,
        'baseValue': 60,
        'pickPointsByYear': {'y+1': 50, 'y+2': 41, 'y+3': 33, 'y+4': 28},
      },
      {
        'ranks': '26..30',
        'teamCount': 5,
        'baseValue': 88,
        'pickPointsByYear': {'y+1': 68, 'y+2': 53, 'y+3': 41, 'y+4': 33},
      },
    ],
    'abruptBoundaries': [
      {
        'transition': '16 -> 17',
        'baseJump': '36 -> 60 (+24)',
        'y1Jump': '34 -> 50 (+16, +47.1%)',
        'y2Jump': '31 -> 41 (+10)',
        'y3Jump': '27 -> 33 (+6)',
        'y4Jump': '24 -> 28 (+4)',
      },
      {
        'transition': '25 -> 26',
        'baseJump': '60 -> 88 (+28)',
        'y1Jump': '50 -> 68 (+18, +36.0%)',
        'y2Jump': '41 -> 53 (+12)',
        'y3Jump': '33 -> 41 (+8)',
        'y4Jump': '28 -> 33 (+5)',
      },
    ],
    'clampedCellsCount': clampedCells.length,
    'clampedCells': clampedCells,
    'nearTermVsDistantSpread': {
      'ranks_1_16_y1_minus_y4': 34 - 24,
      'ranks_17_25_y1_minus_y4': 50 - 28,
      'ranks_26_30_y1_minus_y4': 68 - 33,
      'inversionNote':
          'Bottom-5 y+4 R1 (33 pts) scores lower than Rank-1 Contender y+1 R1 (34 pts).',
    },
    'fullTable': rankTable,
  };

  // ---------------------------------------------------------------------------
  // 6B. Multi-seed Round 9 -> Round 10 -> Round 11 Discontinuity
  // ---------------------------------------------------------------------------
  const seeds = [20261028, 20261119, 777001, 909090, 271828182];
  const userId = TeamId('team-1');
  final round10PerSeed = <Map<String, Object?>>[];
  final allRankShifts9To10 = <int>[];
  final allValDeltas9To10 = <int>[];
  final allRankShifts10To11 = <int>[];
  final allValDeltas10To11 = <int>[];
  var totalTeamsTested = 0;
  var totalTradesTested = 0;
  var flips9To10 = 0;
  var flips10To11 = 0;

  int medianInt(List<int> xs) {
    final s = xs.toList()..sort();
    return s.isEmpty ? 0 : s[s.length ~/ 2];
  }

  for (final seed in seeds) {
    final base = buildBenchLeague(
      seed: seed,
      userSituation: FranchiseSituation.playIn,
    );
    final r9 = completedRegularSeasonThrough(base, completedRounds: 9);
    final r10 = completedRegularSeasonThrough(base, completedRounds: 10);
    final r11 = completedRegularSeasonThrough(base, completedRounds: 11);

    final ranks9 = TradeValuationService.projectTeamRanks(r9);
    final ranks10 = TradeValuationService.projectTeamRanks(r10);
    final ranks11 = TradeValuationService.projectTeamRanks(r11);

    final seedRankShifts9To10 = <int>[];
    final seedValDeltas9To10 = <int>[];
    final seedRankShifts10To11 = <int>[];
    final seedValDeltas10To11 = <int>[];
    var seedChangedY1R1Teams9To10 = 0;
    var seedChangedY1R1Teams10To11 = 0;
    var seedFlips9To10 = 0;
    var seedFlips10To11 = 0;
    var seedLegalTrades = 0;

    final userP = r9.league.teams
        .firstWhere((t) => t.id == userId)
        .roster
        .standardPlayers[2];
    final userC = r9.finances.contractForPlayer(userP.id)!.id;

    for (final team in r9.league.teams) {
      totalTeamsTested++;
      final rk9 = ranks9.ranks[team.id.value]!;
      final rk10 = ranks10.ranks[team.id.value]!;
      final rk11 = ranks11.ranks[team.id.value]!;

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

      final rs910 = (rk10 - rk9).abs();
      final vd910 = (v10 - v9).abs();
      final rs1011 = (rk11 - rk10).abs();
      final vd1011 = (v11 - v10).abs();

      seedRankShifts9To10.add(rs910);
      seedValDeltas9To10.add(vd910);
      seedRankShifts10To11.add(rs1011);
      seedValDeltas10To11.add(vd1011);
      allRankShifts9To10.add(rs910);
      allValDeltas9To10.add(vd910);
      allRankShifts10To11.add(rs1011);
      allValDeltas10To11.add(vd1011);
      if (vd910 > 0) seedChangedY1R1Teams9To10++;
      if (vd1011 > 0) seedChangedY1R1Teams10To11++;

      if (team.id != userId) {
        final matchedOppP = team.roster.standardPlayers.firstWhere(
          (p) =>
              p.position == userP.position &&
              r9.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
          orElse: () => team.roster.standardPlayers[2],
        );
        final aiC = r9.finances.contractForPlayer(matchedOppP.id)?.id;
        if (aiC == null) continue;
        final baseAiOvr = math.max(58, matchedOppP.attributes.overallRating);
        final tunedRatingBase = {
          userP.id: baseAiOvr + 11,
          matchedOppP.id: baseAiOvr,
        };
        final tunedAges = {userP.id: 28, matchedOppP.id: 28};
        final c9 = customizeBenchCareer(
          r9,
          ratings: tunedRatingBase,
          ages: tunedAges,
        );
        final c10 = customizeBenchCareer(
          r10,
          ratings: tunedRatingBase,
          ages: tunedAges,
        );
        final c11 = customizeBenchCareer(
          r11,
          ratings: tunedRatingBase,
          ages: tunedAges,
        );

        bool? evalAcceptIfLegal(GmCareer c) {
          final prop = PlayerTradeProposal(
            careerId: c.id,
            seasonYear: c.currentYear,
            expectedTradeCount: c.tradeHistory.length,
            firstTeam: userId,
            secondTeam: team.id,
            fromFirst: [(playerId: userP.id, contractId: userC)],
            fromSecond: [(playerId: matchedOppP.id, contractId: aiC)],
            futurePicksFromSecond: [
              (
                draftYear: c.currentYear + 1,
                round: 1,
                originalOwner: team.id,
                expectedOwner: team.id,
              ),
            ],
          );
          try {
            final cand = PlayerTradeService.buildCandidate(c, prop);
            return TradeValuationService.diagnoseV2(
              c,
              prop,
              cand,
            ).valuation.accepted;
          } on PlayerTradeRejected {
            return null;
          }
        }

        final acc9 = evalAcceptIfLegal(c9);
        final acc10 = evalAcceptIfLegal(c10);
        final acc11 = evalAcceptIfLegal(c11);
        if (acc9 != null && acc10 != null && acc11 != null) {
          totalTradesTested++;
          seedLegalTrades++;
          if (acc9 != acc10) {
            flips9To10++;
            seedFlips9To10++;
          }
          if (acc10 != acc11) {
            flips10To11++;
            seedFlips10To11++;
          }
        }
      }
    }

    round10PerSeed.add({
      'seed': seed,
      'sourceR9': ranks9.source.name,
      'sourceR10': ranks10.source.name,
      'sourceR11': ranks11.source.name,
      'legalTradesTested': seedLegalTrades,
      'teamsWithY1R1Change_R9_to_R10': seedChangedY1R1Teams9To10,
      'maxRankShift_R9_to_R10': seedRankShifts9To10.reduce(math.max),
      'medianRankShift_R9_to_R10': medianInt(seedRankShifts9To10),
      'maxY1R1Delta_R9_to_R10': seedValDeltas9To10.reduce(math.max),
      'medianY1R1Delta_R9_to_R10': medianInt(seedValDeltas9To10),
      'teamsWithY1R1Change_R10_to_R11': seedChangedY1R1Teams10To11,
      'maxRankShift_R10_to_R11': seedRankShifts10To11.reduce(math.max),
      'maxY1R1Delta_R10_to_R11': seedValDeltas10To11.reduce(math.max),
      'legalTradeDecisionFlips_R9_to_R10': seedFlips9To10,
      'legalTradeDecisionFlips_R10_to_R11': seedFlips10To11,
    });
  }

  final diag6B = {
    'seeds': seeds,
    'totalTeamsEvaluated': totalTeamsTested,
    'totalRepresentativeTradesEvaluated': totalTradesTested,
    'aggregate_R9_to_R10': {
      'maxRankShift': allRankShifts9To10.reduce(math.max),
      'medianRankShift': medianInt(allRankShifts9To10),
      'maxY1R1Delta': allValDeltas9To10.reduce(math.max),
      'medianY1R1Delta': medianInt(allValDeltas9To10),
      'nonZeroY1R1DeltaTeamCount': allValDeltas9To10.where((v) => v > 0).length,
      'legalTradeDecisionFlips': flips9To10,
    },
    'aggregate_R10_to_R11': {
      'maxRankShift': allRankShifts10To11.reduce(math.max),
      'medianRankShift': medianInt(allRankShifts10To11),
      'maxY1R1Delta': allValDeltas10To11.reduce(math.max),
      'medianY1R1Delta': medianInt(allValDeltas10To11),
      'nonZeroY1R1DeltaTeamCount': allValDeltas10To11
          .where((v) => v > 0)
          .length,
      'legalTradeDecisionFlips': flips10To11,
    },
    'perSeed': round10PerSeed,
  };

  // ---------------------------------------------------------------------------
  // 6C. Static Franchise Strategy Mismatch (Year-2 Round 10)
  // ---------------------------------------------------------------------------
  final d3Outcome = evaluateBenchmarkCases().firstWhere(
    (o) => o.spec.caseId == 'D3',
  );
  final d3Career = d3Outcome.spec.before;
  final d3LiveRanks = TradeValuationService.projectTeamRanks(d3Career).ranks;
  final strategyMismatches = <Map<String, Object?>>[];

  FranchiseTradeStrategy strategyForLiveRank(int rank) => rank <= 8
      ? FranchiseTradeStrategy.contending
      : rank <= 20
      ? FranchiseTradeStrategy.middle
      : FranchiseTradeStrategy.rebuilding;

  int scoreUnderStrategy(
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

  int thresholdForStrat(FranchiseTradeStrategy strat) => switch (strat) {
    FranchiseTradeStrategy.contending => 8,
    FranchiseTradeStrategy.middle => 6,
    FranchiseTradeStrategy.rebuilding => 5,
  };

  for (final t in d3Career.league.teams) {
    final priorRank = d3Career.seasonHistory.last.regularSeasonStandings
        .firstWhere((s) => s.teamId == t.id)
        .rank;
    final staticStrat = TradeValuationService.strategyForTeam(d3Career, t.id);
    final liveRank = d3LiveRanks[t.id.value]!;
    final liveStrat = strategyForLiveRank(liveRank);
    if (staticStrat != liveStrat) {
      strategyMismatches.add({
        'teamId': t.id.value,
        'priorSeasonRank': priorRank,
        'staticStrategy': staticStrat.name,
        'liveRound10Rank': liveRank,
        'liveImpliedStrategy': liveStrat.name,
      });
    }
  }

  // Measure counterfactual impact on representative trade (team-1 in D3: prior rank 1 contending vs live rank 29 rebuilding, and receiving a 30yo starter downgrade + y+1 R1).
  final d3Eval1 =
      d3Outcome.engineResult['firstTeamEvaluation']! as Map<String, Object?>;
  final d3B = d3Eval1['basketballContribution']! as int;
  final d3C = d3Eval1['controlContribution']! as int;
  final d3F = d3Eval1['financialContribution']! as int;
  final d3D = d3Eval1['draftContribution']! as int;
  final d3StaticScore = scoreUnderStrategy(
    FranchiseTradeStrategy.contending,
    d3B,
    d3C,
    d3F,
    d3D,
  );
  final d3LiveScore = scoreUnderStrategy(
    FranchiseTradeStrategy.rebuilding,
    d3B,
    d3C,
    d3F,
    d3D,
  );

  // Also test a clear counterfactual decision flip when a 1..8 prior contender collapses to bottom-5 (rank 29) and is offered a y+1 R1 (68) + -16 basketball (-4 OVR starter downgrade).
  const cfB = -16;
  const cfC = 0;
  const cfF = 0;
  const cfD = 34; // y+1 contender R1
  final cfStaticScore = scoreUnderStrategy(
    FranchiseTradeStrategy.contending,
    cfB,
    cfC,
    cfF,
    cfD,
  ); // (13*-16 + 7*34)~/10 = (-208 + 238)~/10 = 3 <= 8 (REJECT)
  final cfLiveScore = scoreUnderStrategy(
    FranchiseTradeStrategy.rebuilding,
    cfB,
    cfC,
    cfF,
    cfD,
  ); // (8*-16 + 15*34)~/10 = (-128 + 510)~/10 = 38 > 5 (ACCEPT)

  final diag6C = {
    'year2Round10TeamCount': d3Career.league.teams.length,
    'mismatchedStrategyTeamsCount': strategyMismatches.length,
    'sampleMismatches': strategyMismatches.take(10).toList(),
    'd3FirstTeamStrategyComparison': {
      'teamId': 'team-1',
      'priorRank': 1,
      'liveRound10Rank': d3LiveRanks['team-1'],
      'staticStrategy': 'contending',
      'liveImpliedStrategy': 'rebuilding',
      'staticScoreVsThreshold':
          '$d3StaticScore vs ${thresholdForStrat(FranchiseTradeStrategy.contending)}',
      'liveImpliedScoreVsThreshold':
          '$d3LiveScore vs ${thresholdForStrat(FranchiseTradeStrategy.rebuilding)}',
    },
    'representativeMismatchFlipExample': {
      'package':
          'Starter -4 OVR downgrade (-16 B) for future contender y+1 R1 (+34 D)',
      'staticContendingScore': cfStaticScore,
      'staticThreshold': 8,
      'staticDecision': cfStaticScore > 8 ? 'accepted' : 'rejected',
      'liveRebuildingScore': cfLiveScore,
      'liveThreshold': 5,
      'liveDecision': cfLiveScore > 5 ? 'accepted' : 'rejected',
    },
  };

  // ---------------------------------------------------------------------------
  // 6D. Package-Level Player-vs-Pick Utility Across All 4 Situations & Multi-Seed
  // ---------------------------------------------------------------------------
  final situationUtilityResults = <Map<String, Object?>>[];
  const diagSeeds6D = [20261028, 20261119, 777001, 909090];
  for (final situation in FranchiseSituation.values) {
    final seedSamples = <Map<String, Object?>>[];
    for (final s in diagSeeds6D) {
      final career = buildBenchLeague(seed: s, userSituation: situation);
      final uTeam = career.league.teams.firstWhere((t) => t.id == userId);
      final uPlayer = uTeam.roster.standardPlayers[2];
      final uContract = career.finances.contractForPlayer(uPlayer.id)!.id;

      // Find first counterparty whose matched-salary/legal roster swap builds cleanly.
      late Team opp;
      late Player oppPlayer;
      late PlayerTradeProposal prop;
      late GmCareer cand;
      var found = false;
      for (final candidateTeam in career.league.teams.where(
        (t) => t.id != userId,
      )) {
        final candidateOppP = candidateTeam.roster.standardPlayers.firstWhere(
          (p) => p.position == uPlayer.position,
          orElse: () => candidateTeam.roster.standardPlayers[2],
        );
        final candidateOppC = career.finances
            .contractForPlayer(candidateOppP.id)
            ?.id;
        if (candidateOppC == null) continue;
        final testProp = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: userId,
          secondTeam: candidateTeam.id,
          fromFirst: [(playerId: uPlayer.id, contractId: uContract)],
          fromSecond: [(playerId: candidateOppP.id, contractId: candidateOppC)],
          futurePicksFromSecond: [
            (
              draftYear: career.currentYear + 1,
              round: 1,
              originalOwner: candidateTeam.id,
              expectedOwner: candidateTeam.id,
            ),
          ],
        );
        try {
          cand = PlayerTradeService.buildCandidate(career, testProp);
          opp = candidateTeam;
          oppPlayer = candidateOppP;
          prop = testProp;
          found = true;
          break;
        } on PlayerTradeRejected {
          continue;
        }
      }
      if (!found) {
        throw StateError(
          'No legal counterparty swap found for ${situation.name} seed $s',
        );
      }
      final res = TradeValuationService.diagnoseV2(
        career,
        prop,
        cand,
        evaluatingTeamId: userId,
      );
      final hardRejections =
          (!res.breakdown.accepted &&
              res.breakdown.reason != TradeEvaluationReason.insufficientValue &&
              res.breakdown.reason != TradeEvaluationReason.accepted)
          ? [res.breakdown.reason.name]
          : <String>[];
      seedSamples.add({
        'seed': s,
        'counterpartyTeamId': opp.id.value,
        'userPlayerOvr': uPlayer.attributes.overallRating,
        'oppPlayerOvr': oppPlayer.attributes.overallRating,
        'strategy': res.breakdown.evaluatingStrategy.name,
        'basketball': res.breakdown.basketball,
        'control': res.breakdown.control,
        'finance': res.breakdown.finance,
        'draftPoints': res.breakdown.draftPoints,
        'score': res.breakdown.score,
        'threshold': res.breakdown.threshold,
        'accepted': res.breakdown.accepted,
        'reason': res.breakdown.reason.name,
        'hardRejectionReasons': hardRejections,
      });
    }
    situationUtilityResults.add({
      'situation': situation.name,
      'samples': seedSamples,
    });
  }

  // Sweep isolated player OVR 44..80 (at age 21, 400 CU x 3yr) to measure exact low-OVR truncation cliff.
  final lowOvrSweep = <Map<String, Object?>>[];
  final baseSeason = cachedBaseYear2Season();
  final uSweepP = baseSeason.league.teams
      .firstWhere((t) => t.id == userId)
      .roster
      .standardPlayers[2];
  final uSweepC = baseSeason.finances.contractForPlayer(uSweepP.id)!.id;
  final oppSweepTeam = TeamId('team-17');
  final oppSweepP = baseSeason.league.teams
      .firstWhere((t) => t.id == oppSweepTeam)
      .roster
      .standardPlayers[2];
  final matchedOpp = baseSeason.league.teams
      .firstWhere((t) => t.id == oppSweepTeam)
      .roster
      .standardPlayers
      .firstWhere(
        (p) =>
            p.position == uSweepP.position &&
            baseSeason.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy,
        orElse: () => oppSweepP,
      );
  final matchedOppC = baseSeason.finances.contractForPlayer(matchedOpp.id)!.id;

  for (final testOvr in [44, 48, 50, 52, 56, 62, 70, 80]) {
    final career = customizeBenchCareer(
      baseSeason,
      ratings: {uSweepP.id: 50, matchedOpp.id: testOvr},
      ages: {uSweepP.id: 29, matchedOpp.id: 21},
      salaries: {
        uSweepC: [400, 400, 400],
        matchedOppC: [400, 400, 400],
      },
    );
    final prop = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: userId,
      secondTeam: oppSweepTeam,
      fromFirst: [(playerId: uSweepP.id, contractId: uSweepC)],
      fromSecond: [(playerId: matchedOpp.id, contractId: matchedOppC)],
    );
    final cand = PlayerTradeService.buildCandidate(career, prop);
    final res = TradeValuationService.diagnoseV2(
      career,
      prop,
      cand,
      evaluatingTeamId: userId,
    );
    lowOvrSweep.add({
      'incomingPlayerOvr': testOvr,
      'incomingAge': 21,
      'contractAnnualCu': 400,
      'baselineOutgoingOvr': 50,
      'basketballDelta': res.breakdown.basketball,
      'controlDelta': res.breakdown.control,
      'financeDelta': res.breakdown.finance,
      'finalScore': res.breakdown.score,
    });
  }

  // Age-related control utility sweep on an OVR-72 3-year cheap contract (400/yr).
  final ageControlSweep = <Map<String, Object?>>[];
  for (final testAge in [20, 23, 25, 27, 30, 34]) {
    final career = customizeBenchCareer(
      baseSeason,
      ratings: {uSweepP.id: 72, matchedOpp.id: 72},
      ages: {uSweepP.id: 28, matchedOpp.id: testAge},
      salaries: {
        uSweepC: [400, 400, 400],
        matchedOppC: [400, 400, 400],
      },
    );
    final prop = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: userId,
      secondTeam: oppSweepTeam,
      fromFirst: [(playerId: uSweepP.id, contractId: uSweepC)],
      fromSecond: [(playerId: matchedOpp.id, contractId: matchedOppC)],
    );
    final cand = PlayerTradeService.buildCandidate(career, prop);
    final res = TradeValuationService.diagnoseV2(
      career,
      prop,
      cand,
      evaluatingTeamId: userId,
    );
    ageControlSweep.add({
      'incomingAge': testAge,
      'outgoingBaselineAge': 28,
      'playerOvr': 72,
      'contractAnnualCu': 400,
      'controlDelta': res.breakdown.control,
      'scoreDelta': res.breakdown.score,
    });
  }

  // Positional coverage bonus effect (+/- 6 coveredPositions per position crossing count >= 2)
  // vs missingNaturalPosition gate from F3.
  final f3Er = evaluateBenchmarkCases()
      .firstWhere((o) => o.spec.caseId == 'F3')
      .engineResult;
  final f3Second = f3Er['secondTeamEvaluation']! as Map<String, Object?>;

  final diag6D = {
    'byFranchiseSituation': situationUtilityResults,
    'lowOvrTruncationSweep': lowOvrSweep,
    'ageRelatedControlSweep': ageControlSweep,
    'positionalEffectsAnchor': {
      'coveredPositionsBonusRule':
          '6 points per Position with >= 2 standard players',
      'f3SecondTeamBasketballDelta': f3Second['basketballContribution'],
      'f3SecondTeamReason': f3Second['decisionReason'],
      'f3HardRejectionReasons': f3Second['hardRejectionReasons'],
    },
  };

  // ---------------------------------------------------------------------------
  // 6E. Exploit-Resistance Diagnostics Across 7 Axes
  // ---------------------------------------------------------------------------
  final benchById = {
    for (final o in evaluateBenchmarkCases()) o.spec.caseId: o.engineResult,
  };

  Map<String, Object?> pickMetrics(String caseId) {
    final er = benchById[caseId]!;
    final second = er['secondTeamEvaluation'] as Map<String, Object?>?;
    final first = er['firstTeamEvaluation'] as Map<String, Object?>?;
    return {
      'caseId': caseId,
      'isStructurallyLegal': er['isStructurallyLegal'],
      'firstTeamScore': first?['finalScore'],
      'firstTeamAccepted': first?['accepted'],
      'firstTeamReason': first?['decisionReason'],
      'secondTeamScore': second?['finalScore'],
      'secondTeamAccepted': second?['accepted'],
      'secondTeamReason': second?['decisionReason'],
    };
  }

  // Test low-OVR swap (50 -> 50) + 3 future bottom-5 R2 picks against rebuilding AI.
  final r2Team = teamIdInRankRange(baseSeason, 26, 30, exclude: {userId});
  final r2Opp = teamIdInRankRange(
    baseSeason,
    17,
    20,
    exclude: {userId, r2Team},
  );
  var r2DumpCareer = customizeBenchCareer(
    baseSeason,
    ratings: {
      uSweepP.id: 50,
      baseSeason.league.teams
              .firstWhere((t) => t.id == r2Opp)
              .roster
              .standardPlayers[2]
              .id:
          50,
    },
    salaries: {
      uSweepC: [400],
      baseSeason.finances
          .contractForPlayer(
            baseSeason.league.teams
                .firstWhere((t) => t.id == r2Opp)
                .roster
                .standardPlayers[2]
                .id,
          )!
          .id: [
        400,
      ],
    },
  );
  r2DumpCareer = transferFuturePicksBatch(r2DumpCareer, [
    (
      draftYear: baseSeason.currentYear + 1,
      round: 2,
      originalOwner: r2Team,
      newOwner: userId,
    ),
    (
      draftYear: baseSeason.currentYear + 2,
      round: 2,
      originalOwner: r2Team,
      newOwner: userId,
    ),
    (
      draftYear: baseSeason.currentYear + 3,
      round: 2,
      originalOwner: r2Team,
      newOwner: userId,
    ),
  ]);
  final r2DumpOppP = r2DumpCareer.league.teams
      .firstWhere((t) => t.id == r2Opp)
      .roster
      .standardPlayers[2];
  final r2DumpOppC = r2DumpCareer.finances.contractForPlayer(r2DumpOppP.id)!.id;
  final r2DumpProp = PlayerTradeProposal(
    careerId: r2DumpCareer.id,
    seasonYear: r2DumpCareer.currentYear,
    expectedTradeCount: r2DumpCareer.tradeHistory.length,
    firstTeam: userId,
    secondTeam: r2Opp,
    fromFirst: [(playerId: uSweepP.id, contractId: uSweepC)],
    fromSecond: [(playerId: r2DumpOppP.id, contractId: r2DumpOppC)],
    futurePicksFromFirst: [
      for (var y = 1; y <= 3; y++)
        (
          draftYear: r2DumpCareer.currentYear + y,
          round: 2,
          originalOwner: r2Team,
          expectedOwner: userId,
        ),
    ],
  );
  final r2DumpCand = PlayerTradeService.buildCandidate(
    r2DumpCareer,
    r2DumpProp,
  );
  final r2DumpRes = TradeValuationService.diagnoseV2(
    r2DumpCareer,
    r2DumpProp,
    r2DumpCand,
    evaluatingTeamId: r2Opp,
  );

  // Measure strategy asymmetry for y+4 contender R1 pick (24 raw points) vs aging rental.
  final stratSymmetry = {
    for (final s in FranchiseTradeStrategy.values)
      s.name: {
        'rawPickPoints': 24,
        'weightedDraftContribution': switch (s) {
          FranchiseTradeStrategy.contending => (7 * 24) ~/ 10,
          FranchiseTradeStrategy.middle => 24,
          FranchiseTradeStrategy.rebuilding => (15 * 24) ~/ 10,
        },
        'threshold': thresholdForStrat(s),
      },
  };

  final diag6E = {
    'incomingR2DiminishingReturns': {
      'benchmarkE1': pickMetrics('E1'),
      'equalFloorSwapPlus3Bottom5R2s': {
        'incomingR2RawSum': r2DumpRes.breakdown.incomingR2RawSum,
        'incomingR2AdjustedSum': r2DumpRes.breakdown.incomingR2AdjustedSum,
        'score': r2DumpRes.breakdown.score,
        'threshold': r2DumpRes.breakdown.threshold,
        'accepted': r2DumpRes.breakdown.accepted,
        'reason': r2DumpRes.breakdown.reason.name,
      },
    },
    'outgoingMultiR1Reluctance': {
      'benchmarkE2_4R1s': pickMetrics('E2'),
      'benchmarkB1_3R1s': pickMetrics('B1'),
      'benchmarkB2_2SpacedR1s': pickMetrics('B2'),
    },
    'badContractDumping': {
      'benchmarkF4_4yr4500PlusY1ContenderR1': pickMetrics('F4'),
    },
    'pickQualityVsDistance': {
      'benchmarkD1': pickMetrics('D1'),
      'benchmarkE4_pick1_vs_3LateR1s': pickMetrics('E4'),
    },
    'acquiredPickOriginalOwnerValuation': {'benchmarkD2': pickMetrics('D2')},
    'distantDraftAssetAcquisition': {
      'y4ContenderR1Points': 24,
      'y4Bottom5R1Points': 33,
      'note':
          'Single-trade scores incentivize rebuilding teams (36 weighted pts vs threshold 5) to acquire y+4 R1 picks when basketball delta >= -26; multi-season closed-loop simulation is outside this single-trade check.',
    },
    'strategyDependentAsymmetry': stratSymmetry,
  };

  return {
    'diagnosticVersion': 'alpha-02b-t04b-03a-v1',
    'rankTierCollapse_6A': diag6A,
    'round10Discontinuity_6B': diag6B,
    'staticStrategyMismatch_6C': diag6C,
    'playerVsPickUtility_6D': diag6D,
    'exploitResistance_6E': diag6E,
  };
}
