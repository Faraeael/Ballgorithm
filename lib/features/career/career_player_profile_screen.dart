import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_ui_labels.dart';
import 'player_development_report_screen.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';

/// Public-safe player dossier union for [CareerPlayerProfileScreen].
///
/// Enforces scouting visibility rules at the type boundary: unsigned free
/// agents and draft prospects only carry their public scouting views and
/// never expose hidden `potential` or `DevelopmentTrajectory`.
sealed class CareerPlayerDossier {
  const CareerPlayerDossier();

  String get playerId;
  String get fullName;
  Position get position;
  int get age;
  PlayerAttributes get attributes;
  int get currentYear;
}

final class RosteredPlayerDossier extends CareerPlayerDossier {
  const RosteredPlayerDossier({
    required this.player,
    required this.team,
    required this.category,
    required this.currentYear,
    required this.isUserTeam,
    this.profile,
    this.contract,
    this.schedule,
    this.seasonTotals,
    this.seasonStats,
    this.developmentHistory = const [],
  });

  final Player player;
  final Team team;
  final RosterCategory category;
  @override
  final int currentYear;
  final bool isUserTeam;
  final PlayerCareerProfile? profile;
  final PlayerContract? contract;
  final ContractFinancials? schedule;
  final SeasonPlayerTotals? seasonTotals;
  final CareerPlayerSeasonStats? seasonStats;
  final List<
    ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})
  >
  developmentHistory;

  @override
  String get playerId => player.id.value;

  @override
  String get fullName => player.fullName;

  @override
  Position get position => player.position;

  @override
  int get age => profile?.age ?? 24;

  @override
  PlayerAttributes get attributes => player.attributes;
}

final class FreeAgentPlayerDossier extends CareerPlayerDossier {
  const FreeAgentPlayerDossier({
    required this.freeAgent,
    required this.currentYear,
    this.valuation,
    this.canOffer = false,
    this.onMakeOffer,
    this.developmentHistory = const [],
  });

  final PublicFreeAgentView freeAgent;
  @override
  final int currentYear;
  final MarketValuation? valuation;
  final bool canOffer;
  final VoidCallback? onMakeOffer;
  final List<
    ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})
  >
  developmentHistory;

  @override
  String get playerId => freeAgent.id.value;

  @override
  String get fullName => freeAgent.fullName;

  @override
  Position get position => freeAgent.position;

  @override
  int get age => freeAgent.age;

  @override
  PlayerAttributes get attributes => freeAgent.attributes;
}

final class DraftProspectPlayerDossier extends CareerPlayerDossier {
  const DraftProspectPlayerDossier({
    required this.prospect,
    required this.currentYear,
    this.canSelect = false,
    this.onSelectProspect,
    this.selectButtonLabel = 'Draft Prospect',
  });

  final PublicProspectScoutingView prospect;
  @override
  final int currentYear;
  final bool canSelect;
  final VoidCallback? onSelectProspect;
  final String selectButtonLabel;

  @override
  String get playerId => prospect.id.value;

  @override
  String get fullName => prospect.fullName;

  @override
  Position get position => prospect.position;

  @override
  int get age => prospect.age;

  @override
  PlayerAttributes get attributes => prospect.attributes;
}

final class CareerPlayerSeasonStats {
  CareerPlayerSeasonStats({
    required this.combined,
    required Map<String, SeasonPlayerTotals> teamStints,
    required Map<String, String> teamNames,
  }) : teamStints = Map.unmodifiable(teamStints),
       teamNames = Map.unmodifiable(teamNames);

  final SeasonPlayerTotals combined;
  final Map<String, SeasonPlayerTotals> teamStints;
  final Map<String, String> teamNames;
}

/// Derives combined season totals and team stints from recorded game lines.
CareerPlayerSeasonStats? computeRegularSeasonPlayerStats({
  required RegularSeasonState? seasonState,
  required String playerId,
  required String currentTeamId,
  required Map<String, String> teamNames,
}) {
  if (seasonState == null || seasonState.gameResults.isEmpty) return null;
  var combined = SeasonPlayerTotals.initial(
    playerId: playerId,
    teamId: currentTeamId,
  );
  final teamStints = <String, SeasonPlayerTotals>{};
  for (final result in seasonState.gameResults.values) {
    final line = result.summary.playerLines[playerId];
    if (line == null) continue;
    combined = combined.applyGame(line);
    final stint =
        teamStints[line.teamId] ??
        SeasonPlayerTotals.initial(playerId: playerId, teamId: line.teamId);
    teamStints[line.teamId] = stint.applyGame(line);
  }
  if (combined.gamesPlayed == 0) return null;
  return CareerPlayerSeasonStats(
    combined: combined,
    teamStints: teamStints,
    teamNames: teamNames,
  );
}

/// Three-tab Hardwood Command player profile (`OVERVIEW`, `ATTRIBUTES`, `CONTRACT`).
class CareerPlayerProfileScreen extends StatefulWidget {
  const CareerPlayerProfileScreen({
    super.key,
    required this.dossier,
    this.initialTabIndex = 0,
    this.controller,
  });

  final CareerPlayerDossier dossier;
  final int initialTabIndex;
  final GmCareerController? controller;

  @override
  State<CareerPlayerProfileScreen> createState() =>
      _CareerPlayerProfileScreenState();
}

class _CareerPlayerProfileScreenState extends State<CareerPlayerProfileScreen> {
  late int _tabIndex = widget.initialTabIndex.clamp(0, 2);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dossier = widget.dossier;

    return Scaffold(
      key: ValueKey('career-player-profile-${dossier.playerId}'),
      backgroundColor: t.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, t, dossier),
            _buildTabBar(t),
            Expanded(
              child: switch (_tabIndex) {
                0 => _OverviewTab(dossier: dossier),
                1 => _AttributesTab(attributes: dossier.attributes),
                _ => _ContractTab(
                  dossier: dossier,
                  controller: widget.controller,
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    HardwoodCommandTokens t,
    CareerPlayerDossier dossier,
  ) {
    final type = context.typeScale;
    final c = context.componentTokens;
    final ovr = dossier.attributes.overallRating;
    final identity = switch (dossier) {
      RosteredPlayerDossier(:final team) => HardwoodFranchiseCatalog.forTeamId(
        team.id.value,
        fallbackName: team.name,
        fallbackAbbreviation: team.abbreviation,
      ),
      _ => context.franchiseTheme.identity,
    };
    final portraitStyle =
        HardwoodPortraitStyle.values[dossier.playerId.hashCode.abs() %
            HardwoodPortraitStyle.values.length];
    final jerseyNumber = (dossier.playerId.hashCode.abs() % 98) + 1;
    final subtitleParts = <String>[
      dossier.position.shortName,
      'Age ${dossier.age}',
      switch (dossier) {
        RosteredPlayerDossier(:final team, :final category) =>
          '${team.abbreviation} • ${category.displayName}',
        FreeAgentPlayerDossier() => 'Free Agent',
        DraftProspectPlayerDossier(:final prospect) =>
          'Proj. #${prospect.projectedRank}',
      },
    ];

    return Container(
      padding: EdgeInsets.fromLTRB(
        t.space300,
        t.space200,
        t.space300,
        t.space300,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [identity.matchupSurface, t.bgCanvas],
        ),
        border: Border(
          bottom: BorderSide(color: t.accentPrimary, width: t.borderAccent),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: 8,
            top: -10,
            child: ExcludeSemantics(
              child: Text(
                '$jerseyNumber',
                style: type.gameWordmark.copyWith(
                  fontSize: 72,
                  color: t.textPrimary.withValues(
                    alpha: c.playerWatermarkOpacity,
                  ),
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppPressable(
                key: const ValueKey('player-profile-back'),
                minWidth: t.touchMin,
                minHeight: t.touchMin,
                semanticLabel: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                child: Container(
                  width: t.touchMin,
                  height: t.touchMin,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.bgElevated,
                    borderRadius: BorderRadius.circular(t.radiusControl),
                    border: Border.all(color: t.borderSubtle),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: t.textPrimary,
                    size: 20,
                  ),
                ),
              ),
              SizedBox(width: t.space200),
              HardwoodPlayerPortrait(
                identity: identity,
                jerseyNumber: jerseyNumber,
                style: portraitStyle,
                size: 46,
              ),
              SizedBox(width: t.space200),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dossier.fullName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.playerName.copyWith(color: t.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' • '),
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space200),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$ovr',
                    style: type.overallRating.copyWith(color: t.accentPrimary),
                  ),
                  Text(
                    'OVR',
                    style: type.secondaryLabel.copyWith(
                      color: t.textSecondary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(HardwoodCommandTokens t) {
    const tabs = [
      (label: 'OVERVIEW', key: ValueKey('player-tab-overview')),
      (label: 'ATTRIBUTES', key: ValueKey('player-tab-attributes')),
      (label: 'CONTRACT', key: ValueKey('player-tab-contract')),
    ];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space300,
        vertical: t.space200,
      ),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            if (i > 0) SizedBox(width: t.space200),
            Expanded(
              child: AppPressable(
                key: tabs[i].key,
                minHeight: t.touchMin,
                semanticLabel: '${tabs[i].label} tab',
                onPressed: () => setState(() => _tabIndex = i),
                child: Container(
                  constraints: BoxConstraints(minHeight: t.touchMin),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: _tabIndex == i ? t.accentSecondaryBg : t.bgElevated,
                    borderRadius: BorderRadius.circular(t.radiusMd),
                    border: Border.all(
                      color: _tabIndex == i
                          ? t.accentSecondary
                          : t.borderSubtle,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tabs[i].label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _tabIndex == i
                            ? t.accentSecondaryFg
                            : t.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.dossier});

  final CareerPlayerDossier dossier;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final attrs = dossier.attributes;
    final offenseAvg =
        ((attrs.insideScoring +
                    attrs.midrange +
                    attrs.threePoint +
                    attrs.freeThrow +
                    attrs.passing +
                    attrs.ballHandling) /
                6.0)
            .round();
    final defenseAvg =
        ((attrs.perimeterDefense + attrs.interiorDefense + attrs.rebounding) /
                3.0)
            .round();
    final physicalAvg =
        ((attrs.athleticism + attrs.stamina + attrs.basketballIQ) / 3.0)
            .round();

    return ListView(
      key: const ValueKey('player-overview-content'),
      padding: EdgeInsets.all(t.space300),
      children: [
        // Identity & Career Status Card
        _sectionCard(
          t,
          title: 'PLAYER IDENTITY & STATUS',
          child: Wrap(
            spacing: t.space400,
            runSpacing: t.space300,
            children: [
              _statTile(t, 'Position', dossier.position.fullName),
              _statTile(t, 'Age', '${dossier.age}'),
              _statTile(t, 'Overall', '${attrs.overallRating}'),
              ...switch (dossier) {
                RosteredPlayerDossier(
                  :final team,
                  :final category,
                  :final profile,
                ) =>
                  [
                    _statTile(t, 'Franchise', team.name),
                    _statTile(t, 'Roster Status', category.displayName),
                    if (profile != null) ...[
                      _statTile(t, 'Potential', '${profile.potential}'),
                      _statTile(
                        t,
                        'Trajectory',
                        profile.trajectory.displayName,
                      ),
                    ],
                  ],
                FreeAgentPlayerDossier(:final valuation) => [
                  _statTile(t, 'Status', 'Free Agent'),
                  if (valuation != null) ...[
                    _statTile(
                      t,
                      'Est. Market Value',
                      moneySpan(context, valuation.estimatedAnnualSalary),
                    ),
                    _statTile(
                      t,
                      'Expected Role',
                      valuation.expectedRole.displayName,
                    ),
                  ],
                ],
                DraftProspectPlayerDossier(:final prospect) => [
                  _statTile(t, 'Status', 'Draft Prospect'),
                  _statTile(t, 'Projected Rank', '#${prospect.projectedRank}'),
                  _statTile(
                    t,
                    'Scouted Potential',
                    '${prospect.estimatedPotentialGrade} (${prospect.estimatedPotentialRange})',
                  ),
                ],
              },
            ],
          ),
        ),
        SizedBox(height: t.space300),

        // Summary Rating Pillars
        _sectionCard(
          t,
          title: 'RATING PILLARS',
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scaled = MediaQuery.textScalerOf(context).scale(14) > 20;
              if (constraints.maxWidth < 310 || scaled) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _pillarBox(t, 'OFFENSE', offenseAvg),
                    SizedBox(height: t.space200),
                    _pillarBox(t, 'DEFENSE', defenseAvg),
                    SizedBox(height: t.space200),
                    _pillarBox(t, 'PHYS / IQ', physicalAvg),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: _pillarBox(t, 'OFFENSE', offenseAvg)),
                  SizedBox(width: t.space200),
                  Expanded(child: _pillarBox(t, 'DEFENSE', defenseAvg)),
                  SizedBox(width: t.space200),
                  Expanded(child: _pillarBox(t, 'PHYS / IQ', physicalAvg)),
                ],
              );
            },
          ),
        ),
        SizedBox(height: t.space300),

        // Season Statistics Card
        _buildSeasonStatsCard(t),
        SizedBox(height: t.space300),
        _buildDevelopmentHistoryCard(context, t),

        if (dossier case FreeAgentPlayerDossier(
          :final canOffer,
          :final onMakeOffer,
        ) when canOffer && onMakeOffer != null) ...[
          SizedBox(height: t.space300),
          HardwoodPrimaryCta(
            key: const ValueKey('player-profile-make-offer'),
            label: 'Make Contract Offer',
            icon: Icons.edit_document,
            onPressed: () {
              Navigator.of(context).pop();
              onMakeOffer();
            },
          ),
        ],

        if (dossier case DraftProspectPlayerDossier(
          :final canSelect,
          :final onSelectProspect,
          :final selectButtonLabel,
        ) when canSelect && onSelectProspect != null) ...[
          SizedBox(height: t.space300),
          HardwoodPrimaryCta(
            key: const ValueKey('player-profile-draft-prospect'),
            label: selectButtonLabel,
            icon: Icons.how_to_reg_rounded,
            onPressed: () {
              Navigator.of(context).pop();
              onSelectProspect();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSeasonStatsCard(HardwoodCommandTokens t) {
    final dossierStats = switch (dossier) {
      RosteredPlayerDossier(:final seasonStats) => seasonStats,
      _ => null,
    };
    final SeasonPlayerTotals? totals =
        dossierStats?.combined ??
        switch (dossier) {
          RosteredPlayerDossier(:final seasonTotals) => seasonTotals,
          _ => null,
        };

    if (totals == null || totals.gamesPlayed == 0) {
      return _sectionCard(
        t,
        title: 'SEASON ${dossier.currentYear} STATISTICS',
        child: Text(
          'No regular-season games played in Season ${dossier.currentYear}.',
          style: TextStyle(color: t.textSecondary, fontSize: 13.5),
        ),
      );
    }

    return _sectionCard(
      t,
      title:
          'SEASON ${dossier.currentYear} PER-GAME AVERAGES'
          '${dossierStats == null ? '' : ' • ALL TEAMS'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: t.space400,
            runSpacing: t.space300,
            children: [
              _statTile(t, 'GP', '${totals.gamesPlayed}'),
              _statTile(t, 'MPG', totals.minutesPerGame.toStringAsFixed(1)),
              _statTile(t, 'PPG', totals.pointsPerGame.toStringAsFixed(1)),
              _statTile(t, 'RPG', totals.reboundsPerGame.toStringAsFixed(1)),
              _statTile(t, 'APG', totals.assistsPerGame.toStringAsFixed(1)),
              _statTile(t, 'SPG', totals.stealsPerGame.toStringAsFixed(1)),
              _statTile(t, 'BPG', totals.blocksPerGame.toStringAsFixed(1)),
              _statTile(
                t,
                'FG%',
                totals.fieldGoalPercentage == null
                    ? '—'
                    : '${(totals.fieldGoalPercentage! * 100).toStringAsFixed(1)}%',
              ),
              _statTile(
                t,
                '3P%',
                totals.threePointPercentage == null
                    ? '—'
                    : '${(totals.threePointPercentage! * 100).toStringAsFixed(1)}%',
              ),
              _statTile(
                t,
                'FT%',
                totals.freeThrowPercentage == null
                    ? '—'
                    : '${(totals.freeThrowPercentage! * 100).toStringAsFixed(1)}%',
              ),
            ],
          ),
          if (dossierStats case final stats?
              when stats.teamStints.length > 1) ...[
            SizedBox(height: t.space300),
            Text(
              'TEAM STINTS',
              style: TextStyle(
                color: t.textSecondary,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
            SizedBox(height: t.space200),
            for (final entry in stats.teamStints.entries)
              Padding(
                padding: EdgeInsets.only(bottom: t.space100),
                child: Text(
                  '${stats.teamNames[entry.key] ?? entry.key}: '
                  '${entry.value.gamesPlayed} GP • '
                  '${entry.value.pointsPerGame.toStringAsFixed(1)} PPG • '
                  '${entry.value.reboundsPerGame.toStringAsFixed(1)} RPG • '
                  '${entry.value.assistsPerGame.toStringAsFixed(1)} APG',
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _pillarBox(HardwoodCommandTokens t, String label, int value) {
    return Container(
      padding: EdgeInsets.all(t.space200),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: t.accentSecondary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDevelopmentHistoryCard(
    BuildContext context,
    HardwoodCommandTokens t,
  ) {
    final List<
      ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry})
    >?
    history = switch (dossier) {
      RosteredPlayerDossier(:final developmentHistory) => developmentHistory,
      FreeAgentPlayerDossier(:final developmentHistory) => developmentHistory,
      DraftProspectPlayerDossier() => null,
    };
    if (history == null) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const ValueKey('player-profile-development-history'),
      width: double.infinity,
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_up_rounded, size: 16, color: t.accentPrimary),
              const SizedBox(width: 6),
              Text(
                'DEVELOPMENT HISTORY',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          SizedBox(height: t.space200),
          if (history.isEmpty)
            Text(
              'No recorded offseason development transitions yet. Historical '
              'records begin after the first completed season rollover.',
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            )
          else ...[
            Builder(
              builder: (context) {
                final latest = history.last;
                final delta = latest.entry.overallDelta;
                final color = PlayerDevelopmentUiHelpers.deltaColor(t, delta);
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(t.radiusMd),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Latest: Y${latest.seasonYear}->Y${latest.seasonYear + 1}',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${PlayerDevelopmentUiHelpers.signedOvr(delta)} '
                        '(OVR ${latest.entry.previousOverall}'
                        '->${latest.entry.updatedOverall})',
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (history.length >= 2) ...[
              SizedBox(height: t.space200),
              Text(
                'OVR PROGRESSION',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _progressionChip(
                    t,
                    'Y${history.first.seasonYear} Base',
                    '${history.first.entry.previousOverall}',
                    t.textSecondary,
                  ),
                  for (final item in history)
                    _progressionChip(
                      t,
                      'Y${item.seasonYear + 1}',
                      '${item.entry.updatedOverall}',
                      PlayerDevelopmentUiHelpers.deltaColor(
                        t,
                        item.entry.overallDelta,
                      ),
                    ),
                ],
              ),
            ],
            SizedBox(height: t.space200),
            for (var i = 0; i < history.length; i++) ...[
              if (i > 0) Divider(color: t.borderSubtle, height: 14),
              _buildHistoryRow(context, t, history[i]),
            ],
            SizedBox(height: t.space200),
            Text(
              'Chronological offseason transitions (earliest to latest). '
              'Tap any season to inspect all 12 attribute changes.',
              style: TextStyle(color: t.textSecondary, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _progressionChip(
    HardwoodCommandTokens t,
    String label,
    String value,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryRow(
    BuildContext context,
    HardwoodCommandTokens t,
    ({int seasonYear, int policyVersion, PlayerDevelopmentEntry entry}) item,
  ) {
    final entry = item.entry;
    final delta = entry.overallDelta;
    final color = PlayerDevelopmentUiHelpers.deltaColor(t, delta);
    final teamLabel = switch (entry.population) {
      DevelopmentPopulation.rostered => entry.teamId?.value ?? 'Rostered',
      DevelopmentPopulation.freeAgent => 'Free Agent',
      DevelopmentPopulation.unsignedProspect => 'Unsigned Rights',
    };
    return InkWell(
      key: ValueKey('player-dev-history-y${item.seasonYear}'),
      onTap: () => PlayerDevelopmentUiHelpers.showEntryDetailSheet(
        context,
        seasonYear: item.seasonYear,
        policyVersion: item.policyVersion,
        entry: entry,
        teamLabel: teamLabel,
      ),
      borderRadius: BorderRadius.circular(t.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Y${item.seasonYear} -> Y${item.seasonYear + 1} '
                    '(Age ${entry.preAgingAge})',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'OVR ${entry.previousOverall} -> ${entry.updatedOverall} '
                    '· $teamLabel',
                    style: TextStyle(color: t.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(t.radiusSm),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Text(
                PlayerDevelopmentUiHelpers.signedOvr(delta),
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: t.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _AttributesTab extends StatelessWidget {
  const _AttributesTab({required this.attributes});

  final PlayerAttributes attributes;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return ListView(
      key: const ValueKey('player-attributes-content'),
      padding: EdgeInsets.all(t.space300),
      children: [
        _sectionCard(
          t,
          title: 'OFFENSE',
          child: Column(
            children: [
              _attributeBar(t, 'Inside Scoring', attributes.insideScoring),
              _attributeBar(t, 'Midrange', attributes.midrange),
              _attributeBar(t, 'Three-Point', attributes.threePoint),
              _attributeBar(t, 'Free Throw', attributes.freeThrow),
              _attributeBar(t, 'Passing', attributes.passing),
              _attributeBar(
                t,
                'Ball Handling',
                attributes.ballHandling,
                isLast: true,
              ),
            ],
          ),
        ),
        SizedBox(height: t.space300),
        _sectionCard(
          t,
          title: 'DEFENSE',
          child: Column(
            children: [
              _attributeBar(
                t,
                'Perimeter Defense',
                attributes.perimeterDefense,
              ),
              _attributeBar(t, 'Interior Defense', attributes.interiorDefense),
              _attributeBar(
                t,
                'Rebounding',
                attributes.rebounding,
                isLast: true,
              ),
            ],
          ),
        ),
        SizedBox(height: t.space300),
        _sectionCard(
          t,
          title: 'PHYSICAL & MENTAL',
          child: Column(
            children: [
              _attributeBar(t, 'Athleticism', attributes.athleticism),
              _attributeBar(t, 'Stamina', attributes.stamina),
              _attributeBar(
                t,
                'Basketball IQ',
                attributes.basketballIQ,
                isLast: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _attributeBar(
    HardwoodCommandTokens t,
    String label,
    int value, {
    bool isLast = false,
  }) {
    final color = value >= 80
        ? t.statusSuccessFg
        : value >= 65
        ? t.accentSecondary
        : value >= 50
        ? t.accentPrimary
        : t.statusWarningFg;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : t.space200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: t.space200),
              Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(t.radiusPill),
            child: LinearProgressIndicator(
              value: (value.clamp(0, 100)) / 100.0,
              minHeight: 7,
              backgroundColor: t.bgElevated,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContractTab extends StatelessWidget {
  const _ContractTab({required this.dossier, this.controller});

  final CareerPlayerDossier dossier;
  final GmCareerController? controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final ctrl = controller;
    final d = dossier;
    if (ctrl != null && d is RosteredPlayerDossier && d.isUserTeam) {
      return ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final liveCareer = ctrl.career;
          final liveContract = liveCareer?.finances.contractForPlayer(
            d.player.id,
          );
          final liveSchedule = (liveCareer != null && liveContract != null)
              ? liveCareer.finances.scheduleFor(liveContract.id)
              : null;
          final liveFutureExt = liveCareer?.finances.futureExtensionForPlayer(
            d.player.id,
            liveCareer.currentYear,
          );
          final liveFutureSchedule =
              (liveCareer != null && liveFutureExt != null)
              ? liveCareer.finances.scheduleFor(liveFutureExt.id)
              : null;
          return _buildRosteredContract(
            context,
            t,
            contract: liveContract ?? d.contract,
            schedule: liveSchedule ?? d.schedule,
            category: d.category,
            currentYear: liveCareer?.currentYear ?? d.currentYear,
            rosteredDossier: d,
            liveCareer: liveCareer,
            futureExtension: liveFutureExt,
            futureExtensionSchedule: liveFutureSchedule,
          );
        },
      );
    }

    return switch (dossier) {
      RosteredPlayerDossier(
        :final contract,
        :final schedule,
        :final category,
        :final currentYear,
      ) =>
        _buildRosteredContract(
          context,
          t,
          contract: contract,
          schedule: schedule,
          category: category,
          currentYear: currentYear,
          rosteredDossier: dossier as RosteredPlayerDossier,
        ),
      FreeAgentPlayerDossier(
        :final valuation,
        :final canOffer,
        :final onMakeOffer,
      ) =>
        ListView(
          key: const ValueKey('player-contract-content'),
          padding: EdgeInsets.all(t.space300),
          children: [
            _sectionCard(
              t,
              title: 'FREE AGENCY CONTRACT STATUS',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unsigned Free Agent — no active franchise contract.',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (valuation != null) ...[
                    SizedBox(height: t.space300),
                    Wrap(
                      spacing: t.space400,
                      runSpacing: t.space200,
                      children: [
                        _statTile(
                          t,
                          'Est. Annual Salary',
                          moneySpan(context, valuation.estimatedAnnualSalary),
                        ),
                        _statTile(
                          t,
                          'Acceptable Range',
                          TextSpan(
                            children: [
                              moneySpan(context, valuation.acceptableMinimum),
                              const TextSpan(text: ' – '),
                              moneySpan(context, valuation.acceptableMaximum),
                            ],
                          ),
                        ),
                        _statTile(
                          t,
                          'Preferred Term',
                          '${valuation.preferredDurationYears} yr(s)',
                        ),
                        _statTile(
                          t,
                          'Expected Role',
                          valuation.expectedRole.displayName,
                        ),
                      ],
                    ),
                  ],
                  if (canOffer && onMakeOffer != null) ...[
                    SizedBox(height: t.space300),
                    HardwoodPrimaryCta(
                      label: 'Make Contract Offer',
                      icon: Icons.edit_document,
                      onPressed: () {
                        Navigator.of(context).pop();
                        onMakeOffer();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      DraftProspectPlayerDossier(:final prospect) => ListView(
        key: const ValueKey('player-contract-content'),
        padding: EdgeInsets.all(t.space300),
        children: [
          _sectionCard(
            t,
            title: 'ROOKIE SCALE ELIGIBILITY',
            child: Text(
              'Draft Prospect (Projected #${prospect.projectedRank}). '
              'Contract terms are assigned by draft-slot rookie scale upon '
              'signing after the Rookie Draft.',
              style: TextStyle(color: t.textSecondary, fontSize: 14),
            ),
          ),
        ],
      ),
    };
  }

  Widget _buildRosteredContract(
    BuildContext context,
    HardwoodCommandTokens t, {
    required PlayerContract? contract,
    required ContractFinancials? schedule,
    required RosterCategory category,
    required int currentYear,
    required RosteredPlayerDossier rosteredDossier,
    GmCareer? liveCareer,
    PlayerContract? futureExtension,
    ContractFinancials? futureExtensionSchedule,
  }) {
    if (contract == null) {
      return ListView(
        key: const ValueKey('player-contract-content'),
        padding: EdgeInsets.all(t.space300),
        children: [
          _sectionCard(
            t,
            title: 'CONTRACT DETAILS',
            child: Text(
              'No active contract record found for Season $currentYear.',
              style: TextStyle(color: t.textSecondary, fontSize: 14),
            ),
          ),
        ],
      );
    }

    final remainingYears =
        (contract.startYear + contract.durationYears) - currentYear;
    final currentSalary = schedule?.salaryForYear(currentYear);

    return ListView(
      key: const ValueKey('player-contract-content'),
      padding: EdgeInsets.all(t.space300),
      children: [
        _sectionCard(
          t,
          title: 'CONTRACT TERMS',
          child: Wrap(
            spacing: t.space400,
            runSpacing: t.space300,
            children: [
              _statTile(t, 'Roster Category', category.displayName),
              _statTile(
                t,
                'Source',
                CareerUiLabels.contractSource(contract.source),
              ),
              _statTile(
                t,
                'Season $currentYear Salary',
                currentSalary == null
                    ? 'N/A'
                    : moneySpan(context, currentSalary),
              ),
              _statTile(
                t,
                'Remaining Years',
                remainingYears > 0 ? '$remainingYears yr(s)' : 'Expiring',
              ),
              _statTile(
                t,
                'Term',
                '${contract.startYear}–${contract.startYear + contract.durationYears - 1} (${contract.durationYears} yr)',
              ),
              if (schedule != null)
                _statTile(
                  t,
                  'Guaranteed Years',
                  '${schedule.guaranteedYears} of ${contract.durationYears}',
                ),
            ],
          ),
        ),
        if (schedule != null) ...[
          SizedBox(height: t.space300),
          _sectionCard(
            t,
            title: 'ANNUAL SALARY SCHEDULE',
            child: Column(
              children: [
                for (var i = 0; i < schedule.annualSalaries.length; i++) ...[
                  _salaryScheduleRow(
                    t,
                    year: contract.startYear + i,
                    salary: schedule.annualSalaries[i],
                    isCurrentYear: contract.startYear + i == currentYear,
                    isGuaranteed: i < schedule.guaranteedYears,
                    isLast: i == schedule.annualSalaries.length - 1,
                  ),
                ],
              ],
            ),
          ),
        ],
        if (futureExtension != null && futureExtensionSchedule != null) ...[
          SizedBox(height: t.space300),
          _sectionCard(
            t,
            title: 'SIGNED FUTURE EXTENSION',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: t.space400,
                  runSpacing: t.space200,
                  children: [
                    _statTile(
                      t,
                      'Effective Season',
                      'Season ${futureExtension.startYear}',
                    ),
                    _statTile(
                      t,
                      'Additional Term',
                      '${futureExtension.durationYears} yr(s)',
                    ),
                    _statTile(
                      t,
                      'Guaranteed Years',
                      '${futureExtensionSchedule.guaranteedYears} of '
                          '${futureExtension.durationYears}',
                    ),
                  ],
                ),
                SizedBox(height: t.space200),
                for (
                  var i = 0;
                  i < futureExtensionSchedule.annualSalaries.length;
                  i++
                )
                  _salaryScheduleRow(
                    t,
                    year: futureExtension.startYear + i,
                    salary: futureExtensionSchedule.annualSalaries[i],
                    isCurrentYear: false,
                    isGuaranteed: i < futureExtensionSchedule.guaranteedYears,
                    isLast:
                        i == futureExtensionSchedule.annualSalaries.length - 1,
                  ),
              ],
            ),
          ),
        ],
        if (controller != null &&
            rosteredDossier.isUserTeam &&
            liveCareer != null) ...[
          SizedBox(height: t.space300),
          _buildContractActionsSection(
            context,
            t,
            career: liveCareer,
            player: rosteredDossier.player,
            contract: contract,
            category: category,
          ),
        ],
      ],
    );
  }

  Widget _buildContractActionsSection(
    BuildContext context,
    HardwoodCommandTokens t, {
    required GmCareer career,
    required Player player,
    required PlayerContract contract,
    required RosterCategory category,
  }) {
    final ctrl = controller!;
    final remainingAttempts = career.extensionOfferLedger.remainingAttempts(
      player.id,
      career.currentYear,
    );
    final extPreview = ctrl.prepareContractExtension(
      playerId: player.id,
      additionalYears: 1,
      firstYearSalary: category == RosterCategory.twoWay
          ? FinancialRules.twoWaySalary
          : FinancialRules.minimumSalary,
    );
    final relPreview = ctrl.preparePlayerRelease(playerId: player.id);

    return _sectionCard(
      t,
      title: 'CONTRACT MANAGEMENT',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Remaining extension offers this season: '
            '$remainingAttempts / ${ExtensionOfferLedger.maxAttemptsPerPlayerPerSeason}',
            key: const ValueKey('extension-attempts-remaining'),
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: t.space200),
          Wrap(
            spacing: t.space200,
            runSpacing: t.space200,
            children: [
              ElevatedButton(
                key: const ValueKey('extend-contract-button'),
                onPressed: extPreview.isEligible
                    ? () => showDialog<void>(
                        context: context,
                        builder: (_) => _ContractExtensionDialog(
                          controller: ctrl,
                          player: player,
                          category: category,
                          activeContract: contract,
                        ),
                      )
                    : null,
                child: const Text('Extend Contract'),
              ),
              OutlinedButton(
                key: const ValueKey('release-player-button'),
                onPressed: relPreview.isEligible
                    ? () => showDialog<void>(
                        context: context,
                        builder: (_) => _PlayerReleaseDialog(
                          controller: ctrl,
                          player: player,
                          preview: relPreview,
                          onReleased: () {
                            if (context.mounted) {
                              Navigator.of(context).maybePop();
                            }
                          },
                        ),
                      )
                    : null,
                child: const Text('Release Player'),
              ),
            ],
          ),
          if (!extPreview.isEligible) ...[
            SizedBox(height: t.space200),
            Text(
              'Extension unavailable: ${extPreview.explanation}',
              key: const ValueKey('extension-ineligible-reason'),
              style: TextStyle(color: t.textMuted, fontSize: 12.5),
            ),
          ],
          if (!relPreview.isEligible) ...[
            SizedBox(height: t.space100),
            Text(
              'Release unavailable: ${relPreview.explanation}',
              key: const ValueKey('release-ineligible-reason'),
              style: TextStyle(color: t.textMuted, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _salaryScheduleRow(
    HardwoodCommandTokens t, {
    required int year,
    required int salary,
    required bool isCurrentYear,
    required bool isGuaranteed,
    required bool isLast,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: t.space200,
        horizontal: t.space200,
      ),
      margin: EdgeInsets.only(bottom: isLast ? 0 : t.space100),
      decoration: BoxDecoration(
        color: isCurrentYear ? t.accentPrimaryTint : t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusSm),
        border: Border.all(
          color: isCurrentYear ? t.borderActive : t.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Season $year${isCurrentYear ? ' (Current)' : ''}',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 13.5,
                    fontWeight: isCurrentYear
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: t.space200),
              MoneyAmount(
                salary,
                style: TextStyle(
                  color: isCurrentYear ? t.accentPrimary : t.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            isGuaranteed ? 'Guaranteed' : 'Non-Guaranteed',
            style: TextStyle(
              color: isGuaranteed ? t.statusSuccessFg : t.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _sectionCard(
  HardwoodCommandTokens t, {
  required String title,
  required Widget child,
}) {
  return Container(
    padding: EdgeInsets.all(t.space300),
    decoration: BoxDecoration(
      color: t.bgSurface,
      borderRadius: BorderRadius.circular(t.radiusLg),
      border: Border.all(color: t.borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        SizedBox(height: t.space300),
        child,
      ],
    ),
  );
}

/// [value] is a plain `String` or an [InlineSpan] (money via [moneySpan]).
Widget _statTile(HardwoodCommandTokens t, String label, Object value) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: TextStyle(
          color: t.textMuted,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
      const SizedBox(height: 2),
      Text.rich(
        value is InlineSpan ? value : TextSpan(text: value as String),
        style: TextStyle(
          color: t.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

class _ContractExtensionDialog extends StatefulWidget {
  const _ContractExtensionDialog({
    required this.controller,
    required this.player,
    required this.category,
    required this.activeContract,
  });

  final GmCareerController controller;
  final Player player;
  final RosterCategory category;
  final PlayerContract activeContract;

  @override
  State<_ContractExtensionDialog> createState() =>
      _ContractExtensionDialogState();
}

class _ContractExtensionDialogState extends State<_ContractExtensionDialog> {
  late int _years = 1;
  late final TextEditingController _salaryController;
  String? _statusMessage;
  bool _submitting = false;
  int _submissionSeq = 0;

  bool get _isTwoWay => widget.category == RosterCategory.twoWay;
  int get _maxYears => FinancialRules.maxDurationForCategory(widget.category);

  int get _salary => _isTwoWay
      ? FinancialRules.twoWaySalary
      : (int.tryParse(_salaryController.text.trim()) ?? 0);

  @override
  void initState() {
    super.initState();
    _salaryController = TextEditingController(
      text:
          (_isTwoWay
                  ? FinancialRules.twoWaySalary
                  : FinancialRules.minimumSalary)
              .toString(),
    );
  }

  @override
  void dispose() {
    _salaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final preview = widget.controller.prepareContractExtension(
      playerId: widget.player.id,
      additionalYears: _years,
      firstYearSalary: _salary,
    );

    return AlertDialog(
      key: const ValueKey('contract-extension-dialog'),
      title: Text('Extend ${widget.player.fullName}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Original contract (${widget.activeContract.startYear}–'
                '${widget.activeContract.startYear + widget.activeContract.durationYears - 1}) '
                'remains unchanged. Remaining offers: ${preview.remainingAttempts}.',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              SizedBox(height: t.space200),
              Text(
                'Additional Years (1–$_maxYears)',
                style: TextStyle(
                  color: t.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: t.space100),
              Wrap(
                spacing: 8,
                children: [
                  for (var y = 1; y <= _maxYears; y++)
                    ChoiceChip(
                      key: ValueKey('ext-years-$y'),
                      label: Text('$y yr${y == 1 ? '' : 's'}'),
                      selected: _years == y,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() {
                              _years = y;
                              _statusMessage = null;
                            }),
                    ),
                ],
              ),
              SizedBox(height: t.space200),
              if (_isTwoWay)
                Text(
                  'Two-Way Extension Salary: '
                  '${FinancialRules.twoWaySalary} CU / yr (0 guaranteed years)',
                  style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                )
              else
                TextField(
                  key: const ValueKey('ext-salary-input'),
                  controller: _salaryController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Year-1 Extension Salary (CU)',
                    helperText:
                        'Standard range: 400–8,000 CU (+5% annual raises)',
                  ),
                  onChanged: (_) => setState(() => _statusMessage = null),
                ),
              SizedBox(height: t.space200),
              if (preview.annualSalaries.isNotEmpty) ...[
                Text(
                  'Effective Season: Season ${preview.extensionStartYear}',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Schedule: ${preview.annualSalaries.join(' / ')} CU • '
                  'Total: ${preview.totalCommitment} CU '
                  '(Guaranteed: ${preview.guaranteedAmount} CU)',
                  style: TextStyle(color: t.textSecondary, fontSize: 13),
                ),
                SizedBox(height: t.space100),
                for (final proj in preview.yearProjections)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Season ${proj.seasonYear}: Cap ${proj.projectedCapPayroll} / '
                      '${FinancialRules.salaryCap} CU '
                      '(Room ${proj.capRoomRemaining >= 0 ? '+${proj.capRoomRemaining}' : '${proj.capRoomRemaining}'}) • '
                      'Cash Payroll ${proj.projectedCashPayroll} CU',
                      style: TextStyle(
                        color: proj.capRoomRemaining < 0
                            ? t.accentSecondaryFg
                            : t.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                Text(
                  'Note: Projected cash uses current baseline revenue and is not guaranteed future revenue.',
                  style: TextStyle(color: t.textMuted, fontSize: 11.5),
                ),
              ],
              if (!preview.canSubmit) ...[
                SizedBox(height: t.space200),
                Text(
                  preview.explanation,
                  key: const ValueKey('ext-preview-error'),
                  style: TextStyle(
                    color: t.accentSecondaryFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (_statusMessage != null) ...[
                SizedBox(height: t.space200),
                Text(
                  _statusMessage!,
                  key: const ValueKey('ext-submission-status'),
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        ElevatedButton(
          key: const ValueKey('submit-extension-button'),
          onPressed: (_submitting || !preview.canSubmit)
              ? null
              : () async {
                  setState(() {
                    _submitting = true;
                    _statusMessage = null;
                  });
                  _submissionSeq++;
                  final subId =
                      'ui-ext-${widget.activeContract.id}-$_submissionSeq-${DateTime.now().microsecondsSinceEpoch}';
                  final navigator = Navigator.of(context);
                  try {
                    final res = await widget.controller.submitContractExtension(
                      playerId: widget.player.id,
                      additionalYears: _years,
                      firstYearSalary: _salary,
                      expectedActiveContractId: widget.activeContract.id,
                      submissionId: subId,
                    );
                    if (!mounted) return;
                    if (res.outcome == ExtensionSubmissionOutcome.accepted) {
                      navigator.pop();
                    } else {
                      setState(() {
                        _statusMessage = res.explanation;
                      });
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _statusMessage = '$e');
                    }
                  } finally {
                    if (mounted) {
                      setState(() => _submitting = false);
                    }
                  }
                },
          child: const Text('Submit Offer'),
        ),
      ],
    );
  }
}

class _PlayerReleaseDialog extends StatefulWidget {
  const _PlayerReleaseDialog({
    required this.controller,
    required this.player,
    required this.preview,
    required this.onReleased,
  });

  final GmCareerController controller;
  final Player player;
  final PlayerReleasePreview preview;
  final VoidCallback onReleased;

  @override
  State<_PlayerReleaseDialog> createState() => _PlayerReleaseDialogState();
}

class _PlayerReleaseDialogState extends State<_PlayerReleaseDialog> {
  bool _submitting = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = widget.preview;
    final capDelta = p.afterCapPayroll - p.beforeCapPayroll;
    final cashDelta = p.afterCashPayroll - p.beforeCashPayroll;

    return AlertDialog(
      key: const ValueKey('player-release-dialog'),
      title: Text('Release ${widget.player.fullName}?'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Active Contract: ${p.activeContractId}'
                '${p.futureExtensionContractId != null ? ' • Terminates Future Extension: ${p.futureExtensionContractId}' : ''}',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              SizedBox(height: t.space200),
              Text(
                'Current-Year Salary Retained: '
                '${p.retainedCurrentYearSalary} CU',
                style: TextStyle(
                  color: t.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (p.retainedFutureGuaranteedByYear.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Future Guaranteed Dead Salary: '
                  '${p.retainedFutureGuaranteedByYear.entries.map((e) => 'S${e.key}: ${e.value} CU').join(', ')}',
                  style: TextStyle(color: t.textSecondary, fontSize: 13),
                ),
              ] else ...[
                const SizedBox(height: 4),
                Text(
                  'Future Guaranteed Dead Salary: 0 CU',
                  style: TextStyle(color: t.textSecondary, fontSize: 13),
                ),
              ],
              SizedBox(height: t.space100),
              Text(
                'Cap Payroll: ${p.beforeCapPayroll} -> ${p.afterCapPayroll} CU '
                '(${capDelta >= 0 ? '+$capDelta' : '$capDelta'})',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              Text(
                'Cash Payroll: ${p.beforeCashPayroll} -> ${p.afterCashPayroll} CU '
                '(${cashDelta >= 0 ? '+$cashDelta' : '$cashDelta'})',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              SizedBox(height: t.space100),
              Text(
                'Roster Slot Freed: ${p.category?.displayName ?? 'Roster'} • '
                'Destination: Free Agency',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              Text(
                'Restriction: Your franchise cannot re-sign or trade back for '
                '${widget.player.fullName} this season.',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
              ),
              if (p.repairsManualRotation) ...[
                SizedBox(height: t.space200),
                Text(
                  'Warning: Releasing this player will reset your manual rotation to AUTO.',
                  key: const ValueKey('release-rotation-warning'),
                  style: TextStyle(
                    color: t.accentSecondaryFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (_error != null) ...[
                SizedBox(height: t.space200),
                Text(
                  _error!,
                  key: const ValueKey('release-dialog-error'),
                  style: TextStyle(color: t.accentSecondaryFg),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('cancel-release-button'),
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const ValueKey('confirm-release-button'),
          onPressed: _submitting
              ? null
              : () async {
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  final navigator = Navigator.of(context);
                  try {
                    final res = await widget.controller.submitPlayerRelease(
                      playerId: widget.player.id,
                      expectedActiveContractId: p.activeContractId!,
                      expectedFutureExtensionContractId:
                          p.futureExtensionContractId,
                      submissionId:
                          'ui-rel-${p.activeContractId}-${DateTime.now().microsecondsSinceEpoch}',
                    );
                    if (!mounted) return;
                    if (res.outcome == PlayerReleaseOutcome.accepted) {
                      navigator.pop();
                      widget.onReleased();
                    } else {
                      setState(() => _error = res.explanation);
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _error = '$e');
                    }
                  } finally {
                    if (mounted) {
                      setState(() => _submitting = false);
                    }
                  }
                },
          child: const Text('Confirm Release'),
        ),
      ],
    );
  }
}
