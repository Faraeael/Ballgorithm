import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_career_tab.dart';
import 'career_controller.dart';
import 'career_home_screen.dart';
import 'career_league_tab.dart';
import 'career_market_tab.dart';
import 'career_team_tab.dart';
import 'career_ui_labels.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';
import 'widgets/hardwood_editorial_components.dart';

/// Persistent 4-destination Hardwood navigation shell (`Home | My Team | Market | League`)
/// across all four GM Career phases (`openingOffseason`, `regularSeason`,
/// `playIn`, `playoffs`).
class CareerShellScaffold extends StatefulWidget {
  const CareerShellScaffold({
    super.key,
    required this.controller,
    required this.onReturnToMainMenu,
    this.initialTabIndex = 0,
  });

  final GmCareerController controller;
  final VoidCallback onReturnToMainMenu;
  final int initialTabIndex;

  @override
  State<CareerShellScaffold> createState() => _CareerShellScaffoldState();
}

class _CareerShellScaffoldState extends State<CareerShellScaffold> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTabIndex.clamp(0, 3);
  }

  void _selectTab(int index) {
    final bounded = index.clamp(0, 3);
    if (_selectedIndex == bounded) return;
    setState(() => _selectedIndex = bounded);
  }

  Future<void> _openCareerMenu(BuildContext context, GmCareer career) async {
    final t = context.tokens;
    final type = context.typeScale;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(t.radiusControl),
        ),
        side: BorderSide(color: t.borderSubtle),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(t.space400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${career.userTeam.name} • Season ${career.currentYear}',
                style: type.screenTitle.copyWith(color: t.textPrimary),
              ),
              SizedBox(height: t.space100),
              Text(
                '${CareerUiLabels.phaseName(career.phase)} • Offline Local Save',
                style: type.secondaryLabel.copyWith(color: t.textSecondary),
              ),
              SizedBox(height: t.space400),
              HardwoodSecondaryButton(
                key: const ValueKey('menu-open-career-history'),
                label: 'Career History & Trophy Cabinet',
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        backgroundColor: t.bgCanvas,
                        appBar: AppBar(
                          title: const Text('Career History & Trophy Cabinet'),
                        ),
                        body: CareerCareerTab(
                          controller: widget.controller,
                          onReturnToMainMenu: widget.onReturnToMainMenu,
                        ),
                      ),
                    ),
                  );
                },
              ),
              SizedBox(height: t.space200),
              HardwoodSecondaryButton(
                key: const ValueKey('return-to-main-menu-button'),
                label: 'Return to Main Menu',
                onPressed:
                    widget.controller.isLoading ||
                        widget.controller.isBatchSimulating
                    ? null
                    : () {
                        Navigator.of(sheetContext).pop();
                        widget.onReturnToMainMenu();
                      },
              ),
              SizedBox(height: t.space200),
              HardwoodSecondaryButton(
                label: 'Close Menu',
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selectedIndex != 0) {
          _selectTab(0);
        } else if (!widget.controller.isLoading &&
            !widget.controller.isBatchSimulating) {
          widget.onReturnToMainMenu();
        }
      },
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final career = widget.controller.career;
          if (career == null) {
            return Scaffold(
              backgroundColor: context.tokens.bgCanvas,
              body: const Center(child: CircularProgressIndicator()),
            );
          }

          final identity = HardwoodFranchiseCatalog.forTeamId(
            career.userFranchiseId.value,
            fallbackName: career.userTeam.name,
            fallbackAbbreviation: career.userTeam.abbreviation,
          );

          final body = IndexedStack(
            index: _selectedIndex,
            children: [
              CareerHomeScreen(
                controller: widget.controller,
                onSelectTab: _selectTab,
              ),
              CareerTeamTab(controller: widget.controller),
              CareerMarketTab(controller: widget.controller),
              CareerLeagueTab(
                controller: widget.controller,
                onReturnToMainMenu: widget.onReturnToMainMenu,
              ),
            ],
          );

          return Theme(
            data: buildHardwoodCommandTheme(franchise: identity),
            child: Builder(
              builder: (context) {
                final t = context.tokens;
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final useRail = constraints.maxWidth >= 600;
                    return Scaffold(
                      backgroundColor: t.bgCanvas,
                      body: SafeArea(
                        bottom: !useRail,
                        child: Column(
                          children: [
                            HardwoodFranchiseHeader(
                              identity: identity,
                              subtitle: _headerSubtitle(career),
                              menuButtonKey: const ValueKey(
                                'career-shell-menu-button',
                              ),
                              onMenuPressed:
                                  widget.controller.isLoading ||
                                      widget.controller.isBatchSimulating
                                  ? null
                                  : () => _openCareerMenu(context, career),
                            ),
                            Expanded(
                              child: useRail
                                  ? Row(
                                      children: [
                                        _buildNavigationRail(
                                          context,
                                          t,
                                          extended: constraints.maxWidth >= 960,
                                        ),
                                        VerticalDivider(
                                          width: 1,
                                          color: t.hairlineDivider,
                                        ),
                                        Expanded(child: body),
                                      ],
                                    )
                                  : body,
                            ),
                          ],
                        ),
                      ),
                      bottomNavigationBar: useRail
                          ? null
                          : HardwoodBottomNavBar(
                              selected:
                                  HardwoodNavDestination.values[_selectedIndex],
                              onSelected: (dest) => _selectTab(dest.index),
                              itemKeys: const <String>[
                                'nav-tab-home',
                                'nav-tab-team',
                                'nav-tab-market',
                                'nav-tab-league',
                              ],
                            ),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  String _headerSubtitle(GmCareer career) {
    final phaseLabel = CareerUiLabels.phaseName(career.phase);
    final season = career.regularSeasonState;
    if (season == null) {
      return 'Season ${career.currentYear} • $phaseLabel';
    }
    final ranked = season.standings.ranked;
    final idx = ranked.indexWhere(
      (row) => row.teamId == career.userFranchiseId,
    );
    if (idx == -1) {
      return 'Season ${career.currentYear} • Round ${season.completedRounds} of 82';
    }
    final row = ranked[idx];
    return 'Season ${career.currentYear} • Round ${season.completedRounds} of 82 • ${row.wins}–${row.losses} (#${idx + 1} of 30)';
  }

  static const _railMeta =
      <({String label, HardwoodNavDestination dest, String key})>[
        (label: 'Home', dest: HardwoodNavDestination.home, key: 'nav-tab-home'),
        (
          label: 'My Team',
          dest: HardwoodNavDestination.myTeam,
          key: 'nav-tab-team',
        ),
        (
          label: 'Market',
          dest: HardwoodNavDestination.market,
          key: 'nav-tab-market',
        ),
        (
          label: 'League',
          dest: HardwoodNavDestination.league,
          key: 'nav-tab-league',
        ),
      ];

  Widget _buildNavigationRail(
    BuildContext context,
    HardwoodCommandTokens t, {
    required bool extended,
  }) {
    final type = context.typeScale;
    return NavigationRail(
      backgroundColor: t.bgSurface,
      selectedIndex: _selectedIndex,
      extended: extended,
      onDestinationSelected: _selectTab,
      indicatorColor: t.accentPrimaryTint,
      selectedLabelTextStyle: type.secondaryLabel.copyWith(
        color: t.accentPrimary,
        fontWeight: FontWeight.w800,
      ),
      unselectedLabelTextStyle: type.secondaryLabel.copyWith(
        color: t.textSecondary,
      ),
      destinations: [
        for (final item in _railMeta)
          NavigationRailDestination(
            icon: KeyedSubtree(
              key: ValueKey(item.key),
              child: HardwoodNavIcon(
                destination: item.dest,
                color: t.textSecondary,
              ),
            ),
            selectedIcon: KeyedSubtree(
              key: ValueKey(item.key),
              child: HardwoodNavIcon(
                destination: item.dest,
                color: t.accentPrimary,
              ),
            ),
            label: Text(item.label),
          ),
      ],
    );
  }
}
