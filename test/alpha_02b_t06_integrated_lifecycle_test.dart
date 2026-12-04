import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_draft_assets_view.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const TeamId _user = TeamId('team-1');
const int _seed = 20261028;

class _FaultArchiveStorage extends FileGmCareerStorage {
  _FaultArchiveStorage({required super.directoryPath});

  bool failNextActiveWrite = false;
  int writesAttempted = 0;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    writesAttempted++;
    if (failNextActiveWrite) {
      failNextActiveWrite = false;
      throw const GmCareerStorageException('Simulated active write failure');
    }
    await super.write(data, slot: slot);
  }
}

void _assertFutureInventoryInvariants(
  GmCareer career, {
  required List<int> expectedFutureYears,
}) {
  final picks = career.futureDraftPicks.picks;
  expect(picks, hasLength(expectedFutureYears.length * 60));
  expect(career.futureDraftPicks.draftYears, expectedFutureYears);
  final seenLogical = <String>{};
  final rawJson =
      jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>;
  final rawFuture = (rawJson['futureDraftPicks'] as List).cast<Map>();
  for (final rawPick in rawFuture) {
    expect(rawPick.containsKey('overallPick'), isFalse);
    expect(rawPick.containsKey('pickInRound'), isFalse);
  }
  for (final y in expectedFutureYears) {
    final yearPicks = career.futureDraftPicks.forDraftYear(y);
    expect(yearPicks, hasLength(60));
    for (final round in [1, 2]) {
      final roundPicks = yearPicks.where((p) => p.round == round).toList();
      expect(roundPicks, hasLength(30));
      expect(
        roundPicks.map((p) => p.originalOwnerTeamId).toSet(),
        hasLength(30),
      );
      for (final p in roundPicks) {
        expect(seenLogical.add(p.logicalId), isTrue);
      }
    }
  }
  expect(career.draftOrder.totalPicks, 60);
  // No future draft year overlaps currentYear materialized draftOrder.
  expect(expectedFutureYears.contains(career.currentYear), isFalse);
}

GmCareer _completeSeasonFromRegularReady(
  GmCareer regularReady, {
  int stopAfterRound = 82,
}) {
  const adapter = RegularSeasonGameAdapter();
  var c = regularReady;
  final simLeague = adapter.simulationLeagueFor(c);
  final rs0 = c.regularSeasonState!;
  final schedule = rs0.schedule!;
  final sampleFixture = schedule.rounds.first.fixtures.first;
  final sampleInput = adapter.createGameInput(
    c,
    gameId: sampleFixture.id,
    homeTeamId: sampleFixture.homeTeamId,
    awayTeamId: sampleFixture.awayTeamId,
    seed: sampleFixture.gameSeed,
    simulationLeague: simLeague,
  );
  final leagueJson = jsonEncode(
    GameFingerprint.canonicalPayload(sampleInput)['league'],
  );
  final snapshotId = sha256.convert(utf8.encode(leagueJson)).toString();
  final marker = '__BALLGORITHM_LEAGUE_SNAPSHOT_${snapshotId}__';
  final markerJson = jsonEncode(marker);
  final teamById = {for (final t in simLeague.teams) t.id: t};

  final results = Map<String, RegularSeasonGameResult>.of(rs0.gameResults);
  final updatedRounds = <RegularSeasonRound>[];
  for (final round in schedule.rounds) {
    if (round.roundNumber <= rs0.completedRounds ||
        round.roundNumber > stopAfterRound) {
      updatedRounds.add(round);
      continue;
    }
    final updatedFixtures = <RegularSeasonFixture>[];
    for (final f in round.fixtures) {
      final input = adapter.createGameInput(
        c,
        gameId: f.id,
        homeTeamId: f.homeTeamId,
        awayTeamId: f.awayTeamId,
        seed: f.gameSeed,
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
      void addLines(Team team, int ptsTotal) {
        final active = team.players.take(10).toList();
        var rem = ptsTotal;
        for (var i = 0; i < active.length; i++) {
          final p = active[i];
          final pts = i == active.length - 1
              ? rem
              : (ptsTotal ~/ active.length);
          rem -= pts;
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

      addLines(teamById[f.homeTeamId]!, 104);
      addLines(teamById[f.awayTeamId]!, 96);
      results[f.id] = RegularSeasonGameResult(
        fixtureId: f.id,
        seasonId: rs0.seasonId,
        seasonYear: rs0.seasonYear,
        homeTeamId: f.homeTeamId,
        awayTeamId: f.awayTeamId,
        gameSeed: f.gameSeed,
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
          winnerTeamId: f.homeTeamId,
          periodScoresHome: const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26},
          periodScoresAway: const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24},
          playerLines: lines,
        ),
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
  return c.copyWith(
    regularSeasonState: rs0.copyWith(
      gameResults: results,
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

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_02b_t06_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'Integrated lifecycle (accelerated regular season): pre-draft -> partial draft Stepien/lock -> completion replenishment -> Round 55 open/56 deadline -> Play-In/Playoffs -> controller rollover retry & Draft Assets materialization',
    (tester) async {
      final storage = _FaultArchiveStorage(directoryPath: tempDir.path);
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);

      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.playIn,
          seed: _seed,
        ),
      );
      await tester.runAsync(
        () => ctrl.startCareer(setup, slot: 't06_lifecycle'),
      );
      var career = ctrl.career!;

      // 1. Pre-draft invariants: 180 future [2, 3, 4], 60 materialized [1].
      _assertFutureInventoryInvariants(career, expectedFutureYears: [2, 3, 4]);
      expect(career.draftExecutionState.isNotStarted, isTrue);

      // Acquire a counterparty's Year-2 R1 cleanly via production controller quote + persist.
      PlayerTradeProposal? acqOffer;
      for (final opp in career.league.teams.where((t) => t.id != _user)) {
        final attempt = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: 1,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 2,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 4,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futurePicksFromSecond: [
            (
              draftYear: 2,
              round: 1,
              originalOwner: opp.id,
              expectedOwner: opp.id,
            ),
          ],
        );
        if (ctrl.evaluateTrade(attempt).status ==
            TradeOfferStatus.legalAccepted) {
          acqOffer = attempt;
          break;
        }
      }
      expect(acqOffer, isNotNull);
      final acqPartner = acqOffer!.secondTeam;
      final qAcq = ctrl.evaluateTrade(acqOffer);
      expect(qAcq.status, TradeOfferStatus.legalAccepted);
      await tester.runAsync(() async {
        await ctrl.executeTrade(acqOffer!, qAcq, slot: 't06_lifecycle');
        await ctrl.loadCareer(slot: 't06_lifecycle');
      });
      career = ctrl.career!;
      expect(
        career.futureDraftPicks
            .pickFor(draftYear: 2, round: 1, originalOwnerTeamId: acqPartner)!
            .currentOwnerTeamId,
        _user,
      );
      expect(
        career.futureDraftPicks
            .pickFor(draftYear: 2, round: 1, originalOwnerTeamId: _user)!
            .currentOwnerTeamId,
        acqPartner,
      );

      // 2. Partial in-progress draft: 180 future [2,3,4], k consumed / 60-k available,
      // Stepien helper evaluates [1..4] consistently while window locks trading.
      await tester.runAsync(() async {
        await ctrl.startDraft(slot: 't06_lifecycle');
        if (!ctrl.career!.draftExecutionState.isCompleted) {
          final pick = ctrl.career!.draftClass.prospects.firstWhere(
            (p) => !ctrl.career!.draftExecutionState.isProspectSelected(p.id),
          );
          await ctrl.makeHumanSelection(
            prospectId: pick.id,
            slot: 't06_lifecycle',
          );
        }
      });
      final partial = ctrl.career!;
      _assertFutureInventoryInvariants(partial, expectedFutureYears: [2, 3, 4]);
      expect(
        partial.draftExecutionState.selections.length,
        inInclusiveRange(1, 59),
      );
      final partialWindow = CareerTradeWindowPolicy.evaluate(partial);
      expect(partialWindow.isOpen, isFalse);
      expect(partialWindow.reason, TradeWindowClosureReason.draftInProgress);
      final partialStepien = TradeOfferService.stepienStatus(partial, _user);
      expect(partialStepien.horizonYears, [1, 2, 3, 4]);
      expect(partialStepien.isCompliant, isTrue);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: CareerDraftAssetsView(controller: ctrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Trade window closed (read-only)'), findsOneWidget);
      expect(find.textContaining('Selection completed'), findsWidgets);

      // 3. Complete draft: replenishes once to 240 picks [2, 3, 4, 5],
      // Stepien horizon excludes consumed Y1 ([2..5]), consumed Y1 pick blocked.
      await tester.runAsync(() async {
        while (!ctrl.career!.draftExecutionState.isCompleted) {
          final pick = ctrl.career!.draftClass.prospects.firstWhere(
            (p) => !ctrl.career!.draftExecutionState.isProspectSelected(p.id),
          );
          await ctrl.makeHumanSelection(
            prospectId: pick.id,
            slot: 't06_lifecycle',
          );
        }
        await ctrl.loadCareer(slot: 't06_lifecycle');
      });
      await tester.pumpAndSettle();
      final postDraft = ctrl.career!;
      expect(postDraft.draftExecutionState.isCompleted, isTrue);
      _assertFutureInventoryInvariants(
        postDraft,
        expectedFutureYears: [2, 3, 4, 5],
      );
      final postDraftStepien = TradeOfferService.stepienStatus(
        postDraft,
        _user,
      );
      expect(postDraftStepien.horizonYears, [2, 3, 4, 5]);
      final consumedQuote = ctrl.evaluateTrade(
        PlayerTradeProposal(
          careerId: postDraft.id,
          seasonYear: 1,
          expectedTradeCount: postDraft.tradeHistory.length,
          firstTeam: _user,
          secondTeam: const TeamId('team-2'),
          picksFromFirst: [
            (
              draftYear: 1,
              overallPick: postDraft.draftOrder.round1Picks
                  .firstWhere((p) => p.currentOwnerTeamId == _user)
                  .overallPick,
              expectedOwner: _user,
            ),
          ],
          futurePicksFromSecond: const [
            (
              draftYear: 5,
              round: 2,
              originalOwner: TeamId('team-2'),
              expectedOwner: TeamId('team-2'),
            ),
          ],
        ),
      );
      expect(consumedQuote.status, TradeOfferStatus.illegal);

      // Complete remaining offseason steps & enter regular season.
      await tester.runAsync(() async {
        await ctrl.advanceAiRookieSigning(slot: 't06_lifecycle');
        for (final r in ctrl.career!.unsignedDraftRights.toList()) {
          if (r.owningTeamId == _user) {
            final team = ctrl.career!.userTeam;
            final stdCount = team.roster.players
                .where(
                  (p) =>
                      team.roster.categoryOf(p.id) == RosterCategory.standard,
                )
                .length;
            if (stdCount < 14) {
              await ctrl.signDraftedRookie(
                prospectId: r.prospectId,
                category: RosterCategory.standard,
                durationYears: 2,
                slot: 't06_lifecycle',
              );
            }
          }
        }
        for (var round = 0; round < 2; round++) {
          await ctrl.startFreeAgencyRound(slot: 't06_lifecycle');
          if (round == 0) {
            final userTeam = ctrl.career!.userTeam;
            final stdCount = userTeam.roster.players
                .where(
                  (p) =>
                      userTeam.roster.categoryOf(p.id) ==
                      RosterCategory.standard,
                )
                .length;
            if (stdCount < 12 &&
                ctrl.career!.freeAgentPool.entries.isNotEmpty) {
              final fa = ctrl.career!.freeAgentPool.entries.first;
              await ctrl.stageFreeAgentOffer(
                freeAgentId: fa.id,
                category: RosterCategory.standard,
                durationYears: 1,
                firstYearSalary: FinancialRules.minimumSalary,
                slot: 't06_lifecycle',
              );
            }
          }
          await ctrl.prepareFreeAgencyResolution(slot: 't06_lifecycle');
          await ctrl.resolveFreeAgencyRound(slot: 't06_lifecycle');
        }
        await ctrl.startOffseasonClearance(slot: 't06_lifecycle');
        final userNeedStd = ctrl.career!.userTeam.roster.players
            .where(
              (p) =>
                  ctrl.career!.userTeam.roster.categoryOf(p.id) ==
                  RosterCategory.standard,
            )
            .length;
        if (userNeedStd < 12 && ctrl.career!.freeAgentPool.entries.isNotEmpty) {
          for (final fa in ctrl.career!.freeAgentPool.entries) {
            try {
              await ctrl.stageClearanceOffer(
                freeAgentId: fa.id,
                durationYears: 1,
                firstYearSalary: FinancialRules.minimumSalary,
                slot: 't06_lifecycle',
              );
              break;
            } catch (_) {}
          }
        }
        await ctrl.prepareOffseasonClearance(slot: 't06_lifecycle');
        if (ctrl.career!.offseasonClearance.isResolvable) {
          await ctrl.resolveOffseasonClearance(slot: 't06_lifecycle');
        }
        if (!ctrl.career!.hardshipSettlement.isComplete) {
          await ctrl.prepareHardshipSettlement(
            humanParticipationConfirmed: true,
            slot: 't06_lifecycle',
          );
          if (ctrl.career!.hardshipSettlement.isResolvable) {
            await ctrl.resolveHardshipSettlement(slot: 't06_lifecycle');
          }
        }
        if (const OffseasonReadinessGate().evaluate(ctrl.career!).status !=
                OffseasonReadinessStatus.readyForConfirmation &&
            ctrl.career!.emergencySettlement == null) {
          final plan = const EmergencyRosterService().preview(ctrl.career!);
          expect(plan.blockers, isEmpty);
          if (plan.status == EmergencyPlanStatus.optimal ||
              plan.status == EmergencyPlanStatus.feasibleNotProvenOptimal) {
            await ctrl.executeEmergencyRoster(
              plan,
              humanApproved: true,
              slot: 't06_lifecycle',
            );
          }
        }
        await ctrl.markOffseasonCleared(slot: 't06_lifecycle');
        await ctrl.startRegularSeason(confirmed: true, slot: 't06_lifecycle');
        await ctrl.generateRegularSeasonSchedule(slot: 't06_lifecycle');

        // 4. Advance (accelerated) to Round 55 completed: window OPEN, 240 future picks.
        final rs55 = _completeSeasonFromRegularReady(
          ctrl.career!,
          stopAfterRound: 55,
        );
        await storage.write(GmCareerCodec.encode(rs55), slot: 't06_lifecycle');
        await ctrl.loadCareer(slot: 't06_lifecycle');
      });
      await tester.pumpAndSettle();
      expect(ctrl.career!.regularSeasonState!.completedRounds, 55);
      _assertFutureInventoryInvariants(
        ctrl.career!,
        expectedFutureYears: [2, 3, 4, 5],
      );
      expect(CareerTradeWindowPolicy.evaluate(ctrl.career!).isOpen, isTrue);

      // Issue legal accepted quote at Round 55; verify quote becomes rejected once Round 56 plays.
      PlayerTradeProposal? deadlineProposal;
      for (final opp in ctrl.career!.league.teams.where(
        (t) => t.id != _user && t.id != acqPartner,
      )) {
        final candidateProp = PlayerTradeProposal(
          careerId: ctrl.career!.id,
          seasonYear: 1,
          expectedTradeCount: ctrl.career!.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          futurePicksFromFirst: const [
            (
              draftYear: 5,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 3,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 4,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futurePicksFromSecond: [
            (
              draftYear: 4,
              round: 1,
              originalOwner: opp.id,
              expectedOwner: opp.id,
            ),
          ],
        );
        if (ctrl.evaluateTrade(candidateProp).status ==
            TradeOfferStatus.legalAccepted) {
          deadlineProposal = candidateProp;
          break;
        }
      }
      expect(deadlineProposal, isNotNull);
      final r55Quote = ctrl.evaluateTrade(deadlineProposal!);
      expect(r55Quote.status, TradeOfferStatus.legalAccepted);

      // Simulate Round 56 via production controller -> trade deadline closes!
      await tester.runAsync(() async {
        await ctrl.simulateNextRegularSeasonRound(
          expectedRoundNumber: 56,
          confirmed: true,
          slot: 't06_lifecycle',
        );
      });
      await tester.pumpAndSettle();
      final after56Window = CareerTradeWindowPolicy.evaluate(ctrl.career!);
      expect(after56Window.isOpen, isFalse);
      expect(after56Window.reason, TradeWindowClosureReason.deadlinePassed);
      await tester.runAsync(() async {
        await expectLater(
          ctrl.executeTrade(deadlineProposal!, r55Quote, slot: 't06_lifecycle'),
          throwsA(isA<TradeQuoteRejected>()),
        );

        // Complete Regular Season (82 rounds), Play-In, Playoffs -> verify 240 future picks throughout.
        final rs82 = _completeSeasonFromRegularReady(ctrl.career!);
        await storage.write(GmCareerCodec.encode(rs82), slot: 't06_lifecycle');
        await ctrl.loadCareer(slot: 't06_lifecycle');
        await ctrl.enterPlayIn(confirmed: true, slot: 't06_lifecycle');
      });
      _assertFutureInventoryInvariants(
        ctrl.career!,
        expectedFutureYears: [2, 3, 4, 5],
      );
      expect(CareerTradeWindowPolicy.evaluate(ctrl.career!).isOpen, isFalse);
      await tester.runAsync(() async {
        while (!ctrl.career!.playInState!.isComplete) {
          final pi = ctrl.career!.playInState!;
          final seed = ctrl.career!.regularSeasonState!.scheduleSeed;
          String? nextGame;
          for (var g = 1; g <= 3; g++) {
            final fix = pi.fixture(gameNumber: g, scheduleSeed: seed);
            if (fix != null && !pi.gameResults.containsKey(fix.id)) {
              nextGame = fix.id;
              break;
            }
          }
          await ctrl.simulatePlayInGame(
            expectedGameId: nextGame!,
            confirmed: true,
            slot: 't06_lifecycle',
          );
        }
        await ctrl.enterPlayoffs(confirmed: true, slot: 't06_lifecycle');
        while (!ctrl.career!.playoffState!.isComplete) {
          await ctrl.simulateNextPlayoffSlate(
            confirmed: true,
            slot: 't06_lifecycle',
          );
        }
      });
      _assertFutureInventoryInvariants(
        ctrl.career!,
        expectedFutureYears: [2, 3, 4, 5],
      );

      // 5. Controller continueToNextSeason failure -> reload recovery -> successful retry:
      // No double materialization / replenishment; acqPartner Year-2 R1 lands at acqPartner standing slot owned by _user.
      await tester.runAsync(() async {
        storage.failNextActiveWrite = true;
        await expectLater(
          ctrl.continueToNextSeason(confirmed: true, slot: 't06_lifecycle'),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(ctrl.draftRecoveryRequired, isTrue);
        expect(ctrl.career!.currentYear, 1);

        await ctrl.loadCareer(slot: 't06_lifecycle');
        expect(ctrl.draftRecoveryRequired, isFalse);
        await ctrl.continueToNextSeason(confirmed: true, slot: 't06_lifecycle');
      });
      final y2 = ctrl.career!;
      expect(y2.currentYear, 2);
      expect(y2.phase, CareerPhase.openingOffseason);
      _assertFutureInventoryInvariants(y2, expectedFutureYears: [3, 4, 5]);
      final matAcqY2R1 = y2.draftOrder.round1Picks.singleWhere(
        (p) => p.originalOwnerTeamId == acqPartner,
      );
      expect(matAcqY2R1.currentOwnerTeamId, _user);
      expect(y2.seasonHistory, hasLength(1));
      final y1RawArchive = (await tester.runAsync(
        () => storage.readArchive(seasonYear: 1, slot: 't06_lifecycle'),
      ))!;
      expect(
        SeasonArchiveCodec.digestOf(y1RawArchive),
        y2.seasonHistory.single.archiveDigest,
      );

      // Draft Assets UI in Year 2 displays acquired acqPartner pick strictly as materialized slot Pick #N (not future).
      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: CareerDraftAssetsView(controller: ctrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final matRow = find.byKey(
        ValueKey('draft-assets-pick-2-r1-${acqPartner.value}'),
      );
      expect(matRow, findsOneWidget);
      expect(
        find.descendant(
          of: matRow,
          matching: find.textContaining('Pick #${matAcqY2R1.overallPick}'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: matRow,
          matching: find.textContaining('Acquired pick (from'),
        ),
        findsOneWidget,
      );
      expect(find.text('Years 2–5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Stepien both-team validation, R2 exclusion, same-season anti-retrade vs Year-2 retrade, and recovery/quote integrity',
    () async {
      final storage = _FaultArchiveStorage(directoryPath: tempDir.path);
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);

      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.playIn,
          seed: _seed,
        ),
      );
      await ctrl.startCareer(setup, slot: 't06_stepien_quotes');
      var c = ctrl.career!;

      // R2 picks excluded from Stepien: sending consecutive Y2 R2 + Y3 R2 for team-2 Y4 R2 is NOT stepienRule.
      final r2Only = PlayerTradeProposal(
        careerId: c.id,
        seasonYear: 1,
        expectedTradeCount: c.tradeHistory.length,
        firstTeam: _user,
        secondTeam: const TeamId('team-2'),
        futurePicksFromFirst: const [
          (draftYear: 2, round: 2, originalOwner: _user, expectedOwner: _user),
          (draftYear: 3, round: 2, originalOwner: _user, expectedOwner: _user),
        ],
        futurePicksFromSecond: const [
          (
            draftYear: 4,
            round: 2,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      final r2Quote = ctrl.evaluateTrade(r2Only);
      expect(r2Quote.legalReason, isNot(PlayerTradeRejection.stepienRule));

      // Both teams validated: team-2 sending consecutive Y2 R1 + Y3 R1 rejects naming team-2.
      final aiStepien = PlayerTradeProposal(
        careerId: c.id,
        seasonYear: 1,
        expectedTradeCount: c.tradeHistory.length,
        firstTeam: _user,
        secondTeam: const TeamId('team-2'),
        futurePicksFromFirst: const [
          (draftYear: 4, round: 2, originalOwner: _user, expectedOwner: _user),
        ],
        futurePicksFromSecond: const [
          (
            draftYear: 2,
            round: 1,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
          (
            draftYear: 3,
            round: 1,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      final aiStepienQuote = ctrl.evaluateTrade(aiStepien);
      expect(aiStepienQuote.status, TradeOfferStatus.illegal);
      expect(aiStepienQuote.legalReason, PlayerTradeRejection.stepienRule);
      expect(aiStepienQuote.legalRejectionTeamId, const TeamId('team-2'));

      // Execute a legal future R1 acquisition, verify failed write leaves ownership untouched,
      // reload clears recovery, fresh quote executes, repeated confirm rejects, and same-season retrade blocks.
      PlayerTradeProposal? acq;
      for (final opp in c.league.teams.where((t) => t.id != _user)) {
        final attempt = PlayerTradeProposal(
          careerId: c.id,
          seasonYear: 1,
          expectedTradeCount: c.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 1,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 2,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
            (
              draftYear: 3,
              round: 2,
              originalOwner: _user,
              expectedOwner: _user,
            ),
          ],
          futurePicksFromSecond: [
            (
              draftYear: 3,
              round: 1,
              originalOwner: opp.id,
              expectedOwner: opp.id,
            ),
          ],
        );
        if (ctrl.evaluateTrade(attempt).status ==
            TradeOfferStatus.legalAccepted) {
          acq = attempt;
          break;
        }
      }
      expect(acq, isNotNull);
      final targetTeam = acq!.secondTeam;
      final q0 = ctrl.evaluateTrade(acq);
      expect(q0.status, TradeOfferStatus.legalAccepted);
      storage.failNextActiveWrite = true;
      await expectLater(
        ctrl.executeTrade(acq, q0, slot: 't06_stepien_quotes'),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(
        ctrl.career!.futureDraftPicks
            .pickFor(draftYear: 3, round: 1, originalOwnerTeamId: targetTeam)!
            .currentOwnerTeamId,
        targetTeam,
      );
      await expectLater(
        ctrl.executeTrade(acq, q0, slot: 't06_stepien_quotes'),
        throwsA(isA<StateError>()),
      );

      await ctrl.loadCareer(slot: 't06_stepien_quotes');
      expect(ctrl.draftRecoveryRequired, isFalse);
      final q1 = ctrl.evaluateTrade(acq);
      expect(q1.status, TradeOfferStatus.legalAccepted);
      await ctrl.executeTrade(acq, q1, slot: 't06_stepien_quotes');
      await expectLater(
        ctrl.executeTrade(acq, q1, slot: 't06_stepien_quotes'),
        throwsA(isA<TradeQuoteRejected>()),
      );
      final thirdTeam = c.league.teams
          .firstWhere((t) => t.id != _user && t.id != targetTeam)
          .id;
      final sameSeasonRetrade = PlayerTradeProposal(
        careerId: c.id,
        seasonYear: 1,
        expectedTradeCount: ctrl.career!.tradeHistory.length,
        firstTeam: _user,
        secondTeam: thirdTeam,
        futurePicksFromFirst: [
          (
            draftYear: 3,
            round: 1,
            originalOwner: targetTeam,
            expectedOwner: _user,
          ),
        ],
        futurePicksFromSecond: [
          (
            draftYear: 2,
            round: 1,
            originalOwner: thirdTeam,
            expectedOwner: thirdTeam,
          ),
        ],
      );
      final retradeQuote = ctrl.evaluateTrade(sameSeasonRetrade);
      expect(retradeQuote.status, TradeOfferStatus.illegal);
      expect(retradeQuote.legalReason, PlayerTradeRejection.alreadyTraded);
    },
  );
}
