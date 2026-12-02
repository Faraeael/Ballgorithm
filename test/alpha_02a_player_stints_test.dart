import 'package:basketball_manager/features/career/career_player_profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

void main() {
  test(
    'profile totals combine recorded stints across a regular-season trade',
    () {
      final scheduled = scheduledSeason(
        clearOffseason(preFreeAgencyOffseason()),
      );
      final throughOne = completedRegularSeasonThrough(
        scheduled,
        completedRounds: 1,
      );
      final firstTeam = throughOne.userTeam;
      PlayerTradeProposal? accepted;
      GmCareer? traded;
      Player? outgoing;
      Team? secondTeam;

      for (final partner in throughOne.league.teams.where(
        (team) => team.id != firstTeam.id,
      )) {
        for (final fromUser in firstTeam.roster.standardPlayers) {
          final hasPriorLine = throughOne.regularSeasonState!.gameResults.values
              .any(
                (result) =>
                    result.summary.playerLines.containsKey(fromUser.id.value),
              );
          if (!hasPriorLine) continue;
          for (final fromPartner in partner.roster.standardPlayers) {
            final proposal = PlayerTradeProposal(
              careerId: throughOne.id,
              seasonYear: throughOne.currentYear,
              expectedTradeCount: throughOne.tradeHistory.length,
              firstTeam: firstTeam.id,
              secondTeam: partner.id,
              fromFirst: [
                (
                  playerId: fromUser.id,
                  contractId: throughOne.finances
                      .contractForPlayer(fromUser.id)!
                      .id,
                ),
              ],
              fromSecond: [
                (
                  playerId: fromPartner.id,
                  contractId: throughOne.finances
                      .contractForPlayer(fromPartner.id)!
                      .id,
                ),
              ],
            );
            try {
              traded = PlayerTradeService.buildCandidate(throughOne, proposal);
              accepted = proposal;
              outgoing = fromUser;
              secondTeam = partner;
              break;
            } on PlayerTradeRejected catch (error) {
              if (error.reason == PlayerTradeRejection.invalidCareer) rethrow;
            }
          }
          if (accepted != null) break;
        }
        if (accepted != null) break;
      }
      expect(accepted, isNotNull);
      expect(traded, isNotNull);
      expect(outgoing, isNotNull);
      expect(secondTeam, isNotNull);

      final afterTwo = const RegularSeasonRoundService().simulateNextRound(
        traded!,
        expectedRoundNumber: 2,
      );
      final outgoingId = outgoing!.id.value;
      final priorLine = throughOne.regularSeasonState!.gameResults.values
          .expand((result) => result.summary.playerLines.values)
          .firstWhere((line) => line.playerId == outgoingId);
      final postTradeLine = afterTwo.regularSeasonState!.gameResults.values
          .expand((result) => result.summary.playerLines.values)
          .firstWhere(
            (line) =>
                line.playerId == outgoingId &&
                line.teamId == secondTeam!.id.value,
          );
      expect(priorLine.teamId, firstTeam.id.value);
      expect(postTradeLine.teamId, secondTeam!.id.value);

      final stats = computeRegularSeasonPlayerStats(
        seasonState: afterTwo.regularSeasonState,
        playerId: outgoingId,
        currentTeamId: secondTeam.id.value,
        teamNames: {
          for (final team in afterTwo.league.teams)
            team.id.value: team.abbreviation,
        },
      );
      expect(stats, isNotNull);
      expect(stats!.combined.gamesPlayed, 2);
      expect(stats.combined.points, priorLine.points + postTradeLine.points);
      expect(stats.teamStints[firstTeam.id.value]!.gamesPlayed, 1);
      expect(stats.teamStints[secondTeam.id.value]!.gamesPlayed, 1);
    },
  );
}
