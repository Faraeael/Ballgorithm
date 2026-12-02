import 'dart:async';

import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_trade_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

class _ControlledWriteStorage extends InMemoryGmCareerStorage {
  _ControlledWriteStorage(super.initialSlots);

  Completer<void>? pendingWrite;
  bool persistBeforeThrow = false;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (pendingWrite != null) {
      await pendingWrite!.future;
    }
    if (shouldThrowOnWrite) {
      if (persistBeforeThrow) {
        shouldThrowOnWrite = false;
        await super.write(data, slot: slot);
        shouldThrowOnWrite = true;
      }
      throw const GmCareerStorageException('Simulated write failure');
    }
    return super.write(data, slot: slot);
  }
}

PlayerTradeProposal _legalProposal(GmCareer career) {
  int salaryOf(Player p) {
    final contract = career.finances.contractForPlayer(p.id);
    if (contract == null) return 0;
    return career.finances.scheduleFor(contract.id)?.annualSalaries.first ?? 0;
  }

  final first = career.userTeam;
  final userPlayers = first.roster.standardPlayers.toList()
    ..sort((a, b) => salaryOf(b).compareTo(salaryOf(a)));
  for (final second in career.league.teams.where((t) => t.id != first.id)) {
    final partnerPlayers = second.roster.standardPlayers.toList()
      ..sort((a, b) => salaryOf(a).compareTo(salaryOf(b)));
    for (final outgoing in userPlayers) {
      for (final incoming in partnerPlayers) {
        final proposal = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: first.id,
          secondTeam: second.id,
          fromFirst: [
            (
              playerId: outgoing.id,
              contractId: career.finances.contractForPlayer(outgoing.id)!.id,
            ),
          ],
          fromSecond: [
            (
              playerId: incoming.id,
              contractId: career.finances.contractForPlayer(incoming.id)!.id,
            ),
          ],
        );
        final quote = TradeOfferService.evaluate(career, proposal);
        if (quote.status == TradeOfferStatus.legalAccepted) {
          return proposal;
        }
      }
    }
  }
  throw StateError('No legal trade in fixture');
}

void main() {
  late GmCareer scheduled;
  late GmCareer round54;

  setUpAll(() {
    scheduled = scheduledSeason(clearOffseason(preFreeAgencyOffseason()));
    round54 = completedRegularSeasonThrough(scheduled, completedRounds: 54);
  });

  testWidgets('shows regular-season window and deadline simulation action', (
    tester,
  ) async {
    final controller = GmCareerController(
      storage: InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(scheduled),
      }),
    );
    addTearDown(controller.dispose);
    await controller.loadCareer();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: Scaffold(body: CareerTradeScreen(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('OPEN • 55 rounds remain before the Round 56 deadline.'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: Scaffold(
          body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final options = find.byKey(const ValueKey('home-sim-options-button'));
    await tester.ensureVisible(options);
    await tester.tap(options);
    await tester.pumpAndSettle();
    final deadline = find.byKey(const ValueKey('sim-option-trade-deadline'));
    expect(deadline, findsOneWidget);
    expect(find.text('Simulate to Trade Deadline (55 rounds)'), findsOneWidget);
    await tester.tap(deadline);
    await tester.pumpAndSettle();
    expect(find.text('Simulate 55 Rounds?'), findsOneWidget);
    expect(
      find.textContaining('Simulate Rounds 1–55 (825 league games)'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('cancel-start-regular-season')));
    await tester.pumpAndSettle();
  });
  testWidgets('deadline simulation commits Round 55 without starting 56', (
    tester,
  ) async {
    final controller = GmCareerController(
      storage: InMemoryGmCareerStorage({
        'default': GmCareerCodec.encode(round54),
      }),
    );
    addTearDown(controller.dispose);
    await controller.loadCareer();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildHardwoodCommandTheme(),
        home: Scaffold(
          body: CareerHomeScreen(controller: controller, onSelectTab: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('home-sim-options-button')),
    );
    await tester.tap(find.byKey(const ValueKey('home-sim-options-button')));
    await tester.pumpAndSettle();
    final deadline = find.byKey(const ValueKey('sim-option-trade-deadline'));
    expect(find.text('Simulate to Trade Deadline (1 round)'), findsOneWidget);
    await tester.tap(deadline);
    await tester.pumpAndSettle();
    expect(find.text('Simulate 1 Round?'), findsOneWidget);
    expect(
      find.textContaining('Simulate Rounds 55–55 (15 league games)'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('confirm-simulate-batch')));
    await tester.pump();
    await tester.runAsync(() async {
      final timeout = Stopwatch()..start();
      while (controller.isBatchSimulating &&
          timeout.elapsed < const Duration(minutes: 2)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(controller.isBatchSimulating, isFalse);
    expect(controller.career!.regularSeasonState!.completedRounds, 55);
  });

  test(
    'round 56 save-failure, recovery, reload, and committed close semantics',
    () async {
      final round55 = const RegularSeasonRoundService().simulateNextRound(
        round54,
        expectedRoundNumber: 55,
      );
      final storage = _ControlledWriteStorage({
        'default': GmCareerCodec.encode(round55),
      });
      final controller = GmCareerController(storage: storage);
      addTearDown(controller.dispose);
      await controller.loadCareer();

      expect(controller.career!.regularSeasonState!.completedRounds, 55);
      expect(controller.tradeWindowStatus!.isOpen, isTrue);
      expect(controller.tradeWindowStatus!.roundsRemaining, 0);

      final proposal = _legalProposal(controller.career!);
      final quote = controller.evaluateTrade(proposal);
      expect(quote.status, TradeOfferStatus.legalAccepted);

      // Pause Round 56 write so we can observe active-simulation trade lock,
      // then fail the write before durable state changes.
      final writeGate = Completer<void>();
      storage.pendingWrite = writeGate;
      storage.shouldThrowOnWrite = true;

      final simFuture = controller.simulateNextRegularSeasonRound(
        expectedRoundNumber: 56,
        confirmed: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(controller.tradeWindowStatus!.isOpen, isFalse);
      expect(
        controller.tradeWindowStatus!.reason,
        TradeWindowClosureReason.commandInProgress,
      );
      expect(
        controller.evaluateTrade(proposal).legalReason,
        PlayerTradeRejection.windowClosed,
      );
      await expectLater(
        controller.executeTrade(proposal, quote),
        throwsStateError,
      );

      writeGate.complete();
      storage.pendingWrite = null;
      await expectLater(simFuture, throwsA(isA<GmCareerStorageException>()));

      // Failed save must not publish uncommitted Round 56 and must require recovery.
      expect(controller.career!.regularSeasonState!.completedRounds, 55);
      expect(controller.draftRecoveryRequired, isTrue);
      expect(controller.tradeWindowStatus!.isOpen, isFalse);
      expect(
        controller.tradeWindowStatus!.reason,
        TradeWindowClosureReason.recoveryRequired,
      );
      expect(
        controller.evaluateTrade(proposal).legalReason,
        PlayerTradeRejection.windowClosed,
      );
      await expectLater(
        controller.executeTrade(proposal, quote),
        throwsStateError,
      );

      // Reload restores durable Round 55 deadline status.
      await controller.loadCareer();
      expect(controller.draftRecoveryRequired, isFalse);
      expect(controller.career!.regularSeasonState!.completedRounds, 55);
      expect(controller.tradeWindowStatus!.isOpen, isTrue);
      expect(controller.tradeWindowStatus!.roundsRemaining, 0);

      // Uncertain write: storage persists Round 56 before throwing.
      storage.persistBeforeThrow = true;
      storage.shouldThrowOnWrite = true;
      await expectLater(
        controller.simulateNextRegularSeasonRound(
          expectedRoundNumber: 56,
          confirmed: true,
        ),
        throwsA(isA<GmCareerStorageException>()),
      );
      expect(controller.career!.regularSeasonState!.completedRounds, 55);
      expect(controller.draftRecoveryRequired, isTrue);

      // Reload restores committed Round 56 from durable state and closes trading.
      await controller.loadCareer();
      expect(controller.draftRecoveryRequired, isFalse);
      expect(controller.career!.regularSeasonState!.completedRounds, 56);
      expect(controller.tradeWindowStatus!.isOpen, isFalse);
      expect(
        controller.tradeWindowStatus!.reason,
        TradeWindowClosureReason.deadlinePassed,
      );
      await expectLater(
        controller.executeTrade(proposal, quote),
        throwsA(isA<TradeQuoteRejected>()),
      );
    },
  );
}
