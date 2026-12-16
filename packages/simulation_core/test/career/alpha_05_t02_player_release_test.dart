import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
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

({GmCareer career, Player targetPlayer}) _ensureReleasableStandardPlayer(
  GmCareer career,
  TeamId teamId,
) {
  final team = career.league.teams.firstWhere((t) => t.id == teamId);
  final posCounts = <Position, int>{};
  for (final p in team.roster.standardPlayers) {
    posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
  }
  final candidate = team.roster.standardPlayers.firstWhere((p) {
    final c = career.finances.contractForPlayer(p.id)!;
    final rem = c.startYear + c.durationYears - career.currentYear;
    return (posCounts[p.position] ?? 0) >= 2 && rem >= 2;
  });
  return (career: career, targetPlayer: candidate);
}

void main() {
  const releaseService = PlayerReleaseService();
  const extensionService = ContractExtensionService();
  const evaluator = FreeAgentOfferEvaluator();
  const acquisitionService = FreeAgentAcquisitionService();

  late GmCareer openingCareer;
  late GmCareer regularSeasonCareer;
  late GmCareer postDeadlineCareer;
  late GmCareer playInCareer;
  late GmCareer playoffCareer;
  late GmCareer completedYear1;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.contender,
        seed: 20261030,
      ),
    );
    openingCareer = GmCareer.fromSetupResult(setup, id: 'alpha05-t02');
    // Sign one 1-year two-way player for two-way extension & release tests.
    final twFa = openingCareer.freeAgentPool.entries.first;
    openingCareer = const FreeAgentAcquisitionService().acquire(
      career: openingCareer,
      teamId: openingCareer.userFranchiseId,
      freeAgentId: twFa.id,
      category: RosterCategory.twoWay,
      durationYears: 1,
      agreedFirstYearSalary: FinancialRules.twoWaySalary,
    );
    final rsStart = _enterRegularSeason(openingCareer);
    regularSeasonCareer = _completeRegularSeason(rsStart, stopAfterRound: 5);
    postDeadlineCareer = _completeRegularSeason(rsStart, stopAfterRound: 55);
    final rsDone = _completeRegularSeason(rsStart);
    playInCareer = const PlayInEntryService().enter(rsDone);
    var c = playInCareer;
    for (var g = 1; g <= 3; g++) {
      c = const PlayInGameService().simulateGame(
        c,
        expectedGameId: '${c.regularSeasonState!.seasonId}-playin-g$g',
      );
    }
    playoffCareer = const PlayoffEntryService().enter(c);
    var p = playoffCareer;
    while (!p.playoffState!.isComplete) {
      p = const PlayoffSlateService().simulateNextSlate(p);
    }
    completedYear1 = p;
  });

  group('ALPHA-05 T02: Guarantee Correction, Player Release & Schema v35', () {
    test(
      'T01 guarantee correction: 0-year guarantee allowed for two-way only, rejected for standard',
      () {
        final twoWaySchedule = ContractFinancials(
          contractId: 'tw-zero',
          playerId: const PlayerId('p-tw'),
          teamId: const TeamId('team-1'),
          annualSalaries: const [250],
          guaranteedYears: 0,
          source: ContractSource.extension,
          signedYear: 2,
        );
        expect(twoWaySchedule.guaranteedYears, 0);

        final p = openingCareer.userTeam.roster.standardPlayers.first;
        final stdContract = PlayerContract(
          id: 'std-zero-test',
          playerId: p.id,
          teamId: openingCareer.userFranchiseId,
          category: RosterCategory.standard,
          startYear: 10,
          durationYears: 1,
          source: ContractSource.extension,
        );
        expect(
          () => FinancialTransactions.addContract(
            finances: openingCareer.finances,
            contract: stdContract,
            annualSalaries: const [1000],
            guaranteedYears: 0,
          ),
          throwsA(isA<DomainValidationException>()),
        );

        final twPlayer = openingCareer.userTeam.roster.twoWayPlayers.firstWhere(
          (tp) {
            final c = openingCareer.finances.contractForPlayer(tp.id)!;
            return c.startYear + c.durationYears - 1 ==
                openingCareer.currentYear;
          },
        );
        final activeTw = openingCareer.finances.contractForPlayer(twPlayer.id)!;
        final extRes = extensionService.submitOffer(
          career: openingCareer,
          teamId: openingCareer.userFranchiseId,
          playerId: twPlayer.id,
          additionalYears: 1,
          firstYearSalary: FinancialRules.twoWaySalary,
          expectedActiveContractId: activeTw.id,
          submissionId: 't02-tw-ext-1',
        );
        expect(extRes.outcome, ExtensionSubmissionOutcome.accepted);
        final extSchedule =
            extRes.career.finances.schedules[extRes.acceptedContract!.id]!;
        expect(extSchedule.guaranteedYears, 0);
      },
    );

    test(
      'Scenario A & Eligibility: guaranteed standard release, post-Round-55, phase/roster/rotation guards, codec round-trip',
      () {
        final (:career, :targetPlayer) = _ensureReleasableStandardPlayer(
          regularSeasonCareer,
          regularSeasonCareer.userFranchiseId,
        );
        final activeContract = career.finances.contractForPlayer(
          targetPlayer.id,
        )!;
        final activeSchedule = career.finances.schedules[activeContract.id]!;
        final profile = career.careerProfiles.forPlayer(targetPlayer.id)!;

        // Play-In and Playoffs rejected.
        expect(
          releaseService
              .prepareRelease(
                career: playInCareer,
                teamId: playInCareer.userFranchiseId,
                playerId: targetPlayer.id,
              )
              .reasonCode,
          'ineligiblePhase',
        );
        expect(
          releaseService
              .prepareRelease(
                career: playoffCareer,
                teamId: playoffCareer.userFranchiseId,
                playerId: targetPlayer.id,
              )
              .reasonCode,
          'ineligiblePhase',
        );

        // Post-Round-55 regular season is permitted.
        final postDeadlinePreview = releaseService.prepareRelease(
          career: postDeadlineCareer,
          teamId: postDeadlineCareer.userFranchiseId,
          playerId: targetPlayer.id,
        );
        expect(postDeadlinePreview.isEligible, isTrue);

        // Manual rotation referencing targetPlayer as a starter is repaired on release.
        final auto = CareerRotationService.automaticFor(
          RegularSeasonGameAdapter.standardTeamFor(career.userTeam),
        );
        final starters = [
          for (final pos in Position.values)
            pos == targetPlayer.position
                ? targetPlayer.id
                : auto.lineup.slots[pos.index].playerId,
        ];
        final manualSettings = CareerRotationSettings.manual(
          starters: starters,
          preset: RotationPreset.balanced,
        );
        final manualCareer = career.copyWith(userRotation: manualSettings);

        final preview = releaseService.prepareRelease(
          career: manualCareer,
          teamId: manualCareer.userFranchiseId,
          playerId: targetPlayer.id,
        );
        expect(preview.isEligible, isTrue);
        expect(preview.repairsManualRotation, isTrue);
        expect(preview.beforeCapPayroll, preview.afterCapPayroll);
        expect(preview.beforeCashPayroll, preview.afterCashPayroll);
        expect(preview.afterStandardCount, preview.beforeStandardCount - 1);
        expect(
          preview.retainedCurrentYearSalary,
          activeSchedule.annualSalaries[0],
        );

        final submitted = releaseService.submitRelease(
          career: manualCareer,
          teamId: manualCareer.userFranchiseId,
          playerId: targetPlayer.id,
          expectedActiveContractId: activeContract.id,
          submissionId: 'rel-scenario-a-1',
        );
        expect(submitted.outcome, PlayerReleaseOutcome.accepted);
        final next = submitted.career;
        expect(next.userRotation.isManual, isFalse);
        expect(
          next.userTeam.roster.players.any((p) => p.id == targetPlayer.id),
          isFalse,
        );
        expect(next.freeAgentPool.contains(targetPlayer.id), isTrue);
        expect(
          next.freeAgentPool.byId(targetPlayer.id)!.profile,
          equals(profile),
        );
        expect(next.finances.contracts.containsKey(activeContract.id), isFalse);
        expect(
          next
              .finances
              .guaranteedLiabilities[GuaranteedLiability.idFor(
                activeContract.id,
              )]!
              .origin,
          LiabilityOrigin.release,
        );
        expect(
          next.releaseLedger.isRestrictedFromSigning(
            teamId: next.userFranchiseId,
            playerId: targetPlayer.id,
            seasonYear: 1,
          ),
          isTrue,
        );

        // Duplicate submission & stale confirmation rejected without mutation.
        final dup = releaseService.submitRelease(
          career: next,
          teamId: next.userFranchiseId,
          playerId: targetPlayer.id,
          expectedActiveContractId: activeContract.id,
          submissionId: 'rel-scenario-a-1',
        );
        expect(dup.outcome, PlayerReleaseOutcome.invalidOrStale);
        expect(dup.reasonCode, 'duplicateSubmission');

        final stale = releaseService.submitRelease(
          career: manualCareer,
          teamId: manualCareer.userFranchiseId,
          playerId: targetPlayer.id,
          expectedActiveContractId: 'wrong-contract',
          submissionId: 'rel-stale-1',
        );
        expect(stale.outcome, PlayerReleaseOutcome.invalidOrStale);
        expect(stale.reasonCode, 'staleContract');

        // Codec round-trip preserves releaseLedger & liabilities.
        final encoded = GmCareerCodec.encode(next);
        final decoded = GmCareerCodec.decode(encoded);
        expect(decoded.releaseLedger, equals(next.releaseLedger));
        expect(
          decoded.finances.capPayrollFor(next.userFranchiseId, 1),
          next.finances.capPayrollFor(next.userFranchiseId, 1),
        );
      },
    );

    test(
      'Scenario B: release terminates both active contract and future extension while preserving guarantees across rollover',
      () {
        final team = regularSeasonCareer.userTeam;
        final posCounts = <Position, int>{};
        for (final p in team.roster.standardPlayers) {
          posCounts[p.position] = (posCounts[p.position] ?? 0) + 1;
        }
        final target = team.roster.standardPlayers.firstWhere((p) {
          final c = regularSeasonCareer.finances.contractForPlayer(p.id)!;
          return (posCounts[p.position] ?? 0) >= 2 &&
              c.startYear + c.durationYears - 1 ==
                  regularSeasonCareer.currentYear;
        });
        final activeC = regularSeasonCareer.finances.contractForPlayer(
          target.id,
        )!;
        final view = PublicFreeAgentView(
          id: target.id,
          firstName: target.firstName,
          lastName: target.lastName,
          position: target.position,
          age: regularSeasonCareer.careerProfiles.forPlayer(target.id)!.age,
          attributes: target.attributes,
          overallRating: target.attributes.overallRating,
        );
        final est = const FreeAgentMarketValueService().estimate(view);
        final ext = extensionService.submitOffer(
          career: regularSeasonCareer,
          teamId: regularSeasonCareer.userFranchiseId,
          playerId: target.id,
          additionalYears: est.preferredDurationYears,
          firstYearSalary: est.estimatedAnnualSalary,
          expectedActiveContractId: activeC.id,
          submissionId: 'scen-b-ext',
        );
        expect(ext.outcome, ExtensionSubmissionOutcome.accepted);
        final extC = ext.acceptedContract!;

        final rel = releaseService.submitRelease(
          career: ext.career,
          teamId: ext.career.userFranchiseId,
          playerId: target.id,
          expectedActiveContractId: activeC.id,
          expectedFutureExtensionContractId: extC.id,
          submissionId: 'scen-b-rel',
        );
        expect(rel.outcome, PlayerReleaseOutcome.accepted);
        expect(rel.career.finances.contracts.containsKey(activeC.id), isFalse);
        expect(rel.career.finances.contracts.containsKey(extC.id), isFalse);
        final extLiability = rel
            .career
            .finances
            .guaranteedLiabilities[GuaranteedLiability.idFor(extC.id)]!;
        expect(extLiability.origin, LiabilityOrigin.release);
        expect(extLiability.salaryForYear(2), est.estimatedAnnualSalary);

        // Apply same release onto completedYear1 and roll over to Year 2:
        // future extension never reactivates, player stays in free agency.
        final completedReleased = completedYear1.copyWith(
          league: League.create(
            id: completedYear1.league.id,
            name: completedYear1.league.name,
            config: completedYear1.league.config,
            teams: [
              for (final t in completedYear1.league.teams)
                t.id == completedYear1.userFranchiseId
                    ? t.copyWith(roster: t.roster.withoutPlayer(target.id))
                    : t,
            ],
            enforceRosterSize: false,
            enforcePositionCoverage: false,
          ),
          careerProfiles: LeagueCareerProfiles(
            schemaVersion: completedYear1.careerProfiles.schemaVersion,
            leagueSeed: completedYear1.careerProfiles.leagueSeed,
            profiles: {
              for (final e in completedYear1.careerProfiles.profiles.entries)
                if (e.key != target.id.value) e.key: e.value,
            },
          ),
          freeAgentPool: FreeAgentPool(
            seasonYear: completedYear1.freeAgentPool.seasonYear,
            entries: [
              ...completedYear1.freeAgentPool.entries,
              FreeAgentEntry(
                player: target,
                profile: completedYear1.careerProfiles.forPlayer(target.id)!,
              ),
            ],
            initialPlayerIds: completedYear1.freeAgentPool.initialPlayerIds,
            acquisitions: completedYear1.freeAgentPool.acquisitions,
            releasedPlayerIds: {target.id.value},
          ),
          finances: CareerFinances(
            contracts: [
              for (final c in completedYear1.finances.contracts.values)
                if (c.id != activeC.id) c,
            ],
            schedules: [
              for (final s in completedYear1.finances.schedules.values)
                if (s.contractId != activeC.id) s,
            ],
            teamFinances: completedYear1.finances.teamFinances.values,
            staffCommitments: completedYear1.finances.staffCommitments.values,
            facilities: completedYear1.finances.facilities.values,
            guaranteedLiabilities: [
              ...completedYear1.finances.guaranteedLiabilities.values,
              ...rel.createdLiabilities,
            ],
            debtByTeam: completedYear1.finances.debtByTeam,
          ),
          releaseLedger: rel.career.releaseLedger,
        );
        final y2 = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: completedReleased)
            .rolloverResult
            .nextCareer;
        expect(
          y2.userTeam.roster.players.any((p) => p.id == target.id),
          isFalse,
        );
        expect(y2.finances.contractForPlayer(target.id), isNull);
        expect(
          y2.finances.capPayrollFor(y2.userFranchiseId, 2),
          greaterThanOrEqualTo(est.estimatedAnnualSalary),
        );
      },
    );

    test(
      'Scenario C: non-guaranteed two-way release in offseason (0 liability) and regular season (250 cash, 0 cap, 0 future)',
      () {
        final tw = openingCareer.userTeam.roster.twoWayPlayers.first;
        final twContract = openingCareer.finances.contractForPlayer(tw.id)!;
        final twSchedule = openingCareer.finances.schedules[twContract.id]!;

        final zeroGarFinances = CareerFinances(
          contracts: openingCareer.finances.contracts.values,
          schedules: [
            for (final s in openingCareer.finances.schedules.values)
              s.contractId == twContract.id
                  ? ContractFinancials(
                      contractId: s.contractId,
                      playerId: s.playerId,
                      teamId: s.teamId,
                      annualSalaries: s.annualSalaries,
                      guaranteedYears: 0,
                      source: s.source,
                      signedYear: s.signedYear,
                    )
                  : s,
          ],
          teamFinances: openingCareer.finances.teamFinances.values,
          staffCommitments: openingCareer.finances.staffCommitments.values,
          facilities: openingCareer.finances.facilities.values,
          guaranteedLiabilities:
              openingCareer.finances.guaranteedLiabilities.values,
          debtByTeam: openingCareer.finances.debtByTeam,
        );
        final zeroOffseason = openingCareer.copyWith(finances: zeroGarFinances);
        final offRel = releaseService.submitRelease(
          career: zeroOffseason,
          teamId: zeroOffseason.userFranchiseId,
          playerId: tw.id,
          expectedActiveContractId: twContract.id,
          submissionId: 'scen-c-offseason',
        );
        expect(offRel.outcome, PlayerReleaseOutcome.accepted);
        expect(offRel.createdLiabilities, isEmpty);
        expect(offRel.preview.retainedCurrentYearSalary, 0);
        expect(
          offRel.career.releaseLedger.isRestrictedFromSigning(
            teamId: zeroOffseason.userFranchiseId,
            playerId: tw.id,
            seasonYear: 1,
          ),
          isTrue,
        );

        final regTw = regularSeasonCareer.userTeam.roster.twoWayPlayers.first;
        final regTwC = regularSeasonCareer.finances.contractForPlayer(
          regTw.id,
        )!;
        final regTwS = regularSeasonCareer.finances.schedules[regTwC.id]!;
        final zeroRegCareer = regularSeasonCareer.copyWith(
          finances: CareerFinances(
            contracts: regularSeasonCareer.finances.contracts.values,
            schedules: [
              for (final s in regularSeasonCareer.finances.schedules.values)
                s.contractId == regTwC.id
                    ? ContractFinancials(
                        contractId: s.contractId,
                        playerId: s.playerId,
                        teamId: s.teamId,
                        annualSalaries: regTwS.annualSalaries,
                        guaranteedYears: 0,
                        source: s.source,
                        signedYear: s.signedYear,
                      )
                    : s,
            ],
            teamFinances: regularSeasonCareer.finances.teamFinances.values,
            staffCommitments:
                regularSeasonCareer.finances.staffCommitments.values,
            facilities: regularSeasonCareer.finances.facilities.values,
            guaranteedLiabilities:
                regularSeasonCareer.finances.guaranteedLiabilities.values,
            debtByTeam: regularSeasonCareer.finances.debtByTeam,
          ),
        );
        final regRel = releaseService.submitRelease(
          career: zeroRegCareer,
          teamId: zeroRegCareer.userFranchiseId,
          playerId: regTw.id,
          expectedActiveContractId: regTwC.id,
          submissionId: 'scen-c-regular',
        );
        expect(regRel.outcome, PlayerReleaseOutcome.accepted);
        expect(
          regRel.preview.retainedCurrentYearSalary,
          FinancialRules.twoWaySalary,
        );
        expect(regRel.preview.retainedFutureGuaranteedByYear, isEmpty);
        expect(regRel.preview.beforeCapPayroll, regRel.preview.afterCapPayroll);
        expect(
          regRel.preview.beforeCashPayroll,
          regRel.preview.afterCashPayroll,
        );
        expect(twSchedule.annualSalaries.first, FinancialRules.twoWaySalary);
      },
    );

    test(
      'Scenario D: same-season re-signing restriction, ordinary FA regular-season gate, signing by another team, and Y2 expiration',
      () {
        final (:career, :targetPlayer) = _ensureReleasableStandardPlayer(
          regularSeasonCareer,
          regularSeasonCareer.userFranchiseId,
        );
        final activeC = career.finances.contractForPlayer(targetPlayer.id)!;

        // Ordinary (non-released) FA remains blocked in regular season.
        final ordinaryFa = career.freeAgentPool.entries.first;
        final ordinaryEval = evaluator.evaluate(
          career: career,
          teamId: career.userFranchiseId,
          freeAgentId: ordinaryFa.id,
          category: RosterCategory.standard,
          durationYears: 1,
          agreedFirstYearSalary: FinancialRules.minimumSalary,
        );
        expect(ordinaryEval.reasonCode, 'wrongPhase');

        final rel = releaseService.submitRelease(
          career: career,
          teamId: career.userFranchiseId,
          playerId: targetPlayer.id,
          expectedActiveContractId: activeC.id,
          submissionId: 'scen-d-rel',
        );
        final afterRel = rel.career;

        // Releasing franchise cannot re-sign in same season (evaluator & direct acquisition).
        final selfEval = evaluator.evaluate(
          career: afterRel,
          teamId: afterRel.userFranchiseId,
          freeAgentId: targetPlayer.id,
          category: RosterCategory.standard,
          durationYears: 1,
          agreedFirstYearSalary: FinancialRules.minimumSalary,
        );
        expect(selfEval.reasonCode, 'releasingTeamRestricted');
        expect(
          () => acquisitionService.acquire(
            career: afterRel,
            teamId: afterRel.userFranchiseId,
            freeAgentId: targetPlayer.id,
            category: RosterCategory.standard,
            durationYears: 1,
            agreedFirstYearSalary: FinancialRules.minimumSalary,
          ),
          throwsA(isA<DomainValidationException>()),
        );

        // Another franchise with roster space (< 15 standard) and cap room can sign in regular season!
        final otherTeam = afterRel.league.teams.firstWhere(
          (t) =>
              t.id != afterRel.userFranchiseId &&
              t.roster.standardCount < RosterRules.maxRegularSeasonStandard &&
              afterRel.finances.capPayrollFor(t.id, 1) +
                      FinancialRules.minimumSalary <=
                  FinancialRules.salaryCap,
        );
        final signedByOther = acquisitionService.acquire(
          career: afterRel,
          teamId: otherTeam.id,
          freeAgentId: targetPlayer.id,
          category: RosterCategory.standard,
          durationYears: 1,
          agreedFirstYearSalary: FinancialRules.minimumSalary,
        );
        expect(
          signedByOther.league.teams
              .firstWhere((t) => t.id == otherTeam.id)
              .roster
              .players
              .any((p) => p.id == targetPlayer.id),
          isTrue,
        );
        expect(
          signedByOther
              .finances
              .guaranteedLiabilities[GuaranteedLiability.idFor(activeC.id)],
          isNotNull,
        );

        // Next season: restriction expires (`isRestrictedFromSigning` for seasonYear 2 is false).
        expect(
          signedByOther.releaseLedger.isRestrictedFromSigning(
            teamId: afterRel.userFranchiseId,
            playerId: targetPlayer.id,
            seasonYear: 2,
          ),
          isFalse,
        );

        // Codec round-trip of v35 career with release + other-team signing.
        final signedRoundTrip = GmCareerCodec.decode(
          GmCareerCodec.encode(signedByOther),
        );
        expect(
          signedRoundTrip.releaseLedger,
          equals(signedByOther.releaseLedger),
        );

        // Legacy < 35 migration defaults to empty ReleaseLedger and rejects premature key.
        final v35Map =
            jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>;
        final badV34 = Map<String, dynamic>.from(v35Map)
          ..['schemaVersion'] = 34
          ..remove('extensionOfferLedger');
        expect(
          () => GmCareerCodec.decode(jsonEncode(badV34)),
          throwsFormatException,
        );
        badV34.remove('releaseLedger');
        badV34.remove('aiContractCheckpoints');
        final migrated = GmCareerCodec.decode(jsonEncode(badV34));
        expect(migrated.releaseLedger.isEmpty, isTrue);
      },
    );
  });
}
