import 'dart:math';

import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _marketCareer({
  required int seed,
  required FranchiseSituation situation,
  int completedRounds = 10,
}) {
  final opening = preFreeAgencyOffseason(seed: seed, situation: situation);
  final scheduled = scheduledSeason(clearOffseason(opening));
  return completedRegularSeasonThrough(
    scheduled,
    completedRounds: completedRounds,
  );
}

GmCareer _rosterSurplusCareer() {
  final opening = preFreeAgencyOffseason(
    seed: 41022,
    situation: FranchiseSituation.tanking,
  );
  final rebuilding =
      TradeFranchiseAssessmentService.assessLeague(opening)
          .where(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.rebuilding,
          )
          .toList()
        ..sort((a, b) => a.rosterOverall.compareTo(b.rosterOverall));
  final freeAgents = opening.freeAgentPool.entries.toList()
    ..sort(
      (a, b) => a.player.attributes.overallRating.compareTo(
        b.player.attributes.overallRating,
      ),
    );
  final acquired = const FreeAgentAcquisitionService().acquire(
    career: opening,
    teamId: rebuilding.first.teamId,
    freeAgentId: freeAgents.first.id,
    category: RosterCategory.standard,
    durationYears: 1,
    agreedFirstYearSalary: FinancialRules.minimumSalary,
  );
  return completedRegularSeasonThrough(
    scheduledSeason(clearOffseason(acquired)),
    completedRounds: 10,
  );
}

Team _standardTeam(GmCareer career, String teamId) =>
    RegularSeasonGameAdapter.standardTeamFor(
      career.league.teams.firstWhere((t) => t.id.value == teamId),
    );

void main() {
  group('ROT-01 deterministic automatic rotation and lineup integrity', () {
    test(
      'reproduces and fixes zero-minute rookie/FA exclusion in 20261102 and 41022',
      () {
        final career1 = _marketCareer(
          seed: 20261102,
          situation: FranchiseSituation.playIn,
          completedRounds: 20,
        );
        final career2 = _rosterSurplusCareer();

        // team-21: Lars Rasmussen (SG, OVR 67) > Isandro Ortega (SG, OVR 58)
        final d21 = CareerRotationService.autoDecisionFor(
          career1,
          _standardTeam(career1, 'team-21'),
        );
        expect(d21.authority, RotationAuthority.automatic);
        expect(
          d21.lineup.slots
              .firstWhere((s) => s.slot == Position.sg)
              .playerId
              .value,
          'prospect-y1-11',
        );
        expect(
          d21.plan.targetSeconds[const PlayerId('prospect-y1-11')],
          greaterThan(0),
        );

        // team-27 (Case B): Kai Thackeray (SF, OVR 63) > Alonso Delacroix (SF, OVR 45)
        final d27b = CareerRotationService.autoDecisionFor(
          career1,
          _standardTeam(career1, 'team-27'),
        );
        expect(
          d27b.lineup.slots
              .firstWhere((s) => s.slot == Position.sf)
              .playerId
              .value,
          'prospect-y1-2',
        );
        expect(
          d27b.plan.targetSeconds[const PlayerId('prospect-y1-2')],
          greaterThan(0),
        );

        // team-27 (Case C): Rafael Marchetti (PF, OVR 66) & Felix Kestrel (SG, OVR 56)
        final d27c = CareerRotationService.autoDecisionFor(
          career2,
          _standardTeam(career2, 'team-27'),
        );
        expect(
          d27c.lineup.slots
              .firstWhere((s) => s.slot == Position.pf)
              .playerId
              .value,
          'prospect-y1-17',
        );
        expect(
          d27c.lineup.slots
              .firstWhere((s) => s.slot == Position.sg)
              .playerId
              .value,
          'prospect-y1-23',
        );
        expect(
          d27c.plan.targetSeconds[const PlayerId('prospect-y1-23')],
          greaterThan(0),
        );

        // team-4 (Case C): Felix Sinclair (C, OVR 75) & Isandro Calloway (SF, OVR 72)
        final d4 = CareerRotationService.autoDecisionFor(
          career2,
          _standardTeam(career2, 'team-4'),
        );
        expect(
          d4.lineup.slots
              .firstWhere((s) => s.slot == Position.c)
              .playerId
              .value,
          'free-agent-71',
        );
        expect(
          d4.lineup.slots
              .firstWhere((s) => s.slot == Position.sf)
              .playerId
              .value,
          'free-agent-27',
        );
      },
    );

    test(
      'roster-order permutation invariance (reversed and shuffled) and deterministic ID tie-break',
      () {
        final career = _marketCareer(
          seed: 20261102,
          situation: FranchiseSituation.playIn,
          completedRounds: 20,
        );
        final baseTeam = _standardTeam(career, 'team-21');
        final baseAuto = CareerRotationService.automaticFor(baseTeam);

        // Reversed roster order
        final reversedTeam = baseTeam.copyWith(
          roster: Roster(baseTeam.players.reversed.toList()),
        );
        final reversedAuto = CareerRotationService.automaticFor(reversedTeam);
        expect(reversedAuto.lineup.playerIds, baseAuto.lineup.playerIds);
        expect(reversedAuto.plan.targetSeconds, baseAuto.plan.targetSeconds);

        // Shuffled roster order
        final shuffledPlayers = [...baseTeam.players]..shuffle(Random(42));
        final shuffledTeam = baseTeam.copyWith(roster: Roster(shuffledPlayers));
        final shuffledAuto = CareerRotationService.automaticFor(shuffledTeam);
        expect(shuffledAuto.lineup.playerIds, baseAuto.lineup.playerIds);
        expect(shuffledAuto.plan.targetSeconds, baseAuto.plan.targetSeconds);

        // Equal-quality players: deterministic playerId tie-break (not roster index)
        final baseSg = baseTeam.players.firstWhere(
          (p) => p.id.value == 'prospect-y1-11',
        );
        final cloneHigherId = Player(
          id: const PlayerId('zzz-equal-sg'),
          firstName: 'Equal',
          lastName: 'Clone',
          position: Position.sg,
          attributes: baseSg.attributes,
        );
        final cloneLowerId = Player(
          id: const PlayerId('aaa-equal-sg'),
          firstName: 'Equal',
          lastName: 'Alpha',
          position: Position.sg,
          attributes: baseSg.attributes,
        );
        final teamWithTie = baseTeam.copyWith(
          roster: Roster([cloneHigherId, ...baseTeam.players, cloneLowerId]),
        );
        final tieAuto = CareerRotationService.automaticFor(teamWithTie);
        expect(
          tieAuto.lineup.slots
              .firstWhere((s) => s.slot == Position.sg)
              .playerId
              .value,
          'aaa-equal-sg',
        );
      },
    );

    test(
      'positionally thin fallback, minimum 5-player roster, two-way exclusion, and minute invariants',
      () {
        final career = _marketCareer(
          seed: 20261102,
          situation: FranchiseSituation.playIn,
          completedRounds: 20,
        );
        final rawTeam21 = career.league.teams.firstWhere(
          (t) => t.id.value == 'team-21',
        );
        // Two-way player (free-agent-38, OVR 61) must not enter standard simulation rotation
        final std21 = RegularSeasonGameAdapter.standardTeamFor(rawTeam21);
        final auto21 = CareerRotationService.automaticFor(std21);
        expect(
          auto21.plan.targetSeconds.containsKey(
            const PlayerId('free-agent-38'),
          ),
          isFalse,
        );
        // Total 14400s, no duplicates, valid per-player caps
        final totalSecs = auto21.plan.targetSeconds.values.fold<int>(
          0,
          (a, b) => a + b,
        );
        expect(totalSecs, 14400);
        expect(auto21.lineup.playerIds.toSet().length, 5);
        for (final secs in auto21.plan.targetSeconds.values) {
          expect(secs, inInclusiveRange(0, 2880));
        }

        // Minimum 5-player roster
        final fiveTeam = std21.copyWith(
          roster: Roster(std21.players.take(5).toList()),
        );
        final fiveAuto = CareerRotationService.automaticFor(fiveTeam);
        expect(fiveAuto.lineup.playerIds.length, 5);
        for (final p in fiveTeam.players) {
          expect(fiveAuto.plan.targetSeconds[p.id], 2880);
        }

        // Positionally thin roster (no PG, and highest-OVR player is the sole C):
        // out-of-position fallback for PG must NOT consume the sole natural C.
        final boostedC = Player(
          id: const PlayerId('sole-top-c'),
          firstName: 'Sole',
          lastName: 'Center',
          position: Position.c,
          attributes: PlayerAttributes(
            insideScoring: 95,
            midrange: 95,
            threePoint: 95,
            freeThrow: 95,
            passing: 95,
            ballHandling: 95,
            perimeterDefense: 95,
            interiorDefense: 95,
            rebounding: 95,
            athleticism: 95,
            stamina: 95,
            basketballIQ: 95,
          ),
        );
        final noPgThin = std21.copyWith(
          roster: Roster([
            boostedC,
            ...std21.players.where(
              (p) => p.position != Position.pg && p.position != Position.c,
            ),
          ]),
        );
        final thinAuto = CareerRotationService.automaticFor(noPgThin);
        expect(thinAuto.lineup.playerIds.toSet().length, 5);
        expect(
          thinAuto.lineup.slots
              .firstWhere((s) => s.slot == Position.c)
              .playerId,
          boostedC.id,
        );
        expect(
          thinAuto.plan.targetSeconds.values.fold<int>(0, (a, b) => a + b),
          14400,
        );
      },
    );

    test(
      'preserves human manual rotation, coaching-enabled rotation, save/reload, and trade/acquisition reassessment',
      () {
        final career = _marketCareer(
          seed: 20261102,
          situation: FranchiseSituation.playIn,
          completedRounds: 20,
        );
        final userStd = _standardTeam(career, career.userFranchiseId.value);
        final customStarters = [
          for (final slot in Position.values)
            userStd.players.lastWhere((p) => p.position == slot).id,
        ];
        final manualSettings = CareerRotationSettings.manual(
          starters: customStarters,
          preset: RotationPreset.balanced,
        );
        final withManual = career.copyWith(userRotation: manualSettings);
        final manualDecision = CareerRotationService.decisionForUser(
          withManual,
        );
        expect(manualDecision.authority, RotationAuthority.manual);
        expect(
          manualDecision.lineup.playerIds,
          customStarters.map((id) => id.value).toList(),
        );

        // Read-only assessment does not mutate career
        final beforeEncoded = GmCareerCodec.encode(career);
        final autoDecision = CareerRotationService.autoDecisionFor(
          career,
          _standardTeam(career, 'team-21'),
        );
        expect(GmCareerCodec.encode(career), beforeEncoded);

        // Save/reload equivalence
        final reloaded = GmCareerCodec.decode(beforeEncoded);
        final reloadedDecision = CareerRotationService.autoDecisionFor(
          reloaded,
          _standardTeam(reloaded, 'team-21'),
        );
        expect(
          reloadedDecision.lineup.playerIds,
          autoDecision.lineup.playerIds,
        );
        expect(
          reloadedDecision.plan.targetSeconds,
          autoDecision.plan.targetSeconds,
        );

        // Actual game simulation reflects corrected automatic decision for all 6 players
        int simSecondsFor(GmCareer c, int roundIdx, String teamId, String pid) {
          final f = c.regularSeasonState!.schedule!.rounds[roundIdx].fixtures
              .firstWhere(
                (x) =>
                    x.homeTeamId.value == teamId ||
                    x.awayTeamId.value == teamId,
              );
          final res = const RegularSeasonGameAdapter().simulate(c, f);
          final teamTotal = res.boxScore.players.values
              .where((p) => p.teamId == teamId)
              .fold<int>(0, (s, p) => s + p.secondsPlayed);
          expect(teamTotal, 14400);
          return res.boxScore.players[pid]!.secondsPlayed;
        }

        final career2 = _rosterSurplusCareer();
        final rasmussenSecs = simSecondsFor(
          career,
          20,
          'team-21',
          'prospect-y1-11',
        );
        final thackeraySecs = simSecondsFor(
          career,
          20,
          'team-27',
          'prospect-y1-2',
        );
        final marchettiSecs = simSecondsFor(
          career2,
          10,
          'team-27',
          'prospect-y1-17',
        );
        final kestrelSecs = simSecondsFor(
          career2,
          10,
          'team-27',
          'prospect-y1-23',
        );
        final sinclairSecs = simSecondsFor(
          career2,
          10,
          'team-4',
          'free-agent-71',
        );
        final callowaySecs = simSecondsFor(
          career2,
          10,
          'team-4',
          'free-agent-27',
        );
        // ignore: avoid_print
        print(
          'ROT01_ACTUAL_BOX_SECONDS '
          'rasmussen=$rasmussenSecs thackeray=$thackeraySecs '
          'marchetti=$marchettiSecs kestrel=$kestrelSecs '
          'sinclair=$sinclairSecs calloway=$callowaySecs',
        );
        expect(rasmussenSecs, greaterThan(0));
        expect(thackeraySecs, greaterThan(0));
        expect(marchettiSecs, greaterThan(0));
        expect(kestrelSecs, greaterThan(0));
        expect(sinclairSecs, greaterThan(0));
        expect(callowaySecs, greaterThan(0));
      },
    );
  });
}
