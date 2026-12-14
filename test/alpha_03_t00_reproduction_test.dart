import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/rookie_signing_screen.dart';
import 'package:basketball_manager/features/career/trade_inbox_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const _seedA = 20261028;
const _userTeam = TeamId('team-1');

GmCareer _buildCompletedDraftCareer({
  required String id,
  required int seed,
  TeamId userTeam = _userTeam,
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: userTeam,
      selectedSituation: FranchiseSituation.tanking,
      seed: seed,
    ),
  );
  var career = GmCareer.fromSetupResult(setup, id: id);
  const draftService = DraftExecutionService();
  career = draftService.startDraft(career);
  while (!career.draftExecutionState.isCompleted) {
    if (career.draftExecutionState.isHumanTurn(
      order: career.draftOrder,
      userTeamId: career.userFranchiseId,
    )) {
      final pick = career.draftClass.prospects.firstWhere(
        (p) => !career.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      career = draftService.makeHumanSelection(
        career: career,
        prospectId: pick.id,
      );
    } else {
      career = draftService.executeAiSelection(career);
    }
  }
  return career;
}

GmCareer _buildRegularSeasonCareer({
  required String id,
  required int seed,
  TeamId userTeam = _userTeam,
}) {
  var c = _buildCompletedDraftCareer(id: id, seed: seed, userTeam: userTeam);
  const signingService = RookieSigningService();
  const aiSigningService = RookieAiSigningService();
  const marketService = FreeAgentMarketService();
  const clearanceService = OffseasonClearanceService();
  const hardshipService = HardshipSettlementService();
  const rsEntryService = RegularSeasonEntryService();
  const rsScheduleService = RegularSeasonScheduleService();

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

GmCareer _buildCompletedYear1({
  required String id,
  TeamId userTeam = _userTeam,
}) {
  var c = _buildRegularSeasonCareer(id: id, seed: _seedA, userTeam: userTeam);
  const adapter = RegularSeasonGameAdapter();
  final simLeague = adapter.simulationLeagueFor(c);
  final rs0 = c.regularSeasonState!;
  final schedule = rs0.schedule!;
  final sampleInput = adapter.createGameInput(
    c,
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
    int gameSeed, {
    bool homeWins = true,
  }) {
    final input = adapter.createGameInput(
      c,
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

    addLines(teamById[homeTeamId]!, homeWins ? 104 : 96);
    addLines(teamById[awayTeamId]!, homeWins ? 96 : 104);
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
        homeScore: homeWins ? 104 : 96,
        awayScore: homeWins ? 96 : 104,
        winnerTeamId: homeWins ? homeTeamId : awayTeamId,
        periodScoresHome: homeWins
            ? const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26}
            : const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24},
        periodScoresAway: homeWins
            ? const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24}
            : const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26},
        playerLines: lines,
      ),
    );
  }

  final rsResults = <String, RegularSeasonGameResult>{};
  final updatedRounds = <RegularSeasonRound>[];
  for (final round in schedule.rounds) {
    final updatedFixtures = <RegularSeasonFixture>[];
    for (final f in round.fixtures) {
      rsResults[f.id] = buildResult(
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
  }
  c = c.copyWith(
    regularSeasonState: rs0.copyWith(
      gameResults: rsResults,
      gameInputSnapshots: {snapshotId: leagueJson},
      schedule: RegularSeasonSchedule(
        seasonId: schedule.seasonId,
        seasonYear: schedule.seasonYear,
        scheduleSeed: schedule.scheduleSeed,
        rounds: updatedRounds,
      ),
    ),
  );
  c = const PlayInEntryService().enter(c);
  for (var g = 1; g <= 3; g++) {
    final pi = c.playInState!;
    final fix = pi.fixture(gameNumber: g, scheduleSeed: rs0.scheduleSeed)!;
    final res = buildResult(
      fix.id,
      pi.seasonId,
      pi.seasonYear,
      fix.homeTeamId,
      fix.awayTeamId,
      fix.gameSeed,
    );
    c = c.copyWith(
      playInState: pi.withResult(
        result: res,
        leagueSnapshotJson: leagueJson,
        scheduleSeed: rs0.scheduleSeed,
      ),
    );
  }
  c = const PlayoffEntryService().enter(c);
  while (!c.playoffState!.isComplete) {
    final po = c.playoffState!;
    final resList = <RegularSeasonGameResult>[];
    for (final g in po.nextEligibleGames) {
      final slot = po.seriesAt(g.seriesIndex);
      resList.add(
        buildResult(
          g.id,
          po.seasonId,
          po.seasonYear,
          g.homeTeamId,
          g.awayTeamId,
          g.gameSeed,
          homeWins: g.homeTeamId == slot.firstTeamId,
        ),
      );
    }
    c = c.copyWith(
      playoffState: po.withResults(
        results: resList,
        addedSnapshots: {snapshotId: leagueJson},
        scheduleSeed: rs0.scheduleSeed,
        franchiseIds: [for (final t in rs0.openingTeams) t.teamId],
      ),
    );
  }
  return c;
}

void main() {
  group('ALPHA-03 T00 Defect Reproductions', () {
    test(
      '1. Career replacement preserves previous career backup/archive and allows new career rollover (T01 fixed)',
      timeout: const Timeout(Duration(minutes: 2)),
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t00_archive_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final storage = FileGmCareerStorage(directoryPath: tempDir.path);
        final careerA = _buildCompletedYear1(id: 'career-a');
        final careerB = _buildCompletedYear1(
          id: 'career-b',
          userTeam: const TeamId('team-2'),
        );

        // 1-2. Career A completes Season 1 and archives it in the default slot.
        await storage.write(GmCareerCodec.encode(careerA));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        await controller.continueToNextSeason(confirmed: true);
        expect(controller.career!.currentYear, 2);
        expect(
          await storage.hasArchive(seasonYear: 1, careerId: 'career-a'),
          isTrue,
        );

        // 3. Replace Career A with Career B through startCareer (retains Career A backup).
        await controller.startCareer(
          const CareerSetupService().generate(
            const CareerSetupRequest(
              selectedTeamId: TeamId('team-2'),
              selectedSituation: FranchiseSituation.tanking,
              seed: _seedA,
            ),
          ),
        );
        expect(await controller.listReplacedCareerIds(), contains('career-a'));
        expect(
          await storage.readReplacedCareerBackup(careerId: 'career-a'),
          isNotNull,
        );

        // 4-5. Career B completes Season 1 and rolls over to Season 2 without conflict.
        await storage.replaceActiveCareer(GmCareerCodec.encode(careerB));
        await controller.loadCareer();
        await controller.continueToNextSeason(confirmed: true);
        expect(controller.career!.currentYear, 2);
        expect(controller.career!.id, 'career-b');

        // 6-8. Both Year 1 archives are distinct, readable, and isolated; reload preserves Career B.
        final archiveA = await storage.readArchive(
          seasonYear: 1,
          careerId: 'career-a',
        );
        final archiveB = await storage.readArchive(
          seasonYear: 1,
          careerId: 'career-b',
        );
        expect(archiveA, isNotNull);
        expect(archiveB, isNotNull);
        expect(archiveA, isNot(equals(archiveB)));
        expect(
          await storage.hasArchive(seasonYear: 1, careerId: 'career-b'),
          isTrue,
        );

        final reloaded = GmCareerController(storage: storage);
        await reloaded.loadCareer();
        expect(reloaded.career!.id, 'career-b');
        expect(reloaded.career!.currentYear, 2);
        final loadedBArchive = await reloaded.loadSeasonArchive(1);
        expect(loadedBArchive.careerId, 'career-b');
      },
    );

    testWidgets(
      '2. Leaving human draft right unsigned allows AI rookie signing in Home UI and offseason progression (T02 fixed)',
      (tester) async {
        final career = _buildCompletedDraftCareer(
          id: 'alpha03-t00-unsigned',
          seed: _seedA,
        );
        final userUnsignedCount = career.unsignedDraftRights
            .where((r) => r.owningTeamId == career.userFranchiseId)
            .length;
        expect(userUnsignedCount, greaterThan(0));
        expect(
          const RookieAiSigningService().pendingRights(career),
          isNotEmpty,
        );

        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(career));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
            home: Scaffold(
              body: CareerHomeScreen(
                controller: controller,
                onSelectTab: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ctaFinder = find.byKey(const ValueKey('home-primary-cta'));
        expect(ctaFinder, findsOneWidget);
        final ctaText = tester.widget<Text>(
          find.descendant(of: ctaFinder, matching: find.byType(Text)).first,
        );
        expect(ctaText.data?.toLowerCase(), 'resolve ai rookie signing');
        expect(
          find.byKey(const ValueKey('home-secondary-rookie-signing')),
          findsOneWidget,
        );

        // Tap Resolve AI Rookie Signing while human draft rights remain unsigned.
        await tester.tap(ctaFinder);
        await tester.pumpAndSettle();

        expect(
          const RookieAiSigningService().pendingRights(controller.career!),
          isEmpty,
        );
        expect(
          controller.career!.unsignedDraftRights
              .where(
                (r) => r.owningTeamId == controller.career!.userFranchiseId,
              )
              .length,
          userUnsignedCount,
        );
      },
    );

    testWidgets(
      '3. Carried/acquired draft right is visible and signable in GmRookieSigningScreen (T02 fixed)',
      (tester) async {
        final completedYear1 = _buildCompletedYear1(id: 'alpha03-t00-carried');
        final year2 = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: completedYear1)
            .rolloverResult
            .nextCareer;

        const prospectId = PlayerId('carried-prospect-y1-1');
        final carried = CarriedUnsignedProspect(
          playerId: prospectId,
          firstName: 'Carried',
          lastName: 'Prospect',
          position: Position.pg,
          attributes: year2.userTeam.roster.standardPlayers.first.attributes,
          age: 21,
          potential: 84,
          trajectory: DevelopmentTrajectory.steady,
          draftSeasonYear: 1,
          overallPick: 18,
          projectedRank: 20,
          estimatedPotentialGrade: 'B+',
          estimatedPotentialRange: '80-88',
        );
        final carriedRights = DraftRights(
          prospectId: prospectId,
          owningTeamId: year2.userFranchiseId,
          overallPick: 18,
          seasonYear: 1,
        );
        final withCarried = year2.copyWith(
          careerDraftRights: {
            ...year2.careerDraftRights,
            prospectId.value: carriedRights,
          },
          carriedUnsignedProspects: {
            ...year2.carriedUnsignedProspects,
            prospectId.value: carried,
          },
        );

        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(withCarried));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          MaterialApp(home: GmRookieSigningScreen(controller: controller)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Carried Prospect'), findsOneWidget);
        expect(find.textContaining('Carried Rights • Year 1'), findsOneWidget);

        await tester.tap(
          find.byKey(
            ValueKey('rookie-sign-button-carried-${prospectId.value}'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('signing-financial-terms')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('confirm-signing')));
        await tester.pumpAndSettle();

        expect(
          controller.career!.userTeam.roster.standardPlayers.any(
            (p) => p.id == prospectId,
          ),
          isTrue,
        );
        expect(
          controller.career!.careerDraftRights.containsKey(prospectId.value),
          isFalse,
        );
      },
    );

    testWidgets(
      '4. Batch simulation pauses at Round 10 on genuine incoming offers, opens Trade Inbox, and resumes to Round 15 (T03 fixed)',
      (tester) async {
        final rsCareer = _buildRegularSeasonCareer(
          id: 'alpha03-t00-batch',
          seed: _seedA,
        );
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(rsCareer));

        final controller = GmCareerController(
          storage: storage,
          roundSimulationWorker: (career, expectedRound) async =>
              const RegularSeasonRoundService().simulateNextRound(
                career,
                expectedRoundNumber: expectedRound,
              ),
        );
        await controller.loadCareer();

        // 1-5. Request 15-round batch; production Round 10 generates genuine offers and pauses.
        final pauseResult = (await tester.runAsync(
          () => controller.simulateRegularSeasonBatch(
            expectedStartRound: 1,
            roundCount: 15,
            confirmed: true,
          ),
        ))!;

        expect(
          pauseResult.outcome,
          BatchSimulationOutcome.pausedForIncomingOffers,
        );
        expect(pauseResult.roundsCompleted, 10);
        expect(pauseResult.roundsRemaining, 5);
        expect(pauseResult.currentCompletedRound, 10);
        expect(pauseResult.newPendingOfferIds, isNotEmpty);
        expect(controller.career!.regularSeasonState!.completedRounds, 10);
        expect(
          controller.career!.incomingTradeOffers.where((o) => o.isPending),
          isNotEmpty,
        );

        // 6-9. Mount CareerHomeScreen, inspect Trade Inbox without auto-resuming, return, then resume.
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
            home: Scaffold(
              body: CareerHomeScreen(
                controller: controller,
                onSelectTab: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('home-batch-paused-card')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('batch-pause-open-inbox')));
        await tester.pumpAndSettle();
        expect(find.byType(TradeInboxScreen), findsOneWidget);

        // Return from Trade Inbox without accepting/declining; batch stays paused.
        Navigator.of(tester.element(find.byType(TradeInboxScreen))).pop();
        await tester.pumpAndSettle();
        expect(controller.pausedBatchResult, isNotNull);
        expect(controller.career!.regularSeasonState!.completedRounds, 10);

        // 10-12. Explicitly resume remaining 5 rounds; existing pending offers do NOT re-interrupt.
        final resumeButton = find.byKey(const ValueKey('batch-pause-resume'));
        await tester.ensureVisible(resumeButton);
        expect(resumeButton, findsOneWidget);
        await tester.runAsync(() => controller.resumePausedBatchSimulation());
        await tester.pump();

        expect(
          controller.lastBatchResult?.outcome,
          BatchSimulationOutcome.completed,
        );
        expect(controller.career!.regularSeasonState!.completedRounds, 15);
        expect(controller.pausedBatchResult, isNull);
      },
    );
  });
}
