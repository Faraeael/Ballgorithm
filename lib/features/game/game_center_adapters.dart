import 'package:simulation_core/simulation_core.dart';

import 'game_center_view.dart';
import 'game_runner.dart';
import 'game_seed.dart';
import 'participation_view.dart';

abstract final class GameCenterAdapters {
  static GameCenterData live({
    required GameRequest request,
    required GameResult result,
  }) {
    final teams = {
      for (final team in request.league.teams) team.id.value: team,
    };
    final home = teams[result.homeTeamId.value]!;
    final away = teams[result.awayTeamId.value]!;
    final lines = <GameCenterPlayerLine>[];

    for (final team in [away, home]) {
      final participated = participationRows(result, team);
      for (final row in participated) {
        final stats = row.box;
        lines.add(
          GameCenterPlayerLine(
            playerId: stats.playerId,
            name: row.player.fullName,
            teamId: team.id,
            position: row.player.position.shortName,
            role: roleLabel(row.role),
            status: statusLabel(row.status),
            stats: _playerStats(stats),
          ),
        );
      }
      final entered = participated.map((row) => row.box.playerId).toSet();
      for (final player in team.players.where(
        (player) => !entered.contains(player.id.value),
      )) {
        lines.add(
          GameCenterPlayerLine(
            playerId: player.id.value,
            name: player.fullName,
            teamId: team.id,
            position: player.position.shortName,
            didNotPlay: true,
          ),
        );
      }
    }

    final homeBox = result.boxScore.teams[home.id.value]!;
    final awayBox = result.boxScore.teams[away.id.value]!;
    return GameCenterData(
      home: _team(home),
      away: _team(away),
      winnerTeamId: result.winnerTeamId,
      homeScore: result.homeScore,
      awayScore: result.awayScore,
      players: lines,
      periods: [
        for (var period = 1; period <= result.periodsPlayed; period++)
          GameCenterPeriodScore(
            label: period <= result.input.rules.periods
                ? 'Q$period'
                : 'OT${period - result.input.rules.periods}',
            awayPoints: result.boxScore.periodPoints[away.id.value]?[period],
            homePoints: result.boxScore.periodPoints[home.id.value]?[period],
          ),
      ],
      homeStats: _teamStats(homeBox),
      awayStats: _teamStats(awayBox),
      contextLabel: '${result.periodsPlayed} periods',
      detailLabel: 'Seed ${describeGameSeed(request.seed)}',
      overtimes: result.overtimes,
    );
  }

  static GameCenterData careerResult({
    required RegularSeasonGameResult result,
    required List<RegularSeasonTeamIdentity> openingTeams,
    required Map<String, String> gameInputSnapshots,
    required String contextLabel,
  }) {
    League? historicalLeague;
    String? identityNote;
    final evidence = result.inputEvidence;
    if (evidence != null) {
      final snapshot = gameInputSnapshots[evidence.leagueSnapshotId];
      if (snapshot == null) {
        identityNote =
            'Historical player names unavailable; recorded IDs shown.';
      } else {
        try {
          historicalLeague = RegularSeasonGameInputEvidence.parseLeagueSnapshot(
            snapshotId: evidence.leagueSnapshotId,
            leagueSnapshotJson: snapshot,
            openingTeamIds: {
              for (final team in openingTeams) team.teamId.value,
            },
          );
        } on FormatException {
          identityNote =
              'Historical identity snapshot is invalid; recorded IDs shown.';
        }
      }
    } else {
      identityNote = 'Historical player names unavailable; recorded IDs shown.';
    }

    final historicalTeams = {
      for (final team in historicalLeague?.teams ?? const <Team>[])
        team.id.value: _team(team),
    };
    final openingTeamById = {
      for (final team in openingTeams)
        team.teamId.value: GameCenterTeam(
          id: team.teamId,
          name: team.name,
          abbreviation: team.abbreviation,
        ),
    };
    GameCenterTeam teamFor(TeamId id) =>
        historicalTeams[id.value] ??
        openingTeamById[id.value] ??
        GameCenterTeam(id: id, name: id.value, abbreviation: id.value);

    final historicalPlayers = {
      for (final team in historicalLeague?.teams ?? const <Team>[])
        for (final player in team.players) player.id.value: player,
    };
    final summary = result.summary;
    final periodLabels = summary.periodScoresHome.keys
        .where(summary.periodScoresAway.containsKey)
        .toList(growable: false);
    return GameCenterData(
      home: teamFor(result.homeTeamId),
      away: teamFor(result.awayTeamId),
      winnerTeamId: summary.winnerTeamId,
      homeScore: summary.homeScore,
      awayScore: summary.awayScore,
      players: [
        for (final line in summary.playerLines.values)
          if (line.teamId == result.homeTeamId.value ||
              line.teamId == result.awayTeamId.value)
            GameCenterPlayerLine(
              playerId: line.playerId,
              name: historicalPlayers[line.playerId]?.fullName ?? line.playerId,
              teamId: TeamId(line.teamId),
              position: historicalPlayers[line.playerId]?.position.shortName,
              stats: _careerPlayerStats(line),
            ),
      ],
      periods: [
        for (final label in periodLabels)
          GameCenterPeriodScore(
            label: label,
            awayPoints: summary.periodScoresAway[label],
            homePoints: summary.periodScoresHome[label],
          ),
      ],
      contextLabel: contextLabel,
      unavailableIdentityNote: identityNote,
    );
  }

  static GameCenterData seasonFixture({
    required SeasonFixture fixture,
    required Team home,
    required Team away,
  }) {
    final summary = fixture.summary!;
    return GameCenterData(
      home: _team(home),
      away: _team(away),
      winnerTeamId: summary.winnerTeamId,
      homeScore: summary.homeScore,
      awayScore: summary.awayScore,
      players: [
        for (final line in summary.playerLines.values)
          GameCenterPlayerLine(
            playerId: line.playerId,
            name: line.playerId,
            teamId: TeamId(line.teamId),
            stats: _careerPlayerStats(line),
          ),
      ],
      periods: [
        for (final label in summary.periodScoresHome.keys)
          if (summary.periodScoresAway.containsKey(label))
            GameCenterPeriodScore(
              label: label,
              awayPoints: summary.periodScoresAway[label],
              homePoints: summary.periodScoresHome[label],
            ),
      ],
      contextLabel: 'REGULAR SEASON · ROUND ${fixture.roundNumber}',
      unavailableIdentityNote:
          'Historical player names were not saved; recorded IDs shown.',
    );
  }

  static GameCenterTeam _team(Team team) => GameCenterTeam(
    id: team.id,
    name: team.name,
    abbreviation: team.abbreviation,
  );

  static GameCenterPlayerStats _playerStats(PlayerBoxScore box) =>
      GameCenterPlayerStats(
        secondsPlayed: box.secondsPlayed,
        points: box.points,
        rebounds: box.rebounds,
        offensiveRebounds: box.oreb,
        defensiveRebounds: box.dreb,
        assists: box.assists,
        fieldGoalsMade: box.fgm,
        fieldGoalsAttempted: box.fga,
        threePointersMade: box.threePm,
        threePointersAttempted: box.threePa,
        freeThrowsMade: box.ftm,
        freeThrowsAttempted: box.fta,
        steals: box.steals,
        blocks: box.blocks,
        turnovers: box.turnovers,
        personalFouls: box.personalFouls,
      );

  static GameCenterPlayerStats _careerPlayerStats(SeasonPlayerGameLine line) =>
      GameCenterPlayerStats(
        secondsPlayed: line.secondsPlayed,
        points: line.points,
        rebounds: line.rebounds,
        offensiveRebounds: line.oreb,
        defensiveRebounds: line.dreb,
        assists: line.assists,
        fieldGoalsMade: line.fgm,
        fieldGoalsAttempted: line.fga,
        threePointersMade: line.threePm,
        threePointersAttempted: line.threePa,
        freeThrowsMade: line.ftm,
        freeThrowsAttempted: line.fta,
        steals: line.steals,
        blocks: line.blocks,
        turnovers: line.turnovers,
        personalFouls: line.personalFouls,
      );

  static GameCenterTeamStats _teamStats(TeamBoxScore box) =>
      GameCenterTeamStats(
        points: box.points,
        fieldGoalsMade: box.fgm,
        fieldGoalsAttempted: box.fga,
        threePointersMade: box.threePm,
        threePointersAttempted: box.threePa,
        freeThrowsMade: box.ftm,
        freeThrowsAttempted: box.fta,
        rebounds: box.rebounds,
        assists: box.assists,
        steals: box.steals,
        blocks: box.blocks,
        turnovers: box.turnovers,
        personalFouls: box.personalFouls,
      );
}
