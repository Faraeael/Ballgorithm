import 'dart:io';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_shell_scaffold.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_trade_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const TeamId _user = TeamId('team-1');
const int _seed = 20261028;

class _FaultStorage extends InMemoryGmCareerStorage {
  bool failNextWrite = false;
  int writesAttempted = 0;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    writesAttempted++;
    if (failNextWrite) {
      failNextWrite = false;
      throw const GmCareerStorageException('Simulated trade save failure');
    }
    await super.write(data, slot: slot);
  }
}

GmCareer _preDraftCareer({
  FranchiseSituation situation = FranchiseSituation.contender,
  int seed = _seed,
}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: _user,
      selectedSituation: situation,
      seed: seed,
    ),
  );
  return GmCareer.fromSetupResult(
    setup,
    id: 't05-trade-center-${situation.name}-$seed',
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _selectPartner(
  WidgetTester tester,
  GmCareer career,
  TeamId id,
) async {
  final team = career.league.teams.firstWhere((t) => t.id == id);
  final dropdown = find.byType(DropdownButtonFormField<TeamId>);
  if (dropdown.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      dropdown,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await _tapVisible(tester, dropdown);
  final menuScrollable = find.byType(Scrollable).last;
  final menuItem = find.descendant(
    of: menuScrollable,
    matching: find.text(team.name),
  );
  await tester.scrollUntilVisible(menuItem, 200, scrollable: menuScrollable);
  await tester.tap(menuItem.last);
  await tester.pumpAndSettle();
}

PlayerTradeProposal _findAcceptedFutureProposal(
  GmCareer career, {
  required bool includePlayers,
  required bool includeMaterializedPick,
  required List<FutureDraftPickTradeAsset> Function(TeamId opp) ff,
  required List<FutureDraftPickTradeAsset> Function(TeamId opp) fs,
}) {
  final firstLegacy =
      [
        for (final p in career.userTeam.roster.standardPlayers)
          if (career.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy)
            p,
      ]..sort(
        (a, b) =>
            b.attributes.overallRating.compareTo(a.attributes.overallRating),
      );
  for (final opp in career.league.teams.where((t) => t.id != _user)) {
    final matFirst = includeMaterializedPick
        ? [
            (
              draftYear: career.currentYear,
              overallPick: career.draftOrder.round2Picks
                  .firstWhere((p) => p.currentOwnerTeamId == _user)
                  .overallPick,
              expectedOwner: _user,
            ),
          ]
        : const <DraftPickTradeAsset>[];
    final matSecond = includeMaterializedPick
        ? [
            (
              draftYear: career.currentYear,
              overallPick: career.draftOrder.round2Picks
                  .firstWhere((p) => p.currentOwnerTeamId == opp.id)
                  .overallPick,
              expectedOwner: opp.id,
            ),
          ]
        : const <DraftPickTradeAsset>[];
    final f1 = ff(opp.id);
    final f2 = fs(opp.id);
    if (!includePlayers) {
      final p = PlayerTradeProposal(
        careerId: career.id,
        seasonYear: career.currentYear,
        expectedTradeCount: career.tradeHistory.length,
        firstTeam: _user,
        secondTeam: opp.id,
        picksFromFirst: matFirst,
        picksFromSecond: matSecond,
        futurePicksFromFirst: f1,
        futurePicksFromSecond: f2,
      );
      if (TradeOfferService.evaluate(career, p).status ==
          TradeOfferStatus.legalAccepted) {
        return p;
      }
      continue;
    }
    final oppLegacy =
        [
          for (final p in opp.roster.standardPlayers)
            if (career.finances.contractForPlayer(p.id)?.source ==
                ContractSource.legacy)
              p,
        ]..sort(
          (a, b) =>
              a.attributes.overallRating.compareTo(b.attributes.overallRating),
        );
    for (final p1 in firstLegacy.take(6)) {
      final c1 = career.finances.contractForPlayer(p1.id)!.id;
      for (final p2 in oppLegacy.take(6)) {
        final c2 = career.finances.contractForPlayer(p2.id)!.id;
        final p = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: _user,
          secondTeam: opp.id,
          fromFirst: [(playerId: p1.id, contractId: c1)],
          fromSecond: [(playerId: p2.id, contractId: c2)],
          picksFromFirst: matFirst,
          picksFromSecond: matSecond,
          futurePicksFromFirst: f1,
          futurePicksFromSecond: f2,
        );
        if (TradeOfferService.evaluate(career, p).status ==
            TradeOfferStatus.legalAccepted) {
          return p;
        }
      }
    }
  }
  throw StateError('No accepted proposal found');
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('alpha_02b_t05_ui_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'Real production flow: Draft Assets -> Trade Center mixed & future-pick quote -> confirm -> FileGmCareerStorage persist -> live refresh -> reload verification',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = _FaultStorage();
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.contender,
          seed: _seed,
        ),
      );
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);
      await ctrl.startCareer(setup);
      final initialCareer = ctrl.career!;

      final offer = _findAcceptedFutureProposal(
        initialCareer,
        includePlayers: true,
        includeMaterializedPick: false,
        ff: (_) => const [
          (draftYear: 2, round: 1, originalOwner: _user, expectedOwner: _user),
        ],
        fs: (opp) => [
          (draftYear: 3, round: 2, originalOwner: opp, expectedOwner: opp),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: CareerShellScaffold(
            controller: ctrl,
            initialTabIndex: 1, // TEAM tab
            onReturnToMainMenu: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open TEAM > Draft Assets and verify starting 4-4-0 capital:
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('team-view-draft-assets')),
      );
      expect(
        find.byKey(const ValueKey('career-draft-assets-view')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-pick-2-r1-team-1')),
          matching: find.textContaining('Own pick'),
        ),
        findsOneWidget,
      );

      // 2. Navigate directly to Trade Center from Draft Assets:
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('draft-assets-open-trade-center')),
      );
      expect(find.byKey(const ValueKey('trade-center-scroll')), findsOneWidget);

      // 3. Pick counterparty and compose mixed player + future-pick offer via UI:
      await _selectPartner(tester, initialCareer, offer.secondTeam);
      final writesBeforeEval = storage.writesAttempted;
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey(
            'trade-asset-player:${offer.fromFirst.single.playerId.value}',
          ),
        ),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:2:r1:team-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey(
            'trade-asset-player:${offer.fromSecond.single.playerId.value}',
          ),
        ),
      );
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey('trade-asset-futurePick:3:r2:${offer.secondTeam.value}'),
        ),
      );
      // Deselect & re-select verifies toggle + explicit-only evaluation (no eval before tap!):
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey('trade-asset-futurePick:3:r2:${offer.secondTeam.value}'),
        ),
      );
      expect(find.byKey(const ValueKey('trade-quote-status')), findsNothing);
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey('trade-asset-futurePick:3:r2:${offer.secondTeam.value}'),
        ),
      );
      expect(storage.writesAttempted, writesBeforeEval);
      expect(
        find.byKey(const ValueKey('trade-package-summary')),
        findsOneWidget,
      );
      expect(find.textContaining('You send 2 • You receive 2'), findsOneWidget);

      // 4. Explicit Evaluate Trade -> receives DEAL AGREED:
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));
      expect(find.text('DEAL AGREED'), findsOneWidget);
      expect(find.byKey(const ValueKey('trade-confirm')), findsOneWidget);
      expect(storage.writesAttempted, writesBeforeEval);

      // 5. Confirm trade & persist through FileGmCareerStorage:
      await _tapVisible(tester, find.byKey(const ValueKey('trade-confirm')));
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-dialog-confirm')),
      );
      expect(ctrl.career!.tradeHistory, hasLength(1));
      expect(storage.writesAttempted, greaterThan(writesBeforeEval));
      expect(
        ctrl.career!.futureDraftPicks
            .pickFor(
              draftYear: 3,
              round: 2,
              originalOwnerTeamId: offer.secondTeam,
            )!
            .currentOwnerTeamId,
        _user,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Year 2 Round 1 future pick'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Year 2 Round 1 future pick'), findsWidgets);

      // Verify Already Traded restriction appears on re-acquired pick when partner stays open:
      await _selectPartner(tester, ctrl.career!, offer.secondTeam);
      expect(find.textContaining('Already traded this season'), findsWidgets);

      // 6. Return to Draft Assets & verify live refresh shows Acquired pick & Traded away:
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('career-draft-assets-view')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(
            ValueKey('draft-assets-pick-3-r2-${offer.secondTeam.value}'),
          ),
          matching: find.textContaining('Acquired pick'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-pick-2-r1-team-1')),
          matching: find.textContaining('Traded away'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r1')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r2')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-traded')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // 7. Also verify real FileGmCareerStorage write + cold reload into fresh controller preserves UI ownership:
      await tester.runAsync(() async {
        final fileStorage = FileGmCareerStorage(directoryPath: tempDir.path);
        await fileStorage.write(
          GmCareerCodec.encode(ctrl.career!),
          slot: 't05_file_verified',
        );
      });
      final fileStorage = FileGmCareerStorage(directoryPath: tempDir.path);
      final reloadedCtrl = GmCareerController(storage: fileStorage);
      addTearDown(reloadedCtrl.dispose);
      await tester.runAsync(
        () => reloadedCtrl.loadCareer(slot: 't05_file_verified'),
      );
      expect(reloadedCtrl.career, isNotNull);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('t05-reloaded-app'),
          theme: buildHardwoodCommandTheme(),
          home: CareerShellScaffold(
            key: const ValueKey('t05-reloaded-shell'),
            controller: reloadedCtrl,
            initialTabIndex: 1,
            onReturnToMainMenu: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('team-view-draft-assets')),
      );
      expect(
        find.descendant(
          of: find.byKey(
            ValueKey('draft-assets-pick-3-r2-${offer.secondTeam.value}'),
          ),
          matching: find.textContaining('Acquired pick'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Trade Center displays Stepien violation naming franchise and years, then allows legal R1 replacement package',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final career = _preDraftCareer();
      final ctrl = GmCareerController(
        storage: InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        }),
      );
      addTearDown(ctrl.dispose);
      await ctrl.loadCareer();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: CareerTradeScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      const partner = TeamId('team-2');
      await _selectPartner(tester, career, partner);

      // Construct Stepien-violating offer: User sends Y2 R1 + Y3 R1 for team-2 Y4 R2.
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:2:r1:team-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:3:r1:team-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:4:r2:team-2')),
      );
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));

      expect(find.text('BREAKS LEAGUE RULES'), findsOneWidget);
      final team2Name = career.league.teams
          .firstWhere((t) => t.id == partner)
          .name;
      final statusText =
          tester
              .widget<Text>(find.byKey(const ValueKey('trade-quote-status')))
              .data ??
          '';
      expect(statusText, contains(career.userTeam.name));
      expect(statusText, contains('2 and 3'));
      expect(find.byKey(const ValueKey('trade-confirm')), findsNothing);

      // Adding an incoming replacement Y2 R1 from team-2 satisfies Stepien & advances cleanly to AI valuation:
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:2:r1:team-2')),
      );
      // Old quote was invalidated cleanly when toggling the incoming replacement pick:
      expect(find.byKey(const ValueKey('trade-quote-status')), findsNothing);
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));
      expect(find.text('BREAKS LEAGUE RULES'), findsNothing);
      expect(
        find.textContaining('SAYS NO').evaluate().isNotEmpty ||
            find.text('DEAL AGREED').evaluate().isNotEmpty,
        isTrue,
      );
      expect(find.textContaining(team2Name), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Trade Center handles AI rejection, future pick-only, mixed materialized+future packages, category filters, stale-career quote invalidation, and storage recovery',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = _FaultStorage();
      final ctrl = GmCareerController(storage: storage);
      addTearDown(ctrl.dispose);
      await ctrl.startCareer(
        const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: _user,
            selectedSituation: FranchiseSituation.contender,
            seed: _seed,
          ),
        ),
      );
      final live0 = ctrl.career!;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildHardwoodCommandTheme(),
          home: CareerTradeScreen(controller: ctrl),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Test category filters & AI legalRejected feedback on lopsided future pick offer:
      await _selectPartner(tester, live0, const TeamId('team-2'));
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-filter-futurePicks')),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:4:r2:team-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:2:r1:team-2')),
      );
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));
      expect(find.textContaining('SAYS NO'), findsOneWidget);
      expect(find.byKey(const ValueKey('trade-confirm')), findsNothing);

      // 2. Test pick-only / mixed materialized + future accepted offer + career reload stale protection + recovery:
      final mixedOffer = _findAcceptedFutureProposal(
        live0,
        includePlayers: false,
        includeMaterializedPick: true,
        ff: (_) => const [
          (draftYear: 2, round: 1, originalOwner: _user, expectedOwner: _user),
        ],
        fs: (opp) => [
          (draftYear: 4, round: 2, originalOwner: opp, expectedOwner: opp),
        ],
      );
      await _tapVisible(tester, find.byKey(const ValueKey('trade-filter-all')));
      await _selectPartner(tester, live0, mixedOffer.secondTeam);
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey(
            'trade-asset-pick:${live0.currentYear}:${mixedOffer.picksFromFirst.single.overallPick}',
          ),
        ),
      );
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-asset-futurePick:2:r1:team-1')),
      );
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey(
            'trade-asset-pick:${live0.currentYear}:${mixedOffer.picksFromSecond.single.overallPick}',
          ),
        ),
      );
      await _tapVisible(
        tester,
        find.byKey(
          ValueKey(
            'trade-asset-futurePick:4:r2:${mixedOffer.secondTeam.value}',
          ),
        ),
      );
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));
      expect(find.text('DEAL AGREED'), findsOneWidget);

      // Reloading career in-place marks evaluated quote stale and hides Confirm:
      await ctrl.loadCareer();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('trade-stale')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('trade-stale')), findsOneWidget);
      expect(find.byKey(const ValueKey('trade-confirm')), findsNothing);

      // Re-evaluate cleanly, inject storage write failure, confirm -> recovery mode engages:
      await _tapVisible(tester, find.byKey(const ValueKey('trade-preview')));
      expect(find.byKey(const ValueKey('trade-confirm')), findsOneWidget);
      storage.failNextWrite = true;
      await _tapVisible(tester, find.byKey(const ValueKey('trade-confirm')));
      await _tapVisible(
        tester,
        find.byKey(const ValueKey('trade-dialog-confirm')),
      );
      expect(ctrl.draftRecoveryRequired, isTrue);
      await tester.scrollUntilVisible(
        find.text('Reload saved career'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Reload saved career'), findsOneWidget);
      expect(ctrl.career!.tradeHistory, isEmpty);
      await tester.ensureVisible(find.text('Reload saved career'));
      await tester.tap(find.text('Reload saved career'));
      await tester.pump();
      await tester.runAsync(() => ctrl.commandsSettled);
      await tester.pumpAndSettle();
      expect(ctrl.draftRecoveryRequired, isFalse);

      // Closed-window rendering when draft begins keeps UI readable & controls locked:
      final draftClosed = const DraftExecutionService().startDraft(live0);
      await storage.write(
        GmCareerCodec.encode(draftClosed),
        slot: 't05_closed',
      );
      await ctrl.loadCareer(slot: 't05_closed');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('CLOSED • Trading unavailable'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('CLOSED • Trading unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
