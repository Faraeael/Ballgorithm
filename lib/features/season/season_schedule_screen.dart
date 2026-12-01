import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';
import '../game/game_center_adapters.dart';
import '../game/game_center_view.dart';

class SeasonScheduleScreen extends StatelessWidget {
  const SeasonScheduleScreen({
    super.key,
    required this.league,
    required this.schedule,
    required this.currentRoundNumber,
    required this.userFranchiseId,
  });

  final League league;
  final SeasonSchedule schedule;
  final int currentRoundNumber;
  final TeamId userFranchiseId;

  String _teamAbbr(TeamId id) {
    for (final t in league.teams) {
      if (t.id == id) return t.abbreviation;
    }
    return id.value;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Season Schedule & Results')),
      body: ListView.builder(
        padding: const EdgeInsets.all(12.0),
        itemCount: schedule.rounds.length,
        itemBuilder: (context, index) {
          final round = schedule.rounds[index];
          final isCurrent = round.roundNumber == currentRoundNumber;
          final isCompleted = round.isCompleted;

          return Card(
            key: ValueKey('round-card-${round.roundNumber}'),
            margin: const EdgeInsets.only(bottom: 12.0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: isCurrent
                  ? BorderSide(color: theme.colorScheme.primary, width: 2)
                  : BorderSide.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Round ${round.roundNumber}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (isCompleted)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'COMPLETED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade800,
                            ),
                          ),
                        )
                      else if (isCurrent)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'CURRENT',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 6),
                  for (final fixture in round.fixtures) ...[
                    _buildFixtureRow(context, theme, fixture),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFixtureRow(
    BuildContext context,
    ThemeData theme,
    SeasonFixture fixture,
  ) {
    final homeAbbr = _teamAbbr(fixture.homeTeamId);
    final awayAbbr = _teamAbbr(fixture.awayTeamId);
    final isUserGame =
        fixture.homeTeamId == userFranchiseId ||
        fixture.awayTeamId == userFranchiseId;

    final summary = fixture.summary;

    return InkWell(
      onTap: summary == null ? null : () => _showBoxScore(context, fixture),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          children: [
            if (isUserGame) ...[
              Container(
                width: 4,
                height: 24,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
            ] else
              const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$awayAbbr @ $homeAbbr',
                style: TextStyle(
                  fontWeight: isUserGame ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            if (summary != null) ...[
              Text(
                '${summary.awayScore} - ${summary.homeScore}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 16),
            ] else
              Text(
                'Upcoming',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showBoxScore(BuildContext context, SeasonFixture fixture) {
    final data = GameCenterAdapters.seasonFixture(
      fixture: fixture,
      home: league.teams.firstWhere((team) => team.id == fixture.homeTeamId),
      away: league.teams.firstWhere((team) => team.id == fixture.awayTeamId),
    );
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text('Round ${fixture.roundNumber} Result')),
          body: GameCenterView(data: data),
        ),
      ),
    );
  }
}
