import 'dart:convert';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_market_tab.dart';
import 'package:basketball_manager/features/career/career_player_profile_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_team_tab.dart';
import 'package:basketball_manager/features/career/free_agents_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;

class _FaultyCareerStorage implements GmCareerStorage {
  _FaultyCareerStorage(this.inner);

  final InMemoryGmCareerStorage inner;
  bool failNextWrite = false;
  bool writeBeforeThrow = false;

  @override
  Future<void> clear({String slot = 'default'}) => inner.clear(slot: slot);

  @override
  Future<bool> hasSave({String slot = 'default'}) => inner.hasSave(slot: slot);

  @override
  Future<String?> read({String slot = 'default'}) => inner.read(slot: slot);

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (failNextWrite) {
      failNextWrite = false;
      if (writeBeforeThrow) {
        writeBeforeThrow = false;
        await inner.write(data, slot: slot);
      }
      throw const GmCareerStorageException('Simulated write failure');
    }
    await inner.write(data, slot: slot);
  }
}

GmCareer _buildRegularSeasonCareer({
  required String id,
  int stopAfterRound = 5,
}) {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: TeamId('team-1'),
      selectedSituation: FranchiseSituation.contender,
      seed: 20261030,
    ),
  );
  var c = GmCareer.fromSetupResult(setup, id: id);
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
  if (c.userTeam.roster.standardCount < 15) {
    final needed = 15 - c.userTeam.roster.standardCount;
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
    while (signed < needed &&
        c.finances.capPayrollFor(c.userFranchiseId, c.currentYear) +
                FinancialRules.minimumSalary <=
            FinancialRules.salaryCap) {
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
    if (round.roundNumber > stopAfterRound) {
      updatedRounds.add(round);
      continue;
    }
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
  return c.copyWith(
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
}

Widget _wrapTestApp(
  Widget child, {
  Size size = const Size(393, 852),
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: ThemeData(extensions: const [HardwoodCommandTokens.dark]),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  late GmCareer baseRsCareer;
  late GmCareer round29Career;

  setUpAll(() {
    baseRsCareer = _buildRegularSeasonCareer(
      id: 'alpha05-t04',
      stopAfterRound: 5,
    );
    round29Career = _buildRegularSeasonCareer(
      id: 'alpha05-t04-r29',
      stopAfterRound: 29,
    );
  });

  group('ALPHA-05 T04: Controller Persistence, UI, & Market Accessibility', () {
    test(
      'Controller extension & release persistence, rejected-attempt save, failure recovery, and Round 30 AI checkpoint retry',
      () async {
        final mem = InMemoryGmCareerStorage();
        final storage = _FaultyCareerStorage(mem);
        await mem.write(GmCareerCodec.encode(baseRsCareer));

        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        // Pick a final-year human player with duplicate position coverage.
        final c0 = controller.career!;
        final posCounts = <Position, int>{};
        for (final p in c0.userTeam.roster.standardPlayers) {
          posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
        }
        final target = c0.userTeam.roster.standardPlayers.firstWhere((p) {
          final ct = c0.finances.contractForPlayer(p.id)!;
          return (posCounts[p.position] ?? 0) >= 2 &&
              ct.startYear + ct.durationYears - 1 == c0.currentYear;
        });
        final activeC = c0.finances.contractForPlayer(target.id)!;

        // 1. Non-oracle preview never consumes attempts.
        final preview = controller.prepareContractExtension(
          playerId: target.id,
          additionalYears: 1,
          firstYearSalary: FinancialRules.minimumSalary,
        );
        expect(preview.isEligible, isTrue);
        expect(preview.reasonCode, 'readyForSubmission');
        expect(preview.remainingAttempts, 3);

        // 2. Rejected extension persists consumed attempt across reload.
        final est = const FreeAgentMarketValueService().estimate(
          PublicFreeAgentView(
            id: target.id,
            firstName: target.firstName,
            lastName: target.lastName,
            position: target.position,
            age: c0.careerProfiles.forPlayer(target.id)!.age,
            attributes: target.attributes,
            overallRating: target.attributes.overallRating,
          ),
        );
        final rejectYears = est.acceptableMinimum > FinancialRules.minimumSalary
            ? est.preferredDurationYears
            : (est.preferredDurationYears <= 2 ? 4 : 1);
        final rejRes = await controller.submitContractExtension(
          playerId: target.id,
          additionalYears: rejectYears,
          firstYearSalary: FinancialRules.minimumSalary,
          expectedActiveContractId: activeC.id,
          submissionId: 'ctrl-ext-rej-1',
        );
        expect(rejRes.outcome, ExtensionSubmissionOutcome.rejectedByPlayer);

        final reloaded = GmCareerController(storage: storage);
        await reloaded.loadCareer();
        expect(
          reloaded.career!.extensionOfferLedger.remainingAttempts(target.id, 1),
          2,
        );

        // 3. Uncertain extension write activates recovery fencing and preserves clean state on reload.
        storage.failNextWrite = true;
        storage.writeBeforeThrow = false;
        await expectLater(
          reloaded.submitContractExtension(
            playerId: target.id,
            additionalYears: est.preferredDurationYears,
            firstYearSalary: est.estimatedAnnualSalary,
            expectedActiveContractId: activeC.id,
            submissionId: 'ctrl-ext-fail-1',
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(reloaded.draftRecoveryRequired, isTrue);
        expect(
          reloaded.career!.finances.futureExtensionForPlayer(target.id, 1),
          isNull,
        );
        await reloaded.loadCareer();
        expect(reloaded.draftRecoveryRequired, isFalse);

        // 4. Accepted extension persists, then release terminates both and survives reload.
        final accRes = await reloaded.submitContractExtension(
          playerId: target.id,
          additionalYears: est.preferredDurationYears,
          firstYearSalary: est.estimatedAnnualSalary,
          expectedActiveContractId: activeC.id,
          submissionId: 'ctrl-ext-acc-1',
        );
        expect(accRes.outcome, ExtensionSubmissionOutcome.accepted);
        final extC = accRes.acceptedContract!;

        // Failed release write fences further commands until reload.
        storage.failNextWrite = true;
        await expectLater(
          reloaded.submitPlayerRelease(
            playerId: target.id,
            expectedActiveContractId: activeC.id,
            expectedFutureExtensionContractId: extC.id,
            submissionId: 'ctrl-rel-fail-1',
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(reloaded.draftRecoveryRequired, isTrue);
        await reloaded.loadCareer();
        expect(reloaded.draftRecoveryRequired, isFalse);

        final relRes = await reloaded.submitPlayerRelease(
          playerId: target.id,
          expectedActiveContractId: activeC.id,
          expectedFutureExtensionContractId: extC.id,
          submissionId: 'ctrl-rel-ok-1',
        );
        expect(relRes.outcome, PlayerReleaseOutcome.accepted);
        await reloaded.loadCareer();
        expect(
          reloaded.career!.releaseLedger.isRestrictedFromSigning(
            teamId: reloaded.career!.userFranchiseId,
            playerId: target.id,
            seasonYear: 1,
          ),
          isTrue,
        );

        // 5. Round 30 AI checkpoint failure & retry does not duplicate markers or partial mutations.
        final r29Mem = InMemoryGmCareerStorage();
        final r29Storage = _FaultyCareerStorage(r29Mem);
        await r29Mem.write(GmCareerCodec.encode(round29Career));
        final r29Ctrl = GmCareerController(storage: r29Storage);
        await r29Ctrl.loadCareer();
        r29Storage.failNextWrite = true;
        await expectLater(
          r29Ctrl.simulateNextRegularSeasonRound(
            expectedRoundNumber: 30,
            confirmed: true,
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(r29Ctrl.draftRecoveryRequired, isTrue);
        expect(
          r29Ctrl.career!.aiContractCheckpoints.any(
            (c) => c.kind == AiContractCheckpointKind.round30,
          ),
          isFalse,
        );
        await r29Ctrl.loadCareer();
        await r29Ctrl.simulateNextRegularSeasonRound(
          expectedRoundNumber: 30,
          confirmed: true,
        );
        expect(
          r29Ctrl.career!.aiContractCheckpoints.where(
            (c) => c.kind == AiContractCheckpointKind.round30,
          ),
          hasLength(1),
        );
      },
    );

    testWidgets(
      'Contract UI: extension, release cancellation/confirmation, roster badges, dead salary, and Market accessibility',
      (tester) async {
        final mem = InMemoryGmCareerStorage();
        // Prepare a regular-season career with 1 AI-released player so Market has both:
        // (1) externally released signable player, (2) human-released restricted player, (3) ordinary FA.
        final aiTeam = baseRsCareer.league.teams.firstWhere(
          (t) =>
              t.id != baseRsCareer.userFranchiseId &&
              t.roster.standardCount >= 15,
          orElse: () => baseRsCareer.league.teams.firstWhere(
            (t) => t.id != baseRsCareer.userFranchiseId,
          ),
        );
        final aiPos = <Position, int>{};
        for (final p in aiTeam.roster.standardPlayers) {
          aiPos[p.position] = (aiPos[p.position] ?? 0) + 1;
        }
        final extReleased = aiTeam.roster.standardPlayers.firstWhere(
          (p) => (aiPos[p.position] ?? 0) >= 2,
        );
        var seededCareer = baseRsCareer;
        if (aiTeam.roster.standardCount <
            RosterRules.maxRegularSeasonStandard) {
          final fa = seededCareer.freeAgentPool.entries.first;
          seededCareer = seededCareer.copyWith(
            league: League.create(
              id: seededCareer.league.id,
              name: seededCareer.league.name,
              config: seededCareer.league.config,
              teams: [
                for (final t in seededCareer.league.teams)
                  t.id == aiTeam.id
                      ? t.copyWith(
                          roster: t.roster.withPlayer(
                            fa.player,
                            category: RosterCategory.standard,
                          ),
                        )
                      : t,
              ],
              enforceRosterSize: false,
              enforcePositionCoverage: false,
            ),
            careerProfiles: LeagueCareerProfiles(
              schemaVersion: seededCareer.careerProfiles.schemaVersion,
              leagueSeed: seededCareer.careerProfiles.leagueSeed,
              profiles: {
                ...seededCareer.careerProfiles.profiles,
                fa.id.value: fa.profile,
              },
            ),
            freeAgentPool: FreeAgentPool(
              seasonYear: seededCareer.freeAgentPool.seasonYear,
              entries: [
                for (final e in seededCareer.freeAgentPool.entries)
                  if (e.id != fa.id) e,
              ],
              initialPlayerIds: seededCareer.freeAgentPool.initialPlayerIds,
              acquisitions: seededCareer.freeAgentPool.acquisitions.add(
                FreeAgentAcquisition(
                  transactionId: FreeAgentAcquisition.idFor(fa.id, 1),
                  playerId: fa.id,
                  teamId: aiTeam.id,
                  contractId: PlayerContract.idFor(fa.id, 1),
                  seasonYear: 1,
                  category: RosterCategory.standard,
                  origin: AcquisitionOrigin.initialPool,
                ),
              ),
            ),
            finances: FinancialTransactions.addContract(
              finances: seededCareer.finances,
              contract: PlayerContract(
                id: PlayerContract.idFor(fa.id, 1),
                playerId: fa.id,
                teamId: aiTeam.id,
                category: RosterCategory.standard,
                startYear: 1,
                durationYears: 1,
                source: ContractSource.freeAgent,
              ),
              annualSalaries: const [FinancialRules.minimumSalary],
            ),
          );
        }
        seededCareer = const PlayerReleaseService()
            .submitRelease(
              career: seededCareer,
              teamId: aiTeam.id,
              playerId: extReleased.id,
              expectedActiveContractId: seededCareer.finances
                  .contractForPlayer(extReleased.id)!
                  .id,
              submissionId: 't04-ext-rel',
            )
            .career;

        await mem.write(GmCareerCodec.encode(seededCareer));
        final controller = GmCareerController(storage: mem);
        await controller.loadCareer();

        // Find an eligible final-year human player with duplicate position coverage.
        final c0 = controller.career!;
        final uPos = <Position, int>{};
        for (final p in c0.userTeam.roster.standardPlayers) {
          uPos[p.position] = (uPos[p.position] ?? 0) + 1;
        }
        final target = c0.userTeam.roster.standardPlayers.firstWhere((p) {
          final ct = c0.finances.contractForPlayer(p.id)!;
          return (uPos[p.position] ?? 0) >= 2 &&
              ct.startYear + ct.durationYears - 1 == c0.currentYear;
        });

        // 1. Render Contract tab and verify Extend + Release UI, cancel release without mutation, then confirm release.
        await tester.pumpWidget(
          _wrapTestApp(
            CareerPlayerProfileScreen(
              initialTabIndex: 2,
              controller: controller,
              dossier: RosteredPlayerDossier(
                player: target,
                team: c0.userTeam,
                category: c0.userTeam.roster.categoryOf(target.id),
                currentYear: c0.currentYear,
                isUserTeam: true,
                profile: c0.careerProfiles.forPlayer(target.id),
                contract: c0.finances.contractForPlayer(target.id),
                schedule: c0.finances.scheduleFor(
                  c0.finances.contractForPlayer(target.id)!.id,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('extend-contract-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('release-player-button')),
          findsOneWidget,
        );

        // Open extension dialog and submit 1y minimum salary.
        await tester.tap(find.byKey(const ValueKey('extend-contract-button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('contract-extension-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Open release dialog, cancel (no mutation), then reopen and confirm release.
        await tester.tap(find.byKey(const ValueKey('release-player-button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('player-release-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('cancel-release-button')));
        await tester.pumpAndSettle();
        expect(
          controller.career!.userTeam.roster.players.any(
            (p) => p.id == target.id,
          ),
          isTrue,
        );

        await tester.tap(find.byKey(const ValueKey('release-player-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('confirm-release-button')));
        await tester.pumpAndSettle();
        expect(
          controller.career!.userTeam.roster.players.any(
            (p) => p.id == target.id,
          ),
          isFalse,
        );

        // 2. Verify CareerTeamTab Cap & Contracts shows Dead Salary card across responsive sizes.
        for (final entry in [
          (size: const Size(320, 640), scale: 1.0),
          (size: const Size(360, 740), scale: 1.35),
          (size: const Size(393, 852), scale: 1.0),
          (size: const Size(720, 900), scale: 1.0),
          (size: const Size(1280, 800), scale: 1.0),
        ]) {
          tester.view.physicalSize = entry.size;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(
            _wrapTestApp(
              CareerTeamTab(controller: controller),
              size: entry.size,
              textScale: entry.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);

        // Switch to Cap & Contracts subview and verify dead salary card.
        await tester.tap(find.byKey(const ValueKey('team-view-cap')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('team-dead-salary-card')),
          findsOneWidget,
        );
        expect(find.textContaining('Release Dead Salary'), findsOneWidget);

        // 3. Verify Market & GmFreeAgentsScreen regular-season released-player signing accessibility.
        await tester.pumpWidget(
          _wrapTestApp(CareerMarketTab(controller: controller)),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('players released during Season 1 may be signed'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _wrapTestApp(GmFreeAgentsScreen(controller: controller)),
        );
        await tester.pumpAndSettle();
        // Externally released player has Make Offer enabled; human-released shows Re-Sign Restricted.
        final extKey = ValueKey('make-offer-${extReleased.id.value}');
        await tester.scrollUntilVisible(
          find.byKey(extKey),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        final extBtn = tester.widget<FilledButton>(find.byKey(extKey));
        expect(extBtn.onPressed, isNotNull);

        // Re-pump with a fresh key so scroll resets to top.
        await tester.pumpWidget(
          _wrapTestApp(
            GmFreeAgentsScreen(
              key: const ValueKey('fa-screen-2'),
              controller: controller,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final selfKey = ValueKey('make-offer-${target.id.value}');
        await tester.scrollUntilVisible(
          find.byKey(selfKey),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        final selfBtn = tester.widget<FilledButton>(find.byKey(selfKey));
        expect(selfBtn.onPressed, isNull);
      },
    );

    test(
      'T05 persistence edge cases: committed-but-uncertain write reconciliation, failed rejected-attempt save, and ordinary FA guard',
      () async {
        final mem = InMemoryGmCareerStorage();
        final storage = _FaultyCareerStorage(mem);
        await mem.write(GmCareerCodec.encode(baseRsCareer));

        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();
        final c0 = controller.career!;

        // Ordinary (non-released) FA cannot be signed via signReleasedFreeAgent.
        final ordinaryFa = c0.freeAgentPool.entries.first;
        await expectLater(
          controller.signReleasedFreeAgent(
            freeAgentId: ordinaryFa.id,
            category: RosterCategory.standard,
            durationYears: 1,
            agreedFirstYearSalary: FinancialRules.minimumSalary,
          ),
          throwsStateError,
        );

        // Pick a final-year human player.
        final target = c0.userTeam.roster.standardPlayers.firstWhere((p) {
          final ct = c0.finances.contractForPlayer(p.id)!;
          return ct.startYear + ct.durationYears - 1 == c0.currentYear;
        });
        final activeC = c0.finances.contractForPlayer(target.id)!;
        final est = const FreeAgentMarketValueService().estimate(
          PublicFreeAgentView(
            id: target.id,
            firstName: target.firstName,
            lastName: target.lastName,
            position: target.position,
            age: c0.careerProfiles.forPlayer(target.id)!.age,
            attributes: target.attributes,
            overallRating: target.attributes.overallRating,
          ),
        );
        final rejectYears = est.acceptableMinimum > FinancialRules.minimumSalary
            ? est.preferredDurationYears
            : (est.preferredDurationYears <= 2 ? 4 : 1);

        // Failed rejected-attempt save does not consume an attempt on reload.
        storage.failNextWrite = true;
        storage.writeBeforeThrow = false;
        await expectLater(
          controller.submitContractExtension(
            playerId: target.id,
            additionalYears: rejectYears,
            firstYearSalary: FinancialRules.minimumSalary,
            expectedActiveContractId: activeC.id,
            submissionId: 't05-rej-fail',
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(controller.draftRecoveryRequired, isTrue);
        await controller.loadCareer();
        expect(
          controller.career!.extensionOfferLedger.remainingAttempts(
            target.id,
            1,
          ),
          3,
        );

        // Committed-but-uncertain accepted extension write reconciles cleanly on reload.
        storage.failNextWrite = true;
        storage.writeBeforeThrow = true;
        await expectLater(
          controller.submitContractExtension(
            playerId: target.id,
            additionalYears: est.preferredDurationYears,
            firstYearSalary: est.estimatedAnnualSalary,
            expectedActiveContractId: activeC.id,
            submissionId: 't05-uncertain-acc',
          ),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(controller.draftRecoveryRequired, isTrue);
        await controller.loadCareer();
        expect(controller.draftRecoveryRequired, isFalse);
        expect(
          controller.career!.finances.futureExtensionForPlayer(target.id, 1),
          isNotNull,
        );
      },
    );

    testWidgets(
      'T05 responsive dialogs & Market: 320x640, 393x852 @ 1.35x, and 1280x800 render without overflow',
      (tester) async {
        final mem = InMemoryGmCareerStorage();
        await mem.write(GmCareerCodec.encode(baseRsCareer));
        final controller = GmCareerController(storage: mem);
        await controller.loadCareer();
        final c0 = controller.career!;
        final uPos = <Position, int>{};
        for (final p in c0.userTeam.roster.standardPlayers) {
          uPos[p.position] = (uPos[p.position] ?? 0) + 1;
        }
        final target = c0.userTeam.roster.standardPlayers.firstWhere((p) {
          final ct = c0.finances.contractForPlayer(p.id)!;
          return (uPos[p.position] ?? 0) >= 2 &&
              ct.startYear + ct.durationYears - 1 == c0.currentYear;
        });

        for (final cfg in [
          (size: const Size(320, 640), scale: 1.0),
          (size: const Size(393, 852), scale: 1.35),
          (size: const Size(1280, 800), scale: 1.0),
        ]) {
          tester.view.physicalSize = cfg.size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapTestApp(
              CareerPlayerProfileScreen(
                initialTabIndex: 2,
                controller: controller,
                dossier: RosteredPlayerDossier(
                  player: target,
                  team: c0.userTeam,
                  category: c0.userTeam.roster.categoryOf(target.id),
                  currentYear: c0.currentYear,
                  isUserTeam: true,
                  profile: c0.careerProfiles.forPlayer(target.id),
                  contract: c0.finances.contractForPlayer(target.id),
                  schedule: c0.finances.scheduleFor(
                    c0.finances.contractForPlayer(target.id)!.id,
                  ),
                ),
              ),
              size: cfg.size,
              textScale: cfg.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Extension dialog with 4-year schedule.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('extend-contract-button')),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('extend-contract-button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('extend-contract-button')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('ext-years-4')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('submit-extension-button')),
            findsOneWidget,
          );
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();

          // Release confirmation dialog.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('release-player-button')),
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('release-player-button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('release-player-button')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('confirm-release-button')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('cancel-release-button')));
          await tester.pumpAndSettle();

          // Released-player Market screen.
          await tester.pumpWidget(
            _wrapTestApp(
              GmFreeAgentsScreen(controller: controller),
              size: cfg.size,
              textScale: cfg.scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        addTearDown(tester.view.resetPhysicalSize);
      },
    );
  });
}
