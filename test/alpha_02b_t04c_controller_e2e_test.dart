import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const TeamId _user = TeamId('team-1');
const int _seed = 20261028;

class _FaultStorage extends FileGmCareerStorage {
  _FaultStorage({required super.directoryPath});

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

GmCareer _completeSeasonFromRegularReady(GmCareer regularReady) {
  const adapter = RegularSeasonGameAdapter();
  var c = regularReady;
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

GmCareer _completeOffseasonToRegularReady(GmCareer c) {
  const draft = DraftExecutionService();
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  const market = FreeAgentMarketService();
  const clearance = OffseasonClearanceService();
  const hardship = HardshipSettlementService();
  const rsEntry = RegularSeasonEntryService();
  const rsSchedule = RegularSeasonScheduleService();

  if (c.draftExecutionState.isNotStarted) {
    c = draft.startDraft(c);
  }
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
    if (r.owningTeamId == c.userFranchiseId &&
        c.userTeam.roster.standardCount < RosterRules.maxOffseasonStandard) {
      c = signing.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  const marketValue = FreeAgentMarketValueService();
  const submission = FreeAgentOfferSubmissionService();
  for (var round = 0; round < 2; round++) {
    c = market.startRound(c);
    if (round == 0) {
      final byAffordable = c.freeAgentPool.entries.toList()
        ..sort(
          (a, b) => a.player.attributes.overallRating.compareTo(
            b.player.attributes.overallRating,
          ),
        );
      for (final pos in Position.values) {
        if (c.userTeam.roster.covers(pos)) continue;
        for (final entry in byAffordable) {
          if (entry.player.position != pos) continue;
          final est = marketValue.estimate(entry.toPublicView());
          final res = submission.submit(
            career: c,
            teamId: c.userFranchiseId,
            freeAgentId: entry.player.id,
            category: RosterCategory.standard,
            durationYears: 1,
            agreedFirstYearSalary: est.acceptableMaximum,
          );
          if (res.status == FreeAgentOfferSubmissionStatus.accepted) {
            c = res.career;
            break;
          }
        }
      }
      while (c.userTeam.roster.standardCount <
          RosterRules.minRegularSeasonStandard) {
        var added = false;
        final remainingPool = c.freeAgentPool.entries.toList()
          ..sort(
            (a, b) => a.player.attributes.overallRating.compareTo(
              b.player.attributes.overallRating,
            ),
          );
        for (final entry in remainingPool) {
          final est = marketValue.estimate(entry.toPublicView());
          final res = submission.submit(
            career: c,
            teamId: c.userFranchiseId,
            freeAgentId: entry.player.id,
            category: RosterCategory.standard,
            durationYears: 1,
            agreedFirstYearSalary: est.acceptableMaximum,
          );
          if (res.status == FreeAgentOfferSubmissionStatus.accepted) {
            c = res.career;
            added = true;
            break;
          }
        }
        if (!added) break;
      }
    }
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
  return rsSchedule.generate(rsEntry.start(c));
}

PlayerTradeProposal _findControllerAcceptedMixedOffer(
  GmCareerController ctrl, {
  required TeamId secondTeam,
  required List<FutureDraftPickTradeAsset> fromFirstPicks,
  required List<FutureDraftPickTradeAsset> fromSecondPicks,
  bool includePlayers = true,
}) {
  final c = ctrl.career!;
  if (!includePlayers) {
    final prop = PlayerTradeProposal(
      careerId: c.id,
      seasonYear: c.currentYear,
      expectedTradeCount: c.tradeHistory.length,
      firstTeam: _user,
      secondTeam: secondTeam,
      futurePicksFromFirst: fromFirstPicks,
      futurePicksFromSecond: fromSecondPicks,
    );
    expect(ctrl.evaluateTrade(prop).status, TradeOfferStatus.legalAccepted);
    return prop;
  }
  final firstLegacy =
      [
        for (final p in c.userTeam.roster.standardPlayers)
          if (c.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy)
            p,
      ]..sort(
        (a, b) =>
            b.attributes.overallRating.compareTo(a.attributes.overallRating),
      );
  final opp = c.league.teams.firstWhere((t) => t.id == secondTeam);
  final secondLegacy =
      [
        for (final p in opp.roster.standardPlayers)
          if (c.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy)
            p,
      ]..sort(
        (a, b) =>
            a.attributes.overallRating.compareTo(b.attributes.overallRating),
      );
  for (final p1 in firstLegacy.take(6)) {
    final c1 = c.finances.contractForPlayer(p1.id)!.id;
    for (final p2 in secondLegacy.take(6)) {
      final c2 = c.finances.contractForPlayer(p2.id)!.id;
      final prop = PlayerTradeProposal(
        careerId: c.id,
        seasonYear: c.currentYear,
        expectedTradeCount: c.tradeHistory.length,
        firstTeam: _user,
        secondTeam: secondTeam,
        fromFirst: [(playerId: p1.id, contractId: c1)],
        fromSecond: [(playerId: p2.id, contractId: c2)],
        futurePicksFromFirst: fromFirstPicks,
        futurePicksFromSecond: fromSecondPicks,
      );
      final q = ctrl.evaluateTrade(prop);
      if (q.status == TradeOfferStatus.legalAccepted) return prop;
    }
  }
  throw StateError(
    'No controller accepted offer found for ${secondTeam.value}',
  );
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_02b_t04c_ctrl_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'production controller executes future-pick & mixed transactions, recovers cleanly on failed save, and preserves pre-failure state',
    () async {
      final storage = _FaultStorage(directoryPath: tempDir.path);
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);

      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.contender,
          seed: _seed,
        ),
      );
      await ctrl.startCareer(setup, slot: 't04c_recovery');
      final initialCareer = ctrl.career!;
      final initialEncoded = GmCareerCodec.encode(initialCareer);
      final writesBefore = storage.writesAttempted;

      final mixedProp = _findControllerAcceptedMixedOffer(
        ctrl,
        secondTeam: const TeamId('team-2'),
        fromFirstPicks: const [
          (draftYear: 2, round: 1, originalOwner: _user, expectedOwner: _user),
        ],
        fromSecondPicks: const [
          (
            draftYear: 3,
            round: 2,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      final quote = ctrl.evaluateTrade(mixedProp);
      expect(quote.status, TradeOfferStatus.legalAccepted);
      expect(quote.valuationVersion, 2);
      expect(quote.balancingRevision, 2);
      expect(storage.writesAttempted, writesBefore); // Evaluate is read-only.

      // Inject disk write failure on executeTrade -> recovery lock engaged, memory unchanged.
      storage.failNextWrite = true;
      await expectLater(
        ctrl.executeTrade(mixedProp, quote, slot: 't04c_recovery'),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      expect(identical(ctrl.career, initialCareer), isTrue);
      expect(ctrl.career!.tradeHistory, isEmpty);
      expect(
        ctrl.evaluateTrade(mixedProp).legalReason,
        PlayerTradeRejection.windowClosed,
      );
      await expectLater(
        ctrl.executeTrade(mixedProp, quote, slot: 't04c_recovery'),
        throwsStateError,
      );

      // Reload restores committed pre-failure career atomically; old quote rejected; fresh quote succeeds.
      await ctrl.loadCareer(slot: 't04c_recovery');
      expect(ctrl.draftRecoveryRequired, isFalse);
      expect(GmCareerCodec.encode(ctrl.career!), initialEncoded);
      await expectLater(
        ctrl.executeTrade(mixedProp, quote, slot: 't04c_recovery'),
        throwsA(isA<TradeQuoteRejected>()),
      );

      final freshQuote = ctrl.evaluateTrade(mixedProp);
      expect(freshQuote.status, TradeOfferStatus.legalAccepted);
      await ctrl.executeTrade(mixedProp, freshQuote, slot: 't04c_recovery');
      expect(ctrl.career!.tradeHistory, hasLength(1));
      expect(
        ctrl.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 2,
              originalOwnerTeamId: const TeamId('team-2'),
            )!
            .currentOwnerTeamId,
        _user,
      );
      expect(
        ctrl.career!.futureDraftPicks
            .pickFor(draftYear: 2, round: 1, originalOwnerTeamId: _user)!
            .currentOwnerTeamId,
        const TeamId('team-2'),
      );

      // Replay blocked, and cold app restart (new controller instance) restores transferred inventory cleanly.
      await expectLater(
        ctrl.executeTrade(mixedProp, freshQuote, slot: 't04c_recovery'),
        throwsA(isA<TradeQuoteRejected>()),
      );
      final restarted = GmCareerController(storage: storage);
      addTearDown(restarted.dispose);
      await restarted.loadCareer(slot: 't04c_recovery');
      expect(restarted.career!.tradeHistory, hasLength(1));
      expect(
        restarted.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 2,
              originalOwnerTeamId: const TeamId('team-2'),
            )!
            .currentOwnerTeamId,
        _user,
      );
    },
  );

  test(
    'multi-season end-to-end production trade path: Y1 future acquisition -> rollover -> Y2 retransfer -> Y3 materialization -> Y3 draft selection & archive',
    timeout: const Timeout(Duration(minutes: 4)),
    () async {
      final storage = _FaultStorage(directoryPath: tempDir.path);
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);

      // Step 1 (Year 1 pre-draft): Acquire team-5's Year-3 R1 via controller quote & execution.
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.contender,
          seed: _seed,
        ),
      );
      await ctrl.startCareer(setup, slot: 't04c_multiseason');
      final y1Offer = _findControllerAcceptedMixedOffer(
        ctrl,
        secondTeam: const TeamId('team-5'),
        fromFirstPicks: const [
          (draftYear: 2, round: 1, originalOwner: _user, expectedOwner: _user),
          (draftYear: 2, round: 2, originalOwner: _user, expectedOwner: _user),
        ],
        fromSecondPicks: const [
          (
            draftYear: 3,
            round: 1,
            originalOwner: TeamId('team-5'),
            expectedOwner: TeamId('team-5'),
          ),
        ],
      );
      final qY1 = ctrl.evaluateTrade(y1Offer);
      expect(qY1.status, TradeOfferStatus.legalAccepted);
      await ctrl.executeTrade(y1Offer, qY1, slot: 't04c_multiseason');
      expect(
        ctrl.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 1,
              originalOwnerTeamId: const TeamId('team-5'),
            )!
            .currentOwnerTeamId,
        _user,
      );

      // Save/reload check in Year 1.
      final ctrlReloadY1 = GmCareerController(storage: storage);
      addTearDown(ctrlReloadY1.dispose);
      await ctrlReloadY1.loadCareer(slot: 't04c_multiseason');
      expect(
        ctrlReloadY1.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 1,
              originalOwnerTeamId: const TeamId('team-5'),
            )!
            .currentOwnerTeamId,
        _user,
      );

      // Step 2: Complete Year 1 -> Rollover into Year 2!
      final y1Complete = _completeSeasonFromRegularReady(
        _completeOffseasonToRegularReady(ctrlReloadY1.career!),
      );
      final y1Roll = const SeasonRolloverService().prepareArchiveAndRollover(
        current: y1Complete,
      );
      await storage.writeArchive(
        seasonYear: 1,
        archiveJson: y1Roll.archiveJson,
        expectedDigest: y1Roll.archiveDigest,
        slot: 't04c_multiseason',
      );
      final y2Opening = y1Roll.rolloverResult.nextCareer;
      expect(y2Opening.currentYear, 2);
      expect(
        y2Opening.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 1,
              originalOwnerTeamId: const TeamId('team-5'),
            )!
            .currentOwnerTeamId,
        _user,
      );
      expect(y2Opening.futureDraftPicks.length, 180);

      // Step 3 (Year 2): Lawfully retrade that exact team-5 Year-3 R1 to team-17 via controller!
      await storage.write(
        GmCareerCodec.encode(y2Opening),
        slot: 't04c_multiseason',
      );
      final ctrlY2 = GmCareerController(storage: storage);
      addTearDown(ctrlY2.dispose);
      await ctrlY2.loadCareer(slot: 't04c_multiseason');

      final y2Retransfer = _findControllerAcceptedMixedOffer(
        ctrlY2,
        secondTeam: const TeamId('team-17'),
        includePlayers: false,
        fromFirstPicks: const [
          (
            draftYear: 3,
            round: 1,
            originalOwner: TeamId('team-5'),
            expectedOwner: _user,
          ),
        ],
        fromSecondPicks: const [
          (
            draftYear: 4,
            round: 2,
            originalOwner: TeamId('team-17'),
            expectedOwner: TeamId('team-17'),
          ),
        ],
      );
      final qY2 = ctrlY2.evaluateTrade(y2Retransfer);
      expect(qY2.status, TradeOfferStatus.legalAccepted);
      await ctrlY2.executeTrade(y2Retransfer, qY2, slot: 't04c_multiseason');
      expect(
        ctrlY2.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 1,
              originalOwnerTeamId: const TeamId('team-5'),
            )!
            .currentOwnerTeamId,
        const TeamId('team-17'),
      );

      // Same-season anti-retrade prevents acquiring the Year-3 team-5 R1 back during Year 2.
      final reacquireBlocked = PlayerTradeProposal(
        careerId: ctrlY2.career!.id,
        seasonYear: 2,
        expectedTradeCount: ctrlY2.career!.tradeHistory.length,
        firstTeam: _user,
        secondTeam: const TeamId('team-17'),
        futurePicksFromFirst: const [
          (draftYear: 4, round: 1, originalOwner: _user, expectedOwner: _user),
        ],
        futurePicksFromSecond: const [
          (
            draftYear: 3,
            round: 1,
            originalOwner: TeamId('team-5'),
            expectedOwner: TeamId('team-17'),
          ),
        ],
      );
      final blockedQuote = ctrlY2.evaluateTrade(reacquireBlocked);
      expect(blockedQuote.status, TradeOfferStatus.illegal);
      expect(blockedQuote.legalReason, PlayerTradeRejection.alreadyTraded);

      // Step 4: Complete Year 2 -> Rollover into Year 3 (Year-3 R1 materializes in draftOrder for team-17!).
      final y2Complete = _completeSeasonFromRegularReady(
        _completeOffseasonToRegularReady(ctrlY2.career!),
      );
      final y2Roll = const SeasonRolloverService().prepareArchiveAndRollover(
        current: y2Complete,
      );
      await storage.writeArchive(
        seasonYear: 2,
        archiveJson: y2Roll.archiveJson,
        expectedDigest: y2Roll.archiveDigest,
        slot: 't04c_multiseason',
      );
      var y3Opening = y2Roll.rolloverResult.nextCareer;
      expect(y3Opening.currentYear, 3);
      expect(y3Opening.seasonHistory, hasLength(2));

      final materializedPick = y3Opening.draftOrder.round1Picks.singleWhere(
        (p) => p.originalOwnerTeamId == const TeamId('team-5'),
      );
      expect(materializedPick.currentOwnerTeamId, const TeamId('team-17'));

      // Step 5 (Year 3 pre-draft): Transfer THAT EXACT materialized team-5 Year-3 R1 pick
      // from team-17 to team-1 via production controller quote + save/reload!
      await storage.write(
        GmCareerCodec.encode(y3Opening),
        slot: 't04c_multiseason',
      );
      final ctrlY3 = GmCareerController(storage: storage);
      addTearDown(ctrlY3.dispose);
      await ctrlY3.loadCareer(slot: 't04c_multiseason');

      final t1MatR1 = ctrlY3.career!.draftOrder.round1Picks.firstWhere(
        (p) => p.currentOwnerTeamId == _user,
      );
      // Offer user's own Year-3 R1 + future Year-5 R1 (and swap legacy starters if needed)
      // to acquire the exact materialized team-5 Year-3 R1 back from team-17!
      PlayerTradeProposal? y3SameAssetProposal;
      final t17MatR2 = ctrlY3.career!.draftOrder.round2Picks.firstWhere(
        (p) => p.currentOwnerTeamId == const TeamId('team-17'),
      );
      final uLegacy =
          [
            for (final p in ctrlY3.career!.userTeam.roster.standardPlayers)
              if (ctrlY3.career!.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy)
                p,
          ]..sort(
            (a, b) => b.attributes.overallRating.compareTo(
              a.attributes.overallRating,
            ),
          );
      final t17Team = ctrlY3.career!.league.teams.firstWhere(
        (t) => t.id == const TeamId('team-17'),
      );
      final t17Legacy =
          [
            for (final p in t17Team.roster.standardPlayers)
              if (ctrlY3.career!.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy)
                p,
          ]..sort(
            (a, b) => a.attributes.overallRating.compareTo(
              b.attributes.overallRating,
            ),
          );
      // Try pure pick compensation first, then player+pick fallback if needed:
      final pureMatAttempt = PlayerTradeProposal(
        careerId: ctrlY3.career!.id,
        seasonYear: 3,
        expectedTradeCount: ctrlY3.career!.tradeHistory.length,
        firstTeam: _user,
        secondTeam: const TeamId('team-17'),
        picksFromFirst: [
          (
            draftYear: 3,
            overallPick: t1MatR1.overallPick,
            expectedOwner: _user,
          ),
        ],
        picksFromSecond: [
          (
            draftYear: 3,
            overallPick: materializedPick.overallPick,
            expectedOwner: const TeamId('team-17'),
          ),
        ],
        futurePicksFromFirst: const [
          (draftYear: 5, round: 1, originalOwner: _user, expectedOwner: _user),
        ],
      );
      if (ctrlY3.evaluateTrade(pureMatAttempt).status ==
          TradeOfferStatus.legalAccepted) {
        y3SameAssetProposal = pureMatAttempt;
      } else {
        for (final p1 in uLegacy.take(6)) {
          final c1 = ctrlY3.career!.finances.contractForPlayer(p1.id)!.id;
          for (final p2 in t17Legacy.take(6)) {
            final c2 = ctrlY3.career!.finances.contractForPlayer(p2.id)!.id;
            final attempt = PlayerTradeProposal(
              careerId: ctrlY3.career!.id,
              seasonYear: 3,
              expectedTradeCount: ctrlY3.career!.tradeHistory.length,
              firstTeam: _user,
              secondTeam: const TeamId('team-17'),
              fromFirst: [(playerId: p1.id, contractId: c1)],
              fromSecond: [(playerId: p2.id, contractId: c2)],
              picksFromFirst: [
                (
                  draftYear: 3,
                  overallPick: t1MatR1.overallPick,
                  expectedOwner: _user,
                ),
              ],
              picksFromSecond: [
                (
                  draftYear: 3,
                  overallPick: materializedPick.overallPick,
                  expectedOwner: const TeamId('team-17'),
                ),
              ],
              futurePicksFromFirst: const [
                (
                  draftYear: 5,
                  round: 1,
                  originalOwner: _user,
                  expectedOwner: _user,
                ),
              ],
            );
            if (ctrlY3.evaluateTrade(attempt).status ==
                TradeOfferStatus.legalAccepted) {
              y3SameAssetProposal = attempt;
              break;
            }
          }
          if (y3SameAssetProposal != null) break;
        }
      }
      expect(y3SameAssetProposal, isNotNull);
      final qY3Mat = ctrlY3.evaluateTrade(y3SameAssetProposal!);
      expect(qY3Mat.status, TradeOfferStatus.legalAccepted);
      await ctrlY3.executeTrade(
        y3SameAssetProposal,
        qY3Mat,
        slot: 't04c_multiseason',
      );
      expect(
        ctrlY3.career!.draftOrder
            .pickAt(materializedPick.overallPick)
            .currentOwnerTeamId,
        _user,
      );

      // Verify persisted materialized-pick ownership survives reload before draft:
      final ctrlY3Reload = GmCareerController(storage: storage);
      addTearDown(ctrlY3Reload.dispose);
      await ctrlY3Reload.loadCareer(slot: 't04c_multiseason');
      y3Opening = ctrlY3Reload.career!;
      expect(
        y3Opening.draftOrder
            .pickAt(materializedPick.overallPick)
            .currentOwnerTeamId,
        _user,
      );

      // Execute Year 3 draft and verify the final lawful owner (_user) selects & holds DraftRights
      // for the exact Year-3 R1 asset tracked from Y1 -> Y2 -> Y3!
      const draftService = DraftExecutionService();
      y3Opening = draftService.startDraft(y3Opening);
      while (!y3Opening.draftExecutionState.isCompleted) {
        if (y3Opening.draftExecutionState.isHumanTurn(
          order: y3Opening.draftOrder,
          userTeamId: y3Opening.userFranchiseId,
        )) {
          final pick = y3Opening.draftClass.prospects.firstWhere(
            (p) => !y3Opening.draftExecutionState.draftRights.containsKey(
              p.id.value,
            ),
          );
          y3Opening = draftService.makeHumanSelection(
            career: y3Opening,
            prospectId: pick.id,
          );
        } else {
          y3Opening = draftService.executeAiSelection(y3Opening);
        }
      }
      final selection = y3Opening.draftExecutionState.selections.singleWhere(
        (s) => s.overallPick == materializedPick.overallPick,
      );
      expect(selection.selectingTeamId, _user);
      expect(
        y3Opening
            .draftExecutionState
            .draftRights[selection.prospectId.value]!
            .owningTeamId,
        _user,
      );
      // Uninvolved team-17 R2 pick remained owned and drafted by team-17 cleanly:
      final uninvolvedR2 = y3Opening.draftExecutionState.selections.singleWhere(
        (s) => s.overallPick == t17MatR2.overallPick,
      );
      expect(uninvolvedR2.selectingTeamId, const TeamId('team-17'));
      expect(
        y3Opening
            .draftExecutionState
            .draftRights[uninvolvedR2.prospectId.value]!
            .owningTeamId,
        const TeamId('team-17'),
      );

      final finalReloaded = GmCareerCodec.decode(
        GmCareerCodec.encode(y3Opening),
      );
      expect(finalReloaded.schemaVersion, 31);
      expect(finalReloaded.futureDraftPicks.length, 240);
      expect(finalReloaded.futureDraftPicks.draftYears, [4, 5, 6, 7]);
      expect(finalReloaded.seasonHistory, hasLength(2));
      expect(
        SeasonArchiveCodec.digestOf(
          (await storage.readArchive(seasonYear: 1, slot: 't04c_multiseason'))!,
        ),
        finalReloaded.seasonHistory[0].archiveDigest,
      );
      expect(
        SeasonArchiveCodec.digestOf(
          (await storage.readArchive(seasonYear: 2, slot: 't04c_multiseason'))!,
        ),
        finalReloaded.seasonHistory[1].archiveDigest,
      );
    },
  );

  test(
    'production controller and persistent storage support all 6 required package classes with reload parity',
    () async {
      final storage = _FaultStorage(directoryPath: tempDir.path);
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.contender,
          seed: 777001,
        ),
      );

      Future<void> runClassCheck(
        String slotName,
        PlayerTradeProposal Function(GmCareer c) buildProposal,
        void Function(GmCareer before, GmCareer reloaded) assertOwnership,
      ) async {
        final ctrl = GmCareerController(storage: storage);
        addTearDown(ctrl.dispose);
        await ctrl.startCareer(setup, slot: slotName);
        final before = ctrl.career!;
        final prop = buildProposal(before);
        final quote = ctrl.evaluateTrade(prop);
        expect(quote.status, TradeOfferStatus.legalAccepted, reason: slotName);
        expect(quote.valuationVersion, 2);
        expect(quote.balancingRevision, 2);
        await ctrl.executeTrade(prop, quote, slot: slotName);

        final reloadedCtrl = GmCareerController(storage: storage);
        addTearDown(reloadedCtrl.dispose);
        await reloadedCtrl.loadCareer(slot: slotName);
        final reloaded = reloadedCtrl.career!;
        expect(reloaded.tradeHistory, hasLength(1), reason: slotName);
        expect(reloaded.futureDraftPicks.length, 180, reason: slotName);
        expect(reloaded.draftOrder.totalPicks, 60, reason: slotName);
        assertOwnership(before, reloaded);
      }

      PlayerTradeProposal findAcceptedFor(
        GmCareer c, {
        required bool fromFirstPlayer,
        required bool fromSecondPlayer,
        required bool materializedPicks,
        required List<FutureDraftPickTradeAsset> Function(TeamId opp)
        futureFromFirst,
        required List<FutureDraftPickTradeAsset> Function(TeamId opp)
        futureFromSecond,
      }) {
        final firstLegacy =
            [
              for (final p in c.userTeam.roster.standardPlayers)
                if (c.finances.contractForPlayer(p.id)?.source ==
                    ContractSource.legacy)
                  p,
            ]..sort(
              (a, b) => b.attributes.overallRating.compareTo(
                a.attributes.overallRating,
              ),
            );
        for (final opp in c.league.teams.where((t) => t.id != _user)) {
          final matFirst = materializedPicks
              ? [
                  (
                    draftYear: 1,
                    overallPick: c.draftOrder.picks
                        .firstWhere(
                          (p) => p.currentOwnerTeamId == _user && p.round == 2,
                        )
                        .overallPick,
                    expectedOwner: _user,
                  ),
                ]
              : const <DraftPickTradeAsset>[];
          final matSecond = materializedPicks
              ? [
                  (
                    draftYear: 1,
                    overallPick: c.draftOrder.picks
                        .firstWhere(
                          (p) => p.currentOwnerTeamId == opp.id && p.round == 1,
                        )
                        .overallPick,
                    expectedOwner: opp.id,
                  ),
                ]
              : const <DraftPickTradeAsset>[];
          final ff = futureFromFirst(opp.id);
          final fs = futureFromSecond(opp.id);
          if (!fromFirstPlayer && !fromSecondPlayer) {
            final p = PlayerTradeProposal(
              careerId: c.id,
              seasonYear: 1,
              expectedTradeCount: 0,
              firstTeam: _user,
              secondTeam: opp.id,
              picksFromFirst: matFirst,
              picksFromSecond: matSecond,
              futurePicksFromFirst: ff,
              futurePicksFromSecond: fs,
            );
            if (TradeOfferService.evaluate(c, p).status ==
                TradeOfferStatus.legalAccepted) {
              return p;
            }
            continue;
          }
          final oppLegacy =
              [
                for (final p in opp.roster.standardPlayers)
                  if (c.finances.contractForPlayer(p.id)?.source ==
                      ContractSource.legacy)
                    p,
              ]..sort(
                (a, b) => a.attributes.overallRating.compareTo(
                  b.attributes.overallRating,
                ),
              );
          for (final p1 in firstLegacy.take(5)) {
            final c1 = c.finances.contractForPlayer(p1.id)!.id;
            if (!fromSecondPlayer) {
              final p = PlayerTradeProposal(
                careerId: c.id,
                seasonYear: 1,
                expectedTradeCount: 0,
                firstTeam: _user,
                secondTeam: opp.id,
                fromFirst: [(playerId: p1.id, contractId: c1)],
                picksFromFirst: matFirst,
                picksFromSecond: matSecond,
                futurePicksFromFirst: ff,
                futurePicksFromSecond: fs,
              );
              if (TradeOfferService.evaluate(c, p).status ==
                  TradeOfferStatus.legalAccepted) {
                return p;
              }
              continue;
            }
            for (final p2 in oppLegacy.take(6)) {
              final c2 = c.finances.contractForPlayer(p2.id)!.id;
              final p = PlayerTradeProposal(
                careerId: c.id,
                seasonYear: 1,
                expectedTradeCount: 0,
                firstTeam: _user,
                secondTeam: opp.id,
                fromFirst: fromFirstPlayer
                    ? [(playerId: p1.id, contractId: c1)]
                    : const [],
                fromSecond: [(playerId: p2.id, contractId: c2)],
                picksFromFirst: matFirst,
                picksFromSecond: matSecond,
                futurePicksFromFirst: ff,
                futurePicksFromSecond: fs,
              );
              if (TradeOfferService.evaluate(c, p).status ==
                  TradeOfferStatus.legalAccepted) {
                return p;
              }
            }
          }
        }
        throw StateError('No controller accepted package found');
      }

      // 1. Player for future pick
      late TeamId opp1;
      await runClassCheck(
        'pkg_player_future',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: true,
            fromSecondPlayer: false,
            materializedPicks: false,
            futureFromFirst: (_) => const [],
            futureFromSecond: (opp) => [
              (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
            ],
          );
          opp1 = p.secondTeam;
          return p;
        },
        (_, r) => expect(
          r.futureDraftPicks
              .pickFor(draftYear: 4, round: 2, originalOwnerTeamId: opp1)!
              .currentOwnerTeamId,
          _user,
        ),
      );

      // 2. Future pick for future pick
      late TeamId opp2;
      await runClassCheck(
        'pkg_future_for_future',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: false,
            fromSecondPlayer: false,
            materializedPicks: false,
            futureFromFirst: (_) => const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: _user,
                expectedOwner: _user,
              ),
            ],
            futureFromSecond: (opp) => [
              (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
            ],
          );
          opp2 = p.secondTeam;
          return p;
        },
        (_, r) => expect(
          r.futureDraftPicks
              .pickFor(draftYear: 4, round: 2, originalOwnerTeamId: opp2)!
              .currentOwnerTeamId,
          _user,
        ),
      );

      // 3. Future R1 and R2 mixed package
      late TeamId opp3;
      await runClassCheck(
        'pkg_future_r1_r2',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: false,
            fromSecondPlayer: false,
            materializedPicks: false,
            futureFromFirst: (_) => const [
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
            ],
            futureFromSecond: (opp) => [
              (draftYear: 3, round: 2, originalOwner: opp, expectedOwner: opp),
            ],
          );
          opp3 = p.secondTeam;
          return p;
        },
        (_, r) => expect(
          r.futureDraftPicks
              .pickFor(draftYear: 2, round: 1, originalOwnerTeamId: _user)!
              .currentOwnerTeamId,
          opp3,
        ),
      );

      // 4. Multiple future-pick package (Y2 R1 + Y4 R1 + Y3 R2 vs opp Y3 R2)
      late TeamId opp4;
      await runClassCheck(
        'pkg_multi_future',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: false,
            fromSecondPlayer: false,
            materializedPicks: false,
            futureFromFirst: (_) => const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: _user,
                expectedOwner: _user,
              ),
              (
                draftYear: 4,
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
            ],
            futureFromSecond: (opp) => [
              (draftYear: 3, round: 2, originalOwner: opp, expectedOwner: opp),
            ],
          );
          opp4 = p.secondTeam;
          return p;
        },
        (_, r) => expect(
          r.futureDraftPicks
              .pickFor(draftYear: 4, round: 1, originalOwnerTeamId: _user)!
              .currentOwnerTeamId,
          opp4,
        ),
      );

      // 5. Player and materialized-pick package
      late int matSlot5;
      await runClassCheck(
        'pkg_player_mat',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: true,
            fromSecondPlayer: true,
            materializedPicks: true,
            futureFromFirst: (_) => const [],
            futureFromSecond: (_) => const [],
          );
          matSlot5 = p.picksFromSecond.single.overallPick;
          return p;
        },
        (_, r) =>
            expect(r.draftOrder.pickAt(matSlot5).currentOwnerTeamId, _user),
      );

      // 6. Mixed player, materialized-pick, and future-pick package
      late int matSlot6;
      late TeamId opp6;
      await runClassCheck(
        'pkg_full_mixed',
        (c) {
          final p = findAcceptedFor(
            c,
            fromFirstPlayer: true,
            fromSecondPlayer: true,
            materializedPicks: true,
            futureFromFirst: (_) => const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: _user,
                expectedOwner: _user,
              ),
            ],
            futureFromSecond: (opp) => [
              (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
            ],
          );
          matSlot6 = p.picksFromSecond.single.overallPick;
          opp6 = p.secondTeam;
          return p;
        },
        (_, r) {
          expect(r.draftOrder.pickAt(matSlot6).currentOwnerTeamId, _user);
          expect(
            r.futureDraftPicks
                .pickFor(draftYear: 4, round: 2, originalOwnerTeamId: opp6)!
                .currentOwnerTeamId,
            _user,
          );
        },
      );
    },
  );
}
