import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'widgets/hardwood_components.dart';

enum DevelopmentReportFilter { all, improved, unchanged, declined }

enum DevelopmentReportSort {
  largestImprovement('Largest Improvement'),
  greatestDecline('Greatest Decline'),
  updatedOverall('Updated OVR'),
  playerName('Player Name');

  const DevelopmentReportSort(this.label);
  final String label;
}

enum DevelopmentReportScope {
  userRoster('My Roster'),
  leagueWide('League-Wide'),
  userRights('My Unsigned Rights');

  const DevelopmentReportScope(this.label);
  final String label;
}

/// Shared UI-safe helpers for reading persisted [GmCareer.developmentHistory]
/// without exposing hidden `potential`, `trajectory`, or `isBreakout` fields.
abstract final class PlayerDevelopmentUiHelpers {
  static String attributeLabel(String key) => switch (key) {
    'insideScoring' => 'Inside Scoring',
    'midrange' => 'Midrange',
    'threePoint' => 'Three-Point',
    'freeThrow' => 'Free Throw',
    'passing' => 'Passing',
    'ballHandling' => 'Ball Handling',
    'perimeterDefense' => 'Perimeter Def.',
    'interiorDefense' => 'Interior Def.',
    'rebounding' => 'Rebounding',
    'athleticism' => 'Athleticism',
    'stamina' => 'Stamina',
    'basketballIQ' => 'Basketball IQ',
    _ => key,
  };

  static String signedOvr(int delta) {
    if (delta > 0) return '+$delta OVR';
    if (delta < 0) return '$delta OVR';
    return '0 OVR';
  }

  static String signedInt(int delta) => delta > 0 ? '+$delta' : '$delta';

  static Color deltaColor(HardwoodCommandTokens t, int delta) {
    if (delta > 0) return t.statusSuccess;
    if (delta < 0) return t.statusDanger;
    return t.textMuted;
  }

  static IconData deltaIcon(int delta) {
    if (delta > 0) return Icons.trending_up_rounded;
    if (delta < 0) return Icons.trending_down_rounded;
    return Icons.trending_flat_rounded;
  }

  /// Returns the latest persisted annual development entry for [playerId] from
  /// the most recent completed season transition, or `null` if none exists.
  static ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})?
  latestEntryFor(GmCareer career, PlayerId playerId) {
    if (career.developmentHistory.isEmpty) return null;
    final latestRecord = career.developmentHistory.last;
    for (final entry in latestRecord.entries) {
      if (entry.playerId == playerId) {
        return (
          seasonYear: latestRecord.seasonYear,
          policyVersion: latestRecord.policyVersion,
          entry: entry,
        );
      }
    }
    return null;
  }

  /// Returns chronological development entries for [playerId] across all
  /// persisted [GmCareer.developmentHistory] seasons.
  static List<
    ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})
  >
  historyFor(GmCareer career, PlayerId playerId) {
    final results =
        <({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})>[];
    for (final record in career.developmentHistory) {
      for (final entry in record.entries) {
        if (entry.playerId == playerId) {
          results.add((
            seasonYear: record.seasonYear,
            policyVersion: record.policyVersion,
            entry: entry,
          ));
          break;
        }
      }
    }
    results.sort((a, b) => a.seasonYear.compareTo(b.seasonYear));
    return results;
  }

  static void showEntryDetailSheet(
    BuildContext context, {
    required int seasonYear,
    required int policyVersion,
    required PlayerDevelopmentEntry entry,
    required String teamLabel,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PlayerDevelopmentDetailSheet(
        seasonYear: seasonYear,
        policyVersion: policyVersion,
        entry: entry,
        teamLabel: teamLabel,
      ),
    );
  }
}

/// Annual Offseason Player Development Report consuming persisted
/// [GmCareer.developmentHistory] records.
class PlayerDevelopmentReportScreen extends StatefulWidget {
  const PlayerDevelopmentReportScreen({
    super.key,
    required this.controller,
    this.initialSeasonYear,
  });

  final GmCareerController controller;
  final int? initialSeasonYear;

  @override
  State<PlayerDevelopmentReportScreen> createState() =>
      _PlayerDevelopmentReportScreenState();
}

class _PlayerDevelopmentReportScreenState
    extends State<PlayerDevelopmentReportScreen> {
  int? _selectedSeasonYear;
  DevelopmentReportScope _scope = DevelopmentReportScope.userRoster;
  DevelopmentReportFilter _filter = DevelopmentReportFilter.all;
  DevelopmentReportSort _sort = DevelopmentReportSort.largestImprovement;

  @override
  void initState() {
    super.initState();
    _selectedSeasonYear = widget.initialSeasonYear;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final career = widget.controller.career;
        if (career == null) {
          return Scaffold(
            backgroundColor: t.bgCanvas,
            appBar: AppBar(title: const Text('Player Development Report')),
            body: const Center(child: Text('No active career loaded.')),
          );
        }

        final history = career.developmentHistory;
        return Scaffold(
          key: const ValueKey('player-development-report-screen'),
          backgroundColor: t.bgCanvas,
          appBar: AppBar(
            title: const Text('Player Development Report'),
            backgroundColor: t.bgGlassHeader,
          ),
          body: SafeArea(
            child: history.isEmpty
                ? _buildEmptyHistory(t)
                : _buildReportBody(context, t, career, history),
          ),
        );
      },
    );
  }

  Widget _buildEmptyHistory(HardwoodCommandTokens t) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(t.space400),
        child: _ReportCard(
          key: const ValueKey('dev-report-empty-state'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insights_outlined, color: t.textMuted, size: 36),
              SizedBox(height: t.space200),
              Text(
                'No Annual Development Recorded Yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: t.space200),
              Text(
                'Development history will become available after your next completed season.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textSecondary, fontSize: 13.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportBody(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    List<SeasonDevelopmentRecord> history,
  ) {
    final selectedYear = _selectedSeasonYear ?? history.last.seasonYear;
    final record = history.firstWhere(
      (r) => r.seasonYear == selectedYear,
      orElse: () => history.last,
    );

    final scopedEntries = record.entries.where((entry) {
      return switch (_scope) {
        DevelopmentReportScope.userRoster =>
          entry.population == DevelopmentPopulation.rostered &&
              entry.teamId == career.userFranchiseId,
        DevelopmentReportScope.leagueWide =>
          entry.population != DevelopmentPopulation.unsignedProspect,
        DevelopmentReportScope.userRights =>
          entry.population == DevelopmentPopulation.unsignedProspect &&
              entry.teamId == career.userFranchiseId,
      };
    }).toList();

    final isRightsScope = _scope == DevelopmentReportScope.userRights;
    final effectiveFilter = isRightsScope
        ? DevelopmentReportFilter.all
        : _filter;
    final effectiveSort =
        isRightsScope &&
            (_sort == DevelopmentReportSort.largestImprovement ||
                _sort == DevelopmentReportSort.greatestDecline)
        ? DevelopmentReportSort.updatedOverall
        : _sort;

    final improvedCount = scopedEntries.where((e) => e.overallDelta > 0).length;
    final unchangedCount = scopedEntries
        .where((e) => e.overallDelta == 0)
        .length;
    final declinedCount = scopedEntries.where((e) => e.overallDelta < 0).length;

    final filtered = scopedEntries.where((e) {
      return switch (effectiveFilter) {
        DevelopmentReportFilter.all => true,
        DevelopmentReportFilter.improved => e.overallDelta > 0,
        DevelopmentReportFilter.unchanged => e.overallDelta == 0,
        DevelopmentReportFilter.declined => e.overallDelta < 0,
      };
    }).toList();

    filtered.sort((a, b) {
      return switch (effectiveSort) {
        DevelopmentReportSort.largestImprovement =>
          b.overallDelta != a.overallDelta
              ? b.overallDelta.compareTo(a.overallDelta)
              : a.playerName.compareTo(b.playerName),
        DevelopmentReportSort.greatestDecline =>
          a.overallDelta != b.overallDelta
              ? a.overallDelta.compareTo(b.overallDelta)
              : a.playerName.compareTo(b.playerName),
        DevelopmentReportSort.updatedOverall =>
          b.updatedOverall != a.updatedOverall
              ? b.updatedOverall.compareTo(a.updatedOverall)
              : a.playerName.compareTo(b.playerName),
        DevelopmentReportSort.playerName => a.playerName.compareTo(
          b.playerName,
        ),
      };
    });

    return ListView(
      key: const ValueKey('dev-report-list'),
      padding: EdgeInsets.all(t.space300),
      children: [
        _ReportCard(
          key: const ValueKey('dev-report-summary-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: t.space200,
                runSpacing: t.space200,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    'Season ${record.seasonYear} → Season ${record.seasonYear + 1} Development',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (history.length > 1)
                    DropdownButton<int>(
                      key: const ValueKey('dev-report-season-selector'),
                      value: record.seasonYear,
                      dropdownColor: t.bgSurface,
                      items: [
                        for (final r in history.reversed)
                          DropdownMenuItem<int>(
                            value: r.seasonYear,
                            child: Text(
                              'Season ${r.seasonYear} → ${r.seasonYear + 1}',
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (year) {
                        if (year != null) {
                          setState(() => _selectedSeasonYear = year);
                        }
                      },
                    ),
                ],
              ),
              SizedBox(height: t.space100),
              Text(
                'Evaluated at Season ${record.seasonYear} rollover (${_scope.label}) • ${scopedEntries.length} players',
                style: TextStyle(color: t.textSecondary, fontSize: 12.5),
              ),
              SizedBox(height: t.space200),
              Wrap(
                spacing: t.space200,
                runSpacing: t.space200,
                children: [
                  _SummaryChip(
                    key: const ValueKey('dev-summary-evaluated'),
                    label: isRightsScope ? 'Unsigned Rights' : 'Evaluated',
                    value: '${scopedEntries.length}',
                    color: t.textPrimary,
                  ),
                  if (!isRightsScope) ...[
                    _SummaryChip(
                      key: const ValueKey('dev-summary-improved'),
                      label: 'Improved',
                      value: '$improvedCount',
                      color: t.statusSuccess,
                    ),
                    _SummaryChip(
                      key: const ValueKey('dev-summary-unchanged'),
                      label: 'Unchanged OVR',
                      value: '$unchangedCount',
                      color: t.textMuted,
                    ),
                    _SummaryChip(
                      key: const ValueKey('dev-summary-declined'),
                      label: 'Declined',
                      value: '$declinedCount',
                      color: t.statusDanger,
                    ),
                  ],
                ],
              ),
              if (isRightsScope) ...[
                SizedBox(height: t.space200),
                Text(
                  'Unsigned rights show public scouted OVR only; offseason '
                  'development deltas remain hidden until signed.',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: t.space200),
        Wrap(
          spacing: t.space200,
          runSpacing: t.space200,
          children: [
            for (final s in DevelopmentReportScope.values)
              ChoiceChip(
                key: ValueKey('dev-scope-${s.name}'),
                label: Text(s.label),
                selected: _scope == s,
                onSelected: (_) => setState(() => _scope = s),
              ),
          ],
        ),
        SizedBox(height: t.space200),
        Wrap(
          spacing: t.space200,
          runSpacing: t.space200,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!isRightsScope)
              for (final f in DevelopmentReportFilter.values)
                ChoiceChip(
                  key: ValueKey('dev-filter-${f.name}'),
                  label: Text(switch (f) {
                    DevelopmentReportFilter.all => 'All',
                    DevelopmentReportFilter.improved => 'Improved',
                    DevelopmentReportFilter.unchanged => 'Unchanged',
                    DevelopmentReportFilter.declined => 'Declined',
                  }),
                  selected: effectiveFilter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: DropdownButton<DevelopmentReportSort>(
                key: const ValueKey('dev-report-sort'),
                value: effectiveSort,
                isExpanded: true,
                dropdownColor: t.bgSurface,
                items: [
                  for (final s in DevelopmentReportSort.values)
                    if (!isRightsScope ||
                        s == DevelopmentReportSort.updatedOverall ||
                        s == DevelopmentReportSort.playerName)
                      DropdownMenuItem<DevelopmentReportSort>(
                        value: s,
                        child: Text(
                          'Sort: ${s.label}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                ],
                onChanged: (next) {
                  if (next != null) setState(() => _sort = next);
                },
              ),
            ),
          ],
        ),
        SizedBox(height: t.space200),
        if (filtered.isEmpty)
          _ReportCard(
            key: const ValueKey('dev-report-no-matches'),
            child: Text(
              'No players match the selected filter for this scope.',
              style: TextStyle(color: t.textSecondary, fontSize: 13),
            ),
          )
        else
          for (final entry in filtered)
            _buildEntryRow(context, t, career, record, entry),
      ],
    );
  }

  Widget _buildEntryRow(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    SeasonDevelopmentRecord record,
    PlayerDevelopmentEntry entry,
  ) {
    final color = PlayerDevelopmentUiHelpers.deltaColor(t, entry.overallDelta);
    final icon = PlayerDevelopmentUiHelpers.deltaIcon(entry.overallDelta);
    final anyAttrMoved = entry.attributeDeltas.values.any((d) => d != 0);
    final isUnsignedProspect =
        entry.population == DevelopmentPopulation.unsignedProspect;
    final teamLabel = entry.teamId == null
        ? 'Free Agent'
        : career.league.teams
                  .where((team) => team.id == entry.teamId)
                  .firstOrNull
                  ?.abbreviation ??
              entry.teamId!.value;

    return Padding(
      padding: EdgeInsets.only(bottom: t.space200),
      child: AppPressable(
        key: ValueKey('dev-report-row-${entry.playerId.value}'),
        minHeight: t.touchMin,
        semanticLabel: isUnsignedProspect
            ? '${entry.playerName} scouted rights'
            : '${entry.playerName} development details',
        onPressed: isUnsignedProspect
            ? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Exact development deltas for unsigned prospects are '
                      'hidden under scouting visibility rules.',
                    ),
                  ),
                );
              }
            : () => _openDetailSheet(context, record, entry, teamLabel),
        child: Container(
          padding: EdgeInsets.all(t.space200),
          decoration: BoxDecoration(
            color: t.bgSurface,
            borderRadius: BorderRadius.circular(t.radiusMd),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.playerName,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.position.shortName} • Age ${entry.preAgingAge} → ${entry.preAgingAge + 1} • $teamLabel'
                      '${isUnsignedProspect ? ' • Unsigned Rights' : ''}',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isUnsignedProspect
                          ? 'Scouted OVR ${entry.updatedOverall}'
                          : 'OVR ${entry.previousOverall} → ${entry.updatedOverall}'
                                '${entry.overallDelta == 0 && anyAttrMoved ? ' (attributes shifted)' : ''}',
                      style: TextStyle(color: t.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space200),
              if (isUnsignedProspect)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: t.bgElevated,
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Text(
                    'Scouted',
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 14, color: color),
                      const SizedBox(width: 4),
                      Text(
                        PlayerDevelopmentUiHelpers.signedOvr(
                          entry.overallDelta,
                        ),
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDetailSheet(
    BuildContext context,
    SeasonDevelopmentRecord record,
    PlayerDevelopmentEntry entry,
    String teamLabel,
  ) {
    if (entry.population == DevelopmentPopulation.unsignedProspect) {
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PlayerDevelopmentDetailSheet(
        seasonYear: record.seasonYear,
        policyVersion: record.policyVersion,
        entry: entry,
        teamLabel: teamLabel,
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: t.textMuted, fontSize: 10.5)),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerDevelopmentDetailSheet extends StatelessWidget {
  const _PlayerDevelopmentDetailSheet({
    required this.seasonYear,
    required this.policyVersion,
    required this.entry,
    required this.teamLabel,
  });

  final int seasonYear;
  final int policyVersion;
  final PlayerDevelopmentEntry entry;
  final String teamLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final prevMap = entry.previousAttributes.asMap;
    final gains =
        entry.attributeDeltas.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final declines =
        entry.attributeDeltas.entries.where((e) => e.value < 0).toList()
          ..sort((a, b) => a.value.compareTo(b.value));
    final color = PlayerDevelopmentUiHelpers.deltaColor(t, entry.overallDelta);

    return SafeArea(
      key: const ValueKey('player-development-detail-sheet'),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (context, scrollController) => Container(
          key: ValueKey('dev-detail-sheet-${entry.playerId.value}'),
          color: t.bgCanvas,
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.all(t.space300),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.playerName,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Season $seasonYear → ${seasonYear + 1} • Age ${entry.preAgingAge} → ${entry.preAgingAge + 1} • $teamLabel',
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${entry.previousOverall} → ${entry.updatedOverall} (${PlayerDevelopmentUiHelpers.signedOvr(entry.overallDelta)})',
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              SizedBox(height: t.space200),
              if (entry.overallDelta == 0 &&
                  entry.attributeDeltas.values.any((d) => d != 0))
                Padding(
                  padding: EdgeInsets.only(bottom: t.space200),
                  child: Text(
                    'Overall rating stayed at ${entry.updatedOverall}, while individual attributes shifted.',
                    style: TextStyle(color: t.textSecondary, fontSize: 12.5),
                  ),
                ),
              if (gains.isNotEmpty) ...[
                Text(
                  'Largest Improvements',
                  style: TextStyle(
                    color: t.statusSuccess,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: t.space100),
                Wrap(
                  spacing: t.space200,
                  runSpacing: t.space100,
                  children: [
                    for (final g in gains.take(4))
                      Chip(
                        label: Text(
                          '${PlayerDevelopmentUiHelpers.attributeLabel(g.key)} ${PlayerDevelopmentUiHelpers.signedInt(g.value)}',
                        ),
                      ),
                  ],
                ),
                SizedBox(height: t.space200),
              ],
              if (declines.isNotEmpty) ...[
                Text(
                  'Largest Declines',
                  style: TextStyle(
                    color: t.statusDanger,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: t.space100),
                Wrap(
                  spacing: t.space200,
                  runSpacing: t.space100,
                  children: [
                    for (final d in declines.take(4))
                      Chip(
                        label: Text(
                          '${PlayerDevelopmentUiHelpers.attributeLabel(d.key)} ${PlayerDevelopmentUiHelpers.signedInt(d.value)}',
                        ),
                      ),
                  ],
                ),
                SizedBox(height: t.space200),
              ],
              Text(
                'All 12 Attributes',
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: t.space100),
              for (final attr in PlayerAttributes.attributeNames)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          PlayerDevelopmentUiHelpers.attributeLabel(attr),
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        '${prevMap[attr]!} → ${prevMap[attr]! + entry.attributeDeltas[attr]!}',
                        style: TextStyle(color: t.textPrimary, fontSize: 13),
                      ),
                      SizedBox(width: t.space200),
                      SizedBox(
                        width: 36,
                        child: Text(
                          PlayerDevelopmentUiHelpers.signedInt(
                            entry.attributeDeltas[attr]!,
                          ),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: PlayerDevelopmentUiHelpers.deltaColor(
                              t,
                              entry.attributeDeltas[attr]!,
                            ),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              SizedBox(height: t.space200),
              Text(
                'Policy v$policyVersion: driven by age curves, attribute families, and individual progression.',
                style: TextStyle(color: t.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = HardwoodCommandTokens.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: child,
    );
  }
}
