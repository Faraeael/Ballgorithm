import 'dart:async';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

final class _FaultStorage extends FileGmCareerStorage {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ALPHA-02C-T04 Controller, Persistence & Full-Season Integration', () {
    test(
      'single-round R9->R10, UI market status, atomic recovery, and save/reload idempotency',
      timeout: const Timeout(Duration(minutes: 4)),
      () async {
        final tempDir = Directory.systemTemp.createTempSync('t04_r10_');
        try {
          final storage = _FaultStorage(directoryPath: tempDir.path);
          final r9 = completedRegularSeasonThrough(
            scheduledSeason(
              clearOffseason(
                preFreeAgencyOffseason(
                  seed: 20261028,
                  situation: FranchiseSituation.tanking,
                ),
              ),
            ),
            completedRounds: 9,
          );
          await storage.write(GmCareerCodec.encode(r9));

          final ctrl = GmCareerController(storage: storage);
          try {
            await ctrl.loadCareer();
            expect(ctrl.career!.regularSeasonState!.completedRounds, 9);

            // Inject persistence failure after R10 + market computation
            storage.failNextWrite = true;
            await expectLater(
              ctrl.simulateNextRegularSeasonRound(
                expectedRoundNumber: 10,
                confirmed: true,
              ),
              throwsA(isA<GmCareerStorageException>()),
            );
            expect(ctrl.draftRecoveryRequired, isTrue);
            expect(ctrl.career!.regularSeasonState!.completedRounds, 9);
            expect(ctrl.career!.autonomousTradeMarketCheckpoints, isEmpty);
            expect(ctrl.marketProcessingStatus, isNull);

            // Blocked until reload
            await expectLater(
              ctrl.simulateNextRegularSeasonRound(
                expectedRoundNumber: 10,
                confirmed: true,
              ),
              throwsStateError,
            );

            // Reload R9 and retry R10 observing marketProcessingStatus
            await ctrl.loadCareer();
            expect(ctrl.draftRecoveryRequired, isFalse);
            expect(ctrl.career!.regularSeasonState!.completedRounds, 9);

            final observedStatuses = <String?>[];
            void listener() {
              observedStatuses.add(ctrl.marketProcessingStatus);
            }

            ctrl.addListener(listener);
            final sw = Stopwatch()..start();
            await ctrl.simulateNextRegularSeasonRound(
              expectedRoundNumber: 10,
              confirmed: true,
            );
            sw.stop();
            ctrl.removeListener(listener);

            expect(
              observedStatuses,
              contains('Processing league trade market...'),
            );
            expect(ctrl.marketProcessingStatus, isNull);
            expect(ctrl.career!.regularSeasonState!.completedRounds, 10);
            expect(
              ctrl.career!.autonomousTradeMarketCheckpoints.map((c) => c.key),
              ['season-1-round-10'],
            );
            // ignore: avoid_print
            print(
              'T04_CTRL_R10 elapsedMs=${sw.elapsedMilliseconds} '
              'trades=${ctrl.career!.tradeHistory.length}',
            );

            // Reload and advance R11: R10 market must not re-run
            final ctrlReloaded = GmCareerController(storage: storage);
            try {
              await ctrlReloaded.loadCareer();
              expect(
                ctrlReloaded.career!.regularSeasonState!.completedRounds,
                10,
              );
              await ctrlReloaded.simulateNextRegularSeasonRound(
                expectedRoundNumber: 11,
                confirmed: true,
              );
              expect(
                ctrlReloaded.career!.regularSeasonState!.completedRounds,
                11,
              );
              expect(
                ctrlReloaded.career!.autonomousTradeMarketCheckpoints.length,
                1,
              );
            } finally {
              ctrlReloaded.dispose();
            }
          } finally {
            ctrl.dispose();
          }
        } finally {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'bulk batch R54->R55->R56 processes R55 deadline market before R56',
      timeout: const Timeout(Duration(minutes: 4)),
      () async {
        final tempDir = Directory.systemTemp.createTempSync('t04_r55_');
        try {
          final storage = FileGmCareerStorage(directoryPath: tempDir.path);
          final r54 = completedRegularSeasonThrough(
            scheduledSeason(
              clearOffseason(
                preFreeAgencyOffseason(
                  seed: 20261030,
                  situation: FranchiseSituation.playIn,
                ),
              ),
            ),
            completedRounds: 54,
          );
          await storage.write(GmCareerCodec.encode(r54));

          final ctrl = GmCareerController(storage: storage);
          try {
            await ctrl.loadCareer();
            final sw = Stopwatch()..start();
            await ctrl.simulateRegularSeasonBatch(
              expectedStartRound: 55,
              roundCount: 2,
              confirmed: true,
            );
            while (ctrl.pausedBatchResult != null) {
              await ctrl.resumePausedBatchSimulation();
            }
            sw.stop();
            expect(ctrl.career!.regularSeasonState!.completedRounds, 56);
            expect(
              ctrl.career!.autonomousTradeMarketCheckpoints.any(
                (c) =>
                    c.key == 'season-1-round-55' &&
                    c.disposition == AutonomousTradeMarketDisposition.completed,
              ),
              isTrue,
            );
            expect(ctrl.career!.autonomousTradeMarketCheckpoints.length, 1);
            // ignore: avoid_print
            print(
              'T04_CTRL_R55_BATCH elapsedMs=${sw.elapsedMilliseconds} '
              'trades=${ctrl.career!.tradeHistory.length}',
            );
          } finally {
            ctrl.dispose();
          }
        } finally {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'full 82-game regular season through all 6 checkpoints, Play-In/Playoffs, rollover, and Year 2 R10',
      timeout: const Timeout(Duration(minutes: 10)),
      () async {
        final tempDir = Directory.systemTemp.createTempSync('t04_season_');
        try {
          final storage = FileGmCareerStorage(directoryPath: tempDir.path);
          final ready = scheduledSeason(
            clearOffseason(
              preFreeAgencyOffseason(
                seed: 20261028,
                situation: FranchiseSituation.tanking,
              ),
            ),
          );
          await storage.write(GmCareerCodec.encode(ready));

          final ctrl = GmCareerController(storage: storage);
          try {
            await ctrl.loadCareer();
            final seasonSw = Stopwatch()..start();
            await ctrl.simulateRegularSeasonBatch(
              expectedStartRound: 1,
              roundCount: 82,
              confirmed: true,
            );
            while (ctrl.pausedBatchResult != null) {
              await ctrl.resumePausedBatchSimulation();
            }
            seasonSw.stop();

            final y1 = ctrl.career!;
            expect(y1.regularSeasonState!.completedRounds, 82);
            expect(y1.regularSeasonState!.completedGames, 1230);
            expect(
              y1.autonomousTradeMarketCheckpoints.map((c) => c.key).toList(),
              [
                'season-1-round-10',
                'season-1-round-20',
                'season-1-round-30',
                'season-1-round-40',
                'season-1-round-50',
                'season-1-round-55',
              ],
            );
            for (final t in y1.tradeHistory) {
              expect(t.origin, TradeRecordOrigin.autonomous);
              expect(t.firstTeam, isNot(y1.userFranchiseId));
              expect(t.secondTeam, isNot(y1.userFranchiseId));
            }
            // ignore: avoid_print
            print(
              'T04_FULL_SEASON_82 elapsedMs=${seasonSw.elapsedMilliseconds} '
              'games=${y1.regularSeasonState!.completedGames} '
              'checkpoints=${y1.autonomousTradeMarketCheckpoints.length} '
              'trades=${y1.tradeHistory.length}',
            );

            // Complete Play-In & Playoffs -> Rollover to Year 2 -> Year 2 R10
            var post = const PlayInEntryService().enter(y1);
            for (var g = 1; g <= 3; g++) {
              post = const PlayInGameService().simulateGame(
                post,
                expectedGameId:
                    '${post.regularSeasonState!.seasonId}-playin-g$g',
              );
            }
            post = const PlayoffEntryService().enter(post);
            while (!post.playoffState!.isComplete) {
              post = const PlayoffSlateService().simulateNextSlate(post);
            }
            final prep = const SeasonRolloverService()
                .prepareArchiveAndRollover(current: post);
            await storage.writeArchive(
              seasonYear: 1,
              archiveJson: prep.archiveJson,
              expectedDigest: prep.archiveDigest,
            );
            var y2 = prep.rolloverResult.nextCareer;
            expect(y2.currentYear, 2);
            expect(y2.autonomousTradeMarketCheckpoints, isEmpty);

            // Simulate Year 2 opening offseason -> R10
            y2 = const DraftExecutionService().startDraft(y2);
            while (!y2.draftExecutionState.isCompleted) {
              if (y2.draftExecutionState.isHumanTurn(
                order: y2.draftOrder,
                userTeamId: y2.userFranchiseId,
              )) {
                final pick = y2.draftClass.prospects.firstWhere(
                  (p) => !y2.draftExecutionState.draftRights.containsKey(
                    p.id.value,
                  ),
                );
                y2 = const DraftExecutionService().makeHumanSelection(
                  career: y2,
                  prospectId: pick.id,
                );
              } else {
                y2 = const DraftExecutionService().executeAiSelection(y2);
              }
            }
            const aiSigning = RookieAiSigningService();
            y2 = aiSigning.initialize(y2);
            while (aiSigning.pendingRights(y2).isNotEmpty) {
              y2 = aiSigning.applyNextDecision(y2);
            }
            for (final r in y2.unsignedDraftRights) {
              if (r.owningTeamId == y2.userFranchiseId &&
                  y2.userTeam.roster.standardCount < 15) {
                y2 = const RookieSigningService().signDraftedRookie(
                  career: y2,
                  teamId: y2.userFranchiseId,
                  prospectId: r.prospectId,
                  category: RosterCategory.standard,
                  durationYears: 2,
                );
              }
            }
            y2 = scheduledSeason(clearOffseason(y2));
            await storage.write(GmCareerCodec.encode(y2));
            await ctrl.loadCareer();
            await ctrl.simulateRegularSeasonBatch(
              expectedStartRound: 1,
              roundCount: 10,
              confirmed: true,
            );
            expect(ctrl.career!.currentYear, 2);
            expect(ctrl.career!.regularSeasonState!.completedRounds, 10);
            expect(
              ctrl.career!.autonomousTradeMarketCheckpoints.last.key,
              'season-2-round-10',
            );
            // ignore: avoid_print
            print(
              'T04_Y2_R10 checkpoints=${ctrl.career!.autonomousTradeMarketCheckpoints.length} '
              'totalTrades=${ctrl.career!.tradeHistory.length}',
            );
          } finally {
            ctrl.dispose();
          }
        } finally {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'atomicity & recovery closure: worker failures, in-flight blocking, and disposed controller stale-result rejection',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('t04_atom_');
        try {
          final storage = FileGmCareerStorage(directoryPath: tempDir.path);
          final r9 = completedRegularSeasonThrough(
            scheduledSeason(
              clearOffseason(
                preFreeAgencyOffseason(
                  seed: 20261028,
                  situation: FranchiseSituation.tanking,
                ),
              ),
            ),
            completedRounds: 9,
          );
          await storage.write(GmCareerCodec.encode(r9));

          // 1. Worker throws before returning completed career
          final ctrlFailBefore = GmCareerController(
            storage: storage,
            roundSimulationWorker: (career, round) async {
              throw StateError('Injected pre-return worker failure');
            },
          );
          try {
            await ctrlFailBefore.loadCareer();
            await expectLater(
              ctrlFailBefore.simulateNextRegularSeasonRound(
                expectedRoundNumber: 10,
                confirmed: true,
              ),
              throwsStateError,
            );
            expect(
              ctrlFailBefore.career!.regularSeasonState!.completedRounds,
              9,
            );
            expect(
              ctrlFailBefore.career!.autonomousTradeMarketCheckpoints,
              isEmpty,
            );
            expect(ctrlFailBefore.marketProcessingStatus, isNull);
          } finally {
            ctrlFailBefore.dispose();
          }

          // 2. Worker executes in-memory market transaction, then fails before returning
          final ctrlFailAfterTx = GmCareerController(
            storage: storage,
            roundSimulationWorker: (career, round) async {
              final simulated = const RegularSeasonRoundService()
                  .simulateNextRound(career, expectedRoundNumber: round);
              expect(
                simulated.tradeHistory.length,
                greaterThan(career.tradeHistory.length),
              );
              throw StateError('Injected post-tx worker failure');
            },
          );
          try {
            await ctrlFailAfterTx.loadCareer();
            await expectLater(
              ctrlFailAfterTx.simulateNextRegularSeasonRound(
                expectedRoundNumber: 10,
                confirmed: true,
              ),
              throwsStateError,
            );
            expect(
              ctrlFailAfterTx.career!.regularSeasonState!.completedRounds,
              9,
            );
            expect(ctrlFailAfterTx.career!.tradeHistory, isEmpty);
            expect(
              ctrlFailAfterTx.career!.autonomousTradeMarketCheckpoints,
              isEmpty,
            );
            expect(ctrlFailAfterTx.marketProcessingStatus, isNull);
          } finally {
            ctrlFailAfterTx.dispose();
          }

          // 3. In-flight blocking + disposed controller rejects returned worker result
          final completer = Completer<GmCareer>();
          final ctrlDispose = GmCareerController(
            storage: storage,
            roundSimulationWorker: (career, round) => completer.future,
          );
          await ctrlDispose.loadCareer();
          final future = ctrlDispose.simulateNextRegularSeasonRound(
            expectedRoundNumber: 10,
            confirmed: true,
          );
          await Future<void>.delayed(Duration.zero);
          expect(
            ctrlDispose.marketProcessingStatus,
            'Processing league trade market...',
          );
          expect(ctrlDispose.tradeWindowStatus!.isOpen, isFalse);

          ctrlDispose.dispose();
          completer.complete(
            const RegularSeasonRoundService().simulateNextRound(
              r9,
              expectedRoundNumber: 10,
            ),
          );
          await expectLater(future, throwsStateError);
          final diskCareer = GmCareerCodec.decode((await storage.read())!);
          expect(diskCareer.regularSeasonState!.completedRounds, 9);
          expect(diskCareer.autonomousTradeMarketCheckpoints, isEmpty);
        } finally {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        }
      },
    );
  });
}
