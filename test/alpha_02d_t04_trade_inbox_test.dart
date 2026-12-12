import 'dart:async';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/league_transaction_model.dart';
import 'package:basketball_manager/features/career/trade_inbox_screen.dart';
import 'package:basketball_manager/features/career/career_market_tab.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:basketball_manager/features/career/widgets/hardwood_components.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

class _GatedGmCareerStorage extends InMemoryGmCareerStorage {
  _GatedGmCareerStorage(super.initialSlots);

  final writeStarted = Completer<void>();
  final releaseWrite = Completer<void>();

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (!writeStarted.isCompleted) writeStarted.complete();
    await releaseWrite.future;
    await super.write(data, slot: slot);
  }
}

GmCareer _scheduledSeedCareer() => scheduledSeason(
  clearOffseason(
    preFreeAgencyOffseason(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
    ),
  ),
);

Widget _testApp(GmCareerController controller) => RepaintBoundary(
  key: const ValueKey('t04-screen-capture'),
  child: MaterialApp(
    theme: buildHardwoodCommandTheme(),
    home: Scaffold(
      body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
    ),
  ),
);

Widget _inboxTestApp(GmCareerController controller, {Key? appKey}) =>
    RepaintBoundary(
      key: const ValueKey('t04-screen-capture'),
      child: MaterialApp(
        key: appKey,
        theme: buildHardwoodCommandTheme(),
        home: TradeInboxScreen(controller: controller),
      ),
    );

late GmCareer _captureCareer;

GmCareer _careerWithGeneratedOffers() {
  final round10 = completedRegularSeasonThrough(
    _scheduledSeedCareer(),
    completedRounds: 10,
  );
  final afterAiMarket =
      AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
        round10,
        maxTransactionsPerMarket: 0,
      ).career;
  return IncomingTradeOfferCoordinator.processCompletedRound(
    afterAiMarket,
  ).career;
}

List<IncomingTradeOffer> _orderedPendingOffers(GmCareer career) =>
    career.incomingTradeOffers.where((offer) => offer.isPending).toList()
      ..sort((a, b) => a.id.compareTo(b.id));

void main() {
  setUpAll(() {
    _captureCareer = _careerWithGeneratedOffers();
  });

  testWidgets('empty inbox exposes pending and resolved empty states', (
    tester,
  ) async {
    final career = _scheduledSeedCareer();
    final controller = GmCareerController(
      storage: InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(career),
      }),
    );
    addTearDown(controller.dispose);
    await controller.loadCareer();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: TradeInboxScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No pending trade offers.'), findsOneWidget);
    expect(find.text('0 pending · 0 total'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('offer-filter-resolved')));
    await tester.pumpAndSettle();
    expect(find.text('No resolved trade offers.'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: Scaffold(body: CareerMarketTab(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('market-open-trade-inbox')));
    await tester.pumpAndSettle();
    expect(find.text('Trade Inbox'), findsOneWidget);
  });

  testWidgets(
    'Round 10 offer persists, appears in Home and Inbox, accepts, declines and reloads',
    (tester) async {
      final storage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(_scheduledSeedCareer()),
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
      await tester.pumpWidget(_testApp(controller));
      await tester.pumpAndSettle();

      for (var round = 1; round <= 10; round++) {
        await controller.simulateNextRegularSeasonRound(
          expectedRoundNumber: round,
          confirmed: true,
        );
        await tester.pump();
      }

      final careerAtRound10 = controller.career!;
      expect(careerAtRound10.regularSeasonState!.completedRounds, 10);
      expect(careerAtRound10.regularSeasonState!.gameResults, hasLength(150));
      final pending = careerAtRound10.incomingTradeOffers
          .where((offer) => offer.isPending)
          .toList();
      expect(pending, isNotEmpty);
      expect(controller.newIncomingTradeOfferIds, isNotEmpty);
      await tester.ensureVisible(
        find.byKey(const ValueKey('home-open-trade-inbox')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('new offer'), findsOneWidget);
      final persistedAtRound10 = GmCareerCodec.decode((await storage.read())!);
      expect(
        persistedAtRound10.incomingTradeOffers.map((offer) => offer.id),
        careerAtRound10.incomingTradeOffers.map((offer) => offer.id),
      );

      await tester.tap(find.byKey(const ValueKey('home-open-trade-inbox')));
      await tester.pumpAndSettle();
      final acceptedOffer = _orderedPendingOffers(careerAtRound10).first;
      expect(
        find.byKey(ValueKey('offer-card-${acceptedOffer.id}')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(ValueKey('offer-card-${acceptedOffer.id}')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('offer-detail-${acceptedOffer.id}')),
        findsOneWidget,
      );
      expect(find.text('YOU RECEIVE'), findsOneWidget);
      expect(find.text('YOU SEND'), findsOneWidget);
      expect(find.textContaining('Current-year estimate'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(ValueKey('offer-accept-${acceptedOffer.id}')),
      );
      await tester.tap(
        find.byKey(ValueKey('offer-accept-${acceptedOffer.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('offer-confirm-accept')));
      await tester.pumpAndSettle();

      final acceptedCareer = controller.career!;
      final resolvedAccepted = acceptedCareer.incomingTradeOffers.singleWhere(
        (offer) => offer.id == acceptedOffer.id,
      );
      expect(resolvedAccepted.status, IncomingTradeOfferStatus.accepted);
      expect(find.text('Accepted'), findsOneWidget);
      expect(
        acceptedCareer.tradeHistory,
        hasLength(careerAtRound10.tradeHistory.length + 1),
      );
      final receipt = acceptedCareer.tradeHistory.singleWhere(
        (record) => record.id == resolvedAccepted.transactionReceiptId,
      );
      expect(
        receipt.assets.map((asset) => asset.toJson()),
        acceptedOffer.assets.map((asset) => asset.toJson()),
      );
      var expectedPayrollDelta = 0;
      for (final asset in receipt.assets) {
        if (asset.kind == TradeAssetKind.player) {
          final contract = acceptedCareer.finances.contractForPlayer(
            asset.playerId!,
          );
          expect(contract?.teamId, asset.to);
          final schedule = careerAtRound10.finances.scheduleFor(
            asset.contractId!,
          )!;
          final salary = schedule.salaryForYear(careerAtRound10.currentYear)!;
          if (asset.to == careerAtRound10.userFranchiseId) {
            expectedPayrollDelta += salary;
          } else if (asset.from == careerAtRound10.userFranchiseId) {
            expectedPayrollDelta -= salary;
          }
        } else if (asset.kind == TradeAssetKind.futurePick) {
          final pick = acceptedCareer.futureDraftPicks.pickFor(
            draftYear: asset.draftYear!,
            round: asset.round!,
            originalOwnerTeamId: asset.originalOwner!,
          );
          expect(pick?.currentOwnerTeamId, asset.to);
        }
      }
      expect(
        acceptedCareer.finances.cashPayrollFor(
              careerAtRound10.userFranchiseId,
              careerAtRound10.currentYear,
            ) -
            careerAtRound10.finances.cashPayrollFor(
              careerAtRound10.userFranchiseId,
              careerAtRound10.currentYear,
            ),
        expectedPayrollDelta,
      );
      expect(receipt.origin, TradeRecordOrigin.aiOfferedHumanAccepted);
      expect(receipt.incomingOfferId, acceptedOffer.id);
      expect(
        LeagueTransactionHistoryView.fromCareer(
          acceptedCareer,
        ).entries.any((entry) => entry.id == receipt.id),
        isTrue,
      );
      final persistedAccepted = GmCareerCodec.decode((await storage.read())!);
      expect(
        GmCareerCodec.encode(persistedAccepted),
        GmCareerCodec.encode(acceptedCareer),
      );
      final receiptCount = acceptedCareer.tradeHistory.length;
      final reloadedController = GmCareerController(storage: storage);
      addTearDown(reloadedController.dispose);
      await reloadedController.loadCareer();
      expect(reloadedController.newIncomingTradeOfferIds, isEmpty);
      await expectLater(
        reloadedController.acceptIncomingTradeOffer(acceptedOffer.id),
        throwsA(isA<StateError>()),
      );
      expect(reloadedController.career!.tradeHistory, hasLength(receiptCount));
      expect(
        reloadedController.career!.incomingTradeOffers
            .singleWhere((offer) => offer.id == acceptedOffer.id)
            .status,
        IncomingTradeOfferStatus.accepted,
      );

      final declineStorage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(persistedAtRound10),
      });
      final declineController = GmCareerController(storage: declineStorage);
      addTearDown(declineController.dispose);
      await declineController.loadCareer();
      await tester.pumpWidget(
        _inboxTestApp(
          declineController,
          appKey: const ValueKey('decline-inbox-app'),
        ),
      );
      await tester.pumpAndSettle();
      final beforeDecline = declineController.career!;
      final declinedOffer = _orderedPendingOffers(persistedAtRound10).first;
      await tester.tap(find.byKey(ValueKey('offer-card-${declinedOffer.id}')));
      await tester.pumpAndSettle();
      expect(
        declineController.career!.incomingTradeOffers
            .singleWhere((offer) => offer.id == declinedOffer.id)
            .isPending,
        isTrue,
      );
      expect(
        find.byKey(ValueKey('offer-detail-${declinedOffer.id}')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(ValueKey('offer-decline-${declinedOffer.id}')),
      );
      await tester.tap(
        find.byKey(ValueKey('offer-decline-${declinedOffer.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('offer-confirm-decline')));
      await tester.pumpAndSettle();
      final afterDecline = declineController.career!;
      expect(
        afterDecline.incomingTradeOffers
            .singleWhere((offer) => offer.id == declinedOffer.id)
            .status,
        IncomingTradeOfferStatus.declined,
      );
      expect(find.text('Declined'), findsOneWidget);
      expect(identical(afterDecline.league, beforeDecline.league), isTrue);
      expect(identical(afterDecline.finances, beforeDecline.finances), isTrue);
      expect(
        afterDecline.tradeHistory.map((record) => record.id),
        beforeDecline.tradeHistory.map((record) => record.id),
      );
      await declineController.loadCareer();
      expect(
        declineController.career!.incomingTradeOffers
            .singleWhere((offer) => offer.id == declinedOffer.id)
            .status,
        IncomingTradeOfferStatus.declined,
      );
    },
  );

  testWidgets('busy offer commands disable both resolution actions', (
    tester,
  ) async {
    final offer = _orderedPendingOffers(_captureCareer).first;
    final storage = _GatedGmCareerStorage({
      'default': GmCareerCodec.encode(_captureCareer),
    });
    final controller = GmCareerController(storage: storage);
    addTearDown(controller.dispose);
    await controller.loadCareer();
    await tester.pumpWidget(_inboxTestApp(controller));
    await tester.pumpAndSettle();

    final command = controller.acceptIncomingTradeOffer(offer.id);
    await storage.writeStarted.future;
    await tester.pump();
    expect(
      tester
          .widget<HardwoodPrimaryCta>(
            find.byKey(ValueKey('offer-accept-${offer.id}')),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<HardwoodSecondaryButton>(
            find.byKey(ValueKey('offer-decline-${offer.id}')),
          )
          .onPressed,
      isNull,
    );
    storage.releaseWrite.complete();
    await command;
    await tester.pumpAndSettle();
  });

  testWidgets('failed offer save shows recovery state without resolving', (
    tester,
  ) async {
    final offer = _orderedPendingOffers(_captureCareer).first;
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(_captureCareer),
    });
    final controller = GmCareerController(storage: storage);
    addTearDown(controller.dispose);
    await controller.loadCareer();
    storage.shouldThrowOnWrite = true;
    await tester.pumpWidget(_inboxTestApp(controller));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(ValueKey('offer-accept-${offer.id}')),
    );
    await tester.tap(find.byKey(ValueKey('offer-accept-${offer.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('offer-confirm-accept')));
    await tester.pumpAndSettle();

    expect(controller.draftRecoveryRequired, isTrue);
    expect(
      find.textContaining('Reload the saved career before resolving offers'),
      findsOneWidget,
    );
    expect(
      controller.career!.incomingTradeOffers
          .singleWhere((candidate) => candidate.id == offer.id)
          .isPending,
      isTrue,
    );
    expect(
      controller.career!.tradeHistory,
      hasLength(_captureCareer.tradeHistory.length),
    );
  });

  for (final size in [
    const Size(360, 740),
    const Size(720, 900),
    const Size(1280, 800),
  ]) {
    testWidgets('trade inbox renders at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      final controller = GmCareerController(
        storage: InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(_captureCareer),
        }),
      );
      addTearDown(controller.dispose);
      await controller.loadCareer();
      await tester.pumpWidget(_inboxTestApp(controller));
      await tester.pumpAndSettle();

      final offer = _orderedPendingOffers(controller.career!).first;
      await tester.tap(find.byKey(ValueKey('offer-card-${offer.id}')));
      await tester.pumpAndSettle();
      expect(find.text('YOU RECEIVE'), findsOneWidget);
      expect(find.text('YOU SEND'), findsOneWidget);
    });
  }
}
