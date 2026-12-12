import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_trade_screen.dart';
import 'package:basketball_manager/features/career/trade_inbox_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

void main() {
  testWidgets('genuine inbox counteroffer rejection and execution', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final scheduled = scheduledSeason(
      clearOffseason(
        preFreeAgencyOffseason(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        ),
      ),
    );
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(scheduled),
    });
    final controller = GmCareerController(
      storage: storage,
      roundSimulationWorker: (career, expectedRoundNumber) async =>
          const RegularSeasonRoundService().simulateNextRound(
            career,
            expectedRoundNumber: expectedRoundNumber,
          ),
    );
    addTearDown(controller.dispose);
    await controller.loadCareer();
    for (var round = 1; round <= 10; round++) {
      await controller.simulateNextRegularSeasonRound(
        expectedRoundNumber: round,
        confirmed: true,
      );
    }
    final career = controller.career!;
    expect(career.regularSeasonState!.completedRounds, 10);
    expect(career.regularSeasonState!.gameResults, hasLength(150));
    final originalReceiptIds = career.tradeHistory
        .map((receipt) => receipt.id)
        .toList();
    final offer = career.incomingTradeOffers.firstWhere(
      (candidate) =>
          candidate.isPending &&
          candidate.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == career.userFranchiseId,
          ) &&
          candidate.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == candidate.proposingTeamId,
          ),
    );
    expect(offer.createdCompletedRound, 10);
    final original = _proposalFor(career, offer);
    final sourcePlayer = original.fromFirst.first;
    final human = career.userTeam;
    final alternatives =
        <({String selectedKey, String? sourceKey, TradeOfferQuote quote})>[];
    for (final player in human.players) {
      if (player.id == sourcePlayer.playerId ||
          human.roster.categoryOf(player.id) != RosterCategory.standard ||
          offer.assets.any((asset) => asset.playerId == player.id)) {
        continue;
      }
      final contract = career.finances.contractForPlayer(player.id);
      if (contract == null) continue;
      final proposal = PlayerTradeProposal(
        careerId: original.careerId,
        seasonYear: original.seasonYear,
        expectedTradeCount: original.expectedTradeCount,
        firstTeam: original.firstTeam,
        secondTeam: original.secondTeam,
        fromFirst: [
          for (final asset in original.fromFirst)
            if (asset.playerId != sourcePlayer.playerId) asset,
          (playerId: player.id, contractId: contract.id),
        ],
        fromSecond: original.fromSecond,
        picksFromFirst: original.picksFromFirst,
        picksFromSecond: original.picksFromSecond,
        rightsFromFirst: original.rightsFromFirst,
        rightsFromSecond: original.rightsFromSecond,
        futurePicksFromFirst: original.futurePicksFromFirst,
        futurePicksFromSecond: original.futurePicksFromSecond,
      );
      alternatives.add((
        selectedKey: 'trade-asset-player:${player.id.value}',
        sourceKey: 'trade-asset-player:${sourcePlayer.playerId.value}',
        quote: TradeOfferService.evaluate(
          career,
          proposal,
          counterofferOfferId: offer.id,
        ),
      ));
    }
    final includedPicks = original.futurePicksFromFirst
        .map(
          (pick) =>
              '${pick.draftYear}:r${pick.round}:${pick.originalOwner.value}',
        )
        .toSet();
    for (final pick in career.futureDraftPicks.forCurrentOwner(
      career.userFranchiseId,
    )) {
      final logicalKey =
          '${pick.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
      if (pick.round != 2 || includedPicks.contains(logicalKey)) continue;
      final proposal = PlayerTradeProposal(
        careerId: original.careerId,
        seasonYear: original.seasonYear,
        expectedTradeCount: original.expectedTradeCount,
        firstTeam: original.firstTeam,
        secondTeam: original.secondTeam,
        fromFirst: original.fromFirst,
        fromSecond: original.fromSecond,
        picksFromFirst: original.picksFromFirst,
        picksFromSecond: original.picksFromSecond,
        rightsFromFirst: original.rightsFromFirst,
        rightsFromSecond: original.rightsFromSecond,
        futurePicksFromFirst: [
          ...original.futurePicksFromFirst,
          (
            draftYear: pick.draftYear,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            expectedOwner: career.userFranchiseId,
          ),
        ],
        futurePicksFromSecond: original.futurePicksFromSecond,
      );
      alternatives.add((
        selectedKey:
            'trade-asset-futurePick:${pick.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}',
        sourceKey: null,
        quote: TradeOfferService.evaluate(
          career,
          proposal,
          counterofferOfferId: offer.id,
        ),
      ));
    }
    final rejected = alternatives.firstWhere(
      (item) => item.quote.status == TradeOfferStatus.legalRejected,
    );
    final accepted = alternatives.firstWhere(
      (item) => item.quote.status == TradeOfferStatus.legalAccepted,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: TradeInboxScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('offer-card-${offer.id}')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(ValueKey('offer-counteroffer-${offer.id}')),
    );
    await tester.tap(find.byKey(ValueKey('offer-counteroffer-${offer.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('counteroffer-session')), findsOneWidget);
    expect(
      find.byKey(ValueKey('trade-asset-player:${sourcePlayer.playerId.value}')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(
              ValueKey('trade-asset-player:${sourcePlayer.playerId.value}'),
            ),
          )
          .value,
      isTrue,
    );
    final incomingPlayer = original.fromSecond.first;
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(
              ValueKey('trade-asset-player:${incomingPlayer.playerId.value}'),
            ),
          )
          .value,
      isTrue,
    );
    expect(find.textContaining('YOU SEND'), findsWidgets);
    expect(find.textContaining('YOU RECEIVE'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('counteroffer-return-inbox')));
    await tester.pumpAndSettle();
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((item) => item.id == offer.id)
          .status,
      IncomingTradeOfferStatus.pending,
    );
    expect(
      controller.career!.tradeHistory.map((receipt) => receipt.id),
      originalReceiptIds,
    );
    await tester.ensureVisible(
      find.byKey(ValueKey('offer-counteroffer-${offer.id}')),
    );
    await tester.tap(find.byKey(ValueKey('offer-counteroffer-${offer.id}')));
    await tester.pumpAndSettle();

    Future<void> scrollTo(Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        500,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('trade-center-scroll')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> setSelected(String key, bool selected) async {
      final finder = find.byKey(ValueKey(key));
      await scrollTo(finder);
      if (tester.widget<CheckboxListTile>(finder).value != selected) {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }
    }

    String? selectedChange;
    Future<void> choose(
      ({String selectedKey, String? sourceKey, TradeOfferQuote quote}) option,
    ) async {
      if (selectedChange != null && selectedChange != option.selectedKey) {
        await setSelected(selectedChange!, false);
      }
      final sourceKey = 'trade-asset-player:${sourcePlayer.playerId.value}';
      await setSelected(sourceKey, option.sourceKey == null);
      await setSelected(option.selectedKey, true);
      selectedChange = option.selectedKey;
      final preview = find.byKey(const ValueKey('trade-preview'));
      await scrollTo(preview);
      await tester.tap(preview);
      await tester.pumpAndSettle();
    }

    await choose(rejected);
    expect(find.textContaining('SAYS NO'), findsOneWidget);
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((item) => item.id == offer.id)
          .status,
      IncomingTradeOfferStatus.pending,
    );
    expect(
      controller.career!.tradeHistory.map((receipt) => receipt.id),
      originalReceiptIds,
    );

    await choose(accepted);
    expect(find.text('DEAL AGREED'), findsOneWidget);
    await scrollTo(find.byKey(const ValueKey('trade-confirm')));
    await tester.tap(find.byKey(const ValueKey('trade-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trade-dialog-confirm')));
    await tester.pumpAndSettle();

    final result = controller.career!;
    final resolved = result.incomingTradeOffers.singleWhere(
      (item) => item.id == offer.id,
    );
    expect(resolved.status, IncomingTradeOfferStatus.superseded);
    expect(result.tradeHistory, hasLength(originalReceiptIds.length + 1));
    final receipt = result.tradeHistory.last;
    expect(receipt.origin, TradeRecordOrigin.human);
    expect(receipt.initiatingTeamId, result.userFranchiseId);
    expect(resolved.transactionReceiptId, receipt.id);
    expect(
      resolved.resolutionReason,
      IncomingTradeOfferResolutionReason.counterofferExecuted,
    );
    expect(receipt.incomingOfferId, isNull);
    expect(receipt.assets, isNotEmpty);
    for (final asset in receipt.assets) {
      if (asset.kind == TradeAssetKind.player) {
        expect(
          result.finances.contractForPlayer(asset.playerId!)!.teamId,
          asset.to,
        );
      }
    }
    expect(
      GmCareerCodec.encode(GmCareerCodec.decode((await storage.read())!)),
      GmCareerCodec.encode(result),
    );
    await controller.loadCareer();
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((item) => item.id == offer.id)
          .status,
      IncomingTradeOfferStatus.superseded,
    );
    await expectLater(
      controller.acceptIncomingTradeOffer(offer.id),
      throwsA(isA<StateError>()),
    );
    expect(
      controller.career!.tradeHistory,
      hasLength(originalReceiptIds.length + 1),
    );
  });
  testWidgets(
    'counteroffer builder renders at phone, tablet and desktop widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final scheduled = scheduledSeason(
        clearOffseason(
          preFreeAgencyOffseason(
            seed: 20261028,
            situation: FranchiseSituation.tanking,
          ),
        ),
      );
      final round10 = completedRegularSeasonThrough(
        scheduled,
        completedRounds: 10,
      );
      final career = IncomingTradeOfferCoordinator.processCompletedRound(
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          round10,
          maxTransactionsPerMarket: 0,
        ).career,
      ).career;
      final offer = career.incomingTradeOffers.firstWhere(
        (candidate) => candidate.isPending,
      );
      final controller = GmCareerController(
        storage: InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        }),
      );
      addTearDown(controller.dispose);
      await controller.loadCareer();
      for (final size in [
        const Size(360, 740),
        const Size(720, 900),
        const Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildHardwoodCommandTheme(),
            home: CareerTradeScreen(
              controller: controller,
              initialIncomingOfferId: offer.id,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('counteroffer-session')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('trade-center-scroll')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}

PlayerTradeProposal _proposalFor(GmCareer career, IncomingTradeOffer offer) =>
    PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: career.userFranchiseId,
      secondTeam: offer.proposingTeamId,
      fromFirst: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.player &&
              asset.from == career.userFranchiseId)
            (playerId: asset.playerId!, contractId: asset.contractId!),
      ],
      fromSecond: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.player &&
              asset.from == offer.proposingTeamId)
            (playerId: asset.playerId!, contractId: asset.contractId!),
      ],
      picksFromFirst: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.pick &&
              asset.from == career.userFranchiseId)
            (
              draftYear: asset.draftYear!,
              overallPick: asset.overallPick!,
              expectedOwner: career.userFranchiseId,
            ),
      ],
      picksFromSecond: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.pick &&
              asset.from == offer.proposingTeamId)
            (
              draftYear: asset.draftYear!,
              overallPick: asset.overallPick!,
              expectedOwner: offer.proposingTeamId,
            ),
      ],
      rightsFromFirst: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.rights &&
              asset.from == career.userFranchiseId)
            (
              prospectId: asset.playerId!,
              draftYear: asset.draftYear!,
              overallPick: asset.overallPick!,
              expectedOwner: career.userFranchiseId,
            ),
      ],
      rightsFromSecond: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.rights &&
              asset.from == offer.proposingTeamId)
            (
              prospectId: asset.playerId!,
              draftYear: asset.draftYear!,
              overallPick: asset.overallPick!,
              expectedOwner: offer.proposingTeamId,
            ),
      ],
      futurePicksFromFirst: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.futurePick &&
              asset.from == career.userFranchiseId)
            (
              draftYear: asset.draftYear!,
              round: asset.round!,
              originalOwner: asset.originalOwner!,
              expectedOwner: career.userFranchiseId,
            ),
      ],
      futurePicksFromSecond: [
        for (final asset in offer.assets)
          if (asset.kind == TradeAssetKind.futurePick &&
              asset.from == offer.proposingTeamId)
            (
              draftYear: asset.draftYear!,
              round: asset.round!,
              originalOwner: asset.originalOwner!,
              expectedOwner: offer.proposingTeamId,
            ),
      ],
    );
