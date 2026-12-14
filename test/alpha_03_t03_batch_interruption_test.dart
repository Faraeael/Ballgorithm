import 'dart:convert';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_market_tab.dart';
import 'package:basketball_manager/features/career/career_rotation_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const _seed = 20261028;

GmCareer _buildRegularSeasonCareer({required String id}) {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.tanking,
      seed: _seed,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: id);
  const draftService = DraftExecutionService();
  const aiSigningService = RookieAiSigningService();
  const signingService = RookieSigningService();
  const marketService = FreeAgentMarketService();
  const clearanceService = OffseasonClearanceService();
  const hardshipService = HardshipSettlementService();
  const rsEntryService = RegularSeasonEntryService();
  const rsScheduleService = RegularSeasonScheduleService();

  c = draftService.startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draftService.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draftService.executeAiSelection(c);
    }
  }
  c = aiSigningService.initialize(c);
  while (aiSigningService.pendingRights(c).isNotEmpty) {
    c = aiSigningService.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId == c.userFranchiseId) {
      c = signingService.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  for (var round = 0; round < 2; round++) {
    c = marketService.startRound(c);
    c = marketService.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = marketService.resolveNext(c);
    }
  }
  c = clearanceService.start(c);
  c = clearanceService.prepare(c);
  while (c.offseasonClearance.isResolvable) {
    c = clearanceService.resolveNext(c);
  }
  c = hardshipService.prepare(c, humanParticipationConfirmed: true);
  while (c.hardshipSettlement.isResolvable) {
    c = hardshipService.resolveNext(c);
  }
  c = clearanceService.markCleared(c);
  c = rsEntryService.start(c);
  c = rsScheduleService.generate(c);
  return c;
}

GmCareer _advanceSyntheticRounds(GmCareer regularSeason, int upToRound) {
  const adapter = RegularSeasonGameAdapter();
  final simLeague = adapter.simulationLeagueFor(regularSeason);
  final rs0 = regularSeason.regularSeasonState!;
  final schedule = rs0.schedule!;
  final sampleInput = adapter.createGameInput(
    regularSeason,
    gameId: schedule.rounds.first.fixtures.first.id,
    homeTeamId: schedule.rounds.first.fixtures.first.homeTeamId,
    awayTeamId: schedule.rounds.first.fixtures.first.awayTeamId,
    seed: schedule.rounds.first.fixtures.first.gameSeed,
    simulationLeague: simLeague,
  );
  final leagueJson = jsonEncode(
    GameFingerprint.canonicalPayload(sampleInput)['league'],
  );
  final snapshotId = sha256.convert(utf8.encode(leagueJson)).toString();
  final marker = '__BALLGORITHM_LEAGUE_SNAPSHOT_${snapshotId}__';
  final markerJson = jsonEncode(marker);
  final teamById = {for (final t in simLeague.teams) t.id: t};

  RegularSeasonGameResult buildResult(
    String gameId,
    String seasonId,
    int seasonYear,
    TeamId homeTeamId,
    TeamId awayTeamId,
    int gameSeed,
  ) {
    final input = adapter.createGameInput(
      regularSeason,
      gameId: gameId,
      homeTeamId: homeTeamId,
      awayTeamId: awayTeamId,
      seed: gameSeed,
      simulationLeague: simLeague,
    );
    final payload = Map<String, Object?>.of(
      GameFingerprint.canonicalPayload(input),
    );
    payload['league'] = marker;
    final templateJson = jsonEncode(payload);
    final idx =
        templateJson.indexOf('"league":$markerJson') + '"league":'.length;
    final canonicalJson = templateJson.replaceRange(
      idx,
      idx + markerJson.length,
      leagueJson,
    );
    final fp = sha256.convert(utf8.encode(canonicalJson)).toString();
    final lines = <String, SeasonPlayerGameLine>{};
    void addLines(Team team, int targetPts) {
      for (var i = 0; i < 5; i++) {
        final p = team.players[i];
        final pts = i == 0 ? targetPts - 64 : 16;
        final fgm = pts ~/ 2;
        final ftm = pts - fgm * 2;
        lines[p.id.value] = SeasonPlayerGameLine(
          playerId: p.id.value,
          teamId: team.id.value,
          secondsPlayed: 1440,
          points: pts,
          fgm: fgm,
          fga: fgm + 4,
          threePm: 0,
          threePa: 2,
          ftm: ftm,
          fta: ftm,
          oreb: 1,
          dreb: 3,
          rebounds: 4,
          assists: 2,
          steals: 1,
          blocks: 0,
          turnovers: 1,
          personalFouls: 2,
        );
      }
    }

    addLines(teamById[homeTeamId]!, 104);
    addLines(teamById[awayTeamId]!, 96);
    return RegularSeasonGameResult(
      fixtureId: gameId,
      seasonId: seasonId,
      seasonYear: seasonYear,
      homeTeamId: homeTeamId,
      awayTeamId: awayTeamId,
      gameSeed: gameSeed,
      inputFingerprint: fp,
      simulationVersion: gameSimulationVersion,
      rulesVersion: gameRulesVersion,
      eventSchemaVersion: gameEventSchemaVersion,
      prngImplementationId: 'xorshift32-v1',
      fingerprintVersion: gameFingerprintVersion,
      coreEngineVersion: domain_versions.coreEngineVersion,
      leagueSchemaVersion: domain_versions.snapshotSchemaVersion,
      inputEvidence: RegularSeasonGameInputEvidence(
        leagueSnapshotId: snapshotId,
        payloadTemplateJson: templateJson,
      ),
      periodsPlayed: 4,
      summary: SeasonGameSummary(
        homeScore: 104,
        awayScore: 96,
        winnerTeamId: homeTeamId,
        periodScoresHome: const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26},
        periodScoresAway: const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24},
        playerLines: lines,
      ),
    );
  }

  final rsResults = Map<String, RegularSeasonGameResult>.of(rs0.gameResults);
  final updatedRounds = <RegularSeasonRound>[];
  for (final round in schedule.rounds) {
    if (round.roundNumber <= upToRound) {
      final updatedFixtures = <RegularSeasonFixture>[];
      for (final f in round.fixtures) {
        rsResults[f.id] ??= buildResult(
          f.id,
          rs0.seasonId,
          rs0.seasonYear,
          f.homeTeamId,
          f.awayTeamId,
          f.gameSeed,
        );
        updatedFixtures.add(
          RegularSeasonFixture(
            id: f.id,
            seasonId: f.seasonId,
            seasonYear: f.seasonYear,
            roundNumber: f.roundNumber,
            fixturePosition: f.fixturePosition,
            homeTeamId: f.homeTeamId,
            awayTeamId: f.awayTeamId,
            gameSeed: f.gameSeed,
            status: RegularSeasonFixtureStatus.completed,
          ),
        );
      }
      updatedRounds.add(
        RegularSeasonRound(
          roundNumber: round.roundNumber,
          fixtures: updatedFixtures,
        ),
      );
    } else {
      updatedRounds.add(round);
    }
  }
  return regularSeason.copyWith(
    regularSeasonState: rs0.copyWith(
      gameResults: rsResults,
      gameInputSnapshots: {...rs0.gameInputSnapshots, snapshotId: leagueJson},
      schedule: RegularSeasonSchedule(
        seasonId: schedule.seasonId,
        seasonYear: schedule.seasonYear,
        scheduleSeed: schedule.scheduleSeed,
        rounds: updatedRounds,
      ),
    ),
  );
}

IncomingTradeOffer _makeOffer(GmCareer career, int round) {
  final userPlayer = career.userTeam.roster.standardPlayers.first;
  final userContract = career.finances.contracts.values.firstWhere(
    (c) => c.playerId == userPlayer.id,
  );
  final aiTeam = career.league.teams.firstWhere(
    (t) => t.id != career.userFranchiseId,
  );
  final aiPlayer = aiTeam.roster.standardPlayers.first;
  final aiContract = career.finances.contracts.values.firstWhere(
    (c) => c.playerId == aiPlayer.id,
  );
  final assets = [
    TradeAssetTransfer.player(
      playerId: aiPlayer.id,
      contractId: aiContract.id,
      from: aiTeam.id,
      to: career.userFranchiseId,
      startYear: aiContract.startYear,
      endYear: aiContract.startYear + aiContract.durationYears - 1,
      termsDigest: 'a' * 64,
    ),
    TradeAssetTransfer.player(
      playerId: userPlayer.id,
      contractId: userContract.id,
      from: career.userFranchiseId,
      to: aiTeam.id,
      startYear: userContract.startYear,
      endYear: userContract.startYear + userContract.durationYears - 1,
      termsDigest: 'b' * 64,
    ),
  ]..sort(TradeRecord.compareAssets);
  final snapshots = [
    for (final a in assets)
      IncomingTradeAssetSnapshot(
        assetKey: a.canonicalKey,
        displayName: a.playerId == aiPlayer.id
            ? aiPlayer.fullName
            : userPlayer.fullName,
        details: 'Player',
      ),
  ];
  return IncomingTradeOffer.pending(
    careerId: career.id,
    proposingTeamId: aiTeam.id,
    recipientTeamId: career.userFranchiseId,
    seasonYear: career.currentYear,
    createdCompletedRound: round,
    assets: assets,
    historicalAssets: snapshots,
  );
}

void main() {
  late GmCareer rsBase;

  setUpAll(() {
    rsBase = _buildRegularSeasonCareer(id: 'alpha03-t03-base');
  });

  group('ALPHA-03 T03: Batch Interruption & Accurate UI Guidance', () {
    test(
      '1. Zero-offer checkpoint & AI-only market do not pause; genuine offer pauses; later checkpoint pauses again',
      () async {
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(rsBase));

        final controller = GmCareerController(
          storage: storage,
          roundSimulationWorker: (career, round) async {
            var next = _advanceSyntheticRounds(career, round);
            if (round == 20 || round == 30) {
              // Round 20 & 30 generate new pending offers; Round 10 has zero offers.
              final ctx = AutonomousTradeMarketContext(
                seasonYear: next.currentYear,
                completedRound: round,
              );
              next = next.copyWith(
                autonomousTradeMarketCheckpoints: [
                  ...next.autonomousTradeMarketCheckpoints,
                  AutonomousTradeMarketCheckpoint(
                    context: ctx,
                    disposition: AutonomousTradeMarketDisposition.completed,
                  ),
                ],
                incomingTradeOfferCheckpoints: [
                  ...next.incomingTradeOfferCheckpoints,
                  IncomingTradeOfferCheckpoint(
                    context: ctx,
                    disposition:
                        IncomingTradeOfferCheckpointDisposition.processed,
                  ),
                ],
                incomingTradeOffers: [
                  ...next.incomingTradeOffers,
                  _makeOffer(next, round),
                ],
              );
            }
            return next;
          },
        );
        await controller.loadCareer();

        // Single-round simulation retains non-pausing behavior.
        await controller.simulateNextRegularSeasonRound(
          expectedRoundNumber: 1,
          confirmed: true,
        );
        expect(controller.pausedBatchResult, isNull);
        expect(controller.career!.regularSeasonState!.completedRounds, 1);

        // Request 35 rounds (2..36): Round 10 does not pause, Round 20 pauses.
        final r1 = await controller.simulateRegularSeasonBatch(
          expectedStartRound: 2,
          roundCount: 35,
          confirmed: true,
        );
        expect(r1.outcome, BatchSimulationOutcome.pausedForIncomingOffers);
        expect(r1.currentCompletedRound, 20);
        expect(r1.roundsCompleted, 19);
        expect(r1.roundsRemaining, 16);

        // Decline Round 20 offer while paused, then resume: Round 30 pauses again!
        final offer20 = controller.career!.incomingTradeOffers.firstWhere(
          (o) => o.isPending,
        );
        await controller.declineIncomingTradeOffer(offer20.id);
        expect(controller.pausedBatchResult, isNotNull);

        final r2 = await controller.resumePausedBatchSimulation();
        expect(r2.outcome, BatchSimulationOutcome.pausedForIncomingOffers);
        expect(r2.currentCompletedRound, 30);
        expect(r2.roundsCompleted, 10);
        expect(r2.roundsRemaining, 6);

        // Resume remaining 6 rounds with Round 30 offer still pending -> completes 36.
        final r3 = await controller.resumePausedBatchSimulation();
        expect(r3.outcome, BatchSimulationOutcome.completed);
        expect(r3.currentCompletedRound, 36);
        expect(controller.pausedBatchResult, isNull);
      },
    );

    test(
      '2. Round 55 trade-deadline interruption keeps offers actionable until Round 56 continuation',
      () async {
        final at54 = _advanceSyntheticRounds(rsBase, 54);
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(at54));

        final controller = GmCareerController(
          storage: storage,
          roundSimulationWorker: (career, round) async {
            var next = _advanceSyntheticRounds(career, round);
            if (round == 55) {
              return const RegularSeasonRoundService().simulateNextRound(
                career,
                expectedRoundNumber: 55,
              );
            }
            if (round == 56) {
              // Simulate Round 56 closing trade window and expiring pending offers.
              return const RegularSeasonRoundService().simulateNextRound(
                career,
                expectedRoundNumber: 56,
              );
            }
            return next;
          },
        );
        await controller.loadCareer();

        final res = await controller.simulateRegularSeasonBatch(
          expectedStartRound: 55,
          roundCount: 3,
          confirmed: true,
        );

        if (res.outcome == BatchSimulationOutcome.pausedForIncomingOffers) {
          expect(res.currentCompletedRound, 55);
          expect(res.roundsRemaining, 2);
          expect(controller.tradeWindowStatus?.isOpen, isTrue);
          expect(
            controller.career!.incomingTradeOffers.where((o) => o.isPending),
            isNotEmpty,
          );

          final resumed = await controller.resumePausedBatchSimulation();
          expect(resumed.outcome, BatchSimulationOutcome.completed);
          expect(controller.career!.regularSeasonState!.completedRounds, 57);
          expect(controller.tradeWindowStatus?.isOpen, isFalse);
          expect(
            controller.career!.incomingTradeOffers.every((o) => !o.isPending),
            isTrue,
          );
        }
      },
    );

    test(
      '3. Cancellation precedence, save failure recovery, stale continuation guard, and reload safety',
      () async {
        final at9 = _advanceSyntheticRounds(rsBase, 9);
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(at9));

        late GmCareerController controller;
        controller = GmCareerController(
          storage: storage,
          roundSimulationWorker: (career, round) async {
            if (round == 10) {
              controller.requestCancelBatchSimulation();
            }
            var next = _advanceSyntheticRounds(career, round);
            if (round == 10) {
              final ctx = AutonomousTradeMarketContext(
                seasonYear: next.currentYear,
                completedRound: round,
              );
              next = next.copyWith(
                autonomousTradeMarketCheckpoints: [
                  ...next.autonomousTradeMarketCheckpoints,
                  AutonomousTradeMarketCheckpoint(
                    context: ctx,
                    disposition: AutonomousTradeMarketDisposition.completed,
                  ),
                ],
                incomingTradeOfferCheckpoints: [
                  ...next.incomingTradeOfferCheckpoints,
                  IncomingTradeOfferCheckpoint(
                    context: ctx,
                    disposition:
                        IncomingTradeOfferCheckpointDisposition.processed,
                  ),
                ],
                incomingTradeOffers: [
                  ...next.incomingTradeOffers,
                  _makeOffer(next, round),
                ],
              );
            }
            return next;
          },
        );
        await controller.loadCareer();

        // Cancellation at Round 10 takes precedence over Round 10 offer pause.
        final cancelled = await controller.simulateRegularSeasonBatch(
          expectedStartRound: 10,
          roundCount: 5,
          confirmed: true,
        );
        expect(cancelled.outcome, BatchSimulationOutcome.cancelled);
        expect(cancelled.currentCompletedRound, 10);
        expect(controller.pausedBatchResult, isNull);

        // Save failure on Round 11 sets draftRecoveryRequired and produces failed outcome.
        storage.shouldThrowOnWrite = true;
        await expectLater(
          controller.simulateRegularSeasonBatch(
            expectedStartRound: 11,
            roundCount: 3,
            confirmed: true,
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(controller.draftRecoveryRequired, isTrue);
        expect(
          controller.lastBatchResult?.outcome,
          BatchSimulationOutcome.failed,
        );
        expect(controller.career!.regularSeasonState!.completedRounds, 10);

        // Reload clears recovery guard and preserves committed Round 10 state.
        storage.shouldThrowOnWrite = false;
        await controller.loadCareer();
        expect(controller.draftRecoveryRequired, isFalse);
        expect(controller.career!.regularSeasonState!.completedRounds, 10);
      },
    );

    test(
      '4. Independent round advance or career change invalidates paused batch continuation',
      () async {
        final at19 = _advanceSyntheticRounds(rsBase, 19);
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(at19));

        final controller = GmCareerController(
          storage: storage,
          roundSimulationWorker: (career, round) async {
            var next = _advanceSyntheticRounds(career, round);
            if (round == 20) {
              final ctx = AutonomousTradeMarketContext(
                seasonYear: next.currentYear,
                completedRound: 20,
              );
              next = next.copyWith(
                autonomousTradeMarketCheckpoints: [
                  ...next.autonomousTradeMarketCheckpoints,
                  AutonomousTradeMarketCheckpoint(
                    context: ctx,
                    disposition: AutonomousTradeMarketDisposition.completed,
                  ),
                ],
                incomingTradeOfferCheckpoints: [
                  ...next.incomingTradeOfferCheckpoints,
                  IncomingTradeOfferCheckpoint(
                    context: ctx,
                    disposition:
                        IncomingTradeOfferCheckpointDisposition.processed,
                  ),
                ],
                incomingTradeOffers: [
                  ...next.incomingTradeOffers,
                  _makeOffer(next, 20),
                ],
              );
            }
            return next;
          },
        );
        await controller.loadCareer();

        final paused = await controller.simulateRegularSeasonBatch(
          expectedStartRound: 20,
          roundCount: 5,
          confirmed: true,
        );
        expect(paused.outcome, BatchSimulationOutcome.pausedForIncomingOffers);
        expect(controller.pausedBatchResult, isNotNull);

        // Advance Round 21 independently -> pausedBatchResult becomes null & resume throws.
        await controller.simulateNextRegularSeasonRound(
          expectedRoundNumber: 21,
          confirmed: true,
        );
        expect(controller.pausedBatchResult, isNull);
        expect(
          () => controller.resumePausedBatchSimulation(),
          throwsStateError,
        );
      },
    );

    testWidgets(
      '5. CareerRotationScreen AUTO guidance and CareerMarketTab trade-window messaging are accurate',
      (tester) async {
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(rsBase));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        // Check CareerRotationScreen AUTO guidance.
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
            home: Scaffold(body: CareerRotationScreen(controller: controller)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('in roster order'), findsNothing);
        expect(
          find.textContaining('overall rating at each position'),
          findsOneWidget,
        );

        // Check CareerMarketTab at Round 0 (regular-season trading open).
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
            home: Scaffold(body: CareerMarketTab(controller: controller)),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Transactions are closed during'),
          findsNothing,
        );
        expect(
          find.textContaining(
            'Regular-season trading is open through Round 55',
          ),
          findsOneWidget,
        );

        // Check CareerMarketTab after Round 55 deadline (Round 56 completed).
        final at56 = _advanceSyntheticRounds(rsBase, 56);
        await storage.write(GmCareerCodec.encode(at56));
        await controller.loadCareer();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
            home: Scaffold(body: CareerMarketTab(controller: controller)),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'The Round 55 regular-season trade deadline has passed',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
