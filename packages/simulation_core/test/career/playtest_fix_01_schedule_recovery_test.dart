import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

void _assertAllScheduleInvariants(
  RegularSeasonSchedule schedule,
  List<RegularSeasonTeamIdentity> teams,
) {
  expect(schedule.rounds.length, 82);
  var totalFixtures = 0;
  final gamesPlayed = <String, int>{};
  final homeGames = <String, int>{};
  final awayGames = <String, int>{};
  final pairCounts = <String, int>{};
  final pairHomeCounts = <String, int>{};
  Set<String>? previousPairs;

  for (var r = 0; r < schedule.rounds.length; r++) {
    final round = schedule.rounds[r];
    expect(round.roundNumber, r + 1);
    expect(round.fixtures.length, 15);
    final seenTeams = <String>{};
    final currentPairs = <String>{};
    for (var f = 0; f < round.fixtures.length; f++) {
      final fixture = round.fixtures[f];
      totalFixtures++;
      final home = fixture.homeTeamId.value;
      final away = fixture.awayTeamId.value;
      expect(home, isNot(away), reason: 'Self-matchup in round ${r + 1}');
      expect(seenTeams.add(home), isTrue, reason: 'Duplicate team $home');
      expect(seenTeams.add(away), isTrue, reason: 'Duplicate team $away');
      gamesPlayed[home] = (gamesPlayed[home] ?? 0) + 1;
      gamesPlayed[away] = (gamesPlayed[away] ?? 0) + 1;
      homeGames[home] = (homeGames[home] ?? 0) + 1;
      awayGames[away] = (awayGames[away] ?? 0) + 1;

      final pairKey = home.compareTo(away) < 0 ? '$home|$away' : '$away|$home';
      expect(
        previousPairs?.contains(pairKey) ?? false,
        isFalse,
        reason: 'Consecutive rematch $pairKey in round ${r + 1}',
      );
      currentPairs.add(pairKey);
      pairCounts[pairKey] = (pairCounts[pairKey] ?? 0) + 1;
      pairHomeCounts['$home>$away'] = (pairHomeCounts['$home>$away'] ?? 0) + 1;
    }
    expect(seenTeams.length, 30);
    previousPairs = currentPairs;
  }

  expect(totalFixtures, 1230);
  expect(gamesPlayed.length, 30);
  for (final team in teams) {
    final id = team.teamId.value;
    expect(gamesPlayed[id], 82);
    expect(homeGames[id], 41);
    expect(awayGames[id], 41);

    var fourGameOpponents = 0;
    var twoGameOpponents = 0;
    for (final other in teams) {
      final oid = other.teamId.value;
      if (oid == id) continue;
      final pairKey = id.compareTo(oid) < 0 ? '$id|$oid' : '$oid|$id';
      final count = pairCounts[pairKey] ?? 0;
      if (count == 4) {
        fourGameOpponents++;
        expect(pairHomeCounts['$id>$oid'], 2);
        expect(pairHomeCounts['$oid>$id'], 2);
      } else if (count == 2) {
        twoGameOpponents++;
        expect(pairHomeCounts['$id>$oid'], 1);
        expect(pairHomeCounts['$oid>$id'], 1);
      } else {
        fail('Unexpected opponent count $count for $pairKey');
      }
    }
    expect(fourGameOpponents, 12);
    expect(twoGameOpponents, 17);
  }
}

void main() {
  final openingTeams = List<RegularSeasonTeamIdentity>.generate(
    30,
    (index) => RegularSeasonTeamIdentity(
      teamId: TeamId('team-${index + 1}'),
      name: 'Franchise ${index + 1}',
      abbreviation: 'F${(index + 1).toString().padLeft(2, '0')}',
    ),
  );

  group('PLAYTEST-FIX-01: RegularSeasonScheduleGenerator robustness', () {
    test(
      'reproduced failing seeds succeed deterministically and canonically',
      () {
        const failingSeeds = [
          4,
          5,
          15,
          23,
          39,
          41,
          52,
          60,
          67,
          72,
          83,
          85,
          92,
          97,
          99,
        ];
        const generator = RegularSeasonScheduleGenerator();
        for (final seed in failingSeeds) {
          for (final year in const [1, 2, 3]) {
            final first = generator.generate(
              seasonId: 'season-$year',
              seasonYear: year,
              scheduleSeed: seed,
              openingTeams: openingTeams,
            );
            final second = generator.generate(
              seasonId: 'season-$year',
              seasonYear: year,
              scheduleSeed: seed,
              openingTeams: openingTeams,
            );
            expect(first.canonicalJson, second.canonicalJson);
            _assertAllScheduleInvariants(first, openingTeams);
            RegularSeasonScheduleGenerator.validateCanonical(
              schedule: first,
              openingTeams: openingTeams,
            );
          }
        }
      },
    );

    test(
      '1,008-seed deterministic stress sweep passes with zero violations',
      () {
        const historicalSeeds = [
          20261028,
          1604126146,
          987654321,
          314159265,
          271828182,
          8675309,
          135792468,
          246813579,
        ];
        final seeds = <int>[
          for (var seed = 1; seed <= 1000; seed++) seed,
          ...historicalSeeds,
        ];
        const generator = RegularSeasonScheduleGenerator();
        final elapsedMicros = <int>[];
        var succeeded = 0;
        var failed = 0;

        for (final seed in seeds) {
          final sw = Stopwatch()..start();
          try {
            final schedule = generator.generate(
              seasonId: 'season-1',
              seasonYear: 1,
              scheduleSeed: seed,
              openingTeams: openingTeams,
            );
            sw.stop();
            elapsedMicros.add(sw.elapsedMicroseconds);
            _assertAllScheduleInvariants(schedule, openingTeams);
            succeeded++;
          } catch (_) {
            sw.stop();
            failed++;
            rethrow;
          }
        }

        elapsedMicros.sort();
        final medianMs = elapsedMicros[elapsedMicros.length ~/ 2] / 1000.0;
        final p95Ms =
            elapsedMicros[(elapsedMicros.length * 95) ~/ 100] / 1000.0;
        final maxMs = elapsedMicros.last / 1000.0;
        // ignore: avoid_print
        print(
          'STRESS_SWEEP attempted=${seeds.length} succeeded=$succeeded '
          'failed=$failed medianMs=${medianMs.toStringAsFixed(3)} '
          'p95Ms=${p95Ms.toStringAsFixed(3)} maxMs=${maxMs.toStringAsFixed(3)}',
        );
        expect(succeeded, seeds.length);
        expect(failed, 0);
      },
    );

    test(
      'existing post-entry career with previously failing seed recovers without data loss',
      () {
        final cleared = clearOffseason(
          preFreeAgencyOffseason(
            seed: 4,
            situation: FranchiseSituation.tanking,
          ),
        );
        // Simulate an already-saved career stuck at regularSeason with schedule: null
        // and a previously-failing scheduleSeed (seed = 4).
        final stuck = const RegularSeasonEntryService().start(cleared);
        final encodedStuck = GmCareerCodec.encode(stuck);
        final reloaded = GmCareerCodec.decode(encodedStuck);
        expect(reloaded.phase, CareerPhase.regularSeason);
        expect(reloaded.regularSeasonState?.schedule, isNull);
        expect(reloaded.regularSeasonState?.scheduleSeed, 4);

        final scheduled = const RegularSeasonScheduleService().generate(
          reloaded,
        );
        expect(scheduled.regularSeasonState?.schedule, isNotNull);
        expect(scheduled.league.teams.length, reloaded.league.teams.length);
        expect(scheduled.finances.toJson(), reloaded.finances.toJson());
        expect(
          scheduled.unsignedDraftRights.length,
          reloaded.unsignedDraftRights.length,
        );
        expect(scheduled.userRotation.toJson(), reloaded.userRotation.toJson());

        final afterR1 = const RegularSeasonRoundService().simulateNextRound(
          scheduled,
          expectedRoundNumber: 1,
        );
        final reloadedAfterR1 = GmCareerCodec.decode(
          GmCareerCodec.encode(afterR1),
        );
        expect(reloadedAfterR1.regularSeasonState!.gameResults.length, 15);

        final afterR2 = const RegularSeasonRoundService().simulateNextRound(
          reloadedAfterR1,
          expectedRoundNumber: 2,
        );
        expect(afterR2.regularSeasonState!.gameResults.length, 30);
      },
    );
  });
}
