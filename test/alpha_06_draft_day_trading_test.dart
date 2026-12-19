import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_trade_screen.dart';
import 'package:basketball_manager/features/career/draft_board_screen.dart';
import 'package:basketball_manager/features/career/draft_clock_controller.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

const _user = TeamId('team-1');
const _screenshotDirectory = r'E:\ballgorithm-releases\ALPHA-06';

class _FakeTimer implements Timer {
  _FakeTimer(this.callback);
  final void Function(Timer) callback;
  bool _active = true;

  @override
  bool get isActive => _active;
  @override
  int get tick => 0;
  @override
  void cancel() => _active = false;
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2));
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  final directory = Directory(_screenshotDirectory);
  if (!directory.existsSync()) directory.createSync(recursive: true);
  File('${directory.path}\\$name').writeAsBytesSync(data!.buffer.asUint8List());
}

Future<void> _loadHardwoodFonts() async {
  for (final family in ['Barlow', 'BarlowCondensed']) {
    final loader = FontLoader(family);

    for (final weight in [
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ]) {
      final file = File('assets/fonts/$family-$weight.ttf');
      loader.addFont(
        Future.value(ByteData.sublistView(await file.readAsBytes())),
      );
    }
    await loader.load();
  }
  final materialIcons = File(
    r'C:\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  if (materialIcons.existsSync()) {
    final loader = FontLoader('MaterialIcons');
    loader.addFont(
      Future<ByteData>(
        () async => ByteData.sublistView(await materialIcons.readAsBytes()),
      ),
    );
    await loader.load();
  }
}

GmCareer _newCareer() => GmCareer.fromSetupResult(
  const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: _user,
      selectedSituation: FranchiseSituation.tanking,
      seed: 20261028,
    ),
  ),
);

({PlayerTradeProposal proposal, TradeOfferQuote quote})? _acceptedDownTrade(
  GmCareerController controller,
) {
  final career = controller.career!;
  final active = career.draftExecutionState.currentPick(career.draftOrder)!;
  if (active.currentOwnerTeamId != _user) return null;
  for (final target in career.draftOrder.picks) {
    if (target.currentOwnerTeamId == _user ||
        target.overallPick <= active.overallPick) {
      continue;
    }
    final proposal = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: _user,
      secondTeam: target.currentOwnerTeamId,
      picksFromFirst: [
        (
          draftYear: career.currentYear,
          overallPick: active.overallPick,
          expectedOwner: _user,
        ),
      ],
      picksFromSecond: [
        (
          draftYear: career.currentYear,
          overallPick: target.overallPick,
          expectedOwner: target.currentOwnerTeamId,
        ),
      ],
    );
    final quote = controller.evaluateTrade(proposal, allowDraftDay: true);
    if (quote.status == TradeOfferStatus.legalAccepted) {
      return (proposal: proposal, quote: quote);
    }
  }
  return null;
}

({PlayerTradeProposal proposal, TradeOfferQuote quote})?
_acceptedDownTradeWithFuturePick(GmCareerController controller) {
  final base = _acceptedDownTrade(controller);
  if (base == null) return null;

  final career = controller.career!;
  final futurePick = career.futureDraftPicks
      .forCurrentOwner(_user)
      .firstWhere((pick) => pick.round == 2);
  final proposal = PlayerTradeProposal(
    careerId: base.proposal.careerId,
    seasonYear: base.proposal.seasonYear,
    expectedTradeCount: base.proposal.expectedTradeCount,
    firstTeam: base.proposal.firstTeam,
    secondTeam: base.proposal.secondTeam,
    picksFromFirst: base.proposal.picksFromFirst,
    picksFromSecond: base.proposal.picksFromSecond,
    futurePicksFromFirst: [
      (
        draftYear: futurePick.draftYear,
        round: futurePick.round,
        originalOwner: futurePick.originalOwnerTeamId,
        expectedOwner: futurePick.currentOwnerTeamId,
      ),
    ],
  );
  final quote = controller.evaluateTrade(proposal, allowDraftDay: true);
  if (quote.status != TradeOfferStatus.legalAccepted) return null;
  return (proposal: proposal, quote: quote);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadHardwoodFonts);

  test(
    'controller completes 60 picks with multiple genuine draft-day trades',
    () async {
      final storage = InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(_newCareer()),
      });
      final controller = GmCareerController(storage: storage);
      addTearDown(controller.dispose);
      await controller.loadCareer();
      await controller.beginDraftNight();

      final tradedOriginalPicks = <int>{};
      var completedDraftTrades = 0;
      while (!controller.career!.draftExecutionState.isCompleted) {
        final career = controller.career!;
        final active = career.draftExecutionState.currentPick(
          career.draftOrder,
        )!;
        if (active.currentOwnerTeamId == _user) {
          if (completedDraftTrades < 2 &&
              active.originalOwnerTeamId == _user &&
              tradedOriginalPicks.add(active.overallPick)) {
            final deal = completedDraftTrades == 0
                ? _acceptedDownTradeWithFuturePick(controller)
                : _acceptedDownTrade(controller);
            if (deal != null) {
              final cursor = career.draftExecutionState.currentOverallPick;
              await controller.executeTrade(
                deal.proposal,
                deal.quote,
                allowDraftDay: true,
              );
              expect(
                controller.career!.draftExecutionState.currentOverallPick,
                cursor,
              );
              for (final futurePick in deal.proposal.futurePicksFromFirst) {
                expect(
                  controller.career!.futureDraftPicks
                      .pickFor(
                        draftYear: futurePick.draftYear,
                        round: futurePick.round,
                        originalOwnerTeamId: futurePick.originalOwner,
                      )!
                      .currentOwnerTeamId,
                  deal.proposal.secondTeam,
                );
              }
              completedDraftTrades++;
              continue;
            }
          }
          await controller.selectDraftProspect(
            prospectId: career.draftExecutionState
                .availableProspects(career.draftClass)
                .first
                .id,
          );
        } else {
          await controller.simulateNextAiDraftPick();
        }
      }

      final completed = controller.career!;
      expect(completedDraftTrades, greaterThanOrEqualTo(2));
      expect(completed.draftExecutionState.selections, hasLength(60));
      expect(
        completed.draftExecutionState.selections
            .map((selection) => selection.prospectId)
            .toSet(),
        hasLength(60),
      );
      for (final selection in completed.draftExecutionState.selections) {
        final pick = completed.draftOrder.pickAt(selection.overallPick);
        expect(selection.originalOwnerTeamId, pick.originalOwnerTeamId);
        expect(selection.selectingTeamId, pick.currentOwnerTeamId);
        expect(
          completed
              .draftExecutionState
              .draftRights[selection.prospectId.value]!
              .owningTeamId,
          selection.selectingTeamId,
        );
      }

      await controller.loadCareer();
      expect(controller.career!.draftExecutionState.selections, hasLength(60));
      expect(controller.career!.tradeHistory, hasLength(completedDraftTrades));
      await controller.advanceAiRookieSigning();
      expect(
        const RookieAiSigningService().pendingRights(controller.career!),
        isEmpty,
      );
      await controller.loadCareer();
      expect(controller.career!.draftExecutionState.isCompleted, isTrue);
      expect(controller.career!.tradeHistory, hasLength(completedDraftTrades));
    },
  );

  testWidgets('production draft trade entry preserves clock and cancel state', (
    tester,
  ) async {
    final career = _newCareer();
    final storage = InMemoryGmCareerStorage({
      'default': GmCareerCodec.encode(career),
    });
    final controller = GmCareerController(storage: storage);
    await controller.loadCareer();
    await controller.beginDraftNight();
    final timerFactory = <_FakeTimer>[];
    final clock = DraftClockController(
      initiallyEnabled: true,
      timerFactory: (_, callback) {
        final timer = _FakeTimer(callback);
        timerFactory.add(timer);
        return timer;
      },
    );
    final rootKey = GlobalKey();
    addTearDown(controller.dispose);
    addTearDown(clock.dispose);

    Future<void> pumpAt(Size size, {double scale = 1}) async {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        RepaintBoundary(
          key: rootKey,
          child: MaterialApp(
            theme: buildHardwoodCommandTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: GmDraftBoardScreen(
              controller: controller,
              clockController: clock,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'layout $size scale $scale',
      );
    }

    await pumpAt(const Size(393, 852));
    expect(find.byKey(const ValueKey('draft-trade-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('draft-trade-2')), findsOneWidget);
    await _capture(tester, rootKey, '01-draft-list-enabled-trade.png');

    await tester.tap(find.byKey(const ValueKey('draft-trade-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('draft-trade-entry-asset')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('draft-trade-entry-negotiate')),
      findsOneWidget,
    );
    await _capture(tester, rootKey, '02-trade-entry-pick.png');

    await tester.tap(find.byKey(const ValueKey('draft-trade-entry-asset')));
    await tester.pumpAndSettle();
    expect(find.byType(CareerTradeScreen), findsOneWidget);
    expect(find.text('OPEN • Draft-day trading'), findsOneWidget);
    expect(clock.isPaused, isTrue);
    final active = controller.career!.draftExecutionState.currentPick(
      controller.career!.draftOrder,
    )!;
    expect(
      tester
          .widget<CheckboxListTile>(
            find.byKey(
              ValueKey(
                'trade-asset-pick:${controller.career!.currentYear}:${active.overallPick}',
              ),
            ),
          )
          .value,
      isTrue,
    );
    await _capture(tester, rootKey, '03-trade-screen-preselected-pick.png');

    await tester.tap(
      find.byKey(const ValueKey('trade-filter-materializedPicks')),
    );
    await tester.pumpAndSettle();
    final counterparty = controller.career!.league.teams.firstWhere(
      (team) => team.id != _user,
    );
    final counterpartyPick = controller.career!.draftOrder.picks.firstWhere(
      (pick) =>
          pick.currentOwnerTeamId == counterparty.id &&
          pick.overallPick > active.overallPick,
    );
    final counterpartyAsset = find.byKey(
      ValueKey(
        'trade-asset-pick:${controller.career!.currentYear}:${counterpartyPick.overallPick}',
      ),
    );
    await tester.ensureVisible(counterpartyAsset);
    await tester.pumpAndSettle();
    await tester.tap(counterpartyAsset);
    await tester.pumpAndSettle();
    final futurePick = controller.career!.futureDraftPicks
        .forCurrentOwner(counterparty.id)
        .first;
    final futureFilter = find.byKey(const ValueKey('trade-filter-futurePicks'));
    await tester.ensureVisible(futureFilter);
    await tester.pumpAndSettle();
    await tester.tap(futureFilter);
    await tester.pumpAndSettle();
    final futureAsset = find.byKey(
      ValueKey(
        'trade-asset-futurePick:${futurePick.draftYear}:r${futurePick.round}:${futurePick.originalOwnerTeamId.value}',
      ),
    );
    await tester.ensureVisible(futureAsset);
    await tester.pumpAndSettle();
    await tester.tap(futureAsset);
    await tester.pumpAndSettle();
    await _capture(tester, rootKey, '04-current-future-pick-package.png');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(controller.career!.tradeHistory, isEmpty);
    expect(clock.isPaused, isTrue, reason: 'Cancel must not resume clock');

    final acceptedMaybe = _acceptedDownTrade(controller);
    expect(acceptedMaybe, isNotNull);
    final acceptedDeal = acceptedMaybe!;
    final activePick = controller.career!.draftExecutionState.currentPick(
      controller.career!.draftOrder,
    )!;
    await tester.tap(
      find.byKey(ValueKey('draft-trade-${activePick.overallPick}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('draft-trade-entry-asset')));
    await tester.pumpAndSettle();
    final targetTeam = controller.career!.league.teams.firstWhere(
      (team) => team.id == acceptedDeal.proposal.secondTeam,
    );
    final currentPartner = controller.career!.league.teams.firstWhere(
      (team) => team.id != _user,
    );
    if (targetTeam.id != currentPartner.id) {
      final partnerField = find.byType(DropdownButtonFormField<TeamId>);
      await tester.tap(partnerField);
      await tester.pumpAndSettle();
      await tester.tap(find.text(targetTeam.name).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(
      find.byKey(const ValueKey('trade-filter-materializedPicks')),
    );
    await tester.pumpAndSettle();
    final userActiveAsset = find.byKey(
      ValueKey(
        'trade-asset-pick:${controller.career!.currentYear}:${activePick.overallPick}',
      ),
    );
    await tester.ensureVisible(userActiveAsset);
    await tester.pumpAndSettle();
    if (tester.widget<CheckboxListTile>(userActiveAsset).value != true) {
      await tester.tap(userActiveAsset);
      await tester.pumpAndSettle();
    }
    final acquiredPick = acceptedDeal.proposal.picksFromSecond.single;
    final acquiredAsset = find.byKey(
      ValueKey(
        'trade-asset-pick:${controller.career!.currentYear}:${acquiredPick.overallPick}',
      ),
    );
    await tester.ensureVisible(acquiredAsset);
    await tester.pumpAndSettle();
    await tester.tap(acquiredAsset);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trade-preview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trade-confirm')), findsOneWidget);
    final confirmTrade = find.byKey(const ValueKey('trade-confirm'));
    await tester.ensureVisible(confirmTrade);
    await tester.pumpAndSettle();
    await tester.tap(confirmTrade);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trade-dialog-confirm')));
    await tester.pumpAndSettle();
    expect(controller.career!.tradeHistory, hasLength(1));
    expect(
      controller.career!.draftExecutionState.currentOverallPick,
      activePick.overallPick,
    );
    expect(
      controller.career!.draftOrder
          .pickAt(activePick.overallPick)
          .currentOwnerTeamId,
      targetTeam.id,
    );
    expect(clock.isPaused, isTrue);
    await _capture(tester, rootKey, '05-successful-active-pick-trade.png');
    await _capture(
      tester,
      rootKey,
      '07-ai-on-the-clock-after-trading-down.png',
    );
    final tradedPickButton = find.byKey(
      ValueKey('draft-trade-${activePick.overallPick}'),
    );
    await tester.ensureVisible(tradedPickButton);
    await tester.tap(tradedPickButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('draft-trade-entry-asset')));
    await tester.pumpAndSettle();
    final unavailablePick = find.byKey(
      ValueKey(
        'trade-asset-pick:${controller.career!.currentYear}:${activePick.overallPick}',
      ),
    );
    await tester.ensureVisible(unavailablePick);
    await tester.pumpAndSettle();
    final unavailablePickTile = tester.widget<CheckboxListTile>(
      unavailablePick,
    );
    expect(unavailablePickTile.onChanged, isNull);
    expect(
      (unavailablePickTile.subtitle! as Text).textSpan!.toPlainText(),
      contains('Already traded this season'),
    );
    await _capture(tester, rootKey, '10-unavailable-traded-pick.png');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await controller.simulateNextAiDraftPick();
    await tester.pumpAndSettle();
    final careerBeforeTradeUp = controller.career!;
    final activeAiPick = careerBeforeTradeUp.draftExecutionState.currentPick(
      careerBeforeTradeUp.draftOrder,
    )!;
    expect(activeAiPick.currentOwnerTeamId, isNot(_user));
    final userPick = careerBeforeTradeUp.draftOrder.picks.firstWhere(
      (pick) =>
          pick.originalOwnerTeamId == _user &&
          pick.currentOwnerTeamId == _user &&
          pick.overallPick > activeAiPick.overallPick,
    );
    final futureFirsts = careerBeforeTradeUp.futureDraftPicks
        .forCurrentOwner(_user)
        .where(
          (pick) =>
              pick.round == 1 &&
              pick.draftYear != careerBeforeTradeUp.currentYear + 2,
        )
        .toList();
    final tradeUp = PlayerTradeProposal(
      careerId: careerBeforeTradeUp.id,
      seasonYear: careerBeforeTradeUp.currentYear,
      expectedTradeCount: careerBeforeTradeUp.tradeHistory.length,
      firstTeam: _user,
      secondTeam: activeAiPick.currentOwnerTeamId,
      picksFromFirst: [
        (
          draftYear: careerBeforeTradeUp.currentYear,
          overallPick: userPick.overallPick,
          expectedOwner: _user,
        ),
      ],
      futurePicksFromFirst: [
        for (final pick in futureFirsts)
          (
            draftYear: pick.draftYear,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            expectedOwner: pick.currentOwnerTeamId,
          ),
      ],
      picksFromSecond: [
        (
          draftYear: careerBeforeTradeUp.currentYear,
          overallPick: activeAiPick.overallPick,
          expectedOwner: activeAiPick.currentOwnerTeamId,
        ),
      ],
    );
    final tradeUpQuote = controller.evaluateTrade(tradeUp, allowDraftDay: true);
    expect(
      tradeUpQuote.status,
      TradeOfferStatus.legalAccepted,
      reason: '${tradeUpQuote.legalReason}',
    );
    await controller.executeTrade(tradeUp, tradeUpQuote, allowDraftDay: true);
    await tester.pumpAndSettle();
    expect(
      controller.career!.draftExecutionState.currentOverallPick,
      activeAiPick.overallPick,
    );
    expect(
      controller.career!.draftOrder
          .pickAt(activeAiPick.overallPick)
          .currentOwnerTeamId,
      _user,
    );
    await _capture(
      tester,
      rootKey,
      '06-human-on-the-clock-after-trading-up.png',
    );
    final firstRights = controller
        .career!
        .draftExecutionState
        .draftRights
        .values
        .firstWhere((right) => right.owningTeamId != _user);
    final activeDraftRightsTradeButton = find.byKey(
      ValueKey('draft-trade-${firstRights.overallPick}'),
    );
    await tester.ensureVisible(activeDraftRightsTradeButton);
    await tester.tap(activeDraftRightsTradeButton);
    await tester.pumpAndSettle();
    expect(find.text('Trade for Player Rights'), findsOneWidget);
    await _capture(tester, rootKey, '08-rookie-rights-trade-entry.png');
    await tester.tap(find.byKey(const ValueKey('draft-trade-entry-asset')));
    await tester.pumpAndSettle();
    final rightsFilter = find.byKey(const ValueKey('trade-filter-rights'));
    await tester.ensureVisible(rightsFilter);
    await tester.pumpAndSettle();
    await tester.tap(rightsFilter);
    await tester.pumpAndSettle();
    final draftRightsAsset = find.byKey(
      ValueKey(
        'trade-asset-rights:${firstRights.seasonYear}:${firstRights.prospectId.value}',
      ),
    );
    await tester.ensureVisible(draftRightsAsset);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(draftRightsAsset).value, isTrue);
    expect(
      tester.widget<CheckboxListTile>(draftRightsAsset).onChanged,
      isNotNull,
    );
    await _capture(tester, rootKey, '09-trade-screen-preselected-rights.png');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(clock.isPaused, isTrue);
    final resumeClock = find.byKey(
      const ValueKey('draft-clock-pause-resume-btn'),
    );
    await tester.ensureVisible(resumeClock);
    await tester.pumpAndSettle();
    await tester.tap(resumeClock);
    await tester.pumpAndSettle();

    for (final size in const [
      Size(320, 640),
      Size(360, 800),
      Size(393, 852),
      Size(412, 915),
      Size(1280, 800),
    ]) {
      await pumpAt(size);
      if (size.width == 1280) {
        await _capture(tester, rootKey, '12-desktop-adaptation.png');
      }
    }
    for (final scale in [1.25, 1.5]) {
      await pumpAt(const Size(320, 640), scale: scale);
    }
    expect(timerFactory, isNotEmpty);

    await pumpAt(const Size(393, 852));
    expect(controller.career!.tradeHistory, hasLength(2));
    while (!controller.career!.draftExecutionState.isCompleted) {
      final current = controller.career!;
      final pick = current.draftExecutionState.currentPick(current.draftOrder)!;
      if (pick.currentOwnerTeamId == _user) {
        await controller.selectDraftProspect(
          prospectId: current.draftExecutionState
              .availableProspects(current.draftClass)
              .first
              .id,
        );
      } else {
        await controller.simulateNextAiDraftPick();
      }
      await tester.pumpAndSettle();
    }
    await controller.loadCareer();
    await controller.advanceAiRookieSigning();
    await tester.pumpAndSettle();

    final completedCareer = controller.career!;
    final unsignedRight = completedCareer.draftExecutionState.draftRights.values
        .firstWhere(
          (right) =>
              !completedCareer.rookieSigningLedger.isSigned(right.prospectId),
        );
    expect(
      controller.tradeWindowStatusFor(allowDraftDay: true)?.isOpen,
      isTrue,
    );
    final rightsTradeButton = find.byKey(
      ValueKey('draft-trade-${unsignedRight.overallPick}'),
    );
    final draftList = find.byKey(const ValueKey('draft-order-list'));
    for (
      var attempt = 0;
      attempt < 6 && rightsTradeButton.evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(draftList, const Offset(0, 900));
      await tester.pumpAndSettle();
    }
    expect(rightsTradeButton, findsOneWidget);
    await tester.ensureVisible(rightsTradeButton);
    await tester.pumpAndSettle();
    await tester.tap(rightsTradeButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Player Rights'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('draft-trade-entry-asset')));
    await tester.pumpAndSettle();
    final completedRightsFilter = find.byKey(
      const ValueKey('trade-filter-rights'),
    );
    await tester.ensureVisible(completedRightsFilter);
    await tester.pumpAndSettle();
    await tester.tap(completedRightsFilter);
    await tester.pumpAndSettle();
    final rightsAsset = find.byKey(
      ValueKey(
        'trade-asset-rights:${unsignedRight.seasonYear}:${unsignedRight.prospectId.value}',
      ),
    );
    await tester.ensureVisible(rightsAsset);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(rightsAsset).value, isTrue);
    expect(find.textContaining('→'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _capture(tester, rootKey, '11-completed-draft-after-trades.png');
    await tester.binding.setSurfaceSize(null);
  });
}
