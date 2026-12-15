import 'dart:convert';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_shell_scaffold.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/player_development_report_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

GmCareer _completeSeasonFromOpeningOffseason(GmCareer start) {
  var c = start;
  c = const DraftExecutionService().startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = const DraftExecutionService().makeHumanSelection(
        career: c,
        prospectId: pick.id,
      );
    } else {
      c = const DraftExecutionService().executeAiSelection(c);
    }
  }
  const aiSigning = RookieAiSigningService();
  c = aiSigning.initialize(c);
  while (aiSigning.pendingRights(c).isNotEmpty) {
    c = aiSigning.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId == c.userFranchiseId &&
        c.userTeam.roster.standardCount < 15) {
      c = const RookieSigningService().signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  if (c.userTeam.roster.standardCount < 14) {
    final needed = 14 - c.userTeam.roster.standardCount;
    final missingPos = Position.values
        .where((pos) => !c.userTeam.roster.covers(pos))
        .toList();
    var signed = 0;
    for (final pos in missingPos) {
      final fa = c.freeAgentPool.entries.firstWhere(
        (e) => e.player.position == pos,
      );
      c = const FreeAgentAcquisitionService().acquire(
        career: c,
        teamId: c.userFranchiseId,
        freeAgentId: fa.id,
        category: RosterCategory.standard,
        agreedFirstYearSalary: FinancialRules.minimumSalary,
        durationYears: 1,
      );
      signed++;
    }
    while (signed < needed) {
      final fa = c.freeAgentPool.entries.first;
      c = const FreeAgentAcquisitionService().acquire(
        career: c,
        teamId: c.userFranchiseId,
        freeAgentId: fa.id,
        category: RosterCategory.standard,
        agreedFirstYearSalary: FinancialRules.minimumSalary,
        durationYears: 1,
      );
      signed++;
    }
  }
  const market = FreeAgentMarketService();
  for (var round = 0; round < 2; round++) {
    c = market.startRound(c);
    c = market.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = market.resolveNext(c);
    }
  }
  const clearance = OffseasonClearanceService();
  const hardship = HardshipSettlementService();
  c = clearance.start(c);
  c = clearance.prepare(c);
  while (c.offseasonClearance.isResolvable) {
    c = clearance.resolveNext(c);
  }
  c = hardship.prepare(c, humanParticipationConfirmed: true);
  while (c.hardshipSettlement.isResolvable) {
    c = hardship.resolveNext(c);
  }
  c = clearance.markCleared(c);
  c = const RegularSeasonEntryService().start(c);
  c = const RegularSeasonScheduleService().generate(c);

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
    int gameSeed,
  ) {
    final input = adapter.createGameInput(
      c,
      gameId: gameId,
      homeTeamId: homeTeamId,
      awayTeamId: awayTeamId,
      seed: gameSeed,
      simulationLeague: simLeague,
    );
    final fp = GameFingerprint.of(input);
    final rawPayload = jsonEncode(GameFingerprint.canonicalPayload(input));
    final templateJson = rawPayload.replaceFirst(leagueJson, markerJson);
    final lines = <SeasonPlayerGameLine>[];
    void addLines(Team team, int totalPts) {
      final players = team.players.take(8).toList();
      final base = totalPts ~/ players.length;
      final rem = totalPts % players.length;
      for (var i = 0; i < players.length; i++) {
        final p = players[i];
        final pts = base + (i < rem ? 1 : 0);
        final fgm = pts ~/ 2;
        final ftm = pts % 2;
        lines.add(
          SeasonPlayerGameLine(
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
          ),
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
        playerLines: {for (final l in lines) l.playerId: l},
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
      schedule: RegularSeasonSchedule(
        seasonId: schedule.seasonId,
        seasonYear: schedule.seasonYear,
        scheduleSeed: schedule.scheduleSeed,
        rounds: updatedRounds,
      ),
      gameResults: rsResults,
      gameInputSnapshots: {snapshotId: leagueJson},
    ),
  );
  c = const PlayInEntryService().enter(c);
  for (var g = 1; g <= 3; g++) {
    c = const PlayInGameService().simulateGame(
      c,
      expectedGameId: '${c.regularSeasonState!.seasonId}-playin-g$g',
    );
  }
  c = const PlayoffEntryService().enter(c);
  while (!c.playoffState!.isComplete) {
    c = const PlayoffSlateService().simulateNextSlate(c);
  }
  return c;
}

PlayerDevelopmentEntry _buildValidEntry({
  required PlayerId id,
  required String name,
  required Position position,
  required PlayerAttributes previousAttributes,
  required int age,
  required DevelopmentPopulation population,
  required TeamId? teamId,
  int threePointDelta = 6,
  int passingDelta = 6,
}) {
  final updated = PlayerAttributes(
    insideScoring: previousAttributes.insideScoring,
    midrange: previousAttributes.midrange,
    threePoint: (previousAttributes.threePoint + threePointDelta).clamp(0, 100),
    freeThrow: previousAttributes.freeThrow,
    ballHandling: previousAttributes.ballHandling,
    passing: (previousAttributes.passing + passingDelta).clamp(0, 100),
    perimeterDefense: previousAttributes.perimeterDefense,
    interiorDefense: previousAttributes.interiorDefense,
    rebounding: previousAttributes.rebounding,
    athleticism: previousAttributes.athleticism,
    basketballIQ: previousAttributes.basketballIQ,
    stamina: previousAttributes.stamina,
  );
  return PlayerDevelopmentEntry(
    playerId: id,
    playerName: name,
    position: position,
    preAgingAge: age,
    population: population,
    teamId: teamId,
    previousOverall: previousAttributes.overallRating,
    updatedOverall: updated.overallRating,
    previousPotential: 82,
    updatedPotential: 82,
    previousAttributes: previousAttributes,
    attributeDeltas: {
      'insideScoring': 0,
      'midrange': 0,
      'threePoint': updated.threePoint - previousAttributes.threePoint,
      'freeThrow': 0,
      'ballHandling': 0,
      'passing': updated.passing - previousAttributes.passing,
      'perimeterDefense': 0,
      'interiorDefense': 0,
      'rebounding': 0,
      'athleticism': 0,
      'basketballIQ': 0,
      'stamina': 0,
    },
    isBreakout: false,
  );
}

Widget _wrap(Widget child) => MaterialApp(
  key: UniqueKey(),
  theme: buildHardwoodCommandTheme(),
  home: child,
);

void main() {
  late GmCareer rolledYear2;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    final initial = GmCareer.fromSetupResult(setup, id: 't05-audit');
    final completed = _completeSeasonFromOpeningOffseason(initial);
    rolledYear2 = const SeasonRolloverService()
        .prepareArchiveAndRollover(current: completed)
        .rolloverResult
        .nextCareer;
  });

  group('ALPHA-04 T05 Pre-Commit Audit: Visibility & Historical Attribution', () {
    testWidgets(
      'prospect visibility is enforced across League-Wide, My Unsigned Rights, filters, sorts, summary counts and detail sheet',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final base = rolledYear2;
        final rostered = base.userTeam.roster.standardPlayers.first;
        final freeAgent = base.freeAgentPool.entries.first.toPublicView();
        final humanProspect = base.draftClass.prospects[0];
        final foreignProspect = base.draftClass.prospects[1];
        final tradedProspect = base.draftClass.prospects[2];

        final career = base.copyWith(
          developmentHistory: [
            SeasonDevelopmentRecord(
              seasonYear: 1,
              policyVersion: 1,
              entries: [
                _buildValidEntry(
                  id: rostered.id,
                  name: rostered.fullName,
                  position: rostered.position,
                  previousAttributes: rostered.attributes,
                  age: 22,
                  population: DevelopmentPopulation.rostered,
                  teamId: const TeamId('team-1'),
                ),
                _buildValidEntry(
                  id: freeAgent.id,
                  name: freeAgent.fullName,
                  position: freeAgent.position,
                  previousAttributes: freeAgent.attributes,
                  age: 25,
                  population: DevelopmentPopulation.freeAgent,
                  teamId: null,
                ),
                _buildValidEntry(
                  id: humanProspect.id,
                  name: humanProspect.fullName,
                  position: humanProspect.position,
                  previousAttributes: humanProspect.attributes,
                  age: 19,
                  population: DevelopmentPopulation.unsignedProspect,
                  teamId: const TeamId('team-1'),
                ),
                _buildValidEntry(
                  id: foreignProspect.id,
                  name: foreignProspect.fullName,
                  position: foreignProspect.position,
                  previousAttributes: foreignProspect.attributes,
                  age: 20,
                  population: DevelopmentPopulation.unsignedProspect,
                  teamId: const TeamId('team-2'),
                ),
                _buildValidEntry(
                  id: tradedProspect.id,
                  name: tradedProspect.fullName,
                  position: tradedProspect.position,
                  previousAttributes: tradedProspect.attributes,
                  age: 20,
                  population: DevelopmentPopulation.unsignedProspect,
                  teamId: const TeamId('team-2'),
                ),
              ],
            ),
          ],
        );

        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          _wrap(PlayerDevelopmentReportScreen(controller: controller)),
        );
        await tester.pumpAndSettle();

        // League-Wide excludes all unsigned prospects (human, foreign, trade-acquired).
        await tester.tap(find.byKey(const ValueKey('dev-scope-leagueWide')));
        await tester.pumpAndSettle();
        expect(find.text(rostered.fullName), findsOneWidget);
        expect(find.text(freeAgent.fullName), findsOneWidget);
        expect(find.text(humanProspect.fullName), findsNothing);
        expect(find.text(foreignProspect.fullName), findsNothing);
        expect(find.text(tradedProspect.fullName), findsNothing);

        // My Unsigned Rights shows ONLY humanProspect (team-1 at dev boundary),
        // hides delta summary chips, delta filters, delta sorts, and exact deltas.
        await tester.tap(find.byKey(const ValueKey('dev-scope-userRights')));
        await tester.pumpAndSettle();
        expect(find.text(humanProspect.fullName), findsOneWidget);
        expect(find.text(foreignProspect.fullName), findsNothing);
        expect(find.text(tradedProspect.fullName), findsNothing);

        expect(
          find.byKey(const ValueKey('dev-summary-evaluated')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('dev-summary-improved')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('dev-summary-unchanged')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('dev-summary-declined')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('dev-filter-improved')), findsNothing);
        expect(find.textContaining('Scouted OVR'), findsOneWidget);
        expect(find.text('Scouted'), findsOneWidget);

        // Sort dropdown omits delta-based sorts in My Unsigned Rights.
        await tester.tap(find.byKey(const ValueKey('dev-report-sort')));
        await tester.pumpAndSettle();
        expect(find.text('Sort: Largest Improvement'), findsNothing);
        expect(find.text('Sort: Greatest Decline'), findsNothing);
        expect(find.text('Sort: Updated OVR'), findsWidgets);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Tapping an unsigned prospect row must NOT open the 12-attribute detail sheet.
        await tester.tap(
          find.byKey(ValueKey('dev-report-row-${humanProspect.id.value}')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('player-development-detail-sheet')),
          findsNothing,
        );
        expect(
          find.textContaining('hidden under scouting visibility rules'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'historical franchise and unsigned-right reports preserve boundary ownership after transfers while Team B roster shows Prev. team',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final base = rolledYear2;
        // Player currently on Team B (team-1) whose Season 1 dev record was on Team A (team-2).
        final transferredPlayer = base.userTeam.roster.standardPlayers.reduce(
          (a, b) =>
              a.attributes.overallRating >= b.attributes.overallRating ? a : b,
        );
        // Prospect whose Season 1 dev record was on Team A (team-2) even if rights later moved.
        final transferredProspect = base.draftClass.prospects.first;

        final devRecord = SeasonDevelopmentRecord(
          seasonYear: 1,
          policyVersion: 1,
          entries: [
            _buildValidEntry(
              id: transferredPlayer.id,
              name: transferredPlayer.fullName,
              position: transferredPlayer.position,
              previousAttributes: transferredPlayer.attributes,
              age: 23,
              population: DevelopmentPopulation.rostered,
              teamId: const TeamId('team-2'),
            ),
            _buildValidEntry(
              id: transferredProspect.id,
              name: transferredProspect.fullName,
              position: transferredProspect.position,
              previousAttributes: transferredProspect.attributes,
              age: 20,
              population: DevelopmentPopulation.unsignedProspect,
              teamId: const TeamId('team-2'),
            ),
          ],
        );

        final teamBCareer = base.copyWith(developmentHistory: [devRecord]);
        final teamBController = GmCareerController(
          storage: InMemoryGmCareerStorage({
            'default': GmCareerCodec.encode(teamBCareer),
          }),
        );
        await teamBController.loadCareer();

        // Team B's historical My Roster & My Unsigned Rights do NOT retroactively acquire Team A's players.
        await tester.pumpWidget(
          _wrap(PlayerDevelopmentReportScreen(controller: teamBController)),
        );
        await tester.pumpAndSettle();
        expect(find.text(transferredPlayer.fullName), findsNothing);
        await tester.tap(find.byKey(const ValueKey('dev-scope-userRights')));
        await tester.pumpAndSettle();
        expect(find.text(transferredProspect.fullName), findsNothing);

        // Team B's current roster indicator displays the historical change with (Prev. team).
        await tester.pumpWidget(
          _wrap(
            CareerShellScaffold(
              controller: teamBController,
              onReturnToMainMenu: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav-tab-team')));
        await tester.pumpAndSettle();
        final badgeFinder = find.byKey(
          ValueKey('roster-dev-delta-${transferredPlayer.id.value}'),
        );
        for (var i = 0; i < 6 && badgeFinder.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -250));
          await tester.pumpAndSettle();
        }
        expect(badgeFinder, findsOneWidget);
        expect(
          find.textContaining('Y1→2 (Prev. team)', findRichText: true),
          findsOneWidget,
        );

        // Team A (team-2) retains both players in its historical reports.
        final teamACareer = base.copyWith(
          userFranchiseId: const TeamId('team-2'),
          developmentHistory: [devRecord],
        );
        final teamAController = GmCareerController(
          storage: InMemoryGmCareerStorage({
            'default': GmCareerCodec.encode(teamACareer),
          }),
        );
        await teamAController.loadCareer();

        await tester.pumpWidget(
          _wrap(PlayerDevelopmentReportScreen(controller: teamAController)),
        );
        await tester.pumpAndSettle();
        expect(find.text(transferredPlayer.fullName), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('dev-scope-userRights')));
        await tester.pumpAndSettle();
        expect(find.text(transferredProspect.fullName), findsOneWidget);
      },
    );
  });
}
