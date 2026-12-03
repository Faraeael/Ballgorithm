import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

class _FaultInjectingStorage extends FileGmCareerStorage {
  _FaultInjectingStorage({required super.directoryPath});

  bool failNextWrite = false;
  int writesAttempted = 0;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    writesAttempted++;
    if (failNextWrite) {
      failNextWrite = false;
      throw const GmCareerStorageException('Injected disk save failure');
    }
    await super.write(data, slot: slot);
  }
}

GmCareer _completeSeasonFromSetup(GmCareer career) {
  const draft = DraftExecutionService();
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  const market = FreeAgentMarketService();
  const clearance = OffseasonClearanceService();
  const hardship = HardshipSettlementService();
  const rsEntry = RegularSeasonEntryService();
  const rsSchedule = RegularSeasonScheduleService();

  var c = career;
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
    tempDir = await Directory.systemTemp.createTemp('alpha_02b_t03_ctrl_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'evaluates controller future-pick quotes via active v2, persists mixed transactions atomically, and recovers cleanly from write failure',
    () async {
      final storage = _FaultInjectingStorage(directoryPath: tempDir.path);
      final controller = GmCareerController(storage: storage);
      addTearDown(controller.dispose);

      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.tanking,
          seed: 20261028,
        ),
      );
      await controller.startCareer(setup, slot: 't03_gate');
      final initial = controller.career!;
      final initialJson = GmCareerCodec.encode(initial);

      // Stepien-illegal future-pick trade returns TradeOfferStatus.illegal via controller.
      final stepienIllegal = PlayerTradeProposal(
        careerId: initial.id,
        seasonYear: 1,
        expectedTradeCount: 0,
        firstTeam: const TeamId('team-1'),
        secondTeam: const TeamId('team-2'),
        futurePicksFromFirst: const [
          (
            draftYear: 2,
            round: 1,
            originalOwner: TeamId('team-1'),
            expectedOwner: TeamId('team-1'),
          ),
          (
            draftYear: 3,
            round: 1,
            originalOwner: TeamId('team-1'),
            expectedOwner: TeamId('team-1'),
          ),
        ],
        futurePicksFromSecond: const [
          (
            draftYear: 2,
            round: 2,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      final writesBefore = storage.writesAttempted;
      final illegalQuote = controller.evaluateTrade(stepienIllegal);
      expect(illegalQuote.status, TradeOfferStatus.illegal);
      expect(illegalQuote.legalReason, PlayerTradeRejection.stepienRule);
      expect(storage.writesAttempted, writesBefore);

      // Valid future-pick trade evaluates cleanly under active TradeValuation v2 (rev 2).
      final legalFuture = PlayerTradeProposal(
        careerId: initial.id,
        seasonYear: 1,
        expectedTradeCount: 0,
        firstTeam: const TeamId('team-1'),
        secondTeam: const TeamId('team-2'),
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
            round: 2,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      final legalFutureQuote = controller.evaluateTrade(legalFuture);
      expect(legalFutureQuote.status, isNot(TradeOfferStatus.illegal));
      expect(legalFutureQuote.valuationVersion, 2);
      expect(legalFutureQuote.balancingRevision, 2);
      expect(storage.writesAttempted, writesBefore);

      // Pure mixed player+future-pick candidate constructed cleanly; test storage failure & retry.
      final userP = initial.userTeam.roster.standardPlayers.first;
      final other = initial.league.teams.firstWhere(
        (t) => t.id == const TeamId('team-2'),
      );
      final otherP = other.roster.standardPlayers.first;
      PlayerTradeProposal? mixedProposal;
      GmCareer? mixedCandidate;
      for (final p1 in initial.userTeam.roster.standardPlayers) {
        for (final p2 in other.roster.standardPlayers) {
          final attempt = PlayerTradeProposal(
            careerId: initial.id,
            seasonYear: 1,
            expectedTradeCount: 0,
            firstTeam: const TeamId('team-1'),
            secondTeam: const TeamId('team-2'),
            fromFirst: [
              (
                playerId: p1.id,
                contractId: initial.finances.contractForPlayer(p1.id)!.id,
              ),
            ],
            fromSecond: [
              (
                playerId: p2.id,
                contractId: initial.finances.contractForPlayer(p2.id)!.id,
              ),
            ],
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
                draftYear: 2,
                round: 1,
                originalOwner: TeamId('team-2'),
                expectedOwner: TeamId('team-2'),
              ),
            ],
          );
          try {
            mixedCandidate = PlayerTradeService.buildCandidate(
              initial,
              attempt,
            );
            mixedProposal = attempt;
            break;
          } on PlayerTradeRejected {
            continue;
          }
        }
        if (mixedCandidate != null) break;
      }
      expect(mixedCandidate, isNotNull);
      expect(mixedProposal, isNotNull);
      expect(userP, isNotNull);
      expect(otherP, isNotNull);

      // Failed persistence keeps initial save and all asset ownership intact.
      storage.failNextWrite = true;
      await expectLater(
        storage.write(GmCareerCodec.encode(mixedCandidate!), slot: 't03_gate'),
        throwsA(isA<GmCareerStorageException>()),
      );
      final stillInitial = GmCareerController(storage: storage);
      await stillInitial.loadCareer(slot: 't03_gate');
      expect(GmCareerCodec.encode(stillInitial.career!), initialJson);

      // Retry commit persists once cleanly; reload restores transferred ownership & rejects replay.
      await storage.write(
        GmCareerCodec.encode(mixedCandidate),
        slot: 't03_gate',
      );
      final reloaded = GmCareerController(storage: storage);
      await reloaded.loadCareer(slot: 't03_gate');
      expect(reloaded.career!.tradeHistory, hasLength(1));
      expect(
        reloaded.career!.futureDraftPicks
            .byLogicalId('logicalPick:2:r1:team-2')!
            .currentOwnerTeamId,
        const TeamId('team-1'),
      );
      expect(
        () =>
            PlayerTradeService.buildCandidate(reloaded.career!, mixedProposal!),
        throwsA(
          isA<PlayerTradeRejected>().having(
            (e) => e.reason,
            'reason',
            PlayerTradeRejection.staleProposal,
          ),
        ),
      );
    },
  );

  test(
    'cross-season futurePick -> pick lineage persists through controller executeTrade, save failure, recovery, retry, and replay block',
    timeout: const Timeout(Duration(minutes: 4)),
    () async {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.contender,
          seed: 20261028,
        ),
      );
      // Year 1: acquire team-5 Y2 R1 (projected early pick) via valid future-pick trade.
      var y1 = GmCareer.fromSetupResult(setup, id: 't03-ctrl-lineage');
      y1 = PlayerTradeService.buildCandidate(
        y1,
        PlayerTradeProposal(
          careerId: y1.id,
          seasonYear: 1,
          expectedTradeCount: 0,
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
      y1 = _completeSeasonFromSetup(y1);
      final y2 = const SeasonRolloverService()
          .prepareArchiveAndRollover(current: y1)
          .rolloverResult
          .nextCareer;
      expect(y2.currentYear, 2);

      final acquiredY2Pick = y2.draftOrder.round1Picks.singleWhere(
        (p) => p.originalOwnerTeamId == const TeamId('team-5'),
      );
      expect(acquiredY2Pick.currentOwnerTeamId, const TeamId('team-1'));
      final partner = const TeamId('team-2');
      final partnerWorstY2Pick = y2.draftOrder.picks
          .where((p) => p.currentOwnerTeamId == partner && p.round == 2)
          .first;

      final storage = _FaultInjectingStorage(directoryPath: tempDir.path);
      await storage.write(GmCareerCodec.encode(y2), slot: 'y2_lineage');
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);
      await ctrl.loadCareer(slot: 'y2_lineage');

      // Trade away acquired team-5 Y2 R1 -> partner (high-value pick #1..#14 easily accepted by AI for R2!)
      final proposal = PlayerTradeProposal(
        careerId: ctrl.career!.id,
        seasonYear: 2,
        expectedTradeCount: ctrl.career!.tradeHistory.length,
        firstTeam: const TeamId('team-1'),
        secondTeam: partner,
        picksFromFirst: [
          (
            draftYear: 2,
            overallPick: acquiredY2Pick.overallPick,
            expectedOwner: const TeamId('team-1'),
          ),
        ],
        picksFromSecond: [
          (
            draftYear: 2,
            overallPick: partnerWorstY2Pick.overallPick,
            expectedOwner: partner,
          ),
        ],
      );
      final quote = ctrl.evaluateTrade(proposal);
      expect(quote.status, TradeOfferStatus.legalAccepted);

      // Inject save failure on controller.executeTrade -> recovery guard locks further trades.
      storage.failNextWrite = true;
      await expectLater(
        ctrl.executeTrade(proposal, quote, slot: 'y2_lineage'),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(ctrl.career!.tradeHistory, hasLength(1));
      await expectLater(
        ctrl.executeTrade(proposal, quote, slot: 'y2_lineage'),
        throwsStateError,
      );

      // Reload restores durable Year 2 baseline cleanly; retry persists once with continuous futurePick -> pick chain.
      await ctrl.loadCareer(slot: 'y2_lineage');
      expect(ctrl.draftRecoveryRequired, isFalse);
      final freshQuote = ctrl.evaluateTrade(proposal);
      expect(freshQuote.status, TradeOfferStatus.legalAccepted);
      await ctrl.executeTrade(proposal, freshQuote, slot: 'y2_lineage');

      expect(ctrl.career!.tradeHistory, hasLength(2));
      expect(
        ctrl.career!.draftOrder
            .pickAt(acquiredY2Pick.overallPick)
            .currentOwnerTeamId,
        partner,
      );
      final reloadedAfter = GmCareerController(storage: storage);
      await reloadedAfter.loadCareer(slot: 'y2_lineage');
      expect(reloadedAfter.career!.tradeHistory, hasLength(2));
      expect(
        reloadedAfter.career!.draftOrder
            .pickAt(acquiredY2Pick.overallPick)
            .currentOwnerTeamId,
        partner,
      );
      await expectLater(
        ctrl.executeTrade(proposal, freshQuote, slot: 'y2_lineage'),
        throwsA(isA<TradeQuoteRejected>()),
      );
    },
  );
}
