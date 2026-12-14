import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_setup_screens.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

const _seed = 20261028;

GmCareer _buildCompletedYear1({
  required String id,
  TeamId userTeam = const TeamId('team-1'),
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: userTeam,
      selectedSituation: FranchiseSituation.tanking,
      seed: _seed,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: id);
  const draftService = DraftExecutionService();
  const aiSigningService = RookieAiSigningService();
  const signingService = RookieSigningService();
  const marketService = FreeAgentMarketService();
  const clearanceService = OffseasonClearanceService();
  const hardshipService = HardshipSettlementService();
  const rsEntryService = RegularSeasonEntryService();
  const rsScheduleService = RegularSeasonScheduleService();

  c = draftService.startDraft(c);
  while (!c.draftExecutionState.isCompleted) {
    if (c.draftExecutionState.isHumanTurn(
      order: c.draftOrder,
      userTeamId: c.userFranchiseId,
    )) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !c.draftExecutionState.draftRights.containsKey(p.id.value),
      );
      c = draftService.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draftService.executeAiSelection(c);
    }
  }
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

class _FailingBackupFileOps implements CareerStorageFileOps {
  _FailingBackupFileOps({this.failOnBackupTempWrite = false});

  final bool failOnBackupTempWrite;

  @override
  Future<void> copy(File source, String newPath) => source.copy(newPath);

  @override
  Future<void> createParentDir(File file) =>
      file.parent.create(recursive: true);

  @override
  Future<void> delete(File file) => file.delete();

  @override
  Future<bool> exists(File file) => file.exists();

  @override
  Future<int> length(File file) => file.length();

  @override
  Future<String> readAsString(File file) => file.readAsString();

  @override
  Future<void> rename(File source, String newPath) => source.rename(newPath);

  @override
  Future<void> writeAsString(
    File file,
    String contents, {
    bool flush = false,
  }) async {
    if (failOnBackupTempWrite && file.path.contains('_replaced_')) {
      throw const FileSystemException('Simulated backup write failure');
    }
    await file.writeAsString(contents, flush: flush);
  }
}

void main() {
  late GmCareer careerA;
  late GmCareer careerB;
  late SeasonArchive archiveA;
  late ({String json, String digest}) encodedA;
  late SeasonArchive archiveB;
  late ({String json, String digest}) encodedB;

  setUpAll(() {
    careerA = _buildCompletedYear1(id: 'career-a');
    careerB = _buildCompletedYear1(
      id: 'career-b',
      userTeam: const TeamId('team-2'),
    );
    archiveA = SeasonArchive.fromCareer(careerA);
    encodedA = SeasonArchiveCodec.encodeWithDigest(archiveA);
    archiveB = SeasonArchive.fromCareer(careerB);
    encodedB = SeasonArchiveCodec.encodeWithDigest(archiveB);
  });

  group('ALPHA-03 T01: Career-Scoped Archive Isolation & Safe Replacement', () {
    test(
      '1. Same-configuration independent careers receive distinct career IDs',
      () {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: _seed,
          ),
        );
        final ids = <String>{
          for (var i = 0; i < 10; i++) GmCareer.fromSetupResult(setup).id,
        };
        expect(ids, hasLength(10));
      },
    );

    test(
      '2. Filename and namespace safety rejects empty IDs and sanitizes traversal/special chars',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t01_names_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });
        final storage = FileGmCareerStorage(directoryPath: tempDir.path);

        expect(
          () => storage.resolveArchivePath(1, 'default', ''),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(
          () => storage.resolveArchivePath(1, 'default', '   '),
          throwsA(isA<GmCareerStorageException>()),
        );

        final evilPath = storage.resolveArchivePath(
          1,
          'default',
          '../../etc/passwd:CON',
        );
        expect(evilPath.contains('..'), isFalse);
        expect(evilPath.contains('passwd'), isFalse);
        expect(
          File(evilPath).parent.path,
          equals(Directory(tempDir.path).path),
        );

        // Case-distinct career IDs do not collide on Windows.
        final upperPath = storage.resolveArchivePath(1, 'default', 'Career-X');
        final lowerPath = storage.resolveArchivePath(1, 'default', 'career-x');
        expect(upperPath, isNot(equals(lowerPath)));
      },
    );

    test(
      '3. File-backed & in-memory archive isolation, idempotency, and conflict rejection',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t01_iso_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });

        for (final storage in <GmCareerArchiveStorage>[
          FileGmCareerStorage(directoryPath: tempDir.path),
          InMemoryGmCareerStorage(),
        ]) {
          await storage.writeArchive(
            seasonYear: 1,
            archiveJson: encodedA.json,
            expectedDigest: encodedA.digest,
            careerId: 'career-a',
          );
          // Idempotent repeat succeeds.
          await storage.writeArchive(
            seasonYear: 1,
            archiveJson: encodedA.json,
            expectedDigest: encodedA.digest,
            careerId: 'career-a',
          );
          // Same career + year with different digest/content is rejected.
          await expectLater(
            storage.writeArchive(
              seasonYear: 1,
              archiveJson: encodedB.json,
              expectedDigest: encodedB.digest,
              careerId: 'career-a',
            ),
            throwsA(isA<GmCareerStorageException>()),
          );

          // Different career in same slot + year succeeds without conflict.
          await storage.writeArchive(
            seasonYear: 1,
            archiveJson: encodedB.json,
            expectedDigest: encodedB.digest,
            careerId: 'career-b',
          );

          expect(
            await storage.readArchive(seasonYear: 1, careerId: 'career-a'),
            encodedA.json,
          );
          expect(
            await storage.readArchive(seasonYear: 1, careerId: 'career-b'),
            encodedB.json,
          );
          expect(
            await storage.hasArchive(seasonYear: 1, careerId: 'career-c'),
            isFalse,
          );
        }
      },
    );

    test(
      '4. Legacy archive compatibility: matching read, foreign isolation, corrupt rejection, and non-destructive promotion',
      timeout: const Timeout(Duration(minutes: 2)),
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t01_legacy_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });

        final fileStorage = FileGmCareerStorage(directoryPath: tempDir.path);
        // Write legacy (careerId == null) archive belonging to career-a.
        await fileStorage.writeArchive(
          seasonYear: 1,
          archiveJson: encodedA.json,
          expectedDigest: encodedA.digest,
        );
        final legacyFile = File(fileStorage.resolveArchivePath(1));
        expect(await legacyFile.exists(), isTrue);

        // Matching career-a can read and check legacy archive.
        expect(
          await fileStorage.hasArchive(seasonYear: 1, careerId: 'career-a'),
          isTrue,
        );
        expect(
          await fileStorage.readArchive(seasonYear: 1, careerId: 'career-a'),
          encodedA.json,
        );

        // Foreign career-b cannot read career-a's legacy archive.
        expect(
          await fileStorage.hasArchive(seasonYear: 1, careerId: 'career-b'),
          isFalse,
        );
        expect(
          await fileStorage.readArchive(seasonYear: 1, careerId: 'career-b'),
          isNull,
        );

        // Non-destructive promotion on writeArchive for matching career-a preserves legacy file.
        await fileStorage.writeArchive(
          seasonYear: 1,
          archiveJson: encodedA.json,
          expectedDigest: encodedA.digest,
          careerId: 'career-a',
        );
        expect(await legacyFile.exists(), isTrue);
        expect(
          await File(
            fileStorage.resolveArchivePath(1, 'default', 'career-a'),
          ).exists(),
          isTrue,
        );

        // Corrupt legacy archive is never treated as missing.
        await legacyFile.writeAsString('{corrupt-legacy', flush: true);
        await expectLater(
          fileStorage.readArchive(seasonYear: 1, careerId: 'career-b'),
          throwsA(isA<GmCareerStorageException>()),
        );
        await expectLater(
          fileStorage.hasArchive(seasonYear: 1, careerId: 'career-b'),
          throwsA(isA<GmCareerStorageException>()),
        );
      },
    );

    test(
      '5. Backup failure prevents unsafe replacement; replacement save failure preserves backup & previous career',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t01_failures_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });

        final seedStorage = FileGmCareerStorage(directoryPath: tempDir.path);
        final careerAJson = GmCareerCodec.encode(careerA);
        final careerBJson = GmCareerCodec.encode(careerB);
        await seedStorage.write(careerAJson);

        // Backup failure aborts replacement without touching Career A.
        final failBackupStorage = FileGmCareerStorage(
          directoryPath: tempDir.path,
          fileOps: _FailingBackupFileOps(failOnBackupTempWrite: true),
        );
        await expectLater(
          failBackupStorage.replaceActiveCareer(careerBJson),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(
          GmCareerCodec.decode((await seedStorage.read())!).id,
          'career-a',
        );

        // Replacement write failure preserves Career A backup in-memory.
        final memStorage = InMemoryGmCareerStorage();
        await memStorage.write(careerAJson);
        memStorage.shouldThrowOnWrite = true;
        await expectLater(
          memStorage.replaceActiveCareer(careerBJson),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(
          await memStorage.readReplacedCareerBackup(careerId: 'career-a'),
          careerAJson,
        );
      },
    );

    test(
      '6. Previous-career recovery & bundle export/import isolation',
      timeout: const Timeout(Duration(minutes: 2)),
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'alpha03_t01_restore_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });

        final storage = FileGmCareerStorage(directoryPath: tempDir.path);
        await storage.write(GmCareerCodec.encode(careerA));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        await controller.continueToNextSeason(confirmed: true);
        expect(controller.career!.id, 'career-a');
        expect(controller.career!.currentYear, 2);

        // Replace Career A with Career B, then roll Career B over to Year 2.
        await storage.replaceActiveCareer(GmCareerCodec.encode(careerB));
        await controller.loadCareer();
        await controller.continueToNextSeason(confirmed: true);
        expect(controller.career!.id, 'career-b');
        expect(controller.career!.currentYear, 2);

        // Export Career B bundle: contains only Career B.
        final bundleBJson = await controller.exportCareerBundle();
        final importedB = const CareerBundleService().importBundle(bundleBJson);
        expect(importedB.career.id, 'career-b');
        expect(importedB.verifiedArchivesByYear[1], isNotNull);

        // Restore Career A via controller recovery path: Career A + its Y1 archive work!
        await controller.restoreReplacedCareer(careerId: 'career-a');
        expect(controller.career!.id, 'career-a');
        expect(controller.career!.currentYear, 2);
        final restoredArchiveA = await controller.loadSeasonArchive(1);
        expect(restoredArchiveA.careerId, 'career-a');
        expect(await controller.listReplacedCareerIds(), contains('career-b'));

        final bundleAJson = await controller.exportCareerBundle();
        final importedA = const CareerBundleService().importBundle(bundleAJson);
        expect(importedA.career.id, 'career-a');
      },
    );

    testWidgets(
      '7. Setup confirmation dialog communicates backup retention on replacement',
      (tester) async {
        final storage = InMemoryGmCareerStorage();
        await storage.write(GmCareerCodec.encode(careerA));
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        final setupB = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-2'),
            selectedSituation: FranchiseSituation.tanking,
            seed: _seed,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: CareerLeaguePreviewScreen(
              result: setupB,
              careerStorage: storage,
              careerController: controller,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final startButton = find.byKey(const ValueKey('start-career-button'));
        await tester.scrollUntilVisible(
          startButton,
          300,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('career-preview-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(startButton);
        await tester.pumpAndSettle();

        expect(find.text('Replace Existing Career?'), findsOneWidget);
        expect(
          find.textContaining('recoverable backup of your previous career'),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('confirm-overwrite-career-button')),
        );
        await tester.pumpAndSettle();

        expect(controller.career!.id, isNot('career-a'));
        expect(await controller.listReplacedCareerIds(), contains('career-a'));
      },
    );
  });
}
