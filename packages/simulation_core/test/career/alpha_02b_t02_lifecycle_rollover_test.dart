import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/domain_versions.dart' as domain_versions;
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _draftThroughCount(
  GmCareer career,
  int targetSelections, {
  DraftExecutionService draft = const DraftExecutionService(),
}) {
  var current = career.draftExecutionState.isNotStarted
      ? draft.startDraft(career)
      : career;
  while (current.draftExecutionState.completedSelectionsCount <
      targetSelections) {
    if (current.draftExecutionState.isHumanTurn(
      order: current.draftOrder,
      userTeamId: current.userFranchiseId,
    )) {
      final prospect = current.draftExecutionState
          .availableProspects(current.draftClass)
          .first;
      current = draft.makeHumanSelection(
        career: current,
        prospectId: prospect.id,
      );
    } else {
      current = draft.executeAiSelection(current);
    }
  }
  return current;
}

GmCareer _signCompletedDraftRookies(GmCareer career) {
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  var c = aiSigning.initialize(career);
  while (aiSigning.pendingRights(c).isNotEmpty) {
    c = aiSigning.applyNextDecision(c);
  }
  for (final r in c.unsignedDraftRights) {
    if (r.owningTeamId != c.userFranchiseId) continue;
    final team = c.userTeam;
    if (team.roster.standardCount < RosterRules.maxOffseasonStandard) {
      c = signing.signDraftedRookie(
        career: c,
        teamId: c.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  return c;
}

/// Fabricates an 82-round regular season forcing [worstTeam] to lose every game
/// and [bestTeam] to win every game while keeping real adapter inputs/evidence.
GmCareer _completeSeasonWithExtremeStandings(
  GmCareer scheduled, {
  required TeamId worstTeam,
  required TeamId bestTeam,
}) {
  const adapter = RegularSeasonGameAdapter();
  final simLeague = adapter.simulationLeagueFor(scheduled);
  final rs0 = scheduled.regularSeasonState!;
  final schedule = rs0.schedule!;
  final teamById = {for (final t in simLeague.teams) t.id: t};
  String? leagueJson;
  String? snapshotId;
  final results = <String, RegularSeasonGameResult>{};
  final rounds = <RegularSeasonRound>[];

  for (final round in schedule.rounds) {
    final fixtures = <RegularSeasonFixture>[];
    for (final f in round.fixtures) {
      final input = adapter.createInput(
        scheduled,
        f,
        simulationLeague: simLeague,
      );
      final captured = RegularSeasonGameInputEvidence.capture(input);
      leagueJson ??= captured.leagueSnapshotJson;
      snapshotId ??= captured.evidence.leagueSnapshotId;

      final bool homeWins;
      if (f.homeTeamId == worstTeam || f.awayTeamId == bestTeam) {
        homeWins = false;
      } else if (f.awayTeamId == worstTeam || f.homeTeamId == bestTeam) {
        homeWins = true;
      } else {
        homeWins = true;
      }
      final homeScore = homeWins ? 104 : 96;
      final awayScore = homeWins ? 96 : 104;
      final winnerId = homeWins ? f.homeTeamId : f.awayTeamId;

      final lines = <SeasonPlayerGameLine>[];
      void addLines(Team team, int total) {
        final players = team.players.take(8).toList();
        for (var i = 0; i < players.length; i++) {
          final pts = total ~/ players.length + (i < total % 8 ? 1 : 0);
          lines.add(
            SeasonPlayerGameLine(
              playerId: players[i].id.value,
              teamId: team.id.value,
              secondsPlayed: 1440,
              points: pts,
              fgm: pts ~/ 2,
              fga: pts ~/ 2 + 4,
              threePm: 0,
              threePa: 2,
              ftm: pts % 2,
              fta: pts % 2,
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

      addLines(teamById[f.homeTeamId]!, homeScore);
      addLines(teamById[f.awayTeamId]!, awayScore);
      results[f.id] = RegularSeasonGameResult(
        fixtureId: f.id,
        seasonId: rs0.seasonId,
        seasonYear: rs0.seasonYear,
        homeTeamId: f.homeTeamId,
        awayTeamId: f.awayTeamId,
        gameSeed: f.gameSeed,
        inputFingerprint: GameFingerprint.of(input),
        simulationVersion: gameSimulationVersion,
        rulesVersion: gameRulesVersion,
        eventSchemaVersion: gameEventSchemaVersion,
        prngImplementationId: 'xorshift32-v1',
        fingerprintVersion: gameFingerprintVersion,
        coreEngineVersion: domain_versions.coreEngineVersion,
        leagueSchemaVersion: domain_versions.snapshotSchemaVersion,
        inputEvidence: captured.evidence,
        periodsPlayed: 4,
        summary: SeasonGameSummary(
          homeScore: homeScore,
          awayScore: awayScore,
          winnerTeamId: winnerId,
          periodScoresHome: homeWins
              ? const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26}
              : const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24},
          periodScoresAway: homeWins
              ? const {'Q1': 24, 'Q2': 24, 'Q3': 24, 'Q4': 24}
              : const {'Q1': 26, 'Q2': 26, 'Q3': 26, 'Q4': 26},
          playerLines: {for (final l in lines) l.playerId: l},
        ),
      );
      fixtures.add(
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
    rounds.add(
      RegularSeasonRound(roundNumber: round.roundNumber, fixtures: fixtures),
    );
  }
  var c = scheduled.copyWith(
    regularSeasonState: rs0.copyWith(
      gameResults: results,
      gameInputSnapshots: {snapshotId!: leagueJson!},
      schedule: RegularSeasonSchedule(
        seasonId: schedule.seasonId,
        seasonYear: schedule.seasonYear,
        scheduleSeed: schedule.scheduleSeed,
        rounds: rounds,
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

void _assertHorizonInvariants(
  GmCareer career, {
  required List<int> expectedFutureYears,
}) {
  final inv = career.futureDraftPicks;
  expect(inv.draftYears, expectedFutureYears);
  expect(inv.length, expectedFutureYears.length * 60);
  final teamIds = {for (final t in career.league.teams) t.id.value};
  final logicalIds = <String>{};
  for (final pick in inv.picks) {
    expect(pick.draftYear, greaterThan(career.currentYear));
    expect(teamIds.contains(pick.originalOwnerTeamId.value), isTrue);
    expect(teamIds.contains(pick.currentOwnerTeamId.value), isTrue);
    expect(logicalIds.add(pick.logicalId), isTrue);
  }
  for (final y in expectedFutureYears) {
    final yearPicks = inv.forDraftYear(y);
    expect(yearPicks.length, 60);
    expect(
      yearPicks
          .where((p) => p.round == 1)
          .map((p) => p.originalOwnerTeamId.value)
          .toSet()
          .length,
      30,
    );
    expect(
      yearPicks
          .where((p) => p.round == 2)
          .map((p) => p.originalOwnerTeamId.value)
          .toSet()
          .length,
      30,
    );
  }
  for (var i = 1; i < inv.picks.length; i++) {
    expect(
      FutureDraftPick.compareCanonical(inv.picks[i - 1], inv.picks[i]),
      lessThan(0),
    );
  }
  // No cross-collection duplication with materialized draftOrder year.
  expect(expectedFutureYears.contains(career.currentYear), isFalse);
  career.validate();
}

void main() {
  group('ALPHA-02B-T02 production schema v33 & new-career initialization', () {
    test(
      'canonical schema v33 is active and initializes all four situations',
      () {
        expect(GmCareer.currentSchemaVersion, 35);
        expect(GmCareerCodec.currentSchemaVersion, 35);

        for (final situation in FranchiseSituation.values) {
          final setup = const CareerSetupService().generate(
            CareerSetupRequest(
              selectedTeamId: const TeamId('team-1'),
              selectedSituation: situation,
              seed: 20261028,
            ),
          );
          final career = GmCareer.fromSetupResult(
            setup,
            id: 't02-init-${situation.name}',
          );
          expect(career.schemaVersion, 35);
          expect(career.draftOrder.totalPicks, 60);
          _assertHorizonInvariants(career, expectedFutureYears: [2, 3, 4]);
          for (final team in career.league.teams) {
            expect(career.futureDraftPicks.forOriginalOwner(team.id).length, 6);
            expect(career.futureDraftPicks.forCurrentOwner(team.id).length, 6);
          }

          final encoded = GmCareerCodec.encode(career);
          final decodedMap = jsonDecode(encoded) as Map<String, dynamic>;
          expect(decodedMap['schemaVersion'], 35);
          final reloaded = GmCareerCodec.decode(encoded);
          expect(reloaded.schemaVersion, 35);
          expect(reloaded.futureDraftPicks, equals(career.futureDraftPicks));
          expect(GmCareerCodec.encode(reloaded), equals(encoded));
        }
      },
    );

    test(
      'v30 migration covers pre-draft, partial, completed, regular-season, play-in, and playoff saves',
      () {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        final opening = GmCareer.fromSetupResult(setup, id: 'v30-mig');
        final partial = _draftThroughCount(opening, 12);
        final completed = _draftThroughCount(partial, 60);
        final regularSeason = completedRegularSeasonThrough(
          scheduledSeason(
            clearOffseason(_signCompletedDraftRookies(completed)),
          ),
          completedRounds: 5,
        );
        final fullRs = completedRegularSeasonThrough(
          regularSeason,
          completedRounds: 82,
        );
        final playIn = const PlayInEntryService().enter(fullRs);
        var playInDone = playIn;
        for (var g = 1; g <= 3; g++) {
          playInDone = const PlayInGameService().simulateGame(
            playInDone,
            expectedGameId: '${playIn.regularSeasonState!.seasonId}-playin-g$g',
          );
        }
        var playoffs = const PlayoffEntryService().enter(playInDone);
        while (!playoffs.playoffState!.isComplete) {
          playoffs = const PlayoffSlateService().simulateNextSlate(playoffs);
        }

        String asV30(GmCareer c) {
          final map =
              jsonDecode(GmCareerCodec.encode(c)) as Map<String, dynamic>
                ..['schemaVersion'] = 30
                ..remove('futureDraftPicks')
                ..remove('autonomousTradeMarketCheckpoints')
                ..remove('incomingTradeOffers')
                ..remove('incomingTradeOfferCheckpoints')
                ..remove('developmentPolicyVersion')
                ..remove('developmentHistory')
                ..remove('extensionOfferLedger')
                ..remove('releaseLedger')
                ..remove('aiContractCheckpoints');
          return jsonEncode(map);
        }

        final migOpen = GmCareerCodec.decode(asV30(opening));
        expect(migOpen.schemaVersion, 35);
        _assertHorizonInvariants(migOpen, expectedFutureYears: [2, 3, 4]);

        final migPartial = GmCareerCodec.decode(asV30(partial));
        expect(migPartial.schemaVersion, 35);
        expect(migPartial.draftExecutionState.completedSelectionsCount, 12);
        _assertHorizonInvariants(migPartial, expectedFutureYears: [2, 3, 4]);

        for (final postDraft in [completed, regularSeason, playIn, playoffs]) {
          final migrated = GmCareerCodec.decode(asV30(postDraft));
          expect(migrated.schemaVersion, 35);
          expect(migrated.phase, postDraft.phase);
          _assertHorizonInvariants(migrated, expectedFutureYears: [2, 3, 4, 5]);
          final passedRounds = postDraft.phase == CareerPhase.openingOffseason
              ? null
              : postDraft.regularSeasonState?.completedRounds;
          expect(
            migrated.autonomousTradeMarketCheckpoints
                .map((entry) => '${entry.key}:${entry.disposition.name}')
                .toList(),
            [
              for (final round
                  in AutonomousTradeMarketContext.approvedCheckpoints)
                if (passedRounds != null && round <= passedRounds)
                  'season-${postDraft.currentYear}-round-$round:skippedByMigration',
            ],
          );
          expect(
            migrated.incomingTradeOfferCheckpoints
                .map((entry) => '${entry.key}:${entry.disposition.name}')
                .toList(),
            [
              for (final round
                  in AutonomousTradeMarketContext.approvedCheckpoints)
                if (passedRounds != null && round <= passedRounds)
                  'season-${postDraft.currentYear}-round-$round:skippedByMigration',
            ],
          );
          final actual =
              jsonDecode(GmCareerCodec.encode(migrated)) as Map<String, dynamic>
                ..remove('autonomousTradeMarketCheckpoints')
                ..remove('incomingTradeOfferCheckpoints')
                ..remove('developmentPolicyVersion')
                ..remove('developmentHistory')
                ..remove('extensionOfferLedger')
                ..remove('releaseLedger')
                ..remove('aiContractCheckpoints');
          final expected =
              jsonDecode(GmCareerCodec.encode(postDraft))
                    as Map<String, dynamic>
                ..remove('autonomousTradeMarketCheckpoints')
                ..remove('incomingTradeOfferCheckpoints')
                ..remove('developmentPolicyVersion')
                ..remove('developmentHistory')
                ..remove('extensionOfferLedger')
                ..remove('releaseLedger')
                ..remove('aiContractCheckpoints');
          expect(actual, equals(expected));
        }
      },
    );
  });

  group('ALPHA-02B-T02 draft-completion replenishment', () {
    test(
      'AI final pick (#60), autodraft completion, and save/reload replenish Y+4 once',
      () {
        // Tanking user owns #1 and #31 -> pick #60 is AI-controlled.
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        var career = GmCareer.fromSetupResult(setup, id: 'repl-ai');
        // Transfer a Year 2 pick beforehand via real trade provenance to confirm replenishment preserves existing owners.
        career = PlayerTradeService.buildCandidate(
          career,
          PlayerTradeProposal(
            careerId: career.id,
            seasonYear: career.currentYear,
            expectedTradeCount: career.tradeHistory.length,
            firstTeam: const TeamId('team-1'),
            secondTeam: const TeamId('team-3'),
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: TeamId('team-1'),
                expectedOwner: TeamId('team-1'),
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: TeamId('team-3'),
                expectedOwner: TeamId('team-3'),
              ),
            ],
          ),
        );

        const draft = DraftExecutionService();
        // Picks 1..59 must keep [2, 3, 4] (180 picks).
        final at59 = _draftThroughCount(career, 59, draft: draft);
        expect(at59.draftExecutionState.isInProgress, isTrue);
        expect(at59.draftExecutionState.completedSelectionsCount, 59);
        _assertHorizonInvariants(at59, expectedFutureYears: [2, 3, 4]);
        expect(
          at59.futureDraftPicks
              .byLogicalId('logicalPick:2:r1:team-1')!
              .currentOwnerTeamId,
          const TeamId('team-3'),
        );

        // Save/reload right before #60 preserves 180 picks + transferred owner.
        final reloaded59 = GmCareerCodec.decode(GmCareerCodec.encode(at59));
        _assertHorizonInvariants(reloaded59, expectedFutureYears: [2, 3, 4]);

        // 60th pick via AI selection (executeAiSelection) or autodraft (advanceUntilHumanOrComplete).
        final completedAi = draft.executeAiSelection(reloaded59);
        final completedAuto = draft.advanceUntilHumanOrComplete(reloaded59);
        expect(
          GmCareerCodec.encode(completedAuto),
          equals(GmCareerCodec.encode(completedAi)),
        );
        expect(completedAi.draftExecutionState.isCompleted, isTrue);
        _assertHorizonInvariants(
          completedAi,
          expectedFutureYears: [2, 3, 4, 5],
        );
        expect(
          completedAi.futureDraftPicks
              .byLogicalId('logicalPick:2:r1:team-1')!
              .currentOwnerTeamId,
          const TeamId('team-3'),
        );
        for (final y5Pick in completedAi.futureDraftPicks.forDraftYear(5)) {
          expect(y5Pick.currentOwnerTeamId, y5Pick.originalOwnerTeamId);
        }

        // Save/reload after completion keeps 240 picks and repeated access is no-op / rejected.
        final reloaded60 = GmCareerCodec.decode(
          GmCareerCodec.encode(completedAi),
        );
        _assertHorizonInvariants(reloaded60, expectedFutureYears: [2, 3, 4, 5]);
        expect(() => draft.executeAiSelection(reloaded60), throwsStateError);
        expect(
          () => draft.makeHumanSelection(
            career: reloaded60,
            prospectId: reloaded60.draftExecutionState
                .availableProspects(reloaded60.draftClass)
                .first
                .id,
          ),
          throwsStateError,
        );
        final noOpAdvance = draft.advanceUntilHumanOrComplete(reloaded60);
        expect(identical(noOpAdvance, reloaded60), isTrue);
      },
    );

    test(
      'human-controlled final pick (#60 contender) replenishes Y+4 once',
      () {
        // Contender user owns #30 and #60 -> final pick is human-owned.
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.contender,
            seed: 20261028,
          ),
        );
        final career = GmCareer.fromSetupResult(setup, id: 'repl-human');
        const draft = DraftExecutionService();
        final at59 = _draftThroughCount(career, 59, draft: draft);
        expect(
          at59.draftExecutionState.isHumanTurn(
            order: at59.draftOrder,
            userTeamId: at59.userFranchiseId,
          ),
          isTrue,
        );
        _assertHorizonInvariants(at59, expectedFutureYears: [2, 3, 4]);

        final finalProspect = at59.draftExecutionState
            .availableProspects(at59.draftClass)
            .first;
        final completed = draft.makeHumanSelection(
          career: at59,
          prospectId: finalProspect.id,
        );
        expect(completed.draftExecutionState.isCompleted, isTrue);
        _assertHorizonInvariants(completed, expectedFutureYears: [2, 3, 4, 5]);
      },
    );
  });

  group('ALPHA-02B-T02 ownership-preserving materialization & 3-season lifecycle', () {
    test(
      'transfers survive 3 draft cycles; slots follow original franchise standings; 0/3+ picks execute cleanly',
      () {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        var y1 = GmCareer.fromSetupResult(setup, id: 'lifecycle-3y');

        const teamA = TeamId('team-5'); // 0-82 worst -> #1 / #31
        const teamB = TeamId('team-1'); // 82-0 best (user) -> #30 / #60
        const teamC = TeamId('team-6'); // 0 R1 picks in Year 2
        const teamD = TeamId('team-7'); // multi-hop D -> E -> B in Year 3
        const teamE = TeamId('team-8');

        // Future-pick transactions with full Stepien-compliant trade receipts:
        // - Transferred Y2 R1: A -> B, C -> B (B ends up with 3 R1s: B, A, C; C ends up with 0 R1s)
        // - Transferred Y2 R2: B -> A
        // - Cross-season multi-hop Y3 R1: D -> B (Y1 futurePick), B -> E (Y2 futurePick), E -> B (Y3 pick)
        // - Transferred Y4 R2: A -> B
        y1 = PlayerTradeService.buildCandidate(
          y1,
          PlayerTradeProposal(
            careerId: y1.id,
            seasonYear: y1.currentYear,
            expectedTradeCount: y1.tradeHistory.length,
            firstTeam: teamB,
            secondTeam: teamA,
            futurePicksFromFirst: const [
              (
                draftYear: 2,
                round: 2,
                originalOwner: teamB,
                expectedOwner: teamB,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: teamA,
                expectedOwner: teamA,
              ),
              (
                draftYear: 4,
                round: 2,
                originalOwner: teamA,
                expectedOwner: teamA,
              ),
            ],
          ),
        );
        y1 = PlayerTradeService.buildCandidate(
          y1,
          PlayerTradeProposal(
            careerId: y1.id,
            seasonYear: y1.currentYear,
            expectedTradeCount: y1.tradeHistory.length,
            firstTeam: teamB,
            secondTeam: teamC,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: teamB,
                expectedOwner: teamB,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 2,
                round: 1,
                originalOwner: teamC,
                expectedOwner: teamC,
              ),
            ],
          ),
        );
        y1 = PlayerTradeService.buildCandidate(
          y1,
          PlayerTradeProposal(
            careerId: y1.id,
            seasonYear: y1.currentYear,
            expectedTradeCount: y1.tradeHistory.length,
            firstTeam: teamB,
            secondTeam: teamD,
            futurePicksFromFirst: const [
              (
                draftYear: 4,
                round: 2,
                originalOwner: teamB,
                expectedOwner: teamB,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 1,
                originalOwner: teamD,
                expectedOwner: teamD,
              ),
            ],
          ),
        );
        _assertHorizonInvariants(y1, expectedFutureYears: [2, 3, 4]);

        // Year 1 partial draft (30 picks) preserves [2, 3, 4] and transfers.
        y1 = _draftThroughCount(y1, 30);
        _assertHorizonInvariants(y1, expectedFutureYears: [2, 3, 4]);

        // Year 1 draft completion replenishes Year 5 once -> [2, 3, 4, 5].
        y1 = _draftThroughCount(y1, 60);
        _assertHorizonInvariants(y1, expectedFutureYears: [2, 3, 4, 5]);

        // Finish Year 1 offseason -> scheduled regular season -> Playoffs complete
        // with teamA 0-82 (worst) and teamB 82-0 (best).
        y1 = scheduledSeason(clearOffseason(_signCompletedDraftRookies(y1)));
        y1 = _completeSeasonWithExtremeStandings(
          y1,
          worstTeam: teamA,
          bestTeam: teamB,
        );
        final y1ArchivePrep = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: y1);
        final y1Digest = y1ArchivePrep.archiveDigest;

        // Year 2 opening: materialized Y2 order + [3, 4, 5] future inventory.
        var y2 = y1ArchivePrep.rolloverResult.nextCareer;
        expect(y2.currentYear, 2);
        _assertHorizonInvariants(y2, expectedFutureYears: [3, 4, 5]);
        expect(
          y2.draftOrder.pickAt(1).originalOwnerTeamId,
          teamA,
          reason: 'Slot #1 follows teamA 0-82 standings',
        );
        expect(
          y2.draftOrder.pickAt(1).currentOwnerTeamId,
          teamB,
          reason: 'teamB owns A Y2 R1 despite going 82-0',
        );
        expect(
          y2.draftOrder.pickAt(60).originalOwnerTeamId,
          teamB,
          reason: 'Slot #60 follows teamB 82-0 standings',
        );
        expect(
          y2.draftOrder.pickAt(60).currentOwnerTeamId,
          teamA,
          reason: 'teamA acquired teamB Y2 R2',
        );
        expect(
          y2.draftOrder.round1Picks
              .where((p) => p.currentOwnerTeamId == teamB)
              .length,
          3,
        );
        expect(
          y2.draftOrder.round1Picks
              .where((p) => p.currentOwnerTeamId == teamC)
              .length,
          0,
        );
        expect(
          y2.futureDraftPicks
              .byLogicalId('logicalPick:3:r1:${teamD.value}')!
              .currentOwnerTeamId,
          teamB,
        );
        expect(
          y2.futureDraftPicks
              .byLogicalId('logicalPick:4:r2:${teamA.value}')!
              .currentOwnerTeamId,
          teamB,
        );
        // Archive digest matches Year 1 archive untouched (zero futurePick duplication).
        expect(y1ArchivePrep.archiveJson.contains('logicalPick:'), isFalse);
        expect(y2.seasonHistory.single.archiveDigest, y1Digest);

        // Multi-hop Y3 R1 (D -> B in Y1 -> E in Y2 -> materialized pick E -> B in Y3):
        // First hop D -> B carried into Year 2; trade B -> E pre-draft in Year 2.
        y2 = PlayerTradeService.buildCandidate(
          y2,
          PlayerTradeProposal(
            careerId: y2.id,
            seasonYear: y2.currentYear,
            expectedTradeCount: y2.tradeHistory.length,
            firstTeam: teamB,
            secondTeam: teamE,
            futurePicksFromFirst: const [
              (
                draftYear: 3,
                round: 1,
                originalOwner: teamD,
                expectedOwner: teamB,
              ),
            ],
            futurePicksFromSecond: const [
              (
                draftYear: 3,
                round: 2,
                originalOwner: teamE,
                expectedOwner: teamE,
              ),
            ],
          ),
        );
        expect(
          y2.futureDraftPicks
              .byLogicalId('logicalPick:3:r1:${teamD.value}')!
              .currentOwnerTeamId,
          teamE,
        );

        // Year 2 partial draft: teamB (user) exercises pick #1 (originally teamA's).
        const draft = DraftExecutionService();
        y2 = draft.startDraft(y2);
        expect(
          y2.draftExecutionState.isHumanTurn(
            order: y2.draftOrder,
            userTeamId: teamB,
          ),
          isTrue,
        );
        final y2Pick1Prospect = y2.draftExecutionState
            .availableProspects(y2.draftClass)
            .first;
        y2 = draft.makeHumanSelection(
          career: y2,
          prospectId: y2Pick1Prospect.id,
        );
        expect(
          y2.draftExecutionState.selections.first.originalOwnerTeamId,
          teamA,
        );
        expect(y2.draftExecutionState.selections.first.selectingTeamId, teamB);
        expect(
          y2
              .draftExecutionState
              .draftRights[y2Pick1Prospect.id.value]!
              .owningTeamId,
          teamB,
        );
        _assertHorizonInvariants(y2, expectedFutureYears: [3, 4, 5]);

        // Complete Year 2 draft -> replenishes Year 6 -> [3, 4, 5, 6].
        y2 = _draftThroughCount(y2, 60);
        _assertHorizonInvariants(y2, expectedFutureYears: [3, 4, 5, 6]);
        expect(
          y2.draftExecutionState.selections.where(
            (s) => s.round == 1 && s.selectingTeamId == teamC,
          ),
          isEmpty,
        );
        expect(
          y2.draftExecutionState.selections
              .where((s) => s.round == 1 && s.selectingTeamId == teamB)
              .length,
          3,
        );

        // Finish Year 2 and roll over to Year 3.
        y2 = scheduledSeason(clearOffseason(_signCompletedDraftRookies(y2)));
        y2 = completeSeason(y2);
        final y3Prep = const SeasonRolloverService().prepareArchiveAndRollover(
          current: y2,
        );
        var y3 = y3Prep.rolloverResult.nextCareer;
        expect(y3.currentYear, 3);
        _assertHorizonInvariants(y3, expectedFutureYears: [4, 5, 6]);

        // Multi-hop Y3 R1 (D -> B -> E) materialized at D's slot owned by E;
        // then trade materialized pick E -> B in Year 3 pre-draft.
        final y3DBefore = y3.draftOrder.round1Picks.singleWhere(
          (p) => p.originalOwnerTeamId == teamD,
        );
        expect(y3DBefore.currentOwnerTeamId, teamE);
        y3 = PlayerTradeService.buildCandidate(
          y3,
          PlayerTradeProposal(
            careerId: y3.id,
            seasonYear: y3.currentYear,
            expectedTradeCount: y3.tradeHistory.length,
            firstTeam: teamB,
            secondTeam: teamE,
            picksFromSecond: [
              (
                draftYear: 3,
                overallPick: y3DBefore.overallPick,
                expectedOwner: teamE,
              ),
            ],
            futurePicksFromFirst: const [
              (
                draftYear: 5,
                round: 2,
                originalOwner: teamB,
                expectedOwner: teamB,
              ),
            ],
          ),
        );
        final y3D = y3.draftOrder.round1Picks.singleWhere(
          (p) => p.originalOwnerTeamId == teamD,
        );
        expect(y3D.currentOwnerTeamId, teamB);
        expect(
          y3.futureDraftPicks
              .byLogicalId('logicalPick:4:r2:${teamA.value}')!
              .currentOwnerTeamId,
          teamB,
        );

        // Year 3 draft completion replenishes Year 7 -> [4, 5, 6, 7].
        y3 = _draftThroughCount(y3, 60);
        _assertHorizonInvariants(y3, expectedFutureYears: [4, 5, 6, 7]);
        expect(y3.seasonHistory.first.archiveDigest, y1Digest);
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  });

  group('ALPHA-02B-T02 trade safety & negative tests', () {
    late GmCareer opening;
    late GmCareer completedDraft;
    late GmCareer scheduled;

    setUpAll(() {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.tanking,
          seed: 20261028,
        ),
      );
      opening = GmCareer.fromSetupResult(setup, id: 'neg-base');
      completedDraft = preFreeAgencyOffseason();
      scheduled = scheduledSeason(clearOffseason(completedDraft));
    });

    test(
      'existing player and materialized-pick trades work in v31 while futurePick receipts/proposals stay rejected',
      () {
        final partner = opening.league.teams.firstWhere(
          (t) => t.id != opening.userFranchiseId,
        );
        final userPick = opening.draftOrder
            .picksForTeam(opening.userFranchiseId)
            .first;
        final partnerPick = opening.draftOrder.picksForTeam(partner.id).first;
        final traded = PlayerTradeService.buildCandidate(
          opening,
          PlayerTradeProposal(
            careerId: opening.id,
            seasonYear: opening.currentYear,
            expectedTradeCount: opening.tradeHistory.length,
            firstTeam: opening.userFranchiseId,
            secondTeam: partner.id,
            picksFromFirst: [
              (
                draftYear: 1,
                overallPick: userPick.overallPick,
                expectedOwner: opening.userFranchiseId,
              ),
            ],
            picksFromSecond: [
              (
                draftYear: 1,
                overallPick: partnerPick.overallPick,
                expectedOwner: partner.id,
              ),
            ],
          ),
        );
        expect(traded.schemaVersion, 35);
        expect(
          traded.draftOrder.pickAt(userPick.overallPick).currentOwnerTeamId,
          partner.id,
        );
        expect(
          GmCareerCodec.decode(GmCareerCodec.encode(traded)).schemaVersion,
          35,
        );

        // Attempting to pass future year in DraftPickTradeAsset fails safely.
        expect(
          () => PlayerTradeService.buildCandidate(
            opening,
            PlayerTradeProposal(
              careerId: opening.id,
              seasonYear: opening.currentYear,
              expectedTradeCount: opening.tradeHistory.length,
              firstTeam: opening.userFranchiseId,
              secondTeam: partner.id,
              picksFromFirst: [
                (
                  draftYear: 2,
                  overallPick: 1,
                  expectedOwner: opening.userFranchiseId,
                ),
              ],
              picksFromSecond: [
                (
                  draftYear: 1,
                  overallPick: partnerPick.overallPick,
                  expectedOwner: partner.id,
                ),
              ],
            ),
          ),
          throwsA(
            isA<PlayerTradeRejected>().having(
              (e) => e.reason,
              'reason',
              PlayerTradeRejection.unavailableAsset,
            ),
          ),
        );

        // Trade deadline unchanged: Round 55 open, Round 56 closed.
        final r55 = completedRegularSeasonThrough(
          scheduled,
          completedRounds: 55,
        );
        expect(CareerTradeWindowPolicy.evaluate(r55).isOpen, isTrue);
        final r56 = const RegularSeasonRoundService().simulateNextRound(
          r55,
          expectedRoundNumber: 56,
        );
        expect(
          CareerTradeWindowPolicy.evaluate(r56).reason,
          TradeWindowClosureReason.deadlinePassed,
        );
      },
    );

    test(
      'rejects malformed/missing v31 inventory, wrong horizon years, duplicate replenishment, invalid materialization, and futurePick receipts',
      () {
        final v31Map =
            jsonDecode(GmCareerCodec.encode(opening)) as Map<String, dynamic>;
        final picks = List<Map<String, dynamic>>.from(
          (v31Map['futureDraftPicks'] as List<dynamic>)
              .cast<Map<String, dynamic>>(),
        );

        // 1. Missing futureDraftPicks key in v31 JSON.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)..remove('futureDraftPicks'),
            ),
          ),
          throwsFormatException,
        );

        // 2. Null futureDraftPicks value in v31 JSON.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)..['futureDraftPicks'] = null,
            ),
          ),
          throwsFormatException,
        );

        // 3. Incorrect future years with exact total count (180 across [2, 3, 5]).
        final wrongYears180 = FutureDraftPickInventory(
          picks: [
            for (final p in opening.futureDraftPicks.picks)
              if (p.draftYear == 4)
                FutureDraftPick(
                  draftYear: 5,
                  round: p.round,
                  originalOwnerTeamId: p.originalOwnerTeamId,
                  currentOwnerTeamId: p.currentOwnerTeamId,
                )
              else
                p,
          ],
        );
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = wrongYears180.toJsonList(),
            ),
          ),
          throwsFormatException,
        );

        // 4. Missing original-franchise / round combination (missing 1 team).
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = picks.sublist(1),
            ),
          ),
          throwsFormatException,
        );

        // 5. Duplicate logical identity.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [...picks, picks.first],
            ),
          ),
          throwsFormatException,
        );

        // 6 & 7. Unknown original and current owners.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [
                  Map<String, dynamic>.of(picks.first)
                    ..['originalOwnerTeamId'] = 'team-999',
                  ...picks.skip(1),
                ],
            ),
          ),
          throwsFormatException,
        );
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [
                  Map<String, dynamic>.of(picks.first)
                    ..['currentOwnerTeamId'] = 'team-999',
                  ...picks.skip(1),
                ],
            ),
          ),
          throwsFormatException,
        );

        // 8. Unsupported round.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [
                  Map<String, dynamic>.of(picks.first)..['round'] = 3,
                  ...picks.skip(1),
                ],
            ),
          ),
          throwsFormatException,
        );

        // 9. Invalid draft year (draftYear: 0, draftYear <= currentYear).
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [
                  Map<String, dynamic>.of(picks.first)..['draftYear'] = 1,
                  ...picks.skip(1),
                ],
            ),
          ),
          throwsFormatException,
        );
        expect(
          () => FutureDraftPick(
            draftYear: 0,
            round: 1,
            originalOwnerTeamId: const TeamId('team-1'),
            currentOwnerTeamId: const TeamId('team-1'),
          ),
          throwsFormatException,
        );

        // 10. Speculative overallPick / pickInRound field rejected.
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['futureDraftPicks'] = [
                  Map<String, dynamic>.of(picks.first)..['overallPick'] = 1,
                  ...picks.skip(1),
                ],
            ),
          ),
          throwsFormatException,
        );

        // 11. Duplicate replenishment attempts rejected.
        expect(
          () => completedDraft.futureDraftPicks.replenishDraftYear(
            draftYear: 5,
            currentYear: 1,
            teamIds: completedDraft.league.teams.map((t) => t.id),
          ),
          throwsFormatException,
        );
        expect(
          () => opening.futureDraftPicks.replenishDraftYear(
            draftYear: 4,
            currentYear: 1,
            teamIds: opening.league.teams.map((t) => t.id),
          ),
          throwsFormatException,
        );

        // 12 & 13. Missing materialization assets and wrong draft-year assets.
        expect(
          () => opening.futureDraftPicks.materializeYear(
            targetYear: 2,
            slotTemplateOrder: opening.draftOrder,
            validTeamIds: opening.league.teams.map((t) => t.id),
          ),
          throwsFormatException,
        );
        expect(
          () => completedDraft.futureDraftPicks.materializeYear(
            targetYear: 3,
            slotTemplateOrder: completedDraft.draftOrder,
            validTeamIds: completedDraft.league.teams.map((t) => t.id),
          ),
          throwsFormatException,
        );

        // 14. Repeated rollover request rejected.
        final playoffs = completeSeason(scheduled);
        final rolled = const SeasonRolloverService().rollover(
          current: playoffs,
          archiveRecord:
              SeasonArchiveCodec.encodeWithDigest(
                SeasonArchive.fromCareer(playoffs),
              ).let(
                (e) => SeasonArchive.fromCareer(
                  playoffs,
                ).toHistoryRecord(e.digest),
              ),
        );
        expect(
          () => const SeasonRolloverService().prepareArchiveAndRollover(
            current: rolled,
          ),
          throwsStateError,
        );

        // 15. Future-pick trade receipt whose ownership disagrees with inventory fails closed.
        final futurePickReceipt = TradeRecord(
          seasonYear: 1,
          sequence: 1,
          phase: CareerPhase.openingOffseason,
          firstTeam: const TeamId('team-1'),
          secondTeam: const TeamId('team-2'),
          assets: const [
            TradeAssetTransfer.futurePick(
              draftYear: 2,
              round: 1,
              originalOwner: TeamId('team-1'),
              from: TeamId('team-1'),
              to: TeamId('team-2'),
            ),
            TradeAssetTransfer.futurePick(
              draftYear: 2,
              round: 2,
              originalOwner: TeamId('team-2'),
              from: TeamId('team-2'),
              to: TeamId('team-1'),
            ),
          ],
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
        );
        expect(
          () => GmCareerCodec.decode(
            jsonEncode(
              Map<String, dynamic>.of(v31Map)
                ..['tradeHistory'] = [futurePickReceipt.toJson()],
            ),
          ),
          throwsFormatException,
        );
      },
    );
  });
}

extension<T> on T {
  R let<R>(R Function(T value) block) => block(this);
}
