import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import '../game/game_center_adapters.dart';
import '../game/game_center_view.dart';
import 'widgets/hardwood_components.dart';

enum _ArchiveStage { regularSeason, playIn, playoffs }

class ArchivedSeasonGameResultsScreen extends StatefulWidget {
  const ArchivedSeasonGameResultsScreen({super.key, required this.archive});

  final SeasonArchive archive;

  @override
  State<ArchivedSeasonGameResultsScreen> createState() =>
      _ArchivedSeasonGameResultsScreenState();
}

class _ArchivedSeasonGameResultsScreenState
    extends State<ArchivedSeasonGameResultsScreen> {
  _ArchiveStage _stage = _ArchiveStage.regularSeason;

  @override
  Widget build(BuildContext context) {
    final archive = widget.archive;
    final t = context.tokens;
    final teams = {
      for (final team in archive.regularSeasonState.openingTeams)
        team.teamId.value: team.name,
    };
    final playoffResults = archive.playoffState.gameResults.values.toList()
      ..sort((a, b) {
        final first = archive.playoffState.gameIdentities[a.fixtureId]!;
        final second = archive.playoffState.gameIdentities[b.fixtureId]!;
        final bySeries = first.seriesIndex.compareTo(second.seriesIndex);
        return bySeries != 0
            ? bySeries
            : first.gameNumber.compareTo(second.gameNumber);
      });

    return Scaffold(
      appBar: AppBar(title: Text('Season ${archive.seasonYear} Results')),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(t.space200),
            child: Row(
              children: [
                _stageButton(
                  context,
                  label: 'REGULAR',
                  count: archive.regularSeasonState.completedGames,
                  stage: _ArchiveStage.regularSeason,
                ),
                _stageButton(
                  context,
                  label: 'PLAY-IN',
                  count: archive.playInState.gameResults.length,
                  stage: _ArchiveStage.playIn,
                ),
                _stageButton(
                  context,
                  label: 'PLAYOFFS',
                  count: playoffResults.length,
                  stage: _ArchiveStage.playoffs,
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_stage) {
              _ArchiveStage.regularSeason => _regularSeasonList(context, teams),
              _ArchiveStage.playIn => _playInList(context, teams),
              _ArchiveStage.playoffs => _playoffList(
                context,
                teams,
                playoffResults,
              ),
            },
          ),
        ],
      ),
    );
  }

  Widget _stageButton(
    BuildContext context, {
    required String label,
    required int count,
    required _ArchiveStage stage,
  }) {
    final t = context.tokens;
    final selected = _stage == stage;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: AppPressable(
          key: ValueKey('archive-results-${label.toLowerCase()}'),
          semanticLabel: '$label results, $count games',
          onPressed: () => setState(() => _stage = stage),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? t.accentPrimaryTint : t.bgSurface,
              borderRadius: BorderRadius.circular(t.radiusSm),
              border: Border.all(
                color: selected ? t.borderActive : t.borderSubtle,
              ),
            ),
            child: Text(
              '${selected ? '✓ ' : ''}$label\n$count',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? t.textPrimary : t.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _regularSeasonList(BuildContext context, Map<String, String> teams) {
    final state = widget.archive.regularSeasonState;
    final schedule = state.schedule!;
    final fixturesPerRound = schedule.rounds.first.fixtures.length;
    return ListView.builder(
      key: const ValueKey('archive-regular-results'),
      itemCount: schedule.totalFixtures,
      itemBuilder: (context, index) {
        final fixture = schedule
            .rounds[index ~/ fixturesPerRound]
            .fixtures[index % fixturesPerRound];
        final result = state.gameResults[fixture.id];
        return _resultRow(
          context,
          homeName: teams[fixture.homeTeamId.value] ?? fixture.homeTeamId.value,
          awayName: teams[fixture.awayTeamId.value] ?? fixture.awayTeamId.value,
          homeScore: result?.summary.homeScore,
          awayScore: result?.summary.awayScore,
          subtitle: 'ROUND ${fixture.roundNumber}',
          onTap: result == null
              ? null
              : () => _openResult(
                  context,
                  result,
                  state.gameInputSnapshots,
                  'REGULAR SEASON · ROUND ${fixture.roundNumber} · ${state.seasonYear}',
                ),
        );
      },
    );
  }

  Widget _playInList(BuildContext context, Map<String, String> teams) {
    final state = widget.archive.playInState;
    return ListView.builder(
      key: const ValueKey('archive-play-in-results'),
      itemCount: state.gameIdentities.length,
      itemBuilder: (context, index) {
        final identity = state.gameIdentities[index];
        final result = state.gameResults[identity.id];
        if (result == null) {
          return _resultRow(
            context,
            homeName: identity.homeTeamId?.value ?? 'Team unavailable',
            awayName: identity.awayTeamId?.value ?? 'Team unavailable',
            homeScore: null,
            awayScore: null,
            subtitle: 'GAME ${index + 1} · RESULT NOT AVAILABLE',
          );
        }
        return _resultRow(
          context,
          homeName: teams[result.homeTeamId.value] ?? result.homeTeamId.value,
          awayName: teams[result.awayTeamId.value] ?? result.awayTeamId.value,
          homeScore: result.summary.homeScore,
          awayScore: result.summary.awayScore,
          subtitle: 'PLAY-IN · GAME ${index + 1}',
          onTap: () => _openResult(
            context,
            result,
            state.gameInputSnapshots,
            'PLAY-IN · GAME ${index + 1}',
          ),
        );
      },
    );
  }

  Widget _playoffList(
    BuildContext context,
    Map<String, String> teams,
    List<RegularSeasonGameResult> results,
  ) {
    final state = widget.archive.playoffState;
    return ListView.builder(
      key: const ValueKey('archive-playoff-results'),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final result = results[index];
        final identity = state.gameIdentities[result.fixtureId]!;
        final round = state.series[identity.seriesIndex].round.displayName;
        return _resultRow(
          context,
          homeName: teams[result.homeTeamId.value] ?? result.homeTeamId.value,
          awayName: teams[result.awayTeamId.value] ?? result.awayTeamId.value,
          homeScore: result.summary.homeScore,
          awayScore: result.summary.awayScore,
          subtitle: '${round.toUpperCase()} · GAME ${identity.gameNumber}',
          onTap: () => _openResult(
            context,
            result,
            state.gameInputSnapshots,
            'PLAYOFFS · $round · GAME ${identity.gameNumber}',
          ),
        );
      },
    );
  }

  Widget _resultRow(
    BuildContext context, {
    required String homeName,
    required String awayName,
    required int? homeScore,
    required int? awayScore,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: t.space200,
        vertical: t.space100,
      ),
      child: AppPressable(
        key: ValueKey('archive-result-$subtitle-$awayName-$homeName'),
        semanticLabel: onTap == null
            ? '$subtitle, result unavailable'
            : 'Open $subtitle box score',
        onPressed: onTap,
        child: Container(
          padding: EdgeInsets.all(t.space200),
          decoration: BoxDecoration(
            color: t.bgSurface,
            borderRadius: BorderRadius.circular(t.radiusSm),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Text('$awayName @ $homeName'),
                  ],
                ),
              ),
              Text(
                homeScore == null || awayScore == null
                    ? '—'
                    : '$awayScore–$homeScore',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  void _openResult(
    BuildContext context,
    RegularSeasonGameResult result,
    Map<String, String> snapshots,
    String contextLabel,
  ) {
    final state = widget.archive.regularSeasonState;
    final data = GameCenterAdapters.careerResult(
      result: result,
      openingTeams: state.openingTeams,
      gameInputSnapshots: snapshots,
      contextLabel: contextLabel,
    );
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Box Score')),
          body: GameCenterView(data: data),
        ),
      ),
    );
  }
}
