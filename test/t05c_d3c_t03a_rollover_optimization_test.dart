import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../integration_test/support/d3c_fixture_helper.dart';

String _sha256(String s) => sha256.convert(utf8.encode(s)).toString();

String _projectV27Sha(String encoded) {
  final value = jsonDecode(encoded) as Map<String, dynamic>
    ..['schemaVersion'] = 27
    ..remove('tradeHistory')
    ..remove('futureDraftPicks')
    ..remove('autonomousTradeMarketCheckpoints')
    ..remove('incomingTradeOffers')
    ..remove('incomingTradeOfferCheckpoints')
    ..remove('emergencySettlement');
  return _sha256(jsonEncode(value));
}

void main() {
  // Rebaselined for ROT-01 (CareerRotationService.automaticFor natural-position
  // starter selection), which changes simulated game outcomes in Y1/Y2.
  // Pre-ROT-01 (6664ceb..c460282): 73507ba6..., 03eb0bc0..., efd8aaf9..., cd263778....
  const baselineArch1Sha =
      '4ee116687fbcdf656c8348b900f7a0b6942785f76482d578416d5d900c417ade';
  // M011 schema v27 adds `staff` (180 named, now-unattached incumbents,
  // coachingEnabled false) to career JSON. With that key removed and
  // schemaVersion 26 restored, the career hashes are exactly the v26 values
  // f3b6dbbf… (Y2) and 0b02462c… (Y3); archive digests are unchanged.
  // (v26 itself was v25 30bbf735…/d900d14c… plus M010 `userRotation`.)
  const baselineY2CareerSha =
      '3e087e940400120d88529e60169df250cbced8df472e5a8f1f21be5354ec5ff7';
  const baselineArch2Sha =
      'fa8032b37243ba629af5c2bed586ac8d97f687d3cc169118d9a5aa0db6c86fb8';
  const baselineY3CareerSha =
      '823121103c8357ace384cad71bba3e7567fa2aea1ae367219ac0ee27f5f07576';

  late GmCareer y1Completed;
  late GmCareer y2Completed;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    final y1Initial = GmCareer.fromSetupResult(setup, id: 'd3c-t03a-baseline');
    y1Completed = completeSeasonFromSetup(y1Initial);
    final y2Initial = const SeasonRolloverService()
        .prepareArchiveAndRollover(current: y1Completed)
        .rolloverResult
        .nextCareer;
    y2Completed = completeSeasonFromSetup(y2Initial);
  });

  test(
    'Optimized rollover produces byte-identical Y1->Y2->Y3 outputs and SHA-256 digests',
    timeout: const Timeout(Duration(minutes: 2)),
    () async {
      // 1. rolloverWithPlans path
      final arch1 = SeasonArchive.fromCareer(y1Completed);
      final encArch1 = SeasonArchiveCodec.encodeWithDigest(arch1);
      final rec1 = arch1.toHistoryRecord(encArch1.digest);
      final y2ViaRollover = const SeasonRolloverService()
          .rolloverWithPlans(current: y1Completed, archiveRecord: rec1)
          .nextCareer;
      expect(encArch1.digest, baselineArch1Sha);
      expect(
        _projectV27Sha(GmCareerCodec.encode(y2ViaRollover)),
        baselineY2CareerSha,
      );
      expect(rec1.championTeamId, const TeamId('team-1'));

      // 2. prepareArchiveAndRollover path
      final prep2 = const SeasonRolloverService().prepareArchiveAndRollover(
        current: y2Completed,
      );
      expect(prep2.archiveDigest, baselineArch2Sha);
      expect(
        _projectV27Sha(GmCareerCodec.encode(prep2.rolloverResult.nextCareer)),
        baselineY3CareerSha,
      );

      // 3. Full controller continueToNextSeason path with real FileGmCareerStorage
      final tempDir = Directory.systemTemp.createTempSync('d3c_t03a_ctrl_');
      try {
        final storage = FileGmCareerStorage(directoryPath: tempDir.path);
        await storage.write(GmCareerCodec.encode(y2Completed));
        final ctrl = GmCareerController(storage: storage);
        try {
          await ctrl.loadCareer();
          await ctrl.continueToNextSeason(confirmed: true);
          final y3 = ctrl.career!;
          expect(y3.currentYear, 3);
          expect(y3.phase, CareerPhase.openingOffseason);
          expect(y3.league.teams.length, 30);
          expect(y3.finances.contracts.length, 118);
          expect(y3.finances.guaranteedLiabilities.length, 0);
          expect(y3.retiredPlayers.length, 4);
          expect(y3.seasonSettlements.length, 2);
          expect(y3.marketHistory.length, 2);
          expect(y3.seasonHistory.length, 2);
          // 6664ceb: one carried draft right (40 -> 39) now enters the free-agent
          // pool (408 -> 409); combined total remains 448.
          expect(y3.careerDraftRights.length, 39);
          expect(y3.freeAgentPool.entries.length, 409);
          expect(_projectV27Sha(GmCareerCodec.encode(y3)), baselineY3CareerSha);
          final storedArch2 = await storage.readArchive(seasonYear: 2);
          expect(storedArch2, isNotNull);
          expect(SeasonArchiveCodec.digestOf(storedArch2!), baselineArch2Sha);
        } finally {
          ctrl.dispose();
        }
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    },
  );

  test(
    'Adversarial validation: optimized entry points still reject invalid states and forged records',
    timeout: const Timeout(Duration(minutes: 2)),
    () async {
      const service = SeasonRolloverService();
      const planner = SeasonRolloverPlanner();
      final prep1 = service.prepareArchiveAndRollover(current: y1Completed);

      // Forged digest / mismatched SeasonHistoryRecord
      final forgedRecord = SeasonHistoryRecord(
        seasonYear: prep1.archiveRecord.seasonYear,
        seasonId: prep1.archiveRecord.seasonId,
        championTeamId: prep1.archiveRecord.championTeamId,
        regularSeasonStandings: prep1.archiveRecord.regularSeasonStandings,
        playInOutcome: prep1.archiveRecord.playInOutcome,
        playoffSeries: prep1.archiveRecord.playoffSeries,
        archiveId: prep1.archiveRecord.archiveId,
        archiveDigest: '0' * 64,
      );
      expect(
        () => service.rolloverWithPlans(
          current: y1Completed,
          archiveRecord: forgedRecord,
        ),
        throwsStateError,
      );

      // Duplicate historical record rejected at GmCareer invariant boundary
      expect(
        () => y1Completed.copyWith(seasonHistory: [prep1.archiveRecord]),
        throwsFormatException,
      );

      // Incomplete playoffs / missing championship
      final incompletePlayoffs = y1Completed.copyWith(
        phase: CareerPhase.regularSeason,
        playInState: null,
        playoffState: null,
      );
      expect(
        () => service.prepareArchiveAndRollover(current: incompletePlayoffs),
        throwsStateError,
      );
      expect(() => planner.plan(incompletePlayoffs), throwsStateError);

      // Tampered game fingerprint inside completed season
      final rs = y1Completed.regularSeasonState!;
      final firstKey = rs.gameResults.keys.first;
      final firstGame = rs.gameResults[firstKey]!;
      final tamperedResults = Map<String, RegularSeasonGameResult>.of(
        rs.gameResults,
      );
      tamperedResults[firstKey] = RegularSeasonGameResult(
        fixtureId: firstGame.fixtureId,
        seasonId: firstGame.seasonId,
        seasonYear: firstGame.seasonYear,
        homeTeamId: firstGame.homeTeamId,
        awayTeamId: firstGame.awayTeamId,
        gameSeed: firstGame.gameSeed,
        inputFingerprint: 'f' * 64,
        simulationVersion: firstGame.simulationVersion,
        rulesVersion: firstGame.rulesVersion,
        eventSchemaVersion: firstGame.eventSchemaVersion,
        prngImplementationId: firstGame.prngImplementationId,
        fingerprintVersion: firstGame.fingerprintVersion,
        coreEngineVersion: firstGame.coreEngineVersion,
        leagueSchemaVersion: firstGame.leagueSchemaVersion,
        inputEvidence: firstGame.inputEvidence,
        periodsPlayed: firstGame.periodsPlayed,
        summary: firstGame.summary,
      );
      expect(
        () => y1Completed.copyWith(
          regularSeasonState: rs.copyWith(gameResults: tamperedResults),
        ),
        throwsFormatException,
      );

      // Persistence boundary: writeArchive still rejects malformed JSON, wrong year, wrong digest
      final tempDir = Directory.systemTemp.createTempSync('d3c_t03a_adv_');
      try {
        final storage = FileGmCareerStorage(directoryPath: tempDir.path);
        await expectLater(
          storage.writeArchive(
            seasonYear: 1,
            archiveJson: '{"malformed":',
            expectedDigest: SeasonArchiveCodec.digestOf('{"malformed":'),
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        await expectLater(
          storage.writeArchive(
            seasonYear: 1,
            archiveJson: prep1.archiveJson,
            expectedDigest: '1' * 64,
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        await expectLater(
          storage.writeArchive(
            seasonYear: 2,
            archiveJson: prep1.archiveJson,
            expectedDigest: prep1.archiveDigest,
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    },
  );
}
