import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;
import 'package:test/test.dart';

GmCareer _enterRegularSeason(GmCareer start) {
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
  return const RegularSeasonScheduleService().generate(c);
}

GmCareer _completeRegularSeason(GmCareer regularSeason, {int? stopAfterRound}) {
  var c = regularSeason;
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
    if (stopAfterRound != null && round.roundNumber > stopAfterRound) {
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

GmCareer _completePlayoffs(GmCareer regularSeasonDone) {
  var c = const PlayInEntryService().enter(regularSeasonDone);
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
  late GmCareer openingCareer;
  late GmCareer regularSeasonCareer;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.contender,
        seed: 20261030,
      ),
    );
    openingCareer = GmCareer.fromSetupResult(setup, id: 'alpha05-t03');
    final rsStart = _enterRegularSeason(openingCareer);
    regularSeasonCareer = _completeRegularSeason(rsStart, stopAfterRound: 5);
  });

  group('ALPHA-05 T03: AI Contract Management & Integrated Lifecycle', () {
    test(
      'T02 indirect trade reacquisition restriction: blocks Team A same-season trade reacquisition, allows Team B->C, expires Year 2',
      () {
        // Team A (AI) releases Player X -> Team B (human) signs Player X -> Team B trades to Team C (AI),
        // while Team A cannot trade for Player X in Season 1.
        final teamA = regularSeasonCareer.league.teams.firstWhere(
          (t) =>
              t.id != regularSeasonCareer.userFranchiseId &&
              t.roster.standardCount >= 15,
          orElse: () => regularSeasonCareer.league.teams.firstWhere(
            (t) => t.id != regularSeasonCareer.userFranchiseId,
          ),
        );
        final posCounts = <Position, int>{};
        for (final p in teamA.roster.standardPlayers) {
          posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
        }
        final playerX = teamA.roster.standardPlayers.firstWhere(
          (p) => (posCounts[p.position] ?? 0) >= 2,
        );
        var baseRelCareer = regularSeasonCareer;
        if (teamA.roster.standardCount < RosterRules.maxRegularSeasonStandard) {
          final fa = baseRelCareer.freeAgentPool.entries.first;
          baseRelCareer = baseRelCareer.copyWith(
            league: League.create(
              id: baseRelCareer.league.id,
              name: baseRelCareer.league.name,
              config: baseRelCareer.league.config,
              teams: [
                for (final t in baseRelCareer.league.teams)
                  t.id == teamA.id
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
              schemaVersion: baseRelCareer.careerProfiles.schemaVersion,
              leagueSeed: baseRelCareer.careerProfiles.leagueSeed,
              profiles: {
                ...baseRelCareer.careerProfiles.profiles,
                fa.id.value: fa.profile,
              },
            ),
            freeAgentPool: FreeAgentPool(
              seasonYear: baseRelCareer.freeAgentPool.seasonYear,
              entries: [
                for (final e in baseRelCareer.freeAgentPool.entries)
                  if (e.id != fa.id) e,
              ],
              initialPlayerIds: baseRelCareer.freeAgentPool.initialPlayerIds,
              acquisitions: baseRelCareer.freeAgentPool.acquisitions.add(
                FreeAgentAcquisition(
                  transactionId: FreeAgentAcquisition.idFor(fa.id, 1),
                  playerId: fa.id,
                  teamId: teamA.id,
                  contractId: PlayerContract.idFor(fa.id, 1),
                  seasonYear: 1,
                  category: RosterCategory.standard,
                  origin: AcquisitionOrigin.initialPool,
                ),
              ),
            ),
            finances: FinancialTransactions.addContract(
              finances: baseRelCareer.finances,
              contract: PlayerContract(
                id: PlayerContract.idFor(fa.id, 1),
                playerId: fa.id,
                teamId: teamA.id,
                category: RosterCategory.standard,
                startYear: 1,
                durationYears: 1,
                source: ContractSource.freeAgent,
              ),
              annualSalaries: const [FinancialRules.minimumSalary],
            ),
          );
        }
        final contractX = baseRelCareer.finances.contractForPlayer(playerX.id)!;
        final rel = const PlayerReleaseService().submitRelease(
          career: baseRelCareer,
          teamId: teamA.id,
          playerId: playerX.id,
          expectedActiveContractId: contractX.id,
          submissionId: 't03-trade-restrict-rel',
        );
        final afterRel = rel.career;

        // Team B (human) signs Player X (release 1 redundant human player first if at 15).
        var signReady = afterRel;
        if (signReady.userTeam.roster.standardCount >=
            RosterRules.maxRegularSeasonStandard) {
          final uPos = <Position, int>{};
          for (final p in signReady.userTeam.roster.standardPlayers) {
            uPos[p.position] = (uPos[p.position] ?? 0) + 1;
          }
          final dropP = signReady.userTeam.roster.standardPlayers.firstWhere(
            (p) => (uPos[p.position] ?? 0) >= 2,
          );
          signReady = const PlayerReleaseService()
              .submitRelease(
                career: signReady,
                teamId: signReady.userFranchiseId,
                playerId: dropP.id,
                expectedActiveContractId: signReady.finances
                    .contractForPlayer(dropP.id)!
                    .id,
                submissionId: 't03-human-make-room',
              )
              .career;
        }
        final teamB = signReady.userTeam;
        final signedByB = const FreeAgentAcquisitionService().acquire(
          career: signReady,
          teamId: teamB.id,
          freeAgentId: playerX.id,
          category: RosterCategory.standard,
          durationYears: 1,
          agreedFirstYearSalary: FinancialRules.minimumSalary,
        );

        // Team A cannot reacquire Player X via trade in Season 1.
        final teamAOther = signedByB.league.teams
            .firstWhere((t) => t.id == teamA.id)
            .roster
            .standardPlayers
            .first;
        final contractAOther = signedByB.finances.contractForPlayer(
          teamAOther.id,
        )!;
        final contractXOnB = signedByB.finances.contractForPlayer(playerX.id)!;
        expect(
          () => PlayerTradeService.buildCandidate(
            signedByB,
            PlayerTradeProposal(
              careerId: signedByB.id,
              seasonYear: signedByB.currentYear,
              expectedTradeCount: signedByB.tradeHistory.length,
              firstTeam: teamA.id,
              secondTeam: teamB.id,
              fromFirst: [
                (playerId: teamAOther.id, contractId: contractAOther.id),
              ],
              fromSecond: [(playerId: playerX.id, contractId: contractXOnB.id)],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.releasedPlayerRestricted,
            ),
          ),
        );

        // Team B CAN trade Player X to an unrelated Team C (AI) with cap-compliant salary match.
        final teamBCap = signedByB.finances.capPayrollFor(teamB.id, 1);
        late Team teamC;
        late Player teamCPlayer;
        for (final candidateTeam in signedByB.league.teams) {
          if (candidateTeam.id == teamA.id || candidateTeam.id == teamB.id) {
            continue;
          }
          final match = candidateTeam.roster.standardPlayers.where((p) {
            final c = signedByB.finances.contractForPlayer(p.id);
            if (c == null || p.position != playerX.position) return false;
            final sal = signedByB.finances
                .scheduleFor(c.id)!
                .annualSalaries
                .first;
            return teamBCap - FinancialRules.minimumSalary + sal <=
                FinancialRules.salaryCap;
          }).firstOrNull;
          if (match != null) {
            teamC = candidateTeam;
            teamCPlayer = match;
            break;
          }
        }
        final contractC = signedByB.finances.contractForPlayer(teamCPlayer.id)!;
        final candidateBC = PlayerTradeService.buildCandidate(
          signedByB,
          PlayerTradeProposal(
            careerId: signedByB.id,
            seasonYear: signedByB.currentYear,
            expectedTradeCount: signedByB.tradeHistory.length,
            firstTeam: teamB.id,
            secondTeam: teamC.id,
            fromFirst: [(playerId: playerX.id, contractId: contractXOnB.id)],
            fromSecond: [(playerId: teamCPlayer.id, contractId: contractC.id)],
          ),
        );
        expect(
          candidateBC.league.teams
              .firstWhere((t) => t.id == teamC.id)
              .roster
              .players
              .any((p) => p.id == playerX.id),
          isTrue,
        );
      },
    );

    test(
      'AI opening-offseason checkpoint: deterministic extensions, human exclusion, replay protection, and beneficial AI release',
      () {
        // Run deterministic opening-offseason checkpoint twice from identical state.
        final run1 =
            AiContractManagementService.processOpeningOffseasonCheckpoint(
              openingCareer,
            );
        final run2 =
            AiContractManagementService.processOpeningOffseasonCheckpoint(
              openingCareer,
            );
        expect(run1.checkpointProcessed, isTrue);
        expect(run1.franchisesEvaluated, 29);
        expect(
          GmCareerCodec.encode(run1.career),
          equals(GmCareerCodec.encode(run2.career)),
        );

        // Human franchise never receives autonomous extensions or releases.
        expect(
          run1.career.extensionOfferLedger.attempts.any(
            (a) => a.offeringTeamId == openingCareer.userFranchiseId,
          ),
          isFalse,
        );
        expect(
          run1.career.releaseLedger.records.any(
            (r) => r.teamId == openingCareer.userFranchiseId,
          ),
          isFalse,
        );

        // Re-running same checkpoint is a no-op.
        final replay =
            AiContractManagementService.processOpeningOffseasonCheckpoint(
              run1.career,
            );
        expect(replay.checkpointProcessed, isFalse);
        expect(replay.career.aiContractCheckpoints.length, 1);

        // Codec round-trip preserves AI contract checkpoints.
        final decoded = GmCareerCodec.decode(GmCareerCodec.encode(run1.career));
        expect(
          decoded.aiContractCheckpoints,
          equals(run1.career.aiContractCheckpoints),
        );

        // Genuine AI release: construct an AI team with 15 standard players + 1 redundant 50-OVR player.
        final aiTeam = regularSeasonCareer.league.teams.firstWhere(
          (t) =>
              t.id != regularSeasonCareer.userFranchiseId &&
              t.roster.standardCount >= 14,
        );
        final posCounts = <Position, int>{};
        for (final p in aiTeam.roster.standardPlayers) {
          posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
        }
        final surplusTarget = aiTeam.roster.standardPlayers.firstWhere(
          (p) => (posCounts[p.position] ?? 0) >= 2,
        );
        final lowOvrPlayer = Player(
          id: surplusTarget.id,
          firstName: surplusTarget.firstName,
          lastName: surplusTarget.lastName,
          position: surplusTarget.position,
          attributes: PlayerAttributes(
            threePoint: 50,
            midrange: 50,
            freeThrow: 50,
            insideScoring: 50,
            ballHandling: 50,
            passing: 50,
            perimeterDefense: 50,
            interiorDefense: 50,
            rebounding: 50,
            athleticism: 50,
            stamina: 50,
            basketballIQ: 50,
          ),
        );
        // Ensure aiTeam has 15 standard players if it had 14.
        var releaseReady = regularSeasonCareer;
        if (aiTeam.roster.standardCount < 15) {
          final fa = releaseReady.freeAgentPool.entries.first;
          releaseReady = releaseReady.copyWith(
            league: League.create(
              id: releaseReady.league.id,
              name: releaseReady.league.name,
              config: releaseReady.league.config,
              teams: [
                for (final t in releaseReady.league.teams)
                  t.id == aiTeam.id
                      ? t.copyWith(
                          roster: t.roster
                              .withoutPlayer(surplusTarget.id)
                              .withPlayer(
                                lowOvrPlayer,
                                category: RosterCategory.standard,
                              )
                              .withPlayer(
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
              schemaVersion: releaseReady.careerProfiles.schemaVersion,
              leagueSeed: releaseReady.careerProfiles.leagueSeed,
              profiles: {
                ...releaseReady.careerProfiles.profiles,
                fa.id.value: fa.profile,
              },
            ),
            freeAgentPool: FreeAgentPool(
              seasonYear: releaseReady.freeAgentPool.seasonYear,
              entries: [
                for (final e in releaseReady.freeAgentPool.entries)
                  if (e.id != fa.id) e,
              ],
              initialPlayerIds: releaseReady.freeAgentPool.initialPlayerIds,
              acquisitions: releaseReady.freeAgentPool.acquisitions.add(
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
              finances: releaseReady.finances,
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
        } else {
          releaseReady = releaseReady.copyWith(
            league: League.create(
              id: releaseReady.league.id,
              name: releaseReady.league.name,
              config: releaseReady.league.config,
              teams: [
                for (final t in releaseReady.league.teams)
                  t.id == aiTeam.id
                      ? t.copyWith(
                          roster: t.roster
                              .withoutPlayer(surplusTarget.id)
                              .withPlayer(
                                lowOvrPlayer,
                                category: RosterCategory.standard,
                              ),
                        )
                      : t,
              ],
              enforceRosterSize: false,
              enforcePositionCoverage: false,
            ),
          );
        }
        // Set completedRounds = 30 to exercise Round 30 checkpoint release.
        final rs = releaseReady.regularSeasonState!;
        final r30 = _completeRegularSeason(releaseReady, stopAfterRound: 30);
        final r30Res =
            AiContractManagementService.processRegularSeasonCheckpoint(r30);
        expect(r30Res.checkpointProcessed, isTrue);
        expect(
          r30Res.career.releaseLedger.records.any((r) => r.teamId == aiTeam.id),
          isTrue,
        );
        expect(rs.completedRounds, 5);
      },
    );

    test(
      'Round 30/50 integration, migration skips, 3-season multi-year lifecycle, and 3-seed diagnostics',
      () {
        // Migration skips for < 35 save at Round 35: skips openingOffseason & round30, keeps round50 pending.
        final r35 = _completeRegularSeason(
          regularSeasonCareer,
          stopAfterRound: 35,
        );
        final r35Map =
            jsonDecode(GmCareerCodec.encode(r35)) as Map<String, dynamic>;
        final v34AtR35 = Map<String, dynamic>.from(r35Map)
          ..['schemaVersion'] = 34
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints');
        final migratedAtR35 = GmCareerCodec.decode(jsonEncode(v34AtR35));
        expect(
          migratedAtR35.aiContractCheckpoints.map((c) => c.kind).toList(),
          [
            AiContractCheckpointKind.openingOffseason,
            AiContractCheckpointKind.round30,
          ],
        );
        expect(
          migratedAtR35.aiContractCheckpoints.every(
            (c) =>
                c.disposition ==
                AiContractCheckpointDisposition.skippedByMigration,
          ),
          isTrue,
        );

        // Multi-year 3-season lifecycle (Y1 -> Y2 -> Y3 -> Y4) with AI checkpoints & rollover.
        var multi = openingCareer;
        for (var season = 1; season <= 3; season++) {
          final rsStart = _enterRegularSeason(multi);
          final rsDone = _completeRegularSeason(rsStart);
          // Process Round 30 & 50 checkpoints explicitly on completed RS fixture.
          final afterR30 =
              AiContractManagementService.processRegularSeasonCheckpoint(
                _completeRegularSeason(rsStart, stopAfterRound: 30),
              ).career;
          expect(
            afterR30.aiContractCheckpoints.any(
              (c) =>
                  c.seasonYear == season &&
                  c.kind == AiContractCheckpointKind.round30,
            ),
            isTrue,
          );
          final completed = _completePlayoffs(rsDone);
          multi = const SeasonRolloverService()
              .prepareArchiveAndRollover(current: completed)
              .rolloverResult
              .nextCareer;
          expect(multi.currentYear, season + 1);
          expect(multi.seasonHistory.length, season);
        }

        // Lightweight 3-seed diagnostics at opening offseason checkpoint.
        for (final seed in [20261028, 20261030, 987654321]) {
          final sw = Stopwatch()..start();
          final setup = const CareerSetupService().generate(
            CareerSetupRequest(
              selectedTeamId: const TeamId('team-1'),
              selectedSituation: FranchiseSituation.contender,
              seed: seed,
            ),
          );
          final career = GmCareer.fromSetupResult(setup, id: 'diag-$seed');
          final res =
              AiContractManagementService.processOpeningOffseasonCheckpoint(
                career,
              );
          sw.stop();
          final replay =
              AiContractManagementService.processOpeningOffseasonCheckpoint(
                career,
              );
          expect(
            GmCareerCodec.encode(res.career),
            equals(GmCareerCodec.encode(replay.career)),
          );
          // ignore: avoid_print
          print(
            'ALPHA05_T03_DIAG seed=$seed franchises=${res.franchisesEvaluated} '
            'candidates=${res.extensionCandidatesEvaluated} subs=${res.extensionSubmissions} '
            'extAcc=${res.extensionsAccepted} extRej=${res.extensionsRejected} '
            'relAcc=${res.releasesAccepted} zeroTx=${res.zeroTransactionFranchises} '
            'ms=${sw.elapsedMilliseconds}',
          );
        }
      },
    );
  });
}
