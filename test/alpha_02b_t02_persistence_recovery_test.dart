import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

class _FaultInjectingCareerStorage extends FileGmCareerStorage {
  _FaultInjectingCareerStorage({required super.directoryPath});

  bool failNextWrite = false;
  bool failNextArchiveWrite = false;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (failNextWrite) {
      failNextWrite = false;
      throw const GmCareerStorageException(
        'Injected active save write failure',
      );
    }
    await super.write(data, slot: slot);
  }

  @override
  Future<void> writeArchive({
    required int seasonYear,
    required String archiveJson,
    required String expectedDigest,
    String slot = 'default',
    String? careerId,
  }) async {
    if (failNextArchiveWrite) {
      failNextArchiveWrite = false;
      throw const GmCareerStorageException('Injected archive write failure');
    }
    await super.writeArchive(
      seasonYear: seasonYear,
      archiveJson: archiveJson,
      expectedDigest: expectedDigest,
      slot: slot,
      careerId: careerId,
    );
  }
}

GmCareer _completeSeasonFromPlayableSetup({
  required String id,
  int seed = 20261028,
  GmCareer Function(GmCareer career)? beforeDraft,
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: FranchiseSituation.tanking,
      seed: seed,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: id);
  if (beforeDraft != null) {
    c = beforeDraft(c);
  }
  const draft = DraftExecutionService();
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  const market = FreeAgentMarketService();
  const clearance = OffseasonClearanceService();
  const hardship = HardshipSettlementService();
  const rsEntry = RegularSeasonEntryService();
  const rsSchedule = RegularSeasonScheduleService();

  c = draft.startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draft.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draft.executeAiSelection(c);
    }
  }
  c = aiSigning.initialize(c);
  while (aiSigning.pendingRights(c).isNotEmpty) {
    c = aiSigning.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId == c.userFranchiseId) {
      c = signing.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  for (var round = 0; round < 2; round++) {
    c = market.startRound(c);
    c = market.prepareResolution(c);
    while (c.freeAgentMarket.isResolvable) {
      c = market.resolveNext(c);
    }
  }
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
  c = rsSchedule.generate(rsEntry.start(c));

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

  final results = <String, RegularSeasonGameResult>{};
  final updatedRounds = <RegularSeasonRound>[];
  for (final round in schedule.rounds) {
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
  c = c.copyWith(
    regularSeasonState: rs0.copyWith(
      gameResults: results,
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

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_02b_t02_ctrl_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'v32 persistence across startCareer, v30 legacy load, partial draft, final-pick failure/recovery, and no double replenishment',
    () async {
      final storage = _FaultInjectingCareerStorage(directoryPath: tempDir.path);
      final controller = GmCareerController(storage: storage);

      // 1. Newly initialized career persists v32 with 180 future picks [2, 3, 4].
      final setupContender = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.contender,
          seed: 20261028,
        ),
      );
      await controller.startCareer(setupContender, slot: 'new_v32');
      expect(controller.career!.schemaVersion, 35);
      expect(controller.career!.futureDraftPicks.length, 180);
      expect(controller.career!.futureDraftPicks.draftYears, [2, 3, 4]);

      final reloadedNew = GmCareerController(storage: storage);
      await reloadedNew.loadCareer(slot: 'new_v32');
      expect(reloadedNew.career!.schemaVersion, 35);
      expect(reloadedNew.career!.futureDraftPicks.length, 180);

      // 2. Legacy v30 save migrates cleanly on loadCareer.
      final v30Map =
          jsonDecode(GmCareerCodec.encode(controller.career!))
                as Map<String, dynamic>
            ..['schemaVersion'] = 30
            ..remove('futureDraftPicks')
            ..remove('autonomousTradeMarketCheckpoints')
            ..remove('incomingTradeOffers')
            ..remove('incomingTradeOfferCheckpoints')
            ..remove('developmentPolicyVersion')
            ..remove('developmentHistory')
            ..remove('extensionOfferLedger')
            ..remove('releaseLedger')
            ..remove('aiContractCheckpoints');
      await storage.write(jsonEncode(v30Map), slot: 'legacy_v30');
      final legacyCtrl = GmCareerController(storage: storage);
      await legacyCtrl.loadCareer(slot: 'legacy_v30');
      expect(legacyCtrl.career!.schemaVersion, 35);
      expect(legacyCtrl.career!.futureDraftPicks.draftYears, [2, 3, 4]);

      // 3. Partial draft through pick #59 (with controlled transfer), fail active write at #60, recover, and retry cleanly.
      var career59 = PlayerTradeService.buildCandidate(
        controller.career!,
        PlayerTradeProposal(
          careerId: controller.career!.id,
          seasonYear: controller.career!.currentYear,
          expectedTradeCount: controller.career!.tradeHistory.length,
          firstTeam: const TeamId('team-1'),
          secondTeam: const TeamId('team-5'),
          futurePicksFromFirst: const [
            (
              draftYear: 2,
              round: 2,
              originalOwner: TeamId('team-1'),
              expectedOwner: TeamId('team-1'),
            ),
          ],
          futurePicksFromSecond: const [
            (
              draftYear: 2,
              round: 1,
              originalOwner: TeamId('team-5'),
              expectedOwner: TeamId('team-5'),
            ),
          ],
        ),
      );
      const draft = DraftExecutionService();
      career59 = draft.startDraft(career59);
      while (career59.draftExecutionState.completedSelectionsCount < 59) {
        if (career59.draftExecutionState.isHumanTurn(
          order: career59.draftOrder,
          userTeamId: career59.userFranchiseId,
        )) {
          final p = career59.draftExecutionState
              .availableProspects(career59.draftClass)
              .first;
          career59 = draft.makeHumanSelection(
            career: career59,
            prospectId: p.id,
          );
        } else {
          career59 = draft.executeAiSelection(career59);
        }
      }
      expect(career59.draftExecutionState.completedSelectionsCount, 59);
      expect(career59.futureDraftPicks.length, 180);

      await storage.write(GmCareerCodec.encode(career59), slot: 'pick60_fail');
      final ctrl = GmCareerController(storage: storage);
      await ctrl.loadCareer(slot: 'pick60_fail');
      expect(ctrl.career!.draftExecutionState.completedSelectionsCount, 59);
      expect(ctrl.career!.futureDraftPicks.length, 180);

      final finalProspect = ctrl.career!.draftExecutionState
          .availableProspects(ctrl.career!.draftClass)
          .first;
      storage.failNextWrite = true;
      await expectLater(
        ctrl.makeHumanSelection(
          prospectId: finalProspect.id,
          slot: 'pick60_fail',
        ),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(ctrl.career!.draftExecutionState.completedSelectionsCount, 59);
      expect(ctrl.career!.futureDraftPicks.length, 180);

      // Persisted state remains at #59 with 180 picks and preserved transfer.
      final diskAt59 = GmCareerCodec.decode(
        (await storage.read(slot: 'pick60_fail'))!,
      );
      expect(diskAt59.draftExecutionState.completedSelectionsCount, 59);
      expect(diskAt59.futureDraftPicks.length, 180);
      expect(
        diskAt59.futureDraftPicks
            .byLogicalId('logicalPick:2:r1:team-5')!
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );

      // Reload clears recovery guard and lets #60 succeed once (240 picks [2, 3, 4, 5]).
      await ctrl.loadCareer(slot: 'pick60_fail');
      expect(ctrl.draftRecoveryRequired, isFalse);
      await ctrl.makeHumanSelection(
        prospectId: finalProspect.id,
        slot: 'pick60_fail',
      );
      expect(ctrl.career!.draftExecutionState.isCompleted, isTrue);
      expect(ctrl.career!.futureDraftPicks.draftYears, [2, 3, 4, 5]);
      expect(ctrl.career!.futureDraftPicks.length, 240);
      expect(
        ctrl.career!.futureDraftPicks
            .byLogicalId('logicalPick:2:r1:team-5')!
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );

      // Re-loading or calling advanceDraft never double-replenishes.
      await ctrl.advanceDraft(slot: 'pick60_fail');
      final afterReload60 = GmCareerController(storage: storage);
      await afterReload60.loadCareer(slot: 'pick60_fail');
      expect(afterReload60.career!.futureDraftPicks.draftYears, [2, 3, 4, 5]);
      expect(afterReload60.career!.futureDraftPicks.length, 240);
    },
  );

  test(
    'rollover persistence failure (archive & active save) preserves Y1 and materializes Y2 deterministically without duplicate or reset ownership',
    timeout: const Timeout(Duration(minutes: 4)),
    () async {
      final playoffsY1 = _completeSeasonFromPlayableSetup(
        id: 'rollover-recovery-v31',
        beforeDraft: (career) {
          var next = PlayerTradeService.buildCandidate(
            career,
            PlayerTradeProposal(
              careerId: career.id,
              seasonYear: career.currentYear,
              expectedTradeCount: career.tradeHistory.length,
              firstTeam: const TeamId('team-1'),
              secondTeam: const TeamId('team-5'),
              futurePicksFromFirst: const [
                (
                  draftYear: 2,
                  round: 2,
                  originalOwner: TeamId('team-1'),
                  expectedOwner: TeamId('team-1'),
                ),
              ],
              futurePicksFromSecond: const [
                (
                  draftYear: 2,
                  round: 1,
                  originalOwner: TeamId('team-5'),
                  expectedOwner: TeamId('team-5'),
                ),
              ],
            ),
          );
          next = PlayerTradeService.buildCandidate(
            next,
            PlayerTradeProposal(
              careerId: next.id,
              seasonYear: next.currentYear,
              expectedTradeCount: next.tradeHistory.length,
              firstTeam: const TeamId('team-1'),
              secondTeam: const TeamId('team-2'),
              futurePicksFromFirst: const [
                (
                  draftYear: 3,
                  round: 2,
                  originalOwner: TeamId('team-1'),
                  expectedOwner: TeamId('team-1'),
                ),
              ],
              futurePicksFromSecond: const [
                (
                  draftYear: 3,
                  round: 2,
                  originalOwner: TeamId('team-2'),
                  expectedOwner: TeamId('team-2'),
                ),
              ],
            ),
          );
          return next;
        },
      );
      expect(playoffsY1.futureDraftPicks.draftYears, [2, 3, 4, 5]);

      final expectedY2 = const SeasonRolloverService()
          .prepareArchiveAndRollover(current: playoffsY1)
          .rolloverResult
          .nextCareer;
      final expectedY2Json = GmCareerCodec.encode(expectedY2);

      final storage = _FaultInjectingCareerStorage(directoryPath: tempDir.path);
      await storage.write(GmCareerCodec.encode(playoffsY1), slot: 'roll_slot');

      final ctrl = GmCareerController(storage: storage);
      await ctrl.loadCareer(slot: 'roll_slot');
      expect(ctrl.career!.futureDraftPicks.draftYears, [2, 3, 4, 5]);
      expect(
        ctrl.career!.futureDraftPicks
            .byLogicalId('logicalPick:2:r1:team-5')!
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );

      // (a) Archive write failure preserves Year 1 cleanly.
      storage.failNextArchiveWrite = true;
      await expectLater(
        ctrl.continueToNextSeason(confirmed: true, slot: 'roll_slot'),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(ctrl.career!.currentYear, 1);
      expect(
        await storage.hasArchive(seasonYear: 1, slot: 'roll_slot'),
        isFalse,
      );

      await ctrl.loadCareer(slot: 'roll_slot');
      expect(ctrl.draftRecoveryRequired, isFalse);
      expect(ctrl.career!.currentYear, 1);

      // (b) Active write failure after archive succeeds preserves Year 1 on disk.
      storage.failNextWrite = true;
      await expectLater(
        ctrl.continueToNextSeason(confirmed: true, slot: 'roll_slot'),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(ctrl.career!.currentYear, 1);
      expect(
        await storage.hasArchive(seasonYear: 1, slot: 'roll_slot'),
        isTrue,
      );

      await expectLater(
        ctrl.continueToNextSeason(confirmed: true, slot: 'roll_slot'),
        throwsStateError,
      );

      // Reload Year 1 and retry -> produces byte-identical Year 2 with preserved ownership.
      await ctrl.loadCareer(slot: 'roll_slot');
      expect(ctrl.draftRecoveryRequired, isFalse);
      expect(ctrl.career!.currentYear, 1);
      expect(ctrl.career!.futureDraftPicks.length, 240);

      await ctrl.continueToNextSeason(confirmed: true, slot: 'roll_slot');
      expect(ctrl.career!.currentYear, 2);
      expect(ctrl.career!.schemaVersion, 35);
      expect(ctrl.career!.futureDraftPicks.draftYears, [3, 4, 5]);
      expect(ctrl.career!.futureDraftPicks.length, 180);
      expect(
        ctrl.career!.draftOrder.round1Picks
            .singleWhere((p) => p.originalOwnerTeamId == const TeamId('team-5'))
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );
      expect(
        ctrl.career!.futureDraftPicks
            .byLogicalId('logicalPick:3:r2:team-2')!
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );
      expect(GmCareerCodec.encode(ctrl.career!), equals(expectedY2Json));
      expect(ctrl.career!.seasonHistory, hasLength(1));
      expect(ctrl.career!.seasonHistory.single.seasonYear, 1);
      expect(
        ctrl.career!.seasonHistory.single.archiveDigest,
        expectedY2.seasonHistory.single.archiveDigest,
      );
      final persistedArchive = await storage.readArchive(
        seasonYear: 1,
        slot: 'roll_slot',
      );
      expect(persistedArchive, isNotNull);
      expect(
        SeasonArchiveCodec.digestOf(persistedArchive!),
        expectedY2.seasonHistory.single.archiveDigest,
      );

      // Fresh reload from disk matches byte-for-byte.
      final reloadedY2 = GmCareerController(storage: storage);
      await reloadedY2.loadCareer(slot: 'roll_slot');
      expect(GmCareerCodec.encode(reloadedY2.career!), equals(expectedY2Json));
    },
  );
}
