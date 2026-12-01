import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import '../career/widgets/hardwood_components.dart';

@immutable
class GameCenterTeam {
  const GameCenterTeam({
    required this.id,
    required this.name,
    required this.abbreviation,
  });

  final TeamId id;
  final String name;
  final String abbreviation;
}

@immutable
class GameCenterPlayerStats {
  const GameCenterPlayerStats({
    required this.secondsPlayed,
    required this.points,
    required this.rebounds,
    required this.offensiveRebounds,
    required this.defensiveRebounds,
    required this.assists,
    required this.fieldGoalsMade,
    required this.fieldGoalsAttempted,
    required this.threePointersMade,
    required this.threePointersAttempted,
    required this.freeThrowsMade,
    required this.freeThrowsAttempted,
    required this.steals,
    required this.blocks,
    required this.turnovers,
    required this.personalFouls,
  });

  final int secondsPlayed;
  final int points;
  final int rebounds;
  final int offensiveRebounds;
  final int defensiveRebounds;
  final int assists;
  final int fieldGoalsMade;
  final int fieldGoalsAttempted;
  final int threePointersMade;
  final int threePointersAttempted;
  final int freeThrowsMade;
  final int freeThrowsAttempted;
  final int steals;
  final int blocks;
  final int turnovers;
  final int personalFouls;
}

@immutable
class GameCenterPlayerLine {
  const GameCenterPlayerLine({
    required this.playerId,
    required this.name,
    required this.teamId,
    this.position,
    this.role,
    this.status,
    this.stats,
    this.didNotPlay = false,
  });

  final String playerId;
  final String name;
  final TeamId teamId;
  final String? position;
  final String? role;
  final String? status;
  final GameCenterPlayerStats? stats;
  final bool didNotPlay;
}

@immutable
class GameCenterPeriodScore {
  const GameCenterPeriodScore({
    required this.label,
    required this.awayPoints,
    required this.homePoints,
  });

  final String label;
  final int? awayPoints;
  final int? homePoints;
}

@immutable
class GameCenterTeamStats {
  const GameCenterTeamStats({
    required this.points,
    required this.fieldGoalsMade,
    required this.fieldGoalsAttempted,
    required this.threePointersMade,
    required this.threePointersAttempted,
    required this.freeThrowsMade,
    required this.freeThrowsAttempted,
    required this.rebounds,
    required this.assists,
    required this.steals,
    required this.blocks,
    required this.turnovers,
    required this.personalFouls,
  });

  final int points;
  final int fieldGoalsMade;
  final int fieldGoalsAttempted;
  final int threePointersMade;
  final int threePointersAttempted;
  final int freeThrowsMade;
  final int freeThrowsAttempted;
  final int rebounds;
  final int assists;
  final int steals;
  final int blocks;
  final int turnovers;
  final int personalFouls;
}

@immutable
class GameCenterData {
  const GameCenterData({
    required this.home,
    required this.away,
    required this.winnerTeamId,
    required this.homeScore,
    required this.awayScore,
    required this.players,
    this.periods = const [],
    this.homeStats,
    this.awayStats,
    this.contextLabel,
    this.detailLabel,
    this.unavailableIdentityNote,
    this.overtimes = 0,
  });

  final GameCenterTeam home;
  final GameCenterTeam away;
  final TeamId winnerTeamId;
  final int homeScore;
  final int awayScore;
  final List<GameCenterPlayerLine> players;
  final List<GameCenterPeriodScore> periods;
  final GameCenterTeamStats? homeStats;
  final GameCenterTeamStats? awayStats;
  final String? contextLabel;
  final String? detailLabel;
  final String? unavailableIdentityNote;
  final int overtimes;
}

class GameCenterView extends StatefulWidget {
  const GameCenterView({super.key, required this.data, this.footer});

  final GameCenterData data;
  final Widget? footer;

  @override
  State<GameCenterView> createState() => _GameCenterViewState();
}

class _GameCenterViewState extends State<GameCenterView> {
  static const double _identityWidth = 168;
  static const double _rowHeight = 64;
  static const double _headerHeight = 32;

  int _selection = 0;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final summaryKey = GlobalKey(debugLabel: 'game-summary');
    final boxScoreKey = GlobalKey(debugLabel: 'game-box-score');
    final teamStatsKey = GlobalKey(debugLabel: 'game-team-stats');
    final theme = Theme.of(context);

    return SingleChildScrollView(
      key: const ValueKey('game-success'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _scoreboard(context, data),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _sectionLink(context, 'SUMMARY', summaryKey)),
              const SizedBox(width: 6),
              Expanded(child: _sectionLink(context, 'BOX SCORE', boxScoreKey)),
              const SizedBox(width: 6),
              Expanded(
                child: _sectionLink(context, 'TEAM STATS', teamStatsKey),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            key: summaryKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading(context, 'GAME SUMMARY'),
                const SizedBox(height: 8),
                if (data.periods.isEmpty)
                  _unavailable(context, 'Quarter scoring was not recorded.')
                else
                  _periodTable(context, data),
                const SizedBox(height: 12),
                if (data.players.any((player) => player.stats != null))
                  _scoringLeaders(theme, data),
                if (data.unavailableIdentityNote != null) ...[
                  const SizedBox(height: 8),
                  _unavailable(context, data.unavailableIdentityNote!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          Container(
            key: boxScoreKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading(context, 'BOX SCORE'),
                const SizedBox(height: 8),
                _teamSelection(context, data),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Container(
            key: teamStatsKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading(context, 'TEAM STATS'),
                const SizedBox(height: 8),
                if (data.homeStats == null || data.awayStats == null)
                  _unavailable(context, 'Team totals were not recorded.')
                else
                  _teamStatsTable(context, data),
              ],
            ),
          ),
          if (widget.footer != null) ...[
            const SizedBox(height: 24),
            widget.footer!,
          ],
        ],
      ),
    );
  }

  Widget _sectionLink(BuildContext context, String label, GlobalKey target) {
    final t = context.tokens;
    return AppPressable(
      key: ValueKey(
        'game-stat-nav-${label.toLowerCase().replaceAll(' ', '-')}',
      ),
      semanticLabel: 'Jump to $label',
      onPressed: () {
        final targetContext = target.currentContext;
        if (targetContext != null) {
          Scrollable.ensureVisible(
            targetContext,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Container(
        height: t.touchMin,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.bgSurface,
          borderRadius: BorderRadius.circular(t.radiusSm),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.25,
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(BuildContext context, String label) {
    final t = context.tokens;
    return Row(
      children: [
        Container(width: 3, height: 18, color: t.accentPrimary),
        SizedBox(width: t.space200),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _unavailable(BuildContext context, String message) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: t.textSecondary),
      ),
    );
  }

  Widget _scoreboard(BuildContext context, GameCenterData data) {
    final theme = Theme.of(context);
    final t = context.tokens;
    final winner = data.winnerTeamId == data.home.id ? data.home : data.away;
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          _scoreRow(
            context,
            label: 'AWAY',
            team: data.away,
            score: data.awayScore,
            scoreKey: const ValueKey('result-score-away'),
            accent: t.teamSecondary,
          ),
          Padding(
            padding: EdgeInsets.symmetric(vertical: t.space200),
            child: Row(
              children: [
                Expanded(child: Divider(color: t.borderSubtle)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: t.space200),
                  child: Text(
                    'FINAL',
                    key: const ValueKey('result-status'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: t.accentPrimary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                Expanded(child: Divider(color: t.borderSubtle)),
              ],
            ),
          ),
          _scoreRow(
            context,
            label: 'HOME',
            team: data.home,
            score: data.homeScore,
            scoreKey: const ValueKey('result-score-home'),
            accent: t.teamPrimary,
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Winner: ${winner.name}',
                key: const ValueKey('result-winner'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (data.overtimes > 0)
                Text(
                  '${data.overtimes} OT',
                  key: const ValueKey('result-overtime'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: t.accentPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (data.contextLabel != null || data.detailLabel != null) ...[
            const SizedBox(height: 4),
            if (data.contextLabel != null)
              Text(
                data.contextLabel!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: t.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            if (data.detailLabel != null)
              Text(
                data.detailLabel!,
                key: const ValueKey('result-seed'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: t.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
          ],
        ],
      ),
    );
  }

  Widget _scoreRow(
    BuildContext context, {
    required String label,
    required GameCenterTeam team,
    required int score,
    required Key scoreKey,
    required Color accent,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        FranchiseCrestBadge(abbreviation: team.abbreviation, size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                '${team.abbreviation} · ${team.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Text(
          '$score',
          key: scoreKey,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _periodTable(BuildContext context, GameCenterData data) {
    final theme = Theme.of(context);
    Widget cell(String value, {Key? key, bool header = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Text(
        value,
        key: key,
        textAlign: header ? TextAlign.center : TextAlign.right,
        style:
            (header ? theme.textTheme.labelSmall : theme.textTheme.bodyMedium)
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );

    return Table(
      key: const ValueKey('period-table'),
      columnWidths: {
        0: const FlexColumnWidth(2),
        for (var i = 1; i <= data.periods.length; i++)
          i: const FlexColumnWidth(1),
      },
      border: TableBorder(
        horizontalInside: BorderSide(
          color: theme.colorScheme.outlineVariant,
          width: 0.5,
        ),
      ),
      children: [
        TableRow(
          children: [
            cell('', header: true),
            for (final period in data.periods) cell(period.label, header: true),
          ],
        ),
        for (final team in [data.away, data.home])
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  team.abbreviation,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (var i = 0; i < data.periods.length; i++)
                cell(
                  '${team.id == data.home.id ? data.periods[i].homePoints ?? '—' : data.periods[i].awayPoints ?? '—'}',
                  key: ValueKey(
                    'period-${team.id == data.home.id ? 'home' : 'away'}-${team.id.value}-${i + 1}',
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _scoringLeaders(ThemeData theme, GameCenterData data) {
    final leaders = data.players.where((line) => line.stats != null).toList()
      ..sort((a, b) => b.stats!.points.compareTo(a.stats!.points));
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(left: BorderSide(color: t.accentPrimary, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TOP SCORERS', style: theme.textTheme.labelSmall),
          const SizedBox(height: 8),
          for (final player in leaders.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(player.name, style: theme.textTheme.bodyMedium),
                  ),
                  Text(
                    '${player.stats!.points} PTS',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _teamSelection(BuildContext context, GameCenterData data) {
    final t = context.tokens;
    final options = [
      (label: 'BOTH', value: 0),
      (label: 'AWAY', value: 1),
      (label: 'HOME', value: 2),
    ];
    final teams = switch (_selection) {
      1 => [data.away],
      2 => [data.home],
      _ => [data.away, data.home],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final option in options)
              Expanded(
                child: AppPressable(
                  key: ValueKey('box-score-team-${option.label.toLowerCase()}'),
                  semanticLabel:
                      '${option.label} team box score${_selection == option.value ? ', selected' : ''}',
                  onPressed: () => setState(() => _selection = option.value),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: _selection == option.value
                          ? t.accentSecondaryBg
                          : t.bgSurface,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                      border: Border.all(
                        color: _selection == option.value
                            ? t.accentSecondary
                            : t.borderSubtle,
                      ),
                    ),
                    child: Text(
                      _selection == option.value
                          ? '✓ ${option.label}'
                          : option.label,
                      style: TextStyle(
                        color: _selection == option.value
                            ? t.accentSecondaryFg
                            : t.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (data.players.isEmpty)
          _unavailable(context, 'Player statistics were not recorded.')
        else
          for (final team in teams) ...[
            const SizedBox(height: 12),
            Column(
              key: ValueKey('box-score-content-${team.id.value}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${team.abbreviation} BOX SCORE',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _playerTable(context, data, team),
              ],
            ),
          ],
      ],
    );
  }

  Widget _playerTable(
    BuildContext context,
    GameCenterData data,
    GameCenterTeam team,
  ) {
    final rows = data.players.where((line) => line.teamId == team.id).toList();
    if (rows.isEmpty) {
      return _unavailable(
        context,
        'No recorded player lines for ${team.name}.',
      );
    }
    final starters = rows.where((row) => row.role == 'STARTER').toList();
    final bench = rows.where((row) => row.role == 'SUBSTITUTE').toList();
    final recorded = rows
        .where((row) => row.role == null && !row.didNotPlay)
        .toList();
    final dnp = rows.where((row) => row.didNotPlay).toList();
    final groups = <(String, List<GameCenterPlayerLine>)>[
      if (starters.isNotEmpty) ('STARTERS', starters),
      if (bench.isNotEmpty) ('BENCH', bench),
      if (recorded.isNotEmpty) ('RECORDED PLAYERS', recorded),
      if (dnp.isNotEmpty) ('DID NOT PLAY', dnp),
    ];
    final textScaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context);
    final nameStyle = theme.textTheme.bodySmall ?? const TextStyle();
    final metaStyle = theme.textTheme.labelSmall ?? const TextStyle();
    final t = context.tokens;
    final heights = <String, double>{};

    for (final row in rows) {
      final namePainter = TextPainter(
        text: TextSpan(text: row.name, style: nameStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: _identityWidth - 8);
      final playerMetadata = [
        row.position,
        row.role,
      ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');
      final metaPainter = TextPainter(
        text: TextSpan(
          text: row.didNotPlay
              ? [row.position, 'DNP']
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .join(' · ')
              : playerMetadata,
          style: metaStyle,
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: _identityWidth - 8);
      final statusHeight = row.status == null || row.didNotPlay
          ? 0.0
          : (TextPainter(
              text: TextSpan(text: row.status, style: metaStyle),
              textDirection: TextDirection.ltr,
              textScaler: textScaler,
            )..layout(maxWidth: _identityWidth - 8)).height;
      heights[row.playerId] = math.max(
        _rowHeight,
        namePainter.height + metaPainter.height + statusHeight + 8,
      );
    }

    final statScale = textScaler.scale(14) / 14;
    double statWidth(double width) => width * statScale;
    final metrics = <(String, String Function(GameCenterPlayerStats), double)>[
      ('MIN', (s) => _minutes(s.secondsPlayed), 56),
      ('PTS', (s) => '${s.points}', 48),
      ('REB', (s) => '${s.rebounds}', 48),
      ('OREB', (s) => '${s.offensiveRebounds}', 40),
      ('DREB', (s) => '${s.defensiveRebounds}', 40),
      ('AST', (s) => '${s.assists}', 48),
      ('FG', (s) => '${s.fieldGoalsMade}/${s.fieldGoalsAttempted}', 64),
      ('3PT', (s) => '${s.threePointersMade}/${s.threePointersAttempted}', 64),
      ('FT', (s) => '${s.freeThrowsMade}/${s.freeThrowsAttempted}', 64),
      ('STL', (s) => '${s.steals}', 48),
      ('BLK', (s) => '${s.blocks}', 48),
      ('TO', (s) => '${s.turnovers}', 48),
      ('PF', (s) => '${s.personalFouls}', 48),
    ];

    Widget groupLabel(String label) => SizedBox(
      height: math.max(26.0, 8 + textScaler.scale(12)).toDouble(),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: t.accentPrimary,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
    Widget statCell(
      String value,
      double width, {
      bool header = false,
    }) => SizedBox(
      width: width,
      child: Text(
        value,
        textAlign: TextAlign.right,
        style:
            (header ? theme.textTheme.labelSmall : theme.textTheme.bodyMedium)
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
    final stripeIndex = <String, int>{
      for (var i = 0; i < rows.length; i++) rows[i].playerId: i,
    };

    Widget playerName(GameCenterPlayerLine row) {
      final stripe = stripeIndex[row.playerId]!;
      return Container(
        key: ValueKey(
          row.didNotPlay
              ? 'dnp-player-${row.playerId}'
              : 'player-row-${row.playerId}',
        ),
        height: heights[row.playerId],
        padding: const EdgeInsets.symmetric(horizontal: 4),
        color: stripe.isEven ? t.bgSurface : t.bgCanvas,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.name,
              key: ValueKey('player-name-${row.playerId}'),
              style: nameStyle,
            ),
            if (row.didNotPlay)
              Text(
                [row.position, 'DNP']
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .join(' · '),
                style: metaStyle.copyWith(color: t.textSecondary),
              )
            else ...[
              if (row.position != null || row.role != null)
                Wrap(
                  spacing: 6,
                  children: [
                    if (row.position != null)
                      Text(
                        row.position!,
                        key: ValueKey('player-stat-${row.playerId}-POS'),
                        style: metaStyle.copyWith(color: t.textSecondary),
                      ),
                    if (row.role != null)
                      Text(
                        row.role!,
                        key: ValueKey('player-role-${row.playerId}'),
                        style: metaStyle.copyWith(color: t.textSecondary),
                      ),
                  ],
                ),
              if (row.status != null)
                Text(
                  row.status!,
                  key: ValueKey('player-status-${row.playerId}'),
                  style: metaStyle.copyWith(color: t.textSecondary),
                ),
            ],
          ],
        ),
      );
    }

    Widget playerStats(GameCenterPlayerLine row) {
      final stripe = stripeIndex[row.playerId]!;
      final stats = row.stats;
      return Container(
        key: ValueKey('player-stats-row-${row.playerId}'),
        height: heights[row.playerId],
        alignment: Alignment.center,
        color: stripe.isEven ? t.bgSurface : t.bgCanvas,
        child: Row(
          children: [
            if (row.didNotPlay)
              SizedBox(
                width: statWidth(metrics.first.$3),
                child: Text(
                  'DNP',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else if (stats != null)
              for (final metric in metrics)
                SizedBox(
                  width: statWidth(metric.$3),
                  child: Text(
                    metric.$2(stats),
                    key: ValueKey('player-stat-${row.playerId}-${metric.$1}'),
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                )
            else
              SizedBox(
                width: statWidth(metrics.first.$3),
                child: const Text('—', textAlign: TextAlign.right),
              ),
          ],
        ),
      );
    }

    return Column(
      key: ValueKey('player-table-${team.id.value}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Swipe statistics; names stay fixed.',
          key: ValueKey('player-table-scroll-hint-${team.id.value}'),
          style: theme.textTheme.bodySmall?.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _identityWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: _headerHeight * statScale,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('PLAYER', style: theme.textTheme.labelSmall),
                    ),
                  ),
                  for (final group in groups) ...[
                    groupLabel(group.$1),
                    for (final row in group.$2) playerName(row),
                  ],
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey('player-stats-scroll-${team.id.value}'),
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: _headerHeight * statScale,
                      child: Row(
                        children: [
                          for (final metric in metrics)
                            statCell(
                              metric.$1,
                              statWidth(metric.$3),
                              header: true,
                            ),
                        ],
                      ),
                    ),
                    for (final group in groups) ...[
                      groupLabel(group.$1),
                      for (final row in group.$2) playerStats(row),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _teamStatsTable(BuildContext context, GameCenterData data) {
    final theme = Theme.of(context);
    final rows = <(String, String, String)>[
      ('PTS', '${data.homeStats!.points}', '${data.awayStats!.points}'),
      (
        'FG',
        _made(
          data.homeStats!.fieldGoalsMade,
          data.homeStats!.fieldGoalsAttempted,
        ),
        _made(
          data.awayStats!.fieldGoalsMade,
          data.awayStats!.fieldGoalsAttempted,
        ),
      ),
      (
        '3PT',
        _made(
          data.homeStats!.threePointersMade,
          data.homeStats!.threePointersAttempted,
        ),
        _made(
          data.awayStats!.threePointersMade,
          data.awayStats!.threePointersAttempted,
        ),
      ),
      (
        'FT',
        _made(
          data.homeStats!.freeThrowsMade,
          data.homeStats!.freeThrowsAttempted,
        ),
        _made(
          data.awayStats!.freeThrowsMade,
          data.awayStats!.freeThrowsAttempted,
        ),
      ),
      ('REB', '${data.homeStats!.rebounds}', '${data.awayStats!.rebounds}'),
      ('AST', '${data.homeStats!.assists}', '${data.awayStats!.assists}'),
      ('STL', '${data.homeStats!.steals}', '${data.awayStats!.steals}'),
      ('BLK', '${data.homeStats!.blocks}', '${data.awayStats!.blocks}'),
      ('TOV', '${data.homeStats!.turnovers}', '${data.awayStats!.turnovers}'),
      (
        'PF',
        '${data.homeStats!.personalFouls}',
        '${data.awayStats!.personalFouls}',
      ),
    ];
    Widget text(String value, {Key? key, bool header = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Text(
        value,
        key: key,
        textAlign: header ? TextAlign.center : TextAlign.right,
        style:
            (header ? theme.textTheme.labelSmall : theme.textTheme.bodyMedium)
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );

    return Table(
      key: const ValueKey('team-stats-table'),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
      },
      border: TableBorder(
        horizontalInside: BorderSide(
          color: theme.colorScheme.outlineVariant,
          width: 0.5,
        ),
      ),
      children: [
        TableRow(
          children: [
            text('', header: true),
            text(data.away.abbreviation, header: true),
            text(data.home.abbreviation, header: true),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(row.$1, style: theme.textTheme.bodyMedium),
              ),
              text(
                row.$3,
                key: ValueKey('team-stat-${row.$1}-${data.away.id.value}'),
              ),
              text(
                row.$2,
                key: ValueKey('team-stat-${row.$1}-${data.home.id.value}'),
              ),
            ],
          ),
      ],
    );
  }

  String _minutes(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  String _made(int made, int attempted) => '$made/$attempted';
}
