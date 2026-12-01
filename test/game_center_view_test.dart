import 'package:basketball_manager/features/game/game_center_adapters.dart';
import 'package:basketball_manager/features/game/game_center_view.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import 'game_fixtures.dart';

final _theme = buildHardwoodCommandTheme();

const _homeId = TeamId('archive-home');
const _awayId = TeamId('archive-away');

GameCenterData _fixtureData() => GameCenterData(
  home: const GameCenterTeam(
    id: _homeId,
    name: 'Harbor City Captains',
    abbreviation: 'HCC',
  ),
  away: const GameCenterTeam(
    id: _awayId,
    name: 'Canyon Ridge Outriders',
    abbreviation: 'CRO',
  ),
  winnerTeamId: _homeId,
  homeScore: 108,
  awayScore: 101,
  periods: const [
    GameCenterPeriodScore(label: 'Q1', awayPoints: 22, homePoints: 27),
    GameCenterPeriodScore(label: 'Q2', awayPoints: 28, homePoints: 24),
    GameCenterPeriodScore(label: 'Q3', awayPoints: 25, homePoints: 28),
    GameCenterPeriodScore(label: 'Q4', awayPoints: 26, homePoints: 29),
  ],
  players: [
    for (final (teamId, prefix) in [(_awayId, 'Canyon'), (_homeId, 'Harbor')])
      for (var i = 1; i <= 7; i++)
        GameCenterPlayerLine(
          playerId: '$prefix-$i',
          name: '$prefix Player $i',
          teamId: teamId,
          stats: GameCenterPlayerStats(
            secondsPlayed: 1800 - i * 60,
            points: 18 - i,
            rebounds: 8 - (i % 4),
            offensiveRebounds: 2,
            defensiveRebounds: 4,
            assists: 6 - (i % 3),
            fieldGoalsMade: 7 - (i % 3),
            fieldGoalsAttempted: 14 + i,
            threePointersMade: 2,
            threePointersAttempted: 5,
            freeThrowsMade: 2,
            freeThrowsAttempted: 3,
            steals: i % 3,
            blocks: i % 2,
            turnovers: i % 4,
            personalFouls: i % 5,
          ),
        ),
  ],
  contextLabel: 'REGULAR SEASON · ROUND 18 · 2026',
  unavailableIdentityNote:
      'Historical player names were not saved; recorded IDs shown.',
);

RegularSeasonGameResult _savedResult(
  SeasonGameSummary summary,
  Team home,
  Team away,
) => RegularSeasonGameResult(
  fixtureId: 'test-game',
  seasonId: 'test-season',
  seasonYear: 2026,
  homeTeamId: home.id,
  awayTeamId: away.id,
  gameSeed: 77,
  inputFingerprint: List<String>.filled(64, '0').join(),
  simulationVersion: 1,
  rulesVersion: 1,
  eventSchemaVersion: 1,
  prngImplementationId: 'test',
  periodsPlayed: 4,
  summary: summary,
);

void main() {
  testWidgets('historical adapter preserves snapshot identities and stats', (
    tester,
  ) async {
    final league = generateTestLeague();
    final request = testRequest(league);
    final game = simulateRequest(request);
    final evidence = RegularSeasonGameInputEvidence.capture(game.input);
    final saved = _savedResult(
      SeasonGameSummary.fromResult(game),
      league.teams.singleWhere((team) => team.id == request.homeTeamId),
      league.teams.singleWhere((team) => team.id == request.awayTeamId),
    );
    final openingTeams = [
      for (final team in league.teams)
        RegularSeasonTeamIdentity(
          teamId: team.id,
          name: 'Changed ${team.name}',
          abbreviation: 'OLD',
        ),
    ];
    final data = GameCenterAdapters.careerResult(
      result: RegularSeasonGameResult(
        fixtureId: saved.fixtureId,
        seasonId: saved.seasonId,
        seasonYear: saved.seasonYear,
        homeTeamId: saved.homeTeamId,
        awayTeamId: saved.awayTeamId,
        gameSeed: saved.gameSeed,
        inputFingerprint: saved.inputFingerprint,
        simulationVersion: saved.simulationVersion,
        rulesVersion: saved.rulesVersion,
        eventSchemaVersion: saved.eventSchemaVersion,
        prngImplementationId: saved.prngImplementationId,
        inputEvidence: evidence.evidence,
        periodsPlayed: saved.periodsPlayed,
        summary: saved.summary,
      ),
      openingTeams: openingTeams,
      gameInputSnapshots: {
        evidence.evidence.leagueSnapshotId: evidence.leagueSnapshotJson,
      },
      contextLabel: 'ARCHIVED FINAL',
    );

    final home = league.teams.singleWhere(
      (team) => team.id == request.homeTeamId,
    );
    final archivedPlayer = home.players.first;
    final line = data.players.firstWhere(
      (entry) => entry.playerId == archivedPlayer.id.value,
    );
    expect(data.home.name, home.name);
    expect(line.name, archivedPlayer.fullName);
    expect(line.role, isNull);
    expect(line.didNotPlay, isFalse);
    expect(line.stats!.points, game.boxScore.players[line.playerId]!.points);
    expect(data.homeStats, isNull);
    expect(data.periods, hasLength(4));

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme,
        home: Scaffold(body: GameCenterView(data: data)),
      ),
    );
    expect(find.text('FINAL'), findsOneWidget);
    expect(find.text('Team totals were not recorded.'), findsOneWidget);
    expect(find.text('STARTERS'), findsNothing);
    expect(find.text('DID NOT PLAY'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing historical detail is unavailable, not inferred', (
    tester,
  ) async {
    const line = SeasonPlayerGameLine(
      playerId: 'retired-player-id',
      teamId: 'archive-home',
      points: 12,
      fgm: 4,
      fga: 9,
      threePm: 2,
      threePa: 4,
      ftm: 2,
      fta: 2,
      oreb: 1,
      dreb: 4,
      rebounds: 5,
      assists: 3,
      steals: 1,
      blocks: 0,
      turnovers: 2,
      personalFouls: 1,
      secondsPlayed: 1200,
    );
    final result = RegularSeasonGameResult(
      fixtureId: 'old-game',
      seasonId: 'old-season',
      seasonYear: 2010,
      homeTeamId: _homeId,
      awayTeamId: _awayId,
      gameSeed: 4,
      inputFingerprint: List<String>.filled(64, '0').join(),
      simulationVersion: 1,
      rulesVersion: 1,
      eventSchemaVersion: 1,
      prngImplementationId: 'legacy',
      periodsPlayed: 0,
      summary: SeasonGameSummary(
        homeScore: 90,
        awayScore: 88,
        winnerTeamId: _homeId,
        periodScoresHome: const {},
        periodScoresAway: const {},
        playerLines: const {'retired-player-id': line},
      ),
    );
    final data = GameCenterAdapters.careerResult(
      result: result,
      openingTeams: const [
        RegularSeasonTeamIdentity(
          teamId: _homeId,
          name: 'Historical Home',
          abbreviation: 'HHM',
        ),
        RegularSeasonTeamIdentity(
          teamId: _awayId,
          name: 'Historical Away',
          abbreviation: 'HAW',
        ),
      ],
      gameInputSnapshots: const {},
      contextLabel: 'ARCHIVED FINAL',
    );

    expect(data.players.single.name, 'retired-player-id');
    expect(data.players.single.role, isNull);
    expect(data.players.single.didNotPlay, isFalse);
    expect(data.players.single.stats!.points, 12);
    expect(data.periods, isEmpty);
    expect(data.homeStats, isNull);
    expect(data.unavailableIdentityNote, contains('unavailable'));

    await tester.pumpWidget(
      MaterialApp(
        theme: _theme,
        home: Scaffold(body: GameCenterView(data: data)),
      ),
    );
    expect(find.text('Quarter scoring was not recorded.'), findsOneWidget);
    expect(find.text('Team totals were not recorded.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('player-name-retired-player-id')),
      findsOneWidget,
    );
    expect(find.text('DID NOT PLAY'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('section navigation and team selection switch recorded rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme,
        home: Scaffold(body: GameCenterView(data: _fixtureData())),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('game-stat-nav-box-score')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('player-table-archive-away')),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('box-score-team-home')),
    );
    await tester.tap(find.byKey(const ValueKey('box-score-team-home')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('player-table-archive-home')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('player-table-archive-away')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow layout keeps names fixed through shooting columns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme,
        home: Scaffold(body: GameCenterView(data: _fixtureData())),
      ),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('player-table-archive-home')),
    );
    await tester.pumpAndSettle();

    final nameFinder = find.byKey(const ValueKey('player-name-Harbor-1'));
    expect(nameFinder, findsOneWidget);
    final nameBoundsBefore = tester.getRect(nameFinder);
    final statScroll = find.byKey(
      const ValueKey('player-stats-scroll-archive-home'),
    );
    await tester.drag(statScroll, const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(nameFinder, findsOneWidget);
    expect(tester.getRect(nameFinder).left, nameBoundsBefore.left);
    expect(
      tester
          .state<ScrollableState>(
            find.descendant(of: statScroll, matching: find.byType(Scrollable)),
          )
          .position
          .pixels,
      greaterThan(0),
    );
    final shootingStat = find.byKey(const ValueKey('player-stat-Harbor-1-3PT'));
    final shootingBounds = tester.getRect(shootingStat);
    final statViewport = tester.getRect(statScroll);
    expect(shootingBounds.left, greaterThanOrEqualTo(statViewport.left));
    expect(shootingBounds.right, lessThanOrEqualTo(statViewport.right));
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(360, 640), Size(393, 852)]) {
    testWidgets('large text fits $size without overflow', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
            child: Scaffold(body: GameCenterView(data: _fixtureData())),
          ),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('player-table-archive-home')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
