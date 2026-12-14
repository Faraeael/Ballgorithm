import 'dart:convert';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/rookie_signing_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const _seed = 20261028;
const _userTeam = TeamId('team-1');

GmCareer _buildCompletedDraftCareer({
  required String id,
  TeamId userTeam = _userTeam,
  FranchiseSituation situation = FranchiseSituation.tanking,
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: userTeam,
      selectedSituation: situation,
      seed: _seed,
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

GmCareer _buildCompletedYear1({required String id}) {
  var c = _buildCompletedDraftCareer(id: id);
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

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  late GmCareer year2Base;

  setUpAll(() {
    final y1 = _buildCompletedYear1(id: 'alpha03-t02-y1');
    year2Base = const SeasonRolloverService()
        .prepareArchiveAndRollover(current: y1)
        .rolloverResult
        .nextCareer;
  });

  group('ALPHA-03 T02: Independent AI Rookie Signing & Carried Draft Rights', () {
    testWidgets(
      'Scenario A: Human deferral preserves unsigned right without contract/payroll and completes regular-season entry',
      (tester) async {
        _setViewport(tester, const Size(390, 844));
        final career = _buildCompletedDraftCareer(
          id: 't02-scenario-a',
          situation: FranchiseSituation.tanking,
        );
        final deferredRight = career.unsignedDraftRights.firstWhere(
          (r) => r.owningTeamId == career.userFranchiseId,
        );
        final initialPayroll = career.finances.cashPayrollFor(
          career.userFranchiseId,
          career.currentYear,
        );
        final initialRosterCount = career.userTeam.roster.totalContractedCount;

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

        // 1. Tap secondary Manage Rookie Signing, verify Keep Rights & Continue does not mutate state.
        await tester.tap(
          find.byKey(const ValueKey('home-secondary-rookie-signing')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Financial terms are not modeled'),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const ValueKey('rookie-signing-keep-rights')),
        );
        await tester.pumpAndSettle();

        expect(
          controller.career!.finances.cashPayrollFor(
            career.userFranchiseId,
            career.currentYear,
          ),
          initialPayroll,
        );
        expect(
          controller.career!.userTeam.roster.totalContractedCount,
          initialRosterCount,
        );

        // 2. Resolve AI rookie signing via Home primary CTA while human right stays unsigned.
        await tester.tap(find.byKey(const ValueKey('home-primary-cta')));
        await tester.pumpAndSettle();
        expect(
          const RookieAiSigningService().pendingRights(controller.career!),
          isEmpty,
        );

        // 3. Complete FA (sign 1 minimum FA if human team is below 13 standard players),
        // clearance, hardship, and enter regular season.
        const marketService = FreeAgentMarketService();
        const clearanceService = OffseasonClearanceService();
        const hardshipService = HardshipSettlementService();
        const rsEntryService = RegularSeasonEntryService();

        var c = controller.career!;
        for (var round = 0; round < 2; round++) {
          c = marketService.startRound(c);
          final needed =
              RosterRules.minRegularSeasonStandard -
              c.userTeam.roster.standardCount;
          if (needed > 0) {
            final candidates = c.freeAgentPool.entries.toList()
              ..sort(
                (a, b) => a.player.attributes.overallRating.compareTo(
                  b.player.attributes.overallRating,
                ),
              );
            for (var i = 0; i < needed && i < candidates.length; i++) {
              final fa = candidates[i];
              final ask = const FreeAgentMarketValueService()
                  .estimate(fa.toPublicView())
                  .estimatedAnnualSalary;
              c = marketService.stageHumanOffer(
                career: c,
                teamId: c.userFranchiseId,
                playerId: fa.player.id,
                category: RosterCategory.standard,
                durationYears: 1,
                firstYearSalary: ask,
              );
            }
          }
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

        // 4. Verify deferred right remains owned & unsigned, with no contract/roster slot/payroll.
        expect(c.phase, CareerPhase.regularSeason);
        expect(
          c.unsignedDraftRights.any(
            (r) =>
                r.prospectId == deferredRight.prospectId &&
                r.owningTeamId == c.userFranchiseId,
          ),
          isTrue,
        );
        expect(
          c.rookieSigningLedger.isSigned(deferredRight.prospectId),
          isFalse,
        );
        expect(
          c.userTeam.players.any((p) => p.id == deferredRight.prospectId),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scenario B: Pre-draft carried, trade-acquired, foreign exclusion, financial terms, signing, reload & duplicate prevention',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));
        const carriedId = PlayerId('t02-carried-1');
        const acquiredId = PlayerId('t02-acquired-2');
        const foreignId = PlayerId('t02-foreign-3');

        CarriedUnsignedProspect makeProspect(
          PlayerId id,
          String first,
          int pick,
        ) => CarriedUnsignedProspect(
          playerId: id,
          firstName: first,
          lastName: 'Prospect',
          position: Position.pg,
          attributes:
              year2Base.userTeam.roster.standardPlayers.first.attributes,
          age: 21,
          potential: 84,
          trajectory: DevelopmentTrajectory.steady,
          draftSeasonYear: 1,
          overallPick: pick,
          projectedRank: pick,
          estimatedPotentialGrade: 'B+',
          estimatedPotentialRange: '80-88',
        );

        final tradeRecord = TradeRecord(
          seasonYear: 1,
          sequence: 1,
          phase: CareerPhase.openingOffseason,
          firstTeam: year2Base.userFranchiseId,
          secondTeam: const TeamId('team-2'),
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
          assets: [
            TradeAssetTransfer.rights(
              prospectId: acquiredId,
              draftYear: 1,
              overallPick: 22,
              originalOwner: const TeamId('team-2'),
              from: const TeamId('team-2'),
              to: year2Base.userFranchiseId,
            ),
            TradeAssetTransfer.rights(
              prospectId: foreignId,
              draftYear: 1,
              overallPick: 25,
              originalOwner: year2Base.userFranchiseId,
              from: year2Base.userFranchiseId,
              to: const TeamId('team-2'),
            ),
          ]..sort(TradeRecord.compareAssets),
        );

        final preDraftWithRights = year2Base.copyWith(
          careerDraftRights: {
            ...year2Base.careerDraftRights,
            carriedId.value: DraftRights(
              prospectId: carriedId,
              owningTeamId: year2Base.userFranchiseId,
              overallPick: 18,
              seasonYear: 1,
            ),
            acquiredId.value: DraftRights(
              prospectId: acquiredId,
              owningTeamId: year2Base.userFranchiseId,
              overallPick: 22,
              seasonYear: 1,
            ),
            foreignId.value: const DraftRights(
              prospectId: foreignId,
              owningTeamId: TeamId('team-2'),
              overallPick: 25,
              seasonYear: 1,
            ),
          },
          carriedUnsignedProspects: {
            ...year2Base.carriedUnsignedProspects,
            carriedId.value: makeProspect(carriedId, 'Carried', 18),
            acquiredId.value: makeProspect(acquiredId, 'Acquired', 22),
            foreignId.value: makeProspect(foreignId, 'Foreign', 25),
          },
          tradeHistory: [...year2Base.tradeHistory, tradeRecord],
        );

        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(preDraftWithRights));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          MaterialApp(home: GmRookieSigningScreen(controller: controller)),
        );
        await tester.pumpAndSettle();

        // Pre-draft carried & trade-acquired rights are visible; foreign right is excluded.
        expect(
          find.byKey(const ValueKey('rookie-signing-predraft-note')),
          findsOneWidget,
        );
        expect(find.text('Carried Prospect'), findsOneWidget);
        expect(find.text('Acquired Prospect'), findsOneWidget);
        expect(find.text('Foreign Prospect'), findsNothing);
        expect(find.textContaining('Carried Rights • Year 1'), findsOneWidget);
        expect(
          find.textContaining('Acquired via Trade • Year 1'),
          findsOneWidget,
        );

        final payrollBefore = controller.career!.finances.cashPayrollFor(
          _userTeam,
          controller.career!.currentYear,
        );
        final capBefore = controller.career!.finances.capPayrollFor(
          _userTeam,
          controller.career!.currentYear,
        );

        // Open signing sheet for acquired prospect, verify accurate financial terms, and sign Two-Way.
        await tester.tap(
          find.byKey(
            ValueKey('rookie-sign-button-carried-${acquiredId.value}'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No salary, cap or negotiation model'),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('signing-financial-terms')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('signing-financial-impact')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('sign-category-two-way')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('confirm-signing')));
        await tester.pumpAndSettle();

        final afterSign = controller.career!;
        expect(
          afterSign.userTeam.roster.twoWayPlayers.any(
            (p) => p.id == acquiredId,
          ),
          isTrue,
        );
        expect(afterSign.rookieSigningLedger.isSigned(acquiredId), isTrue);
        expect(
          afterSign.careerDraftRights.containsKey(acquiredId.value),
          isFalse,
        );
        // Two-way adds cash salary (twoWaySalary) and 0 cap payroll.
        expect(
          afterSign.finances.cashPayrollFor(_userTeam, afterSign.currentYear),
          payrollBefore + FinancialRules.twoWaySalary,
        );
        expect(
          afterSign.finances.capPayrollFor(_userTeam, afterSign.currentYear),
          capBefore,
        );

        // Save/reload equivalence & duplicate signing rejection.
        final reloaded = GmCareerController(storage: storage);
        await reloaded.loadCareer();
        expect(
          reloaded.career!.rookieSigningLedger.isSigned(acquiredId),
          isTrue,
        );
        await expectLater(
          reloaded.signDraftedRookie(
            prospectId: acquiredId,
            category: RosterCategory.twoWay,
            durationYears: 1,
          ),
          throwsStateError,
        );

        // Save failure triggers recovery card without partial transfer of carriedId.
        storage.shouldThrowOnWrite = true;
        await expectLater(
          reloaded.signDraftedRookie(
            prospectId: carriedId,
            category: RosterCategory.standard,
            durationYears: 2,
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(reloaded.draftRecoveryRequired, isTrue);
        expect(
          reloaded.career!.rookieSigningLedger.isSigned(carriedId),
          isFalse,
        );
        storage.shouldThrowOnWrite = false;
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Mobile viewport layout renders GmRookieSigningScreen without overflow',
      (tester) async {
        _setViewport(tester, const Size(360, 640));
        final career = _buildCompletedDraftCareer(id: 't02-mobile-layout');
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(career));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          MaterialApp(home: GmRookieSigningScreen(controller: controller)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('rookie-signing-keep-rights')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
