import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';
import '../game/game_center_adapters.dart';
import '../game/game_center_view.dart';

class RegularSeasonResultsScreen extends StatelessWidget {
  const RegularSeasonResultsScreen({super.key, required this.career});
  final GmCareer career;

  @override
  Widget build(BuildContext context) {
    final state = career.regularSeasonState!;
    final schedule = state.schedule!;
    final fixturesPerRound = schedule.rounds.first.fixtures.length;
    final teams = {
      for (final team in state.openingTeams) team.teamId.value: team.name,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('League Results')),
      body: ListView.builder(
        itemCount: schedule.totalFixtures,
        itemBuilder: (context, i) {
          final f = schedule
              .rounds[i ~/ fixturesPerRound]
              .fixtures[i % fixturesPerRound];
          final result = state.gameResults[f.id];
          return ListTile(
            title: Text(
              '${teams[f.homeTeamId.value]} vs ${teams[f.awayTeamId.value]}',
            ),
            subtitle: Text('Round ${f.roundNumber}'),
            trailing: Text(
              result == null
                  ? 'Scheduled'
                  : 'Final ${result.summary.homeScore}–${result.summary.awayScore}',
            ),
            onTap: result == null
                ? null
                : () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RegularSeasonBoxScoreScreen(
                        career: career,
                        fixtureId: f.id,
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class RegularSeasonBoxScoreScreen extends StatelessWidget {
  const RegularSeasonBoxScoreScreen({
    super.key,
    required this.career,
    required this.fixtureId,
  });
  final GmCareer career;
  final String fixtureId;

  @override
  Widget build(BuildContext context) {
    final state = career.regularSeasonState!;
    final result = state.gameResults[fixtureId]!;
    final fixture = state.schedule!.rounds
        .expand((round) => round.fixtures)
        .firstWhere((entry) => entry.id == fixtureId);
    final data = GameCenterAdapters.careerResult(
      result: result,
      openingTeams: state.openingTeams,
      gameInputSnapshots: state.gameInputSnapshots,
      contextLabel:
          'REGULAR SEASON · ROUND ${fixture.roundNumber} · ${state.seasonYear}',
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Box Score')),
      body: GameCenterView(data: data),
    );
  }
}

class RegularSeasonStandingsScreen extends StatelessWidget {
  const RegularSeasonStandingsScreen({super.key, required this.career});
  final GmCareer career;

  @override
  Widget build(BuildContext context) {
    final state = career.regularSeasonState!;
    final teams = {
      for (final team in state.openingTeams) team.teamId.value: team.name,
    };
    final table = state.standings.ranked;
    return Scaffold(
      appBar: AppBar(title: const Text('Standings')),
      body: ListView.builder(
        itemCount: table.length,
        itemBuilder: (context, i) {
          final row = table[i];
          return ListTile(
            leading: Text('${i + 1}'),
            title: Text(teams[row.teamId.value] ?? row.teamId.value),
            subtitle: Text(
              'GP ${row.gamesPlayed} • ${row.wins}-${row.losses} • PF ${row.pointsFor} • PA ${row.pointsAgainst} • Diff ${row.pointDifferential}',
            ),
            trailing: Text(
              '${(row.winPercentage * 100).toStringAsFixed(1)}%\n${row.streak}',
            ),
          );
        },
      ),
    );
  }
}
