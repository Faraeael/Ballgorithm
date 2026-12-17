import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_career_tab.dart';
import 'career_controller.dart';
import 'career_ui_labels.dart';
import 'league_readiness_screen.dart';
import 'league_transactions_screen.dart';
import 'play_in_tournament_screen.dart';
import 'playoff_tournament_screen.dart';
import 'regular_season_results_screen.dart';
import 'regular_season_schedule_screen.dart';
import 'widgets/hardwood_components.dart';
import 'widgets/hardwood_editorial_components.dart';

/// League destination connecting standings, schedule, results, postseason,
/// transactions, and Franchise Legacy (Career History & Trophy Cabinet).
class CareerLeagueTab extends StatelessWidget {
  const CareerLeagueTab({
    super.key,
    required this.controller,
    this.onReturnToMainMenu,
  });

  final GmCareerController controller;
  final VoidCallback? onReturnToMainMenu;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final career = controller.career;
    if (career == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final season = career.regularSeasonState;
    final readiness = LeagueReadinessReport.fromCareer(career);

    return ListView(
      key: const ValueKey('career-league-tab'),
      padding: EdgeInsets.all(t.space400),
      children: [
        HardwoodSectionHeading(
          title:
              'Season ${career.currentYear} • ${CareerUiLabels.phaseName(career.phase)}',
        ),
        if (season == null) ...[
          Text(
            'Regular season standings and schedule unlock after tip-off.',
            style: type.bodyText.copyWith(color: t.textSecondary),
          ),
          SizedBox(height: t.space300),
          HardwoodSecondaryButton(
            key: const ValueKey('league-open-readiness'),
            label: 'View 30-Team Readiness (${readiness.readyCount}/30 Ready)',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => GmLeagueReadinessScreen(controller: controller),
              ),
            ),
          ),
        ] else ...[
          Text(
            season.schedule == null
                ? 'Regular season active — schedule has not been generated yet.'
                : 'Completed rounds: ${season.completedRounds} of 82 • Games played: ${season.completedGames}',
            style: type.bodyText.copyWith(
              color: t.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: t.space300),
          HardwoodSecondaryButton(
            key: const ValueKey('league-open-standings'),
            label: '30-Team League Standings',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => RegularSeasonStandingsScreen(career: career),
              ),
            ),
          ),
          if (season.schedule != null) ...[
            SizedBox(height: t.space200),
            HardwoodSecondaryButton(
              key: const ValueKey('league-open-schedule'),
              label: 'Full 82-Game Schedule',
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RegularSeasonScheduleScreen(career: career),
                ),
              ),
            ),
          ],
          if (season.gameResults.isNotEmpty) ...[
            SizedBox(height: t.space200),
            HardwoodSecondaryButton(
              key: const ValueKey('league-open-results'),
              label: 'League Game Results & Box Scores',
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => RegularSeasonResultsScreen(career: career),
                ),
              ),
            ),
          ],
        ],
        SizedBox(height: t.space300),
        const HardwoodSectionHeading(title: 'Postseason & Transactions'),
        if (career.phase == CareerPhase.playIn)
          HardwoodPrimaryCta(
            key: const ValueKey('league-open-play-in'),
            label: 'Open Play-In Tournament',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PlayInTournamentScreen(controller: controller),
              ),
            ),
          )
        else if (career.phase == CareerPhase.playoffs)
          HardwoodPrimaryCta(
            key: const ValueKey('league-open-playoffs'),
            label: 'Open Playoff Bracket',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PlayoffTournamentScreen(controller: controller),
              ),
            ),
          )
        else
          Text(
            'Play-In (seeds 15–18) and Best-of-7 Playoffs begin after Round 82.',
            style: type.secondaryLabel.copyWith(color: t.textSecondary),
          ),
        SizedBox(height: t.space300),
        HardwoodSecondaryButton(
          key: const ValueKey('league-open-transactions'),
          label: 'League Transactions',
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => LeagueTransactionsScreen(controller: controller),
            ),
          ),
        ),
        SizedBox(height: t.space300),
        const HardwoodSectionHeading(title: 'Franchise Legacy'),
        HardwoodInfoRow(
          label: 'Completed Seasons',
          value: '${career.seasonHistory.length}',
        ),
        HardwoodInfoRow(
          label: 'Championships Won',
          value:
              '${career.seasonHistory.where((r) => r.championTeamId == career.userFranchiseId).length}',
          valueColor: t.accentPrimary,
        ),
        SizedBox(height: t.space300),
        HardwoodSecondaryButton(
          key: const ValueKey('league-open-career-history'),
          label: 'Career History & Trophy Cabinet',
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                backgroundColor: t.bgCanvas,
                appBar: AppBar(
                  title: const Text('Career History & Trophy Cabinet'),
                ),
                body: CareerCareerTab(
                  controller: controller,
                  onReturnToMainMenu: onReturnToMainMenu ?? () {},
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
