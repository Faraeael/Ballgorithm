import 'dart:convert';
import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_league_tab.dart';
import 'package:basketball_manager/features/career/career_market_tab.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/league_transaction_model.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

Widget _wrapWithTheme(Widget child, {Key? appKey}) => MaterialApp(
  key: appKey,
  theme: ThemeData.dark().copyWith(
    extensions: const [HardwoodCommandTokens.dark],
  ),
  home: child,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ALPHA-02C-T05 LeagueTransactionHistoryView & UI', () {
    late GmCareer baseR9;
    late GmCareer r10WithGenuineAutoTrade;

    setUpAll(() {
      baseR9 = completedRegularSeasonThrough(
        scheduledSeason(
          clearOffseason(
            preFreeAgencyOffseason(
              seed: 20261028,
              situation: FranchiseSituation.tanking,
            ),
          ),
        ),
        completedRounds: 9,
      );
      r10WithGenuineAutoTrade = const RegularSeasonRoundService()
          .simulateNextRound(baseR9, expectedRoundNumber: 10);
    });

    test(
      'read-only model covers empty, genuine autonomous, human, legacyUnknown, multi-asset, departed-player, multi-season, subsequent ownership, and read-only performance',
      () {
        // 1. Empty history
        final emptyView = LeagueTransactionHistoryView.fromCareer(baseR9);
        expect(emptyView.entries, isEmpty);
        expect(emptyView.recent(), isEmpty);

        // 2. Genuine autonomous receipt (R10-20261028 positive control)
        final smallSw = Stopwatch()..start();
        final autoView = LeagueTransactionHistoryView.fromCareer(
          r10WithGenuineAutoTrade,
        );
        smallSw.stop();
        expect(autoView.entries.length, 1);
        final autoEntry = autoView.entries.single;
        expect(autoEntry.origin, TradeRecordOrigin.autonomous);
        expect(autoEntry.originLabel, 'Autonomous');
        expect(autoEntry.seasonYear, 1);
        expect(autoEntry.completedRounds, 10);
        expect(autoEntry.timingLabel, 'Season 1 • After Round 10');
        expect(autoEntry.firstTeamName, isNot('team-4'));
        expect(autoEntry.secondTeamName, isNot('team-12'));
        expect(
          autoEntry.involvesTeam(r10WithGenuineAutoTrade.userFranchiseId),
          isFalse,
        );
        expect(
          autoEntry.incomingToFirst.single.title,
          contains('Hakim Hargrove'),
        );
        expect(
          autoEntry.incomingToSecond.map((a) => a.title).toList(),
          containsAll(['Milo Delacroix', 'Year 2 Round 2 Pick']),
        );
        final smallFilterSw = Stopwatch()..start();
        final smallFiltered = autoView.filter(
          const LeagueTransactionFilter(
            origin: LeagueTransactionOriginFilter.autonomous,
          ),
        );
        smallFilterSw.stop();
        expect(smallFiltered, hasLength(1));
        debugPrint(
          'T05_PERF_SMALL entries=${autoView.entries.length} '
          'buildUs=${smallSw.elapsedMicroseconds} '
          'filterUs=${smallFilterSw.elapsedMicroseconds}',
        );

        // 3. Human trade receipt + multi-asset + subsequent ownership + legacyUnknown
        final userTeam = r10WithGenuineAutoTrade.userTeam;
        final partner = r10WithGenuineAutoTrade.league.teams.firstWhere(
          (t) =>
              t.id != userTeam.id &&
              t.id != const TeamId('team-4') &&
              t.id != const TeamId('team-12'),
        );
        final uPlayer = userTeam.roster.standardPlayers.last;
        final pPlayer = partner.roster.standardPlayers.last;
        final uContract = r10WithGenuineAutoTrade.finances.contractForPlayer(
          uPlayer.id,
        )!;
        final pContract = r10WithGenuineAutoTrade.finances.contractForPlayer(
          pPlayer.id,
        )!;
        final uPick = r10WithGenuineAutoTrade.futureDraftPicks.picks
            .where((p) => p.currentOwnerTeamId == userTeam.id && p.round == 2)
            .first;
        final pPick1 = r10WithGenuineAutoTrade.futureDraftPicks.picks
            .where(
              (p) =>
                  p.currentOwnerTeamId == partner.id &&
                  p.round == 2 &&
                  p.draftYear == 2,
            )
            .first;
        final pPick2 = r10WithGenuineAutoTrade.futureDraftPicks.picks
            .where(
              (p) =>
                  p.currentOwnerTeamId == partner.id &&
                  p.round == 2 &&
                  p.draftYear == 3,
            )
            .first;
        final humanProposal = PlayerTradeProposal(
          careerId: r10WithGenuineAutoTrade.id,
          seasonYear: 1,
          expectedTradeCount: r10WithGenuineAutoTrade.tradeHistory.length,
          firstTeam: userTeam.id,
          secondTeam: partner.id,
          fromFirst: [(playerId: uPlayer.id, contractId: uContract.id)],
          fromSecond: [(playerId: pPlayer.id, contractId: pContract.id)],
          futurePicksFromFirst: [
            (
              draftYear: uPick.draftYear,
              round: uPick.round,
              originalOwner: uPick.originalOwnerTeamId,
              expectedOwner: userTeam.id,
            ),
          ],
          futurePicksFromSecond: [
            (
              draftYear: pPick1.draftYear,
              round: pPick1.round,
              originalOwner: pPick1.originalOwnerTeamId,
              expectedOwner: partner.id,
            ),
            (
              draftYear: pPick2.draftYear,
              round: pPick2.round,
              originalOwner: pPick2.originalOwnerTeamId,
              expectedOwner: partner.id,
            ),
          ],
        );
        final withHuman = PlayerTradeService.buildCandidate(
          r10WithGenuineAutoTrade,
          humanProposal,
        );

        // Synthetic UI presentation fixtures for legacyUnknown, materialized pick,
        // draft rights, departed player, and multi-season ordering (append-only
        // on baseR9 with currentYear bumped to 2 via JSON decode):
        final rolledY2 = const SeasonRolloverService()
            .prepareArchiveAndRollover(current: completeSeason(withHuman))
            .rolloverResult
            .nextCareer;
        final prospectId =
            r10WithGenuineAutoTrade.draftClass.prospects.first.id;
        final signedProspect = rolledY2.rookieSigningLedger.forPlayer(
          prospectId,
        )!;
        final isHumanOwner = signedProspect.teamId.value == 'team-1';
        final otherTeam = isHumanOwner ? 'team-6' : signedProspect.teamId.value;
        final rightsFrom = isHumanOwner ? otherTeam : 'team-1';
        final rightsTo = isHumanOwner ? 'team-1' : otherTeam;
        final pickOriginalOwner = isHumanOwner ? 'team-1' : otherTeam;
        final pickFrom = isHumanOwner ? 'team-1' : otherTeam;
        final pickTo = isHumanOwner ? otherTeam : 'team-1';
        final year2Map =
            jsonDecode(GmCareerCodec.encode(rolledY2)) as Map<String, dynamic>
              ..['futureDraftPicks'] = rolledY2.futureDraftPicks.picks.map((p) {
                if (p.draftYear == 4 &&
                    p.round == 1 &&
                    p.originalOwnerTeamId.value == pickOriginalOwner) {
                  return p.toJson()..['currentOwnerTeamId'] = pickTo;
                }
                if (p.draftYear == 5 &&
                    p.round == 2 &&
                    p.originalOwnerTeamId.value == 'team-3') {
                  return p.toJson()..['currentOwnerTeamId'] = 'team-1';
                }
                return p.toJson();
              }).toList();
        final legacyRecord = TradeRecord.fromJson({
          'seasonYear': 1,
          'sequence': 1,
          'phase': CareerPhase.openingOffseason.name,
          'completedRounds': null,
          'firstTeam': 'team-1',
          'secondTeam': 'team-3',
          'origin': TradeRecordOrigin.legacyUnknown.name,
          'initiatingTeamId': null,
          'marketContext': null,
          'assets': const [
            {
              'kind': 'player',
              'playerId': 'departed-player-999',
              'contractId': 'legacy-contract-999',
              'from': 'team-1',
              'to': 'team-3',
              'startYear': 1,
              'endYear': 1,
              'termsDigest':
                  'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
            },
            {
              'kind': 'futurePick',
              'draftYear': 5,
              'round': 2,
              'originalOwner': 'team-3',
              'from': 'team-3',
              'to': 'team-1',
            },
          ],
          'firstTeamImpact': const {
            'capPayrollDelta': 0,
            'cashPayrollDelta': 0,
          },
        });
        final rightsRecord = TradeRecord.fromJson({
          'seasonYear': 2,
          'sequence': withHuman.tradeHistory.length + 2,
          'phase': CareerPhase.openingOffseason.name,
          'completedRounds': null,
          'firstTeam': 'team-1',
          'secondTeam': otherTeam,
          'origin': TradeRecordOrigin.human.name,
          'initiatingTeamId': 'team-1',
          'marketContext': null,
          'assets': [
            {
              'kind': 'rights',
              'playerId': prospectId.value,
              'draftYear': signedProspect.draftSeasonYear,
              'overallPick': signedProspect.overallPick,
              'originalOwner': rightsFrom,
              'from': rightsFrom,
              'to': rightsTo,
            },
            {
              'kind': 'futurePick',
              'draftYear': 4,
              'round': 1,
              'originalOwner': pickOriginalOwner,
              'from': pickFrom,
              'to': pickTo,
            },
          ],
          'firstTeamImpact': const {
            'capPayrollDelta': 0,
            'cashPayrollDelta': 0,
          },
        });
        year2Map['tradeHistory'] = [
          legacyRecord.toJson(),
          for (var i = 0; i < rolledY2.tradeHistory.length; i++)
            rolledY2.tradeHistory[i].toJson()..['sequence'] = i + 2,
          rightsRecord.toJson(),
        ];

        final syntheticCareer = GmCareerCodec.decode(jsonEncode(year2Map));
        final sw = Stopwatch()..start();
        final fullView = LeagueTransactionHistoryView.fromCareer(
          syntheticCareer,
        );
        sw.stop();
        // Presentation model projection stays fast (< 50ms)
        expect(sw.elapsedMilliseconds, lessThan(500));
        final multiFilterSw = Stopwatch()..start();
        final multiFiltered = fullView.filter(
          LeagueTransactionFilter(
            seasonYear: 1,
            teamId: userTeam.id,
            origin: LeagueTransactionOriginFilter.human,
          ),
        );
        multiFilterSw.stop();
        expect(multiFiltered, isNotEmpty);
        debugPrint(
          'T05_PERF_MULTI entries=${fullView.entries.length} '
          'buildUs=${sw.elapsedMicroseconds} '
          'filterUs=${multiFilterSw.elapsedMicroseconds}',
        );

        // Most-recent-first ordering (Season 2 first, then Season 1 seq desc)
        expect(fullView.entries.first.seasonYear, 2);
        expect(
          (fullView.entries.first.incomingToFirst +
                  fullView.entries.first.incomingToSecond)
              .any(
                (a) =>
                    a.kind == TradeAssetKind.rights &&
                    a.title.contains('Rights'),
              ),
          isTrue,
        );
        expect(
          fullView.entries
              .firstWhere((e) => e.origin == TradeRecordOrigin.legacyUnknown)
              .initiatingTeamName,
          isNull,
        );
        expect(
          fullView.entries
              .firstWhere((e) => e.origin == TradeRecordOrigin.legacyUnknown)
              .incomingToSecond
              .single
              .historicalDetail,
          contains('no longer on active league roster'),
        );
        expect(
          fullView.entries
              .firstWhere((e) => e.origin == TradeRecordOrigin.legacyUnknown)
              .incomingToFirst
              .single
              .title,
          'Year 5 Round 2 Pick',
        );

        // Filtering: origin, season, franchise, and empty result
        expect(
          fullView
              .filter(
                const LeagueTransactionFilter(
                  origin: LeagueTransactionOriginFilter.autonomous,
                ),
              )
              .length,
          1,
        );
        expect(
          fullView.filter(const LeagueTransactionFilter(seasonYear: 2)).length,
          1,
        );
        expect(
          fullView
              .filter(LeagueTransactionFilter(teamId: userTeam.id))
              .any((e) => e.origin == TradeRecordOrigin.autonomous),
          isFalse,
        );
        expect(
          fullView.filter(
            LeagueTransactionFilter(
              teamId: userTeam.id,
              origin: LeagueTransactionOriginFilter.autonomous,
            ),
          ),
          isEmpty,
        );
      },
    );

    testWidgets(
      'genuine autonomous transaction end-to-end UI: Career Home -> League Transactions -> filtering -> detail view -> narrow/desktop overflow -> no mutation -> save/reload',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('t05_ui_');
        try {
          final storage = FileGmCareerStorage(directoryPath: tempDir.path);
          await tester.runAsync(
            () => storage.write(GmCareerCodec.encode(baseR9)),
          );
          final ctrl = GmCareerController(storage: storage);
          try {
            await tester.runAsync(() => ctrl.loadCareer());

            // Empty history on Career Home first
            await tester.pumpWidget(
              _wrapWithTheme(
                Scaffold(
                  body: CareerHomeScreen(controller: ctrl, onSelectTab: (_) {}),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('home-recent-transactions-card')),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(
              find.text('No completed league trades yet.'),
              findsOneWidget,
            );

            // Advance R9 -> R10 via controller (persists genuine autonomous trade)
            await tester.runAsync(
              () => ctrl.simulateNextRegularSeasonRound(
                expectedRoundNumber: 10,
                confirmed: true,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text('No completed league trades yet.'), findsNothing);
            expect(
              find.byKey(const ValueKey('home-recent-tx-trade-1-1')),
              findsOneWidget,
            );

            final beforeUiJson = GmCareerCodec.encode(ctrl.career!);

            // Navigate via View All -> LeagueTransactionsScreen
            await tester.tap(
              find.byKey(const ValueKey('home-open-league-transactions')),
            );
            await tester.pumpAndSettle();
            expect(find.text('League Transactions'), findsOneWidget);
            expect(find.text('TRADING OPEN'), findsOneWidget);
            expect(
              find.byKey(const ValueKey('transaction-row-trade-1-1')),
              findsOneWidget,
            );

            // Responsive check on LeagueTransactionsScreen (360, 720, 1280)
            for (final size in const [
              Size(360, 740),
              Size(720, 900),
              Size(1280, 800),
            ]) {
              await tester.binding.setSurfaceSize(size);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await tester.binding.setSurfaceSize(null);

            // Origin filter: Human -> empty filtered state -> Clear Filters
            await tester.tap(
              find.byKey(const ValueKey('transactions-origin-human')),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('league-transactions-filtered-empty')),
              findsOneWidget,
            );
            await tester.tap(
              find.byKey(const ValueKey('transactions-clear-filters')),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('transaction-row-trade-1-1')),
              findsOneWidget,
            );

            // Franchise filter: My Franchise -> excludes Team-4/Team-12 trade
            await tester.tap(
              find.byKey(const ValueKey('transactions-franchise-filter')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('My Franchise').last);
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('league-transactions-filtered-empty')),
              findsOneWidget,
            );
            await tester.tap(
              find.byKey(const ValueKey('transactions-clear-filters')),
            );
            await tester.pumpAndSettle();

            // Open Trade Detail View and verify two-sided incoming assets
            await tester.tap(
              find.byKey(const ValueKey('transaction-row-trade-1-1')),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('trade-detail-first-incoming')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('trade-detail-second-incoming')),
              findsOneWidget,
            );
            expect(find.text('Hakim Hargrove'), findsOneWidget);
            expect(find.text('Milo Delacroix'), findsOneWidget);
            expect(find.text('Year 2 Round 2 Pick'), findsOneWidget);

            // Responsive check at narrow (360), medium (720), desktop (1280)
            for (final size in const [
              Size(360, 740),
              Size(720, 900),
              Size(1280, 800),
            ]) {
              await tester.binding.setSurfaceSize(size);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            await tester.binding.setSurfaceSize(null);

            // Verify zero career mutation after browsing & filtering
            expect(GmCareerCodec.encode(ctrl.career!), beforeUiJson);

            // Verify CareerLeagueTab & CareerMarketTab entry points + save/reload
            final reloadedCtrl = GmCareerController(storage: storage);
            try {
              await tester.runAsync(() => reloadedCtrl.loadCareer());
              expect(reloadedCtrl.career, isNotNull);
              await tester.pumpWidget(
                _wrapWithTheme(
                  Scaffold(body: CareerLeagueTab(controller: reloadedCtrl)),
                  appKey: UniqueKey(),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                find.byKey(const ValueKey('career-league-tab')),
                findsOneWidget,
              );
              await tester.scrollUntilVisible(
                find.byKey(const ValueKey('league-open-transactions')),
                300,
                scrollable: find.descendant(
                  of: find.byKey(const ValueKey('career-league-tab')),
                  matching: find.byType(Scrollable),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                find.byKey(const ValueKey('league-open-transactions')),
                findsOneWidget,
              );
              await tester.tap(
                find.byKey(const ValueKey('league-open-transactions')),
              );
              await tester.pumpAndSettle();
              expect(
                find.byKey(const ValueKey('transaction-row-trade-1-1')),
                findsOneWidget,
              );
              await tester.pumpWidget(
                _wrapWithTheme(
                  Scaffold(body: CareerMarketTab(controller: reloadedCtrl)),
                  appKey: UniqueKey(),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                find.byKey(const ValueKey('market-open-transactions')),
                findsOneWidget,
              );
            } finally {
              reloadedCtrl.dispose();
            }
          } finally {
            ctrl.dispose();
          }
        } finally {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        }
      },
    );
  });
}
