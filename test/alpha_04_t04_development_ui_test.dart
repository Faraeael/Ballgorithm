import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_player_profile_screen.dart';
import 'package:basketball_manager/features/career/career_shell_scaffold.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/offseason_overview_screen.dart';
import 'package:basketball_manager/features/career/player_development_report_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

class _FailingWriteFileStorage extends FileGmCareerStorage {
  _FailingWriteFileStorage({required super.directoryPath});

  bool failNextActiveWrite = false;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (failNextActiveWrite) {
      failNextActiveWrite = false;
      throw const GmCareerStorageException('Simulated active save failure');
    }
    return super.write(data, slot: slot);
  }
}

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

Widget _wrapWithTheme(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    key: UniqueKey(),
    theme: buildHardwoodCommandTheme(),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: child,
  );
}

void main() {
  late GmCareer completedYear1;
  late GmCareer rolledYear2;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    final initial = GmCareer.fromSetupResult(setup, id: 'alpha04-t04-e2e');
    completedYear1 = _completeSeasonFromOpeningOffseason(initial);
    rolledYear2 = const SeasonRolloverService()
        .prepareArchiveAndRollover(current: completedYear1)
        .rolloverResult
        .nextCareer;
  });

  group('ALPHA-04 T04: Development Report, Roster Indicators & Profile History', () {
    test(
      'genuine rollover persists developmentHistory to FileGmCareerStorage and reloads cleanly',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'alpha04_t04_rollover_disk_',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final storage = FileGmCareerStorage(directoryPath: tempDir.path);
        await storage.write(GmCareerCodec.encode(completedYear1));

        final writerController = GmCareerController(storage: storage);
        await writerController.loadCareer();
        await writerController.continueToNextSeason(confirmed: true);
        expect(writerController.career!.currentYear, 2);
        expect(writerController.career!.developmentHistory.length, 1);

        final reloadedController = GmCareerController(storage: storage);
        await reloadedController.loadCareer();
        expect(reloadedController.career!.currentYear, 2);
        expect(reloadedController.career!.developmentHistory.length, 1);
      },
      timeout: const Timeout(Duration(seconds: 90)),
    );

    testWidgets(
      'reloaded persisted rollover drives Home report, filters, detail sheet, roster badges & profile history',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(rolledYear2),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        final reloaded = controller.career!;
        expect(reloaded.currentYear, 2);
        expect(reloaded.developmentHistory.length, 1);

        await tester.pumpWidget(
          _wrapWithTheme(
            CareerShellScaffold(
              controller: controller,
              onReturnToMainMenu: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Offseason Home shows non-blocking Development Report entry point.
        final homeReportBtn = find.byKey(
          const ValueKey('home-development-report-button'),
        );
        expect(homeReportBtn, findsOneWidget);
        await tester.ensureVisible(homeReportBtn);
        await tester.tap(homeReportBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('player-development-report-screen')),
          findsOneWidget,
        );
        expect(find.textContaining('Season 1 →'), findsWidgets);
        expect(find.text('My Roster'), findsOneWidget);
        expect(find.text('League-Wide'), findsOneWidget);
        expect(find.text('My Unsigned Rights'), findsOneWidget);

        // Verify filter chips work.
        await tester.tap(find.text('Improved').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Declined').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').last);
        await tester.pumpAndSettle();

        // Tap first player row to open 12-attribute detail sheet.
        final firstRow = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('dev-report-row-'),
        );
        expect(firstRow, findsWidgets);
        await tester.ensureVisible(firstRow.first);
        await tester.tap(firstRow.first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('player-development-detail-sheet')),
          findsOneWidget,
        );
        final sheetScrollable = find.descendant(
          of: find.byKey(const ValueKey('player-development-detail-sheet')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('All 12 Attributes'),
          200,
          scrollable: sheetScrollable,
        );
        expect(find.text('All 12 Attributes'), findsOneWidget);
        // Never leak hidden internal fields.
        expect(find.textContaining('isBreakout'), findsNothing);
        expect(find.textContaining('Potential:'), findsNothing);

        // Close sheet and report screen.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Navigate to TEAM tab and verify roster indicator + profile history.
        await tester.tap(find.byKey(const ValueKey('nav-tab-team')));
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).last, const Offset(0, -350));
        await tester.pumpAndSettle();
        final anyRosterBadge = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'roster-dev-delta-',
              ),
        );
        expect(anyRosterBadge, findsWidgets);

        // Open player profile from that roster row.
        await tester.tap(anyRosterBadge.first);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('player-profile-development-history')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('player-dev-history-y1')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('player-dev-history-y1')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('player-development-detail-sheet')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'offseason overview button, multi-year profile progression, zero-OVR attribute shift, and traded/FA attribution',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final base = rolledYear2;
        final rosterPlayers = base.userTeam.roster.standardPlayers;
        final pMulti = rosterPlayers[0];
        final pZeroShift = rosterPlayers[1];
        final pMoved = rosterPlayers[2];

        PlayerDevelopmentEntry makeEntry(
          Player p, {
          required int age,
          required DevelopmentPopulation pop,
          TeamId? teamId,
          Map<String, int> deltas = const {'threePoint': 6, 'athleticism': -6},
        }) {
          final fullDeltas = <String, int>{
            for (final k in const [
              'athleticism',
              'stamina',
              'threePoint',
              'midrange',
              'freeThrow',
              'ballHandling',
              'passing',
              'insideScoring',
              'perimeterDefense',
              'interiorDefense',
              'rebounding',
              'basketballIQ',
            ])
              k: deltas[k] ?? 0,
          };
          final updatedAttrs = PlayerAttributes(
            insideScoring:
                (p.attributes.insideScoring + fullDeltas['insideScoring']!)
                    .clamp(0, 100),
            midrange: (p.attributes.midrange + fullDeltas['midrange']!).clamp(
              0,
              100,
            ),
            threePoint: (p.attributes.threePoint + fullDeltas['threePoint']!)
                .clamp(0, 100),
            freeThrow: (p.attributes.freeThrow + fullDeltas['freeThrow']!)
                .clamp(0, 100),
            ballHandling:
                (p.attributes.ballHandling + fullDeltas['ballHandling']!).clamp(
                  0,
                  100,
                ),
            passing: (p.attributes.passing + fullDeltas['passing']!).clamp(
              0,
              100,
            ),
            perimeterDefense:
                (p.attributes.perimeterDefense +
                        fullDeltas['perimeterDefense']!)
                    .clamp(0, 100),
            interiorDefense:
                (p.attributes.interiorDefense + fullDeltas['interiorDefense']!)
                    .clamp(0, 100),
            rebounding: (p.attributes.rebounding + fullDeltas['rebounding']!)
                .clamp(0, 100),
            athleticism: (p.attributes.athleticism + fullDeltas['athleticism']!)
                .clamp(0, 100),
            basketballIQ:
                (p.attributes.basketballIQ + fullDeltas['basketballIQ']!).clamp(
                  0,
                  100,
                ),
            stamina: (p.attributes.stamina + fullDeltas['stamina']!).clamp(
              0,
              100,
            ),
          );
          final actualDeltas = <String, int>{
            'insideScoring':
                updatedAttrs.insideScoring - p.attributes.insideScoring,
            'midrange': updatedAttrs.midrange - p.attributes.midrange,
            'threePoint': updatedAttrs.threePoint - p.attributes.threePoint,
            'freeThrow': updatedAttrs.freeThrow - p.attributes.freeThrow,
            'ballHandling':
                updatedAttrs.ballHandling - p.attributes.ballHandling,
            'passing': updatedAttrs.passing - p.attributes.passing,
            'perimeterDefense':
                updatedAttrs.perimeterDefense - p.attributes.perimeterDefense,
            'interiorDefense':
                updatedAttrs.interiorDefense - p.attributes.interiorDefense,
            'rebounding': updatedAttrs.rebounding - p.attributes.rebounding,
            'athleticism': updatedAttrs.athleticism - p.attributes.athleticism,
            'basketballIQ':
                updatedAttrs.basketballIQ - p.attributes.basketballIQ,
            'stamina': updatedAttrs.stamina - p.attributes.stamina,
          };
          return PlayerDevelopmentEntry(
            playerId: p.id,
            playerName: p.fullName,
            position: p.position,
            preAgingAge: age,
            population: pop,
            teamId: teamId,
            previousOverall: p.attributes.overallRating,
            updatedOverall: updatedAttrs.overallRating,
            previousPotential: 80,
            updatedPotential: 80,
            previousAttributes: p.attributes,
            attributeDeltas: actualDeltas,
            isBreakout: false,
          );
        }

        final career = base.copyWith(
          developmentHistory: [
            SeasonDevelopmentRecord(
              seasonYear: 1,
              policyVersion: 1,
              entries: [
                makeEntry(
                  pMulti,
                  age: 20,
                  pop: DevelopmentPopulation.rostered,
                  teamId: base.userFranchiseId,
                  deltas: const {'threePoint': 6, 'passing': 6},
                ),
                makeEntry(
                  pZeroShift,
                  age: 26,
                  pop: DevelopmentPopulation.rostered,
                  teamId: base.userFranchiseId,
                  deltas: const {'threePoint': 2, 'athleticism': -2},
                ),
                makeEntry(
                  pMoved,
                  age: 24,
                  pop: DevelopmentPopulation.freeAgent,
                  teamId: null,
                  deltas: const {'midrange': 6},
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

        // Offseason overview exposes non-blocking button.
        await tester.pumpWidget(
          _wrapWithTheme(GmOffseasonOverviewScreen(controller: controller)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('offseason-development-report-button')),
          findsOneWidget,
        );

        // Zero-OVR shift appears under Unchanged filter and detail shows +2 / -2.
        await tester.tap(
          find.byKey(const ValueKey('offseason-development-report-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Unchanged'));
        await tester.pumpAndSettle();
        expect(find.text(pZeroShift.fullName), findsOneWidget);
        await tester.tap(
          find.byKey(ValueKey('dev-report-row-${pZeroShift.id.value}')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Three-Point'), findsWidgets);
        expect(find.text('+2'), findsWidgets);
        expect(find.text('-2'), findsWidgets);

        // Multi-year profile progression strip & chronological rows (2 transitions).
        final multiHistory = [
          (
            seasonYear: 1,
            policyVersion: 1,
            entry: makeEntry(
              pMulti,
              age: 20,
              pop: DevelopmentPopulation.rostered,
              teamId: base.userFranchiseId,
              deltas: const {'threePoint': 6, 'passing': 6},
            ),
          ),
          (
            seasonYear: 2,
            policyVersion: 1,
            entry: makeEntry(
              pMulti,
              age: 21,
              pop: DevelopmentPopulation.rostered,
              teamId: base.userFranchiseId,
              deltas: const {'threePoint': 6, 'basketballIQ': 6},
            ),
          ),
        ];
        await tester.pumpWidget(
          _wrapWithTheme(
            CareerPlayerProfileScreen(
              dossier: RosteredPlayerDossier(
                player: pMulti,
                team: base.userTeam,
                category: RosterCategory.standard,
                currentYear: 3,
                isUserTeam: true,
                developmentHistory: multiHistory,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('OVR PROGRESSION'));
        expect(find.text('OVR PROGRESSION'), findsOneWidget);
        expect(find.text('Y1 Base'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('player-dev-history-y1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('player-dev-history-y2')),
          findsOneWidget,
        );

        // Roster shows FA attribution for moved player and omits players without entries.
        await tester.pumpWidget(
          _wrapWithTheme(
            CareerShellScaffold(
              controller: controller,
              onReturnToMainMenu: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav-tab-team')));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).last, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.textContaining('Y1→2 (FA)'), findsOneWidget);
        if (rosterPlayers.length > 3) {
          expect(
            find.byKey(
              ValueKey('roster-dev-delta-${rosterPlayers[3].id.value}'),
            ),
            findsNothing,
          );
        }
      },
    );

    testWidgets(
      'v33 empty state, DraftProspectPlayerDossier visibility protection, and failed rollover safety',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        final v33Like = GmCareer.fromSetupResult(setup, id: 'alpha04-t04-v33');
        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(v33Like),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        // Empty developmentHistory: Home button hidden, Profile shows truthful empty state.
        await tester.pumpWidget(
          _wrapWithTheme(
            CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('home-development-report-button')),
          findsNothing,
        );

        final firstPlayer = v33Like.userTeam.roster.standardPlayers.first;
        await tester.pumpWidget(
          _wrapWithTheme(
            CareerPlayerProfileScreen(
              dossier: RosteredPlayerDossier(
                player: firstPlayer,
                team: v33Like.userTeam,
                category: RosterCategory.standard,
                currentYear: 1,
                isUserTeam: true,
                developmentHistory: const [],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('player-profile-development-history')),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'No recorded offseason development transitions yet',
          ),
          findsOneWidget,
        );

        // DraftProspectPlayerDossier strictly omits developmentHistory & hidden fields.
        final prospect = v33Like.draftClass.prospects.first;
        final scoutingView = prospect.toPublicView();
        await tester.pumpWidget(
          _wrapWithTheme(
            CareerPlayerProfileScreen(
              dossier: DraftProspectPlayerDossier(
                prospect: scoutingView,
                currentYear: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('player-profile-development-history')),
          findsNothing,
        );
        expect(find.textContaining('isBreakout'), findsNothing);
      },
    );

    test(
      'failed rollover save does not publish developmentHistory or advance season',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'alpha04_t04_fail_disk_',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final storage = _FailingWriteFileStorage(directoryPath: tempDir.path);
        await storage.write(GmCareerCodec.encode(completedYear1));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        storage.failNextActiveWrite = true;
        await expectLater(
          controller.continueToNextSeason(confirmed: true),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(controller.career!.currentYear, 1);
        expect(controller.career!.developmentHistory, isEmpty);
      },
      timeout: const Timeout(Duration(seconds: 90)),
    );

    testWidgets(
      'responsive layouts (320x640, 360x740, 393x852, 720x900, 1280x800) and 1.5x text scale render without overflow',
      (tester) async {
        final base = rolledYear2;
        final p0 = base.userTeam.roster.standardPlayers.first;
        final career = base;
        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        const viewports = <({Size size, double scale})>[
          (size: Size(320, 640), scale: 1.0),
          (size: Size(360, 740), scale: 1.0),
          (size: Size(393, 852), scale: 1.0),
          (size: Size(720, 900), scale: 1.0),
          (size: Size(1280, 800), scale: 1.0),
          (size: Size(393, 852), scale: 1.5),
        ];

        for (final vp in viewports) {
          tester.view.physicalSize = vp.size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapWithTheme(
              PlayerDevelopmentReportScreen(controller: controller),
              textScale: vp.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            _wrapWithTheme(
              CareerPlayerProfileScreen(
                dossier: RosteredPlayerDossier(
                  player: p0,
                  team: base.userTeam,
                  category: RosterCategory.standard,
                  currentYear: 2,
                  isUserTeam: true,
                  developmentHistory: PlayerDevelopmentUiHelpers.historyFor(
                    career,
                    p0.id,
                  ),
                ),
              ),
              textScale: vp.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.reset);
      },
    );
  });
}
