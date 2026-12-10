import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

final class _CareerSpec {
  const _CareerSpec({
    required this.label,
    required this.seed,
    required this.situation,
  });

  final String label;
  final int seed;
  final FranchiseSituation situation;
}

const _specs = <_CareerSpec>[
  _CareerSpec(
    label: 'Career-Contender',
    seed: 61001,
    situation: FranchiseSituation.contender,
  ),
  _CareerSpec(
    label: 'Career-Playoff',
    seed: 61002,
    situation: FranchiseSituation.playoff,
  ),
  _CareerSpec(
    label: 'Career-PlayIn',
    seed: 61003,
    situation: FranchiseSituation.playIn,
  ),
  _CareerSpec(
    label: 'Career-Tanking',
    seed: 61004,
    situation: FranchiseSituation.tanking,
  ),
];

final class _CandidateSnapshot {
  _CandidateSnapshot({
    required this.careerLabel,
    required this.seed,
    required this.seasonYear,
    required this.completedRound,
    required this.careerFingerprint,
    required this.proposalDigest,
    required this.candidate,
    required this.decision,
    required this.preMarket,
    required this.assessments,
  });

  final String careerLabel;
  final int seed;
  final int seasonYear;
  final int completedRound;
  final String careerFingerprint;
  final String proposalDigest;
  final AutonomousTradeCandidate candidate;
  final AutonomousTradeDecision decision;
  final GmCareer preMarket;
  final Map<TeamId, TradeFranchiseAssessment> assessments;

  int get combinedMargin {
    final init = decision.initiatingEvaluation;
    final cp = decision.counterpartyEvaluation;
    if (init == null || cp == null) return -999;
    return (init.valuation.score - init.valuation.threshold) +
        (cp.valuation.score - cp.valuation.threshold);
  }

  int get minMargin {
    final init = decision.initiatingEvaluation;
    final cp = decision.counterpartyEvaluation;
    if (init == null || cp == null) return -999;
    final m1 = init.valuation.score - init.valuation.threshold;
    final m2 = cp.valuation.score - cp.valuation.threshold;
    return m1 < m2 ? m1 : m2;
  }
}

void main(List<String> args) {
  final smoke = args.contains('--smoke');
  final contenderOnly = args.contains('--contender-only');
  final heldout = args.contains('--heldout');
  final capturePreMarket = args.contains('--capture-premarket');
  var outDirPath = 'specs/alpha-02c-autonomous-ai-trading';
  int? seed;
  FranchiseSituation? situation;
  var seasonsPerCareer = smoke ? 1 : (heldout ? 2 : 3);
  for (var i = 0; i < args.length - 1; i++) {
    switch (args[i]) {
      case '--out':
        outDirPath = args[i + 1];
      case '--seed':
        seed = int.parse(args[i + 1]);
      case '--situation':
        situation = FranchiseSituation.values.byName(args[i + 1]);
      case '--seasons':
        seasonsPerCareer = int.parse(args[i + 1]);
    }
  }
  final outDir = Directory(outDirPath);
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }
  final captureDir = Directory('${outDir.path}/preMarket');
  if (capturePreMarket) captureDir.createSync(recursive: true);

  final specsToRun = seed == null
      ? ((smoke || contenderOnly) ? [_specs.first] : _specs)
      : [
          _CareerSpec(
            label: 'T06C-${situation?.name ?? 'unspecified'}',
            seed: seed,
            situation: situation ?? FranchiseSituation.contender,
          ),
        ];
  final totalSw = Stopwatch()..start();

  final seasonSummaries = <Map<String, Object?>>[];
  final marketSummaries = <Map<String, Object?>>[];
  final executedTradeLogs = <Map<String, Object?>>[];
  final representativePool = <_CandidateSnapshot>[];

  final franchiseStats = <String, Map<String, int>>{};
  for (var i = 1; i <= 30; i++) {
    final tid = 'team-$i';
    franchiseStats[tid] = {
      'eligibleMarkets': 0,
      'initiatorPriorityFirst5': 0,
      'selectedAsPartner': 0,
      'proposedAsInitiator': 0,
      'shortlistAsInitiator': 0,
      'shortlistAsCounterparty': 0,
      'acceptedAsInitiator': 0,
      'acceptedAsCounterparty': 0,
      'bilateralAccepted': 0,
      'completedTrades': 0,
      'seasonsWithZeroTrades': 0,
    };
  }

  final humanActions = <Map<String, Object?>>[];
  final failedCareers = <Map<String, Object?>>[];

  for (final spec in specsToRun) {
    final setup = const CareerSetupService().generate(
      CareerSetupRequest(
        selectedTeamId: const TeamId('team-1'),
        selectedSituation: spec.situation,
        seed: spec.seed,
      ),
    );
    var career = GmCareer.fromSetupResult(
      setup,
      id: 't06a-${spec.seed}-${spec.situation.name}',
    );

    for (var season = 1; season <= seasonsPerCareer; season++) {
      try {
        final offseasonSw = Stopwatch()..start();
        final offseasonResult = _runDeterministicOffseason(
          career,
          careerLabel: spec.label,
          season: season,
          humanActions: humanActions,
        );
        career = offseasonResult;
        offseasonSw.stop();

        final beginMetrics = _captureEconomicSnapshot(career);
        final seasonTradesBefore = career.tradeHistory.length;
        final regSw = Stopwatch()..start();
        var marketTimeUs = 0;

        final seasonTradesByTeam = <String, int>{};

        for (var round = 1; round <= 82; round++) {
          final preRound = career;
          final isCheckpoint = AutonomousTradeMarketContext.approvedCheckpoints
              .contains(round);

          if (isCheckpoint) {
            final preMarket = _simulateRoundGamesOnly(
              preRound,
              expectedRoundNumber: round,
            );
            if (capturePreMarket && season == 1) {
              File(
                '${captureDir.path}/${spec.seed}-s1-r$round.json',
              ).writeAsStringSync(GmCareerCodec.encode(preMarket));
            }
            final market = AutonomousTradeMarketContext(
              seasonYear: career.currentYear,
              completedRound: round,
            );
            final evalCtx = TradeEvaluationContext.forCareer(preMarket);
            final assessSw = Stopwatch()..start();
            final assessments = TradeFranchiseAssessmentService.assessLeague(
              preMarket,
              context: evalCtx,
            );
            assessSw.stop();
            final assessByTeam = {for (final a in assessments) a.teamId: a};

            final genSw = Stopwatch()..start();
            final gen = AutonomousTradeCandidateGenerator.generate(
              career: preMarket,
              market: market,
              assessments: assessments,
              budget: const AutonomousTradeCandidateBudget(),
              context: evalCtx,
            );
            genSw.stop();

            final runResult =
                AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
                  preMarket,
                );
            final prodAfter = const RegularSeasonRoundService()
                .simulateNextRound(preRound, expectedRoundNumber: round);
            if (GmCareerCodec.encode(runResult.career) !=
                GmCareerCodec.encode(prodAfter)) {
              throw StateError(
                'Diagnostic checkpoint parity mismatch at ${spec.label} S$season R$round',
              );
            }

            final marketElapsedUs = runResult.stageTimingsUs.values.fold<int>(
              0,
              (s, v) => s + v,
            );
            marketTimeUs += marketElapsedUs;

            // Collect full shortlist valuation telemetry + franchise stats.
            final evalSw = Stopwatch()..start();
            final safeguardCounts = <String, int>{};
            var initAccepted = 0;
            var cpAccepted = 0;
            var bilateralAccepted = 0;
            var structuralRejections = 0;

            for (
              var rank = 0;
              rank < gen.initiatorsConsideredList.length;
              rank++
            ) {
              final tid = gen.initiatorsConsideredList[rank].value;
              franchiseStats[tid]!['eligibleMarkets'] =
                  franchiseStats[tid]!['eligibleMarkets']! + 1;
              if (rank < 5) {
                franchiseStats[tid]!['initiatorPriorityFirst5'] =
                    franchiseStats[tid]!['initiatorPriorityFirst5']! + 1;
              }
            }
            for (final c in gen.candidates) {
              final initId = c.initiatingTeamId.value;
              final cpId = c.counterpartyTeamId.value;
              franchiseStats[initId]!['proposedAsInitiator'] =
                  franchiseStats[initId]!['proposedAsInitiator']! + 1;
              franchiseStats[cpId]!['selectedAsPartner'] =
                  franchiseStats[cpId]!['selectedAsPartner']! + 1;
            }

            final preMarketFp = _careerFingerprint(preMarket);
            for (final c in gen.shortlist) {
              final initId = c.initiatingTeamId.value;
              final cpId = c.counterpartyTeamId.value;
              franchiseStats[initId]!['shortlistAsInitiator'] =
                  franchiseStats[initId]!['shortlistAsInitiator']! + 1;
              franchiseStats[cpId]!['shortlistAsCounterparty'] =
                  franchiseStats[cpId]!['shortlistAsCounterparty']! + 1;

              final decision = AutonomousTradeService.evaluate(
                preMarket,
                c,
                context: evalCtx,
              );
              if (!decision.structuralValidationPassed) {
                structuralRejections++;
              }
              final iOk =
                  decision.initiatingEvaluation?.valuation.accepted ?? false;
              final cOk =
                  decision.counterpartyEvaluation?.valuation.accepted ?? false;
              if (iOk) {
                initAccepted++;
                franchiseStats[initId]!['acceptedAsInitiator'] =
                    franchiseStats[initId]!['acceptedAsInitiator']! + 1;
              }
              if (cOk) {
                cpAccepted++;
                franchiseStats[cpId]!['acceptedAsCounterparty'] =
                    franchiseStats[cpId]!['acceptedAsCounterparty']! + 1;
              }
              if (decision.accepted) {
                bilateralAccepted++;
                franchiseStats[initId]!['bilateralAccepted'] =
                    franchiseStats[initId]!['bilateralAccepted']! + 1;
                franchiseStats[cpId]!['bilateralAccepted'] =
                    franchiseStats[cpId]!['bilateralAccepted']! + 1;
              }
              final initReason =
                  decision.initiatingEvaluation?.valuation.reason;
              if (initReason != null && !iOk) {
                safeguardCounts[initReason.name] =
                    (safeguardCounts[initReason.name] ?? 0) + 1;
              }
              final cpReason =
                  decision.counterpartyEvaluation?.valuation.reason;
              if (cpReason != null && !cOk) {
                safeguardCounts[cpReason.name] =
                    (safeguardCounts[cpReason.name] ?? 0) + 1;
              }

              representativePool.add(
                _CandidateSnapshot(
                  careerLabel: spec.label,
                  seed: spec.seed,
                  seasonYear: season,
                  completedRound: round,
                  careerFingerprint: preMarketFp,
                  proposalDigest: TradeOfferService.canonicalProposalDigest(
                    c.proposal,
                  ),
                  candidate: c,
                  decision: decision,
                  preMarket: preMarket,
                  assessments: assessByTeam,
                ),
              );
            }
            evalSw.stop();

            for (final receipt in runResult.executedReceipts) {
              final fId = receipt.firstTeam.value;
              final sId = receipt.secondTeam.value;
              if (fId == 'team-1' || sId == 'team-1') {
                throw StateError(
                  'Human franchise participated in autonomous trade!',
                );
              }
              franchiseStats[fId]!['completedTrades'] =
                  franchiseStats[fId]!['completedTrades']! + 1;
              franchiseStats[sId]!['completedTrades'] =
                  franchiseStats[sId]!['completedTrades']! + 1;
              seasonTradesByTeam[fId] = (seasonTradesByTeam[fId] ?? 0) + 1;
              seasonTradesByTeam[sId] = (seasonTradesByTeam[sId] ?? 0) + 1;

              final matchSnap = representativePool
                  .where(
                    (s) =>
                        s.seasonYear == season &&
                        s.completedRound == round &&
                        s.seed == spec.seed &&
                        s.candidate.initiatingTeamId ==
                            receipt.initiatingTeamId &&
                        ((s.candidate.proposal.firstTeam == receipt.firstTeam &&
                                s.candidate.proposal.secondTeam ==
                                    receipt.secondTeam) ||
                            (s.candidate.proposal.firstTeam ==
                                    receipt.secondTeam &&
                                s.candidate.proposal.secondTeam ==
                                    receipt.firstTeam)),
                  )
                  .firstOrNull;
              executedTradeLogs.add({
                'career': spec.label,
                'seed': spec.seed,
                'seasonYear': season,
                'completedRound': round,
                'receiptId': receipt.id,
                'preTradeCareerFingerprint': preMarketFp,
                'proposalDigest': matchSnap?.proposalDigest,
                'firstTeam': fId,
                'secondTeam': sId,
                'initiatingTeam': receipt.initiatingTeamId?.value,
                'firstStrategy': assessByTeam[receipt.firstTeam]?.strategy.name,
                'secondStrategy':
                    assessByTeam[receipt.secondTeam]?.strategy.name,
                'initiatorScore':
                    matchSnap?.decision.initiatingEvaluation?.valuation.score,
                'initiatorThreshold': matchSnap
                    ?.decision
                    .initiatingEvaluation
                    ?.valuation
                    .threshold,
                'counterpartyScore':
                    matchSnap?.decision.counterpartyEvaluation?.valuation.score,
                'counterpartyThreshold': matchSnap
                    ?.decision
                    .counterpartyEvaluation
                    ?.valuation
                    .threshold,
                'assets': [
                  for (final a in receipt.assets)
                    {
                      'kind': a.kind.name,
                      'from': a.from.value,
                      'to': a.to.value,
                      'playerId': a.playerId?.value,
                      'draftYear': a.draftYear,
                      'round': a.round,
                      'overallPick': a.overallPick,
                      'originalOwner': a.originalOwner?.value,
                    },
                ],
              });
            }

            final strategyCounts = <String, int>{};
            final objectiveCounts = <String, int>{};
            for (final a in assessments) {
              strategyCounts[a.strategy.name] =
                  (strategyCounts[a.strategy.name] ?? 0) + 1;
              for (final obj in a.objectives) {
                objectiveCounts[obj.name] =
                    (objectiveCounts[obj.name] ?? 0) + 1;
              }
            }

            marketSummaries.add({
              'career': spec.label,
              'seed': spec.seed,
              'seasonYear': season,
              'completedRound': round,
              'eligibleAiFranchises': assessments.length,
              'strategies': strategyCounts,
              'objectives': objectiveCounts,
              'diagnostics': gen.diagnostics.toJson(),
              'shortlistStructuralRejections': structuralRejections,
              'shortlistInitiatorAccepted': initAccepted,
              'shortlistCounterpartyAccepted': cpAccepted,
              'shortlistBilateralAccepted': bilateralAccepted,
              'reevaluationsPerformed': runResult.reevaluationsPerformed,
              'contextRebuilds': runResult.contextRebuilds,
              'transactionsExecuted': runResult.transactionsExecuted,
              'executionRejections': runResult.executionRejections,
              'safeguardFailures': safeguardCounts,
              'timingsUs': {
                'assessment': assessSw.elapsedMicroseconds,
                'generation': genSw.elapsedMicroseconds,
                'shortlistDiagnosticEval': evalSw.elapsedMicroseconds,
                'coordinatorTotal': marketElapsedUs,
                'coordinatorStages': runResult.stageTimingsUs,
              },
            });

            career = prodAfter;
          } else {
            career = const RegularSeasonRoundService().simulateNextRound(
              preRound,
              expectedRoundNumber: round,
            );
          }
        }
        regSw.stop();

        // Verify regular-season completion invariants.
        if (career.regularSeasonState!.completedRounds != 82 ||
            career.regularSeasonState!.gameResults.length != 1230) {
          throw StateError(
            'Incomplete regular season for ${spec.label} S$season',
          );
        }
        final seasonCheckpoints = career.autonomousTradeMarketCheckpoints
            .where((c) => c.context.seasonYear == season)
            .toList();
        if (seasonCheckpoints.length != 6) {
          throw StateError(
            'Expected 6 market checkpoints in S$season, got ${seasonCheckpoints.length}',
          );
        }

        // Postseason + Rollover
        final postSw = Stopwatch()..start();
        career = const PlayInEntryService().enter(career);
        for (var g = 1; g <= 3; g++) {
          career = const PlayInGameService().simulateGame(
            career,
            expectedGameId: '${career.regularSeasonState!.seasonId}-playin-g$g',
          );
        }
        career = const PlayoffEntryService().enter(career);
        while (!career.playoffState!.isComplete) {
          career = const PlayoffSlateService().simulateNextSlate(career);
        }
        final champion = career.playoffState!.champion?.value;
        final endMetrics = _captureEconomicSnapshot(career);

        for (var i = 2; i <= 30; i++) {
          final tid = 'team-$i';
          if ((seasonTradesByTeam[tid] ?? 0) == 0) {
            franchiseStats[tid]!['seasonsWithZeroTrades'] =
                franchiseStats[tid]!['seasonsWithZeroTrades']! + 1;
          }
        }

        if (season < seasonsPerCareer) {
          career = const SeasonRolloverService()
              .prepareArchiveAndRollover(current: career)
              .rolloverResult
              .nextCareer;
        }
        postSw.stop();

        final seasonTrades = career.tradeHistory.length - seasonTradesBefore;
        seasonSummaries.add({
          'career': spec.label,
          'seed': spec.seed,
          'situation': spec.situation.name,
          'seasonYear': season,
          'roundsCompleted': 82,
          'gamesPlayed': 1230,
          'checkpointsCompleted': seasonCheckpoints.length,
          'autonomousTradesExecuted': seasonTrades,
          'championTeamId': champion,
          'humanTradesCount': career.tradeHistory
              .where(
                (r) =>
                    r.seasonYear == season &&
                    (r.firstTeam.value == 'team-1' ||
                        r.secondTeam.value == 'team-1'),
              )
              .length,
          'hardshipAuthorizations': [
            for (final auth in career.hardshipSettlement.authorizations)
              {
                'teamId': auth.teamId.value,
                'reason': auth.reason,
                'additionalAmount': auth.additionalAmount,
                'usedAmount': auth.usedAmount,
                'missingPlayers': auth.missingPlayers,
                'transactionIds': auth.transactionIds,
              },
          ],
          'beginEconomics': beginMetrics,
          'endEconomics': endMetrics,
          'timingsMs': {
            'offseason': offseasonSw.elapsedMilliseconds,
            'regularSeason': regSw.elapsedMilliseconds,
            'marketsTotal': marketTimeUs / 1000.0,
            'postseasonAndRollover': postSw.elapsedMilliseconds,
          },
        });
        stdout.writeln(
          '[T06A] ${spec.label} (seed=${spec.seed}) S$season complete: '
          'trades=$seasonTrades champion=$champion '
          'regMs=${regSw.elapsedMilliseconds} postMs=${postSw.elapsedMilliseconds}',
        );
      } catch (e, st) {
        failedCareers.add({
          'career': spec.label,
          'seed': spec.seed,
          'situation': spec.situation.name,
          'seasonYear': season,
          'phase': career.phase.name,
          'completedRounds': career.regularSeasonState?.completedRounds,
          'error': e.toString(),
          'stackTrace': st.toString().split('\n').take(6).join('\n'),
        });
        stderr.writeln(
          '[T06A-FAIL] ${spec.label} (seed=${spec.seed}) S$season '
          'phase=${career.phase.name}: $e',
        );
        break;
      }
    }
  }
  totalSw.stop();

  final telemetry = {
    'mode': heldout
        ? 't06c-heldout'
        : (contenderOnly
              ? 'contender-3-season'
              : (smoke ? 'smoke-1-season' : 'full-12-season')),
    'platform':
        '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'dartVersion': Platform.version,
    'totalElapsedMs': totalSw.elapsedMilliseconds,
    'peakRssBytes': ProcessInfo.maxRss,
    'failedCareers': failedCareers,
    'humanActions': humanActions,
    'seasonSummaries': seasonSummaries,
    'marketSummaries': marketSummaries,
    'executedTrades': executedTradeLogs,
    'franchiseStats': franchiseStats,
  };

  final telemetryFile = heldout
      ? 't06c-heldout-telemetry.json'
      : (contenderOnly
            ? 't06b0-contender-telemetry.json'
            : 't06a-telemetry.json');
  File(
    '${outDir.path}/$telemetryFile',
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(telemetry));

  if (!smoke && !contenderOnly) {
    _writeBlindAndComparisonDocs(outDir.path, representativePool);
  }
  stdout.writeln(
    '[T06A] Finished ${seasonSummaries.length} seasons, '
    '${marketSummaries.length} markets, '
    '${executedTradeLogs.length} autonomous trades in ${totalSw.elapsedMilliseconds}ms. '
    'PeakRSS=${(ProcessInfo.maxRss / (1024 * 1024)).toStringAsFixed(1)} MB',
  );
}

extension on AutonomousTradeCandidateGenerationResult {
  List<TeamId> get initiatorsConsideredList => diagnostics.initiatingOrder;
}

String _careerFingerprint(GmCareer career) =>
    sha256.convert(utf8.encode(GmCareerCodec.encode(career))).toString();

GmCareer _runDeterministicOffseason(
  GmCareer career, {
  required String careerLabel,
  required int season,
  required List<Map<String, Object?>> humanActions,
}) {
  const draftService = DraftExecutionService();
  const aiSigningService = RookieAiSigningService();
  const signingService = RookieSigningService();
  const marketService = FreeAgentMarketService();
  const clearanceService = OffseasonClearanceService();
  const hardshipService = HardshipSettlementService();

  var c = draftService.startDraft(career);
  var draftedByHuman = 0;
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draftService.makeHumanSelection(career: c, prospectId: pick.id);
      draftedByHuman++;
    } else {
      c = draftService.executeAiSelection(c);
    }
  }

  c = aiSigningService.initialize(c);
  while (aiSigningService.pendingRights(c).isNotEmpty) {
    c = aiSigningService.applyNextDecision(c);
  }

  var rookiesSigned = 0;
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId != c.userFranchiseId) continue;
    final team = c.userTeam;
    if (team.roster.standardCount < RosterRules.maxRegularSeasonStandard) {
      c = signingService.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
      rookiesSigned++;
    } else if (team.roster.twoWayCount < RosterRules.maxRegularSeasonTwoWay) {
      c = signingService.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.twoWay,
        durationYears: 2,
      );
      rookiesSigned++;
    }
  }

  var faOffersStaged = 0;
  const marketValuer = FreeAgentMarketValueService();
  for (var round = 0; round < 2; round++) {
    c = marketService.startRound(c);
    final neededStandard =
        RosterRules.minRegularSeasonStandard - c.userTeam.roster.standardCount;
    final missingPositions = Position.values
        .where(
          (pos) =>
              c.userTeam.roster.standardPlayers.every((p) => p.position != pos),
        )
        .toList();
    var capRoom =
        FinancialRules.salaryCap -
        c.finances.capPayrollFor(c.userFranchiseId, c.currentYear);
    if (c.freeAgentMarket.status ==
            FreeAgentMarketStatus.collectingHumanOffers &&
        capRoom >= FinancialRules.minimumSalary &&
        (neededStandard > 0 || missingPositions.isNotEmpty)) {
      final priced =
          [
            for (final e in c.freeAgentPool.entries)
              (entry: e, val: marketValuer.estimate(e.toPublicView())),
          ]..sort((a, b) {
            final bySal = a.val.estimatedAnnualSalary.compareTo(
              b.val.estimatedAnnualSalary,
            );
            if (bySal != 0) return bySal;
            return a.entry.id.value.compareTo(b.entry.id.value);
          });
      var remainingNeeded = neededStandard > 0 ? neededStandard : 0;
      void tryStage(FreeAgentEntry entry, MarketValuation val) {
        final offerSalary = val.estimatedAnnualSalary + (round * 100);
        if (capRoom < offerSalary) return;
        if (c.userTeam.roster.standardCount +
                c.freeAgentMarket.humanOffers.length >=
            RosterRules.maxRegularSeasonStandard) {
          return;
        }
        try {
          c = marketService.stageHumanOffer(
            career: c,
            teamId: c.userFranchiseId,
            playerId: entry.player.id,
            category: RosterCategory.standard,
            durationYears: 1,
            firstYearSalary: offerSalary,
          );
          faOffersStaged++;
          capRoom -= offerSalary;
          if (remainingNeeded > 0) remainingNeeded--;
        } on DomainValidationException {
          // Skip rejected/duplicate/ineligible free-agent offer deterministically.
        }
      }

      for (final pos in missingPositions) {
        final match = priced
            .where((item) => item.entry.player.position == pos)
            .firstOrNull;
        if (match != null) tryStage(match.entry, match.val);
      }
      for (final item in priced) {
        if (remainingNeeded <= 0) break;
        tryStage(item.entry, item.val);
      }
    }
    c = marketService.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = marketService.resolveNext(c);
    }
  }

  c = clearanceService.start(c);
  var clearanceOffers = 0;
  if (c.offseasonClearance.status ==
      OffseasonClearanceStatus.collectingHumanOffers) {
    final needed =
        RosterRules.minRegularSeasonStandard - c.userTeam.roster.standardCount;
    final capRoom =
        FinancialRules.salaryCap -
        c.finances.capPayrollFor(c.userFranchiseId, c.currentYear);
    final maxAffordable = capRoom > 0
        ? capRoom ~/ FinancialRules.minimumSalary
        : 0;
    var limit = needed < maxAffordable ? needed : maxAffordable;
    if (limit > 2) limit = 2;
    final candidates = c.freeAgentPool.entries.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    for (final entry in candidates) {
      if (c.offseasonClearance.humanOffers.length >= limit) break;
      try {
        c = clearanceService.stageHumanOffer(
          career: c,
          teamId: c.userFranchiseId,
          playerId: entry.player.id,
          durationYears: 1,
          firstYearSalary: FinancialRules.minimumSalary,
        );
        clearanceOffers++;
      } on DomainValidationException {
        // Skip ineligible clearance offer deterministically.
      }
    }
  }
  c = clearanceService.prepare(c);
  while (c.offseasonClearance.isResolvable) {
    c = clearanceService.resolveNext(c);
  }
  c = hardshipService.prepare(c, humanParticipationConfirmed: true);
  while (c.hardshipSettlement.isResolvable) {
    c = hardshipService.resolveNext(c);
  }
  c = clearanceService.markCleared(c);
  c = const RegularSeasonEntryService().start(c);
  c = const RegularSeasonScheduleService().generate(c);

  humanActions.add({
    'career': careerLabel,
    'seasonYear': season,
    'drafted': draftedByHuman,
    'rookiesSigned': rookiesSigned,
    'faOffersStaged': faOffersStaged,
    'clearanceOffers': clearanceOffers,
    'finalStandardCount': c.userTeam.roster.standardCount,
    'finalTwoWayCount': c.userTeam.roster.twoWayCount,
  });
  return c;
}

GmCareer _simulateRoundGamesOnly(
  GmCareer career, {
  required int expectedRoundNumber,
}) {
  const adapter = RegularSeasonGameAdapter();
  final state = career.regularSeasonState!;
  final schedule = state.schedule!;
  final results = Map<String, RegularSeasonGameResult>.of(state.gameResults);
  final gameInputSnapshots = Map<String, String>.of(state.gameInputSnapshots);
  final simulationLeague = adapter.simulationLeagueFor(career);
  final simulator = GameSimulator();
  for (final fixture in schedule.fixturesForRound(expectedRoundNumber)) {
    final input = adapter.createInput(
      career,
      fixture,
      simulationLeague: simulationLeague,
    );
    final game = simulator.simulate(input);
    final captured = RegularSeasonGameInputEvidence.capture(input);
    gameInputSnapshots.putIfAbsent(
      captured.evidence.leagueSnapshotId,
      () => captured.leagueSnapshotJson,
    );
    results[fixture.id] = RegularSeasonGameResult(
      fixtureId: fixture.id,
      seasonId: fixture.seasonId,
      seasonYear: fixture.seasonYear,
      homeTeamId: fixture.homeTeamId,
      awayTeamId: fixture.awayTeamId,
      gameSeed: fixture.gameSeed,
      inputFingerprint: game.inputFingerprint,
      simulationVersion: game.simulationVersion,
      rulesVersion: game.rulesVersion,
      eventSchemaVersion: game.eventSchemaVersion,
      prngImplementationId: game.prngImplementationId,
      fingerprintVersion: gameFingerprintVersion,
      coreEngineVersion: domain_versions.coreEngineVersion,
      leagueSchemaVersion: domain_versions.snapshotSchemaVersion,
      inputEvidence: captured.evidence,
      periodsPlayed: game.periodsPlayed,
      summary: SeasonGameSummary.fromResult(game),
    );
  }
  final updatedSchedule = RegularSeasonSchedule(
    seasonId: schedule.seasonId,
    seasonYear: schedule.seasonYear,
    scheduleSeed: schedule.scheduleSeed,
    rounds: [
      for (final round in schedule.rounds)
        RegularSeasonRound(
          roundNumber: round.roundNumber,
          fixtures: [
            for (final fixture in round.fixtures)
              fixture.roundNumber == expectedRoundNumber
                  ? RegularSeasonFixture(
                      id: fixture.id,
                      seasonId: fixture.seasonId,
                      seasonYear: fixture.seasonYear,
                      roundNumber: fixture.roundNumber,
                      fixturePosition: fixture.fixturePosition,
                      homeTeamId: fixture.homeTeamId,
                      awayTeamId: fixture.awayTeamId,
                      gameSeed: fixture.gameSeed,
                      status: RegularSeasonFixtureStatus.completed,
                    )
                  : fixture,
          ],
        ),
    ],
  );
  return career.copyWith(
    regularSeasonState: state.copyWith(
      schedule: updatedSchedule,
      gameResults: results,
      gameInputSnapshots: gameInputSnapshots,
    ),
  );
}

Map<String, Object?> _captureEconomicSnapshot(GmCareer career) {
  var totalStandard = 0;
  var totalTwoWay = 0;
  var totalPayroll = 0;
  var totalGuaranteed = 0;
  var totalCash = 0;
  var totalDebt = 0;
  var overCapTeams = 0;
  final firstRoundByTeam = <String, int>{};

  for (final t in career.league.teams) {
    totalStandard += t.roster.standardCount;
    totalTwoWay += t.roster.twoWayCount;
    final payroll = career.finances.capPayrollFor(t.id, career.currentYear);
    totalPayroll += payroll;
    if (payroll > FinancialRules.salaryCap) overCapTeams++;
    totalGuaranteed += career.finances.guaranteedLiabilityCashFor(
      t.id,
      career.currentYear,
    );
    totalCash += career.finances.cashPayrollFor(t.id, career.currentYear);
    totalDebt += career.finances.debtFor(t.id);
    firstRoundByTeam[t.id.value] = career.futureDraftPicks.picks
        .where((p) => p.currentOwnerTeamId == t.id && p.round == 1)
        .length;
  }

  final maxFirstRound = firstRoundByTeam.values.fold<int>(
    0,
    (m, v) => v > m ? v : m,
  );
  final zeroFirstRound = firstRoundByTeam.values.where((v) => v == 0).length;

  return {
    'totalStandardPlayers': totalStandard,
    'totalTwoWayPlayers': totalTwoWay,
    'totalContracts': career.finances.contracts.length,
    'totalCapPayroll': totalPayroll,
    'totalGuaranteedLiability': totalGuaranteed,
    'totalCash': totalCash,
    'totalDebt': totalDebt,
    'overCapTeams': overCapTeams,
    'futureDraftPicksCount': career.futureDraftPicks.length,
    'draftRightsCount': career.careerDraftRights.length,
    'maxFirstRoundPicksOwned': maxFirstRound,
    'teamsWithZeroFutureFirsts': zeroFirstRound,
    'autonomousTradesTotal': career.tradeHistory
        .where((r) => r.origin == TradeRecordOrigin.autonomous)
        .length,
  };
}

void _writeBlindAndComparisonDocs(
  String outDir,
  List<_CandidateSnapshot> pool,
) {
  if (pool.isEmpty) return;
  final selected = <_CandidateSnapshot>[];
  final seenKeys = <String>{};

  void addIf(_CandidateSnapshot? s) {
    if (s == null || selected.length >= 8) return;
    final k =
        '${s.seed}-${s.seasonYear}-${s.completedRound}-${s.proposalDigest}';
    if (seenKeys.add(k)) selected.add(s);
  }

  for (final s in pool.where((e) => e.decision.accepted).take(3)) {
    addIf(s);
  }
  final rejected =
      pool
          .where(
            (e) =>
                !e.decision.accepted && e.decision.structuralValidationPassed,
          )
          .toList()
        ..sort((a, b) => b.combinedMargin.compareTo(a.combinedMargin));
  for (final s in rejected.take(2)) {
    addIf(s);
  }
  addIf(
    pool
        .where(
          (e) =>
              e.decision.initiatingEvaluation?.valuation.reason ==
                  TradeEvaluationReason.eliteReplacement ||
              e.decision.counterpartyEvaluation?.valuation.reason ==
                  TradeEvaluationReason.eliteReplacement,
        )
        .firstOrNull,
  );
  addIf(
    pool
        .where(
          (e) =>
              e.decision.initiatingEvaluation?.valuation.reason ==
                  TradeEvaluationReason.guaranteeBurden ||
              e.decision.counterpartyEvaluation?.valuation.reason ==
                  TradeEvaluationReason.guaranteeBurden,
        )
        .firstOrNull,
  );
  addIf(
    pool
        .where(
          (e) =>
              !e.decision.accepted &&
              (e.candidate.proposal.futurePicksFromFirst.isNotEmpty ||
                  e.candidate.proposal.futurePicksFromSecond.isNotEmpty ||
                  e.candidate.proposal.picksFromFirst.isNotEmpty ||
                  e.candidate.proposal.picksFromSecond.isNotEmpty),
        )
        .firstOrNull,
  );

  final blindBuf = StringBuffer()
    ..writeln('# ALPHA-02C-T06A: Blind Trade Evaluation Packets')
    ..writeln()
    ..writeln(
      'Blind evaluation cases extracted from the 12-season baseline without '
      'valuation scores, thresholds, safeguards, or engine decisions.',
    )
    ..writeln();
  final cmpBuf = StringBuffer()
    ..writeln('# ALPHA-02C-T06A: Sealed Engine Comparison Sheet')
    ..writeln();

  for (var i = 0; i < selected.length; i++) {
    final s = selected[i];
    final caseId = 'T06A-CASE-${i + 1}';
    final initTeam = s.preMarket.league.teams.firstWhere(
      (t) => t.id == s.candidate.initiatingTeamId,
    );
    final cpTeam = s.preMarket.league.teams.firstWhere(
      (t) => t.id == s.candidate.counterpartyTeamId,
    );
    final initAssess = s.assessments[initTeam.id]!;
    final cpAssess = s.assessments[cpTeam.id]!;

    blindBuf
      ..writeln('## $caseId')
      ..writeln('- **Career:** ${s.careerLabel} (seed `${s.seed}`)')
      ..writeln(
        '- **Season / Round:** Season ${s.seasonYear}, Completed Round ${s.completedRound}',
      )
      ..writeln(
        '- **Initiating Franchise:** ${initTeam.name} (${initTeam.id.value}), '
        'Strategy: `${initAssess.strategy.name}`, Rank: ${initAssess.projectedRank}',
      )
      ..writeln(
        '- **Counterparty Franchise:** ${cpTeam.name} (${cpTeam.id.value}), '
        'Strategy: `${cpAssess.strategy.name}`, Rank: ${cpAssess.projectedRank}',
      )
      ..writeln('- **Proposed Assets:**');
    final p = s.candidate.proposal;
    void writePlayerAsset(Team owner, TeamId to, PlayerTradeAsset asset) {
      final player = owner.roster.players.firstWhere(
        (pl) => pl.id == asset.playerId,
      );
      final assess = s.assessments[owner.id]!;
      final pAssess = assess.players
          .where((pa) => pa.playerId == player.id)
          .firstOrNull;
      blindBuf.writeln(
        '  - `${owner.id.value} -> ${to.value}`: '
        '${player.fullName} (${player.position.shortName}, '
        'age ${pAssess?.age ?? 'n/a'}, OVR ${pAssess?.overall ?? 'n/a'}, '
        'salary ${pAssess?.salary ?? 0}, '
        'years remaining ${pAssess?.contractYearsRemaining ?? 0})',
      );
    }

    for (final a in p.fromFirst) {
      writePlayerAsset(initTeam, cpTeam.id, a);
    }
    for (final a in p.fromSecond) {
      writePlayerAsset(cpTeam, initTeam.id, a);
    }
    for (final a in p.futurePicksFromFirst) {
      blindBuf.writeln(
        '  - `${initTeam.id.value} -> ${cpTeam.id.value}`: '
        'Year ${a.draftYear} Round ${a.round} Pick (Original: ${a.originalOwner.value})',
      );
    }
    for (final a in p.futurePicksFromSecond) {
      blindBuf.writeln(
        '  - `${cpTeam.id.value} -> ${initTeam.id.value}`: '
        'Year ${a.draftYear} Round ${a.round} Pick (Original: ${a.originalOwner.value})',
      );
    }
    for (final a in p.picksFromFirst) {
      blindBuf.writeln(
        '  - `${initTeam.id.value} -> ${cpTeam.id.value}`: '
        'Year ${a.draftYear} Pick #${a.overallPick}',
      );
    }
    for (final a in p.picksFromSecond) {
      blindBuf.writeln(
        '  - `${cpTeam.id.value} -> ${initTeam.id.value}`: '
        'Year ${a.draftYear} Pick #${a.overallPick}',
      );
    }
    blindBuf.writeln();

    final initVal = s.decision.initiatingEvaluation?.valuation;
    final cpVal = s.decision.counterpartyEvaluation?.valuation;
    cmpBuf
      ..writeln('## $caseId')
      ..writeln('- **Proposal Digest:** `${s.proposalDigest}`')
      ..writeln('- **Pre-Trade Career Fingerprint:** `${s.careerFingerprint}`')
      ..writeln(
        '- **Structural Validation:** `${s.decision.structuralValidationPassed}` (${s.decision.structuralRejection ?? 'none'})',
      )
      ..writeln(
        '- **Initiator (`${initTeam.id.value}`):** score=${initVal?.score}, threshold=${initVal?.threshold}, margin=${initVal == null ? null : initVal.score - initVal.threshold}, reason=${initVal?.reason.name}',
      )
      ..writeln(
        '- **Counterparty (`${cpTeam.id.value}`):** score=${cpVal?.score}, threshold=${cpVal?.threshold}, margin=${cpVal == null ? null : cpVal.score - cpVal.threshold}, reason=${cpVal?.reason.name}',
      )
      ..writeln(
        '- **Bilateral Decision:** `${s.decision.accepted ? 'ACCEPTED' : 'REJECTED'}` (${s.decision.rejection?.name ?? 'none'})',
      )
      ..writeln();
  }

  File('$outDir/t06a-blind-cases.md').writeAsStringSync(blindBuf.toString());
  File(
    '$outDir/t06a-engine-comparison.md',
  ).writeAsStringSync(cmpBuf.toString());
}
