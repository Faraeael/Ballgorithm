import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;
import 'package:test/test.dart';

GmCareer _buildCompletedSeason1({int seed = 20261028}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: FranchiseSituation.tanking,
      seed: seed,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: 'alpha04-t02-$seed');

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
  // Sign the user's first draft right and leave the remaining user right(s)
  // unsigned so they roll over as CarriedUnsignedProspect.
  final userRights = c.unsignedDraftRights
      .where((r) => r.owningTeamId == c.userFranchiseId)
      .toList();
  for (var i = 0; i < userRights.length; i++) {
    c = const RookieSigningService().signDraftedRookie(
      career: c,
      teamId: c.userFranchiseId,
      prospectId: userRights[i].prospectId,
      category: RosterCategory.standard,
      durationYears: 2,
    );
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
  late GmCareer completedY1;

  setUpAll(() {
    completedY1 = _buildCompletedSeason1(seed: 20261028);
  });

  group('ALPHA-04 T02: Rollover Development Integration & Schema v34', () {
    test(
      'genuine rollover develops all eligible populations once, excludes retirees & Y2 draft, and matches direct engine',
      () {
        final prep = const SeasonRolloverService().prepareArchiveAndRollover(
          current: completedY1,
        );
        final y2 = prep.rolloverResult.nextCareer;
        final devRecord = prep.rolloverResult.rolloverPlan.developmentRecord;

        expect(y2.schemaVersion, GmCareer.currentSchemaVersion);
        expect(y2.currentYear, 2);
        expect(y2.developmentPolicyVersion, 1);
        expect(y2.developmentHistory, hasLength(1));
        expect(y2.developmentHistory.single.seasonYear, 1);

        final retiredIds = {
          for (final r in prep.rolloverResult.rolloverPlan.retirements)
            r.playerId.value,
        };
        final entryById = {
          for (final e in devRecord.entries) e.playerId.value: e,
        };
        expect(entryById.length, devRecord.entries.length);

        // Retiring players must NOT have development entries.
        for (final rid in retiredIds) {
          expect(entryById.containsKey(rid), isFalse);
        }

        // Newly generated Y2 draft prospects must NOT have development entries.
        for (final p in y2.draftClass.prospects) {
          expect(entryById.containsKey(p.id.value), isFalse);
        }

        // Verify every surviving rostered player against direct PlayerDevelopmentService.
        const engine = PlayerDevelopmentService();
        for (final team in completedY1.league.teams) {
          for (final prevPlayer in team.players) {
            if (retiredIds.contains(prevPlayer.id.value)) continue;
            final prevProf = completedY1.careerProfiles.forPlayer(
              prevPlayer.id,
            )!;
            final expected = engine.develop(
              PlayerDevelopmentRequest(
                attributes: prevPlayer.attributes,
                age: prevProf.age,
                potential: prevProf.potential,
                trajectory: prevProf.trajectory,
                playerId: prevPlayer.id,
                generationSeed: completedY1.generationSeed,
                completedSeasonYear: 1,
                policyVersion: completedY1.developmentPolicyVersion,
              ),
            );
            final entry = entryById[prevPlayer.id.value]!;
            expect(entry.preAgingAge, prevProf.age);
            expect(entry.previousOverall, expected.previousOverallRating);
            expect(entry.updatedOverall, expected.updatedOverallRating);
            expect(entry.attributeDeltas, expected.attributeDeltas);
            expect(entry.updatedPotential, expected.updatedPotential);

            // Check next-season state (continuing roster or expiring FA).
            final y2Prof = y2.careerProfiles.forPlayer(prevPlayer.id);
            if (y2Prof != null) {
              final y2Player = y2.league.teams
                  .expand((t) => t.players)
                  .firstWhere((p) => p.id == prevPlayer.id);
              expect(y2Prof.age, prevProf.age + 1);
              expect(y2Prof.potential, expected.updatedPotential);
              expect(
                y2Player.attributes.asMap,
                expected.updatedAttributes.asMap,
              );
            } else {
              final fa = y2.freeAgentPool.byId(prevPlayer.id)!;
              expect(fa.profile.age, prevProf.age + 1);
              expect(fa.profile.potential, expected.updatedPotential);
              expect(
                fa.player.attributes.asMap,
                expected.updatedAttributes.asMap,
              );
            }
          }
        }

        // Carried unsigned draft prospects developed & aged +1 and remain signable.
        expect(y2.carriedUnsignedProspects, isNotEmpty);
        final carriedId = y2.carriedUnsignedProspects.keys.first;
        final carried = y2.carriedUnsignedProspects[carriedId]!;
        final origProspect = completedY1.draftClass.byId(PlayerId(carriedId))!;
        expect(carried.age, origProspect.age + 1);
        expect(
          entryById[carriedId]!.population,
          DevelopmentPopulation.unsignedProspect,
        );

        // Carried right remains signable via RookieSigningService.
        final signableCarried = y2.careerDraftRights.entries.firstWhere(
          (e) =>
              y2.league.teams
                  .firstWhere((t) => t.id == e.value.owningTeamId)
                  .roster
                  .standardCount <
              15,
        );
        final signedCareer = const RookieSigningService().signDraftedRookie(
          career: y2,
          teamId: signableCarried.value.owningTeamId,
          prospectId: PlayerId(signableCarried.key),
          category: RosterCategory.standard,
          durationYears: 2,
        );
        expect(
          signedCareer.rookieSigningLedger.isSigned(
            PlayerId(signableCarried.key),
          ),
          isTrue,
        );

        // Historical SeasonArchive preserves pre-development Year 1 state, and codec round-trips.
        final archive = SeasonArchiveCodec.decodeAndVerify(
          prep.archiveJson,
          expectedDigest: prep.archiveDigest,
          expectedCareerId: completedY1.id,
          expectedSeasonYear: 1,
        );
        expect(archive.seasonYear, 1);

        final encodedY2 = GmCareerCodec.encode(y2);
        final reloadedY2 = GmCareerCodec.decode(encodedY2);
        expect(reloadedY2.developmentHistory.length, 1);
        expect(GmCareerCodec.encode(reloadedY2), equals(encodedY2));

        // Bundle export/import preserves v34 developmentHistory.
        final bundle = const CareerBundleService().exportBundle(
          activeCareerJson: encodedY2,
          archivesByYear: {1: prep.archiveJson},
        );
        final imported = const CareerBundleService().importBundle(bundle);
        expect(imported.career.developmentHistory.length, 1);

        // Lightweight integration diagnostics printout.
        final devJsonBytes = utf8.encode(jsonEncode(devRecord.toJson())).length;
        final rosteredEntries = devRecord.entries
            .where((e) => e.population == DevelopmentPopulation.rostered)
            .toList();
        final faEntries = devRecord.entries
            .where((e) => e.population == DevelopmentPopulation.freeAgent)
            .toList();
        final prospectEntries = devRecord.entries
            .where(
              (e) => e.population == DevelopmentPopulation.unsignedProspect,
            )
            .toList();
        double meanDelta(List<PlayerDevelopmentEntry> list) => list.isEmpty
            ? 0
            : list.map((e) => e.overallDelta).reduce((a, b) => a + b) /
                  list.length;
        // ignore: avoid_print
        print(
          'ALPHA04_T02_DIAG totalEntries=${devRecord.entries.length} '
          'retired=${retiredIds.length} '
          'rostered=${rosteredEntries.length}(mean=${meanDelta(rosteredEntries).toStringAsFixed(2)}) '
          'fa=${faEntries.length}(mean=${meanDelta(faEntries).toStringAsFixed(2)}) '
          'prospect=${prospectEntries.length}(mean=${meanDelta(prospectEntries).toStringAsFixed(2)}) '
          'devRecordBytes=$devJsonBytes '
          'est10YrKB=${(devJsonBytes * 10 / 1024).toStringAsFixed(1)} '
          'est30YrKB=${(devJsonBytes * 30 / 1024).toStringAsFixed(1)}',
        );
      },
    );

    test(
      'v33 migration preserves players without retroactive development and rejects malformed/unsupported v34 data',
      () {
        final v34Map =
            jsonDecode(GmCareerCodec.encode(completedY1))
                as Map<String, dynamic>;
        final v33Map = Map<String, dynamic>.from(v34Map)
          ..['schemaVersion'] = 33
          ..remove('developmentPolicyVersion')
          ..remove('developmentHistory')
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints')
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints');

        final migrated = GmCareerCodec.decode(jsonEncode(v33Map));
        expect(migrated.schemaVersion, GmCareer.currentSchemaVersion);
        expect(migrated.developmentPolicyVersion, 1);
        expect(migrated.developmentHistory, isEmpty);
        // Players remain identical to pre-migration state.
        expect(
          migrated.league.teams.first.players.first.attributes.asMap,
          completedY1.league.teams.first.players.first.attributes.asMap,
        );

        // Reject v34 fields inside < v34 payload.
        final badV33 = Map<String, dynamic>.from(v33Map)
          ..['developmentHistory'] = <dynamic>[];
        expect(
          () => GmCareerCodec.decode(jsonEncode(badV33)),
          throwsFormatException,
        );

        // Reject unsupported developmentPolicyVersion.
        final badPolicy = Map<String, dynamic>.from(v34Map)
          ..['developmentPolicyVersion'] = 99;
        expect(
          () => GmCareerCodec.decode(jsonEncode(badPolicy)),
          throwsFormatException,
        );

        // Reject future developmentHistory year (>= currentYear).
        final prep = const SeasonRolloverService().prepareArchiveAndRollover(
          current: completedY1,
        );
        final y2Map =
            jsonDecode(GmCareerCodec.encode(prep.rolloverResult.nextCareer))
                as Map<String, dynamic>;
        final hist = List<Map<String, dynamic>>.from(
          (y2Map['developmentHistory'] as List).cast<Map<String, dynamic>>(),
        );
        // Duplicate seasonYear 1
        final dupHist = Map<String, dynamic>.from(y2Map)
          ..['developmentHistory'] = [hist.first, hist.first];
        expect(
          () => GmCareerCodec.decode(jsonEncode(dupHist)),
          throwsFormatException,
        );

        // Future seasonYear 2 when currentYear == 2
        final futureRec = Map<String, dynamic>.from(hist.first)
          ..['seasonYear'] = 2;
        final futureHist = Map<String, dynamic>.from(y2Map)
          ..['developmentHistory'] = [futureRec];
        expect(
          () => GmCareerCodec.decode(jsonEncode(futureHist)),
          throwsFormatException,
        );
      },
    );
  });
}
