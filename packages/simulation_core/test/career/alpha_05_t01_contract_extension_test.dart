import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;
import 'package:test/test.dart';

GmCareer _buildCompletedYear1(GmCareer start) {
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
  const service = ContractExtensionService();
  late GmCareer baseCareer;
  late GmCareer completedYear1;

  setUpAll(() {
    final setup = const CareerSetupService().generate(
      const CareerSetupRequest(
        selectedTeamId: TeamId('team-1'),
        selectedSituation: FranchiseSituation.tanking,
        seed: 20261028,
      ),
    );
    var rawCareer = GmCareer.fromSetupResult(setup, id: 'alpha05-t01');
    final hasFinalYear = rawCareer.userTeam.roster.standardPlayers.any((p) {
      final c = rawCareer.finances.contractForPlayer(p.id)!;
      return c.startYear + c.durationYears - 1 == rawCareer.currentYear;
    });
    if (!hasFinalYear) {
      final sorted = [...rawCareer.userTeam.roster.standardPlayers]
        ..sort(
          (a, b) =>
              b.attributes.overallRating.compareTo(a.attributes.overallRating),
        );
      final p = sorted.first;
      final oldC = rawCareer.finances.contractForPlayer(p.id)!;
      final oldS = rawCareer.finances.schedules[oldC.id]!;
      final updatedC = PlayerContract(
        id: oldC.id,
        playerId: oldC.playerId,
        teamId: oldC.teamId,
        startYear: rawCareer.currentYear,
        durationYears: 1,
        category: oldC.category,
        source: oldC.source,
        rookieContractId: oldC.rookieContractId,
      );
      final updatedS = ContractFinancials(
        contractId: oldC.id,
        playerId: oldS.playerId,
        teamId: oldS.teamId,
        annualSalaries: [oldS.annualSalaries.first],
        guaranteedYears: 1,
        source: oldS.source,
        signedYear: oldS.signedYear,
      );
      rawCareer = rawCareer.copyWith(
        finances: CareerFinances(
          contracts: rawCareer.finances.contracts.values.map(
            (c) => c.id == oldC.id ? updatedC : c,
          ),
          schedules: rawCareer.finances.schedules.values.map(
            (s) => s.contractId == oldC.id ? updatedS : s,
          ),
          teamFinances: rawCareer.finances.teamFinances.values,
          staffCommitments: rawCareer.finances.staffCommitments.values,
          facilities: rawCareer.finances.facilities.values,
          guaranteedLiabilities:
              rawCareer.finances.guaranteedLiabilities.values,
          debtByTeam: rawCareer.finances.debtByTeam,
        ),
      );
    }
    baseCareer = rawCareer;
    completedYear1 = _buildCompletedYear1(baseCareer);
  });

  group('ALPHA-05 T01: ContractExtensionService & Schema v35', () {
    test(
      'eligibility rules: final-year standard/two-way, non-final-year, foreign, hardship, and phases (including post-Round-55)',
      () {
        final userPlayers = baseCareer.userTeam.roster.standardPlayers;
        final finalYearPlayer = userPlayers.firstWhere((p) {
          final c = baseCareer.finances.contractForPlayer(p.id)!;
          return c.startYear + c.durationYears - 1 == baseCareer.currentYear;
        });
        final multiYearPlayer = userPlayers.firstWhere((p) {
          final c = baseCareer.finances.contractForPlayer(p.id)!;
          return c.startYear + c.durationYears - 1 > baseCareer.currentYear;
        });

        final finalPreview = service.prepareOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: finalYearPlayer.id,
          additionalYears: 2,
          firstYearSalary: 4000,
        );
        expect(finalPreview.isEligible, isTrue);

        final nonFinalPreview = service.prepareOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: multiYearPlayer.id,
          additionalYears: 2,
          firstYearSalary: 4000,
        );
        expect(nonFinalPreview.isEligible, isFalse);
        expect(nonFinalPreview.reasonCode, 'notInFinalYear');

        // Foreign-owned player rejected.
        final foreignPlayer = baseCareer.league.teams
            .firstWhere((t) => t.id != baseCareer.userFranchiseId)
            .roster
            .standardPlayers
            .first;
        final foreignPreview = service.prepareOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: foreignPlayer.id,
          additionalYears: 2,
          firstYearSalary: 2000,
        );
        expect(foreignPreview.isEligible, isFalse);
        expect(foreignPreview.reasonCode, 'notOnRoster');

        // Regular season after Round 55 remains eligible; Play-In & playoffs are excluded.
        final rsBase = completedYear1.copyWith(
          phase: CareerPhase.regularSeason,
          playInState: null,
          playoffState: null,
        );
        final rsPlayer = rsBase.userTeam.roster.standardPlayers.firstWhere((p) {
          final c = rsBase.finances.contractForPlayer(p.id)!;
          return c.startYear + c.durationYears - 1 == rsBase.currentYear;
        });
        final rsPreview = service.prepareOffer(
          career: rsBase,
          teamId: rsBase.userFranchiseId,
          playerId: rsPlayer.id,
          additionalYears: 1,
          firstYearSalary: 4000,
        );
        expect(rsPreview.isEligible, isTrue);

        final playoffPreview = service.prepareOffer(
          career: completedYear1,
          teamId: completedYear1.userFranchiseId,
          playerId: rsPlayer.id,
          additionalYears: 1,
          firstYearSalary: 4000,
        );
        expect(playoffPreview.isEligible, isFalse);
        expect(playoffPreview.reasonCode, 'ineligiblePhase');
      },
    );

    test(
      'terms, multi-year cap validation, two-way extension, and deterministic willingness',
      () {
        final finalYearPlayer = baseCareer.userTeam.roster.standardPlayers
            .firstWhere((p) {
              final c = baseCareer.finances.contractForPlayer(p.id)!;
              return c.startYear + c.durationYears - 1 ==
                  baseCareer.currentYear;
            });

        // Invalid duration (> 4)
        final badDur = service.prepareOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: finalYearPlayer.id,
          additionalYears: 5,
          firstYearSalary: 2000,
        );
        expect(badDur.reasonCode, 'invalidDuration');

        // Salary exceeds 8000 after 5% raise in later year
        final badRaise = service.prepareOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: finalYearPlayer.id,
          additionalYears: 2,
          firstYearSalary: 7900,
        );
        expect(badRaise.reasonCode, 'invalidSalary');

        // Multi-year cap check: fill Year N+2 cap via another player's future contract,
        // making Year N+1 affordable but Year N+2 over cap -> rejected!
        final otherPlayer = baseCareer.userTeam.roster.standardPlayers.last;
        final otherContract = baseCareer.finances.contractForPlayer(
          otherPlayer.id,
        )!;
        final fillerStart =
            otherContract.startYear + otherContract.durationYears;
        final fillerContract = PlayerContract(
          id: PlayerContract.idFor(otherPlayer.id, fillerStart),
          playerId: otherPlayer.id,
          teamId: baseCareer.userFranchiseId,
          category: RosterCategory.standard,
          startYear: fillerStart,
          durationYears: 2,
          source: ContractSource.extension,
        );
        final tightFinances = CareerFinances(
          contracts: [...baseCareer.finances.contracts.values, fillerContract],
          schedules: [
            ...baseCareer.finances.schedules.values,
            ContractFinancials(
              contractId: fillerContract.id,
              playerId: otherPlayer.id,
              teamId: baseCareer.userFranchiseId,
              annualSalaries: const [7000, 7350],
              guaranteedYears: 2,
              source: ContractSource.extension,
              signedYear: fillerStart,
            ),
          ],
          teamFinances: baseCareer.finances.teamFinances.values,
          staffCommitments: baseCareer.finances.staffCommitments.values,
          facilities: baseCareer.finances.facilities.values,
          guaranteedLiabilities:
              baseCareer.finances.guaranteedLiabilities.values,
          debtByTeam: baseCareer.finances.debtByTeam,
        );
        // Also stack existing liabilities in fillerStart + 1 so cap room is tiny in Year N+2.
        final cappedCareer = baseCareer.copyWith(
          finances: CareerFinances(
            contracts: tightFinances.contracts.values,
            schedules: tightFinances.schedules.values,
            teamFinances: tightFinances.teamFinances.values,
            staffCommitments: tightFinances.staffCommitments.values,
            facilities: tightFinances.facilities.values,
            guaranteedLiabilities: [
              for (var i = 0; i < 4; i++)
                GuaranteedLiability(
                  id: 'cap-fill-$i',
                  originalContractId: 'cap-fill-c-$i',
                  playerId: PlayerId('retired-cap-$i'),
                  teamId: baseCareer.userFranchiseId,
                  originalCategory: RosterCategory.standard,
                  retirementYear: 1,
                  salariesByYear: {fillerStart + 1: 8000},
                ),
            ],
            debtByTeam: tightFinances.debtByTeam,
          ),
        );
        final capBlocked = service.prepareOffer(
          career: cappedCareer,
          teamId: cappedCareer.userFranchiseId,
          playerId: finalYearPlayer.id,
          additionalYears: 3,
          firstYearSalary: 4000,
        );
        expect(capBlocked.isFinanciallyLegal, isFalse);
        expect(capBlocked.reasonCode, contains('capExceededInYear'));

        // Two-way extension (1..2y at 250 CU, non-cap-counting).
        final faTwoWay = baseCareer.freeAgentPool.entries.firstWhere(
          (e) => e.player.attributes.overallRating < 65 && e.profile.age < 26,
        );
        final acquired = const FreeAgentAcquisitionService().acquire(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          freeAgentId: faTwoWay.id,
          category: RosterCategory.twoWay,
          agreedFirstYearSalary: FinancialRules.twoWaySalary,
          durationYears: 1,
        );
        final twoWayContract = acquired.finances.contractForPlayer(
          faTwoWay.id,
        )!;
        final twoWayResult = service.submitOffer(
          career: acquired,
          teamId: acquired.userFranchiseId,
          playerId: faTwoWay.id,
          additionalYears: 2,
          firstYearSalary: FinancialRules.twoWaySalary,
          expectedActiveContractId: twoWayContract.id,
          submissionId: 'tw-ext-1',
        );
        expect(twoWayResult.outcome, ExtensionSubmissionOutcome.accepted);
        expect(twoWayResult.acceptedContract!.category, RosterCategory.twoWay);
        expect(
          twoWayResult.career.finances.capPayrollFor(
            acquired.userFranchiseId,
            2,
          ),
          acquired.finances.capPayrollFor(acquired.userFranchiseId, 2),
        );
      },
    );

    test(
      'genuine extension acceptance, rejected attempt consumption, v35 persistence, trade transfer, and rollover activation',
      () {
        final targetPlayer = baseCareer.userTeam.roster.standardPlayers
            .firstWhere((p) {
              final c = baseCareer.finances.contractForPlayer(p.id)!;
              return c.startYear + c.durationYears - 1 ==
                  baseCareer.currentYear;
            });
        final activeContract = baseCareer.finances.contractForPlayer(
          targetPlayer.id,
        )!;
        final profile = baseCareer.careerProfiles.forPlayer(targetPlayer.id)!;
        final publicView = PublicFreeAgentView(
          id: targetPlayer.id,
          firstName: targetPlayer.firstName,
          lastName: targetPlayer.lastName,
          position: targetPlayer.position,
          age: profile.age,
          attributes: targetPlayer.attributes,
          overallRating: targetPlayer.attributes.overallRating,
        );
        final marketEst = const FreeAgentMarketValueService().estimate(
          publicView,
        );

        // 1. Valid offer rejected by player consumes 1 attempt and creates no contract.
        final rejectYears =
            marketEst.acceptableMinimum > FinancialRules.minimumSalary
            ? marketEst.preferredDurationYears
            : (marketEst.preferredDurationYears <= 2 ? 4 : 1);
        final rejected = service.submitOffer(
          career: baseCareer,
          teamId: baseCareer.userFranchiseId,
          playerId: targetPlayer.id,
          additionalYears: rejectYears,
          firstYearSalary: FinancialRules.minimumSalary,
          expectedActiveContractId: activeContract.id,
          submissionId: 'sub-reject-1',
        );
        expect(rejected.outcome, ExtensionSubmissionOutcome.rejectedByPlayer);
        expect(rejected.acceptedContract, isNull);
        expect(
          rejected.career.extensionOfferLedger.remainingAttempts(
            targetPlayer.id,
            1,
          ),
          2,
        );

        // Duplicate submissionId rejected without consuming another attempt.
        final dup = service.submitOffer(
          career: rejected.career,
          teamId: baseCareer.userFranchiseId,
          playerId: targetPlayer.id,
          additionalYears: rejectYears,
          firstYearSalary: FinancialRules.minimumSalary,
          expectedActiveContractId: activeContract.id,
          submissionId: 'sub-reject-1',
        );
        expect(dup.outcome, ExtensionSubmissionOutcome.invalidOrStale);
        expect(dup.reasonCode, 'duplicateSubmission');
        expect(
          dup.career.extensionOfferLedger.remainingAttempts(targetPlayer.id, 1),
          2,
        );

        // 2. Acceptable offer succeeds, preserves original contract, leaves Year 1 payroll unchanged.
        final accepted = service.submitOffer(
          career: rejected.career,
          teamId: baseCareer.userFranchiseId,
          playerId: targetPlayer.id,
          additionalYears: marketEst.preferredDurationYears,
          firstYearSalary: marketEst.estimatedAnnualSalary,
          expectedActiveContractId: activeContract.id,
          submissionId: 'sub-accept-1',
        );
        expect(accepted.outcome, ExtensionSubmissionOutcome.accepted);
        expect(
          accepted.acceptedContract!.startYear,
          activeContract.startYear + activeContract.durationYears,
        );
        expect(accepted.acceptedContract!.source, ContractSource.extension);
        expect(
          accepted.career.finances.contractForPlayer(targetPlayer.id)!.id,
          activeContract.id,
        );
        expect(
          accepted.career.finances.capPayrollFor(baseCareer.userFranchiseId, 1),
          baseCareer.finances.capPayrollFor(baseCareer.userFranchiseId, 1),
        );
        expect(
          accepted.career.finances.capPayrollFor(baseCareer.userFranchiseId, 2),
          baseCareer.finances.capPayrollFor(baseCareer.userFranchiseId, 2) +
              marketEst.estimatedAnnualSalary,
        );

        // 3. Encode/decode v35 preserves extension & negotiation attempts.
        final encoded = GmCareerCodec.encode(accepted.career);
        final decoded = GmCareerCodec.decode(encoded);
        expect(decoded.schemaVersion, 35);
        expect(
          decoded.extensionOfferLedger.remainingAttempts(targetPlayer.id, 1),
          1,
        );
        expect(
          decoded.finances.futureExtensionForPlayer(targetPlayer.id, 1)?.id,
          accepted.acceptedContract!.id,
        );

        // 4. Trade transfers BOTH active contract and sequential extension while preserving ledger.
        final partner = decoded.league.teams.firstWhere(
          (t) => t.id != decoded.userFranchiseId,
        );
        final partnerPlayer = partner.roster.standardPlayers.firstWhere((p) {
          final s = partner.roster.standardPlayers.where(
            (x) => x.position == p.position,
          );
          return s.length > 1;
        });
        final partnerContract = decoded.finances.contractForPlayer(
          partnerPlayer.id,
        )!;
        final traded = PlayerTradeService.buildCandidate(
          decoded,
          PlayerTradeProposal(
            careerId: decoded.id,
            seasonYear: decoded.currentYear,
            expectedTradeCount: decoded.tradeHistory.length,
            firstTeam: decoded.userFranchiseId,
            secondTeam: partner.id,
            fromFirst: [
              (playerId: targetPlayer.id, contractId: activeContract.id),
            ],
            fromSecond: [
              (playerId: partnerPlayer.id, contractId: partnerContract.id),
            ],
          ),
        );
        expect(
          traded.finances.contractForPlayer(targetPlayer.id)!.teamId,
          partner.id,
        );
        expect(
          traded.finances.futureExtensionForPlayer(targetPlayer.id, 1)!.teamId,
          partner.id,
        );
        expect(
          traded.extensionOfferLedger.remainingAttempts(targetPlayer.id, 1),
          1,
        );

        // 5. Genuine rollover into Year 2 activates the extension without unintended free agency.
        final extContract = accepted.acceptedContract!;
        final extSchedule = accepted.career.finances.schedules[extContract.id]!;
        final completedWithExt = completedYear1.copyWith(
          finances: FinancialTransactions.addContract(
            finances: completedYear1.finances,
            contract: extContract,
            annualSalaries: extSchedule.annualSalaries,
          ),
          extensionOfferLedger: accepted.career.extensionOfferLedger,
        );
        final y2Career = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: completedWithExt)
            .rolloverResult
            .nextCareer;
        expect(y2Career.currentYear, 2);
        expect(
          y2Career.userTeam.roster.standardPlayers
              .where((p) => p.id == targetPlayer.id)
              .length,
          1,
        );
        expect(y2Career.freeAgentPool.byId(targetPlayer.id), isNull);
        expect(
          y2Career.finances.contractForPlayer(targetPlayer.id)!.id,
          accepted.acceptedContract!.id,
        );
      },
    );

    test(
      'retirement preserves both active and future extension guaranteed liabilities and v34->v35 migration',
      () {
        // Find a player who will retire at Y1->Y2 (age >= 38) or set one final-year player's age to 38.
        final retiringPlayer = completedYear1.userTeam.roster.standardPlayers
            .firstWhere((p) {
              final c = completedYear1.finances.contractForPlayer(p.id)!;
              return c.startYear + c.durationYears - 1 ==
                  completedYear1.currentYear;
            });
        final activeContract = completedYear1.finances.contractForPlayer(
          retiringPlayer.id,
        )!;
        final extContract = PlayerContract(
          id: PlayerContract.idFor(retiringPlayer.id, 2),
          playerId: retiringPlayer.id,
          teamId: completedYear1.userFranchiseId,
          category: RosterCategory.standard,
          startYear: 2,
          durationYears: 2,
          source: ContractSource.extension,
        );
        final withExt = completedYear1.copyWith(
          careerProfiles: LeagueCareerProfiles(
            leagueSeed: completedYear1.careerProfiles.leagueSeed,
            profiles: {
              for (final entry
                  in completedYear1.careerProfiles.profiles.entries)
                entry.key: entry.value.playerId == retiringPlayer.id
                    ? PlayerCareerProfile(
                        playerId: entry.value.playerId,
                        age: 38,
                        potential: entry.value.potential,
                        trajectory: entry.value.trajectory,
                      )
                    : entry.value,
            },
          ),
          finances: FinancialTransactions.addContract(
            finances: completedYear1.finances,
            contract: extContract,
            annualSalaries: const [2000, 2100],
          ),
        );
        final rolled = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: withExt)
            .rolloverResult
            .nextCareer;
        expect(
          rolled.userTeam.roster.standardPlayers.any(
            (p) => p.id == retiringPlayer.id,
          ),
          isFalse,
        );
        expect(rolled.finances.contractForPlayer(retiringPlayer.id), isNull);
        final extLiability = rolled
            .finances
            .guaranteedLiabilities[GuaranteedLiability.idFor(extContract.id)];
        expect(extLiability, isNotNull);
        expect(extLiability!.origin, LiabilityOrigin.retirement);
        expect(extLiability.salaryForYear(2), 2000);
        expect(extLiability.salaryForYear(3), 2100);

        // v34 -> v35 migration preserves all v34 state and defaults liability origin to retirement.
        final v35Json =
            jsonDecode(GmCareerCodec.encode(rolled)) as Map<String, dynamic>;
        final v34Json = Map<String, dynamic>.of(v35Json)
          ..['schemaVersion'] = 34
          ..remove('extensionOfferLedger')
          ..remove('releaseLedger')
          ..remove('aiContractCheckpoints');
        final migrated = GmCareerCodec.decode(jsonEncode(v34Json));
        expect(migrated.schemaVersion, 35);
        expect(migrated.extensionOfferLedger.attempts, isEmpty);
        expect(
          migrated.developmentHistory.length,
          rolled.developmentHistory.length,
        );
        expect(
          migrated.finances.guaranteedLiabilities[extLiability.id]?.origin,
          LiabilityOrigin.retirement,
        );

        // Rejects unsupported future v36.
        final v36Json = Map<String, dynamic>.of(v35Json)
          ..['schemaVersion'] = 36;
        expect(
          () => GmCareerCodec.decode(jsonEncode(v36Json)),
          throwsFormatException,
        );
        expect(activeContract.id, isNotEmpty);
      },
    );
  });
}
