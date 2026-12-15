import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;
import 'package:test/test.dart';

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

void main() {
  group('ALPHA-04 T03: Calibrated Model & Level 2 Multi-Year Rollover', () {
    test(
      'three consecutive authoritative rollovers (Y1->Y4) preserve invariants and measure persistence latency',
      () {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        var career = GmCareer.fromSetupResult(setup, id: 'alpha04-t03-l2');
        final archiveJsons = <int, String>{};

        for (var yr = 1; yr <= 3; yr++) {
          final completed = _completeSeasonFromOpeningOffseason(career);
          final swRoll = Stopwatch()..start();
          final prep = const SeasonRolloverService().prepareArchiveAndRollover(
            current: completed,
          );
          swRoll.stop();

          archiveJsons[yr] = prep.archiveJson;
          career = prep.rolloverResult.nextCareer;

          expect(career.currentYear, yr + 1);
          expect(career.developmentHistory.length, yr);
          expect(career.developmentHistory.last.seasonYear, yr);

          // Ensure SeasonArchive does not contain developmentHistory duplication.
          expect(prep.archiveJson.contains('developmentHistory'), isFalse);

          final swEncode = Stopwatch()..start();
          final encoded = GmCareerCodec.encode(career);
          swEncode.stop();

          final swDecode = Stopwatch()..start();
          final decoded = GmCareerCodec.decode(encoded);
          swDecode.stop();

          expect(decoded.developmentHistory.length, yr);
          final devHistBytes = utf8
              .encode(
                jsonEncode([
                  for (final r in career.developmentHistory) r.toJson(),
                ]),
              )
              .length;
          // ignore: avoid_print
          print(
            'ALPHA04_T03_L2 year=$yr rolloverMs=${swRoll.elapsedMilliseconds} '
            'encodeMs=${swEncode.elapsedMilliseconds} decodeMs=${swDecode.elapsedMilliseconds} '
            'careerBytes=${encoded.length} devHistBytes=$devHistBytes '
            'entries=${career.developmentHistory.last.entries.length}',
          );
        }
      },
    );
  });
}
