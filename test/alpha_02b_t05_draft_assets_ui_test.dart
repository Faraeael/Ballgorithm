import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/career_team_tab.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';

const TeamId _user = TeamId('team-1');
const int _seed = 20261028;

GmCareer _preDraftCareer() {
  final setup = const CareerSetupService().generate(
    const CareerSetupRequest(
      selectedTeamId: _user,
      selectedSituation: FranchiseSituation.contender,
      seed: _seed,
    ),
  );
  return GmCareer.fromSetupResult(setup, id: 't05-draft-assets-predraft');
}

GmCareer _postDraftCareer(GmCareer preDraft) {
  const draft = DraftExecutionService();
  var c = draft.startDraft(preDraft);
  while (!c.draftExecutionState.isCompleted) {
    final state = c.draftExecutionState;
    if (state.isHumanTurn(order: c.draftOrder, userTeamId: c.userFranchiseId)) {
      final pick = c.draftClass.prospects.firstWhere(
        (p) => !state.isProspectSelected(p.id),
      );
      c = draft.makeHumanSelection(career: c, prospectId: pick.id);
    } else {
      c = draft.executeAiSelection(c);
    }
  }
  const aiSign = RookieAiSigningService();
  c = aiSign.initialize(c);
  while (aiSign.pendingRights(c).isNotEmpty) {
    c = aiSign.applyNextDecision(c);
  }
  return c;
}

Future<GmCareerController> _controllerFor(GmCareer career) async {
  final controller = GmCareerController(
    storage: InMemoryGmCareerStorage({'default': GmCareerCodec.encode(career)}),
  );
  await controller.loadCareer();
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _pumpTeamTab(
  WidgetTester tester,
  GmCareerController controller, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: buildHardwoodCommandTheme(),
      home: Scaffold(body: CareerTeamTab(controller: controller)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDraftAssets(WidgetTester tester) async {
  final btn = find.byKey(const ValueKey('team-view-draft-assets'));
  expect(btn, findsOneWidget);
  await tester.ensureVisible(btn);
  await tester.pumpAndSettle();
  await tester.tap(btn);
  await tester.pumpAndSettle();
  expect(
    find.byKey(const ValueKey('career-draft-assets-view')),
    findsOneWidget,
  );
}

void main() {
  testWidgets(
    'Draft Assets renders pre-draft [Y..Y+3] horizon, materialized slots, projected future quality without invented slots, and responsive layouts cleanly',
    (tester) async {
      final career = _preDraftCareer();
      final ctrl = await _controllerFor(career);

      for (final viewport in [
        const Size(360, 640),
        const Size(390, 844),
        const Size(800, 1280),
        const Size(1280, 900),
      ]) {
        await _pumpTeamTab(tester, ctrl, size: viewport);
        await _openDraftAssets(tester);
        expect(tester.takeException(), isNull, reason: 'overflow at $viewport');
      }

      // Summary counts reconcile with pre-draft 4-year inventory:
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r1')),
          matching: find.text('4'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r2')),
          matching: find.text('4'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-traded')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      expect(find.text('Years 1–4'), findsOneWidget);

      for (final y in [1, 2, 3, 4]) {
        expect(find.byKey(ValueKey('draft-assets-year-$y')), findsOneWidget);
      }

      // Year 1 shows materialized overallPick slots; future Year 2-4 rows show projected quality tiers and NO '#N' slots:
      final y1Row = find.byKey(const ValueKey('draft-assets-pick-1-r1-team-1'));
      final y1Pick = career.draftOrder.round1Picks.singleWhere(
        (p) => p.originalOwnerTeamId == _user,
      );
      expect(
        find.descendant(
          of: y1Row,
          matching: find.textContaining('Pick #${y1Pick.overallPick}'),
        ),
        findsOneWidget,
      );

      final y2Row = find.byKey(const ValueKey('draft-assets-pick-2-r1-team-1'));
      final y2Texts = tester
          .widgetList<Text>(
            find.descendant(of: y2Row, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? '')
          .join(' | ');
      expect(y2Texts, contains('Projected'));
      expect(RegExp(r'#\d+').hasMatch(y2Texts), isFalse);
      expect(find.textContaining('Own pick'), findsWidgets);
    },
  );

  testWidgets(
    'Draft Assets renders post-draft [Y+1..Y+4] horizon cleanly without consumed Y selections',
    (tester) async {
      final post = _postDraftCareer(_preDraftCareer());
      final ctrl = await _controllerFor(post);

      await _pumpTeamTab(tester, ctrl, size: const Size(1280, 900));
      await _openDraftAssets(tester);

      expect(find.byKey(const ValueKey('draft-assets-year-1')), findsNothing);
      for (final y in [2, 3, 4, 5]) {
        expect(find.byKey(ValueKey('draft-assets-year-$y')), findsOneWidget);
      }
      expect(find.text('Years 2–5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Draft Assets distinguishes consumed picks from available selections during partial in-progress draft',
    (tester) async {
      final pre = _preDraftCareer();
      const draft = DraftExecutionService();
      var partial = draft.startDraft(pre);
      // Execute first 3 picks only.
      for (var i = 0; i < 3; i++) {
        final state = partial.draftExecutionState;
        if (state.isHumanTurn(
          order: partial.draftOrder,
          userTeamId: partial.userFranchiseId,
        )) {
          final pick = partial.draftClass.prospects.firstWhere(
            (p) => !state.isProspectSelected(p.id),
          );
          partial = draft.makeHumanSelection(
            career: partial,
            prospectId: pick.id,
          );
        } else {
          partial = draft.executeAiSelection(partial);
        }
      }
      // Also test when user's own R1 #pick WAS consumed vs unconsumed: execute until pick #userPick is selected if needed,
      // or verify all picks <= 3 show Selection completed and unconsumed remain available:
      while (partial.draftExecutionState.selections.length <
          pre.draftOrder.round1Picks
              .singleWhere((p) => p.originalOwnerTeamId == _user)
              .overallPick) {
        final state = partial.draftExecutionState;
        if (state.isHumanTurn(
          order: partial.draftOrder,
          userTeamId: partial.userFranchiseId,
        )) {
          final pick = partial.draftClass.prospects.firstWhere(
            (p) => !state.isProspectSelected(p.id),
          );
          partial = draft.makeHumanSelection(
            career: partial,
            prospectId: pick.id,
          );
        } else {
          partial = draft.executeAiSelection(partial);
        }
      }

      final ctrl = await _controllerFor(partial);
      await _pumpTeamTab(tester, ctrl, size: const Size(390, 844));
      await _openDraftAssets(tester);

      // Consumed Y1 R1 pick displays 'Selection completed', and user R2 Y1 pick remains 'Trade window closed' (draft in progress).
      final consumedRow = find.byKey(
        const ValueKey('draft-assets-pick-1-r1-team-1'),
      );
      expect(
        find.descendant(
          of: consumedRow,
          matching: find.textContaining('Selection completed'),
        ),
        findsWidgets,
      );
      final remainingR2Row = find.byKey(
        const ValueKey('draft-assets-pick-1-r2-team-1'),
      );
      expect(
        find.descendant(
          of: remainingR2Row,
          matching: find.text('Trade window closed'),
        ),
        findsOneWidget,
      );
      // Consumed Y1 R1 is NOT counted in available 1st-round picks (only Y2, Y3, Y4 = 3 available R1s):
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r1')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(find.text('Trade window closed (read-only)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Draft Assets clearly presents Own, Acquired, Traded Away, multiple R1s, empty rounds, and already-traded status',
    (tester) async {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: _user,
          selectedSituation: FranchiseSituation.contender,
          seed: _seed,
        ),
      );
      var c = GmCareer.fromSetupResult(setup, id: 't05-mixed-ownership');

      // Acquire team-2 & team-3 Year-2 R1 picks via TradeOfferService/PlayerTradeService;
      // also trade away user Year-3 R1 and Year-3 R2 to leave Year-3 empty for user!
      PlayerTradeProposal buildSwap(
        GmCareer cur, {
        required TeamId opp,
        required List<FutureDraftPickTradeAsset> ff,
        required List<FutureDraftPickTradeAsset> fs,
      }) => PlayerTradeProposal(
        careerId: cur.id,
        seasonYear: cur.currentYear,
        expectedTradeCount: cur.tradeHistory.length,
        firstTeam: _user,
        secondTeam: opp,
        futurePicksFromFirst: ff,
        futurePicksFromSecond: fs,
      );

      // Step 1: Trade user Y3 R1 + Y3 R2 to team-2 for team-2 Y2 R1 + team-2 Y4 R2
      final p1 = buildSwap(
        c,
        opp: const TeamId('team-2'),
        ff: const [
          (draftYear: 3, round: 1, originalOwner: _user, expectedOwner: _user),
          (draftYear: 3, round: 2, originalOwner: _user, expectedOwner: _user),
        ],
        fs: const [
          (
            draftYear: 2,
            round: 1,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
          (
            draftYear: 4,
            round: 2,
            originalOwner: TeamId('team-2'),
            expectedOwner: TeamId('team-2'),
          ),
        ],
      );
      c = PlayerTradeService.buildCandidate(c, p1);
      // Step 2: Trade acquired team-2 Y4 R2 + user Y4 R2? Let's just acquire team-3 Y2 R1 for user Y4 R2 + user Y1 R2
      final uY1R2 = c.draftOrder.round2Picks.firstWhere(
        (p) => p.currentOwnerTeamId == _user,
      );
      final p2 = PlayerTradeProposal(
        careerId: c.id,
        seasonYear: c.currentYear,
        expectedTradeCount: c.tradeHistory.length,
        firstTeam: _user,
        secondTeam: const TeamId('team-3'),
        picksFromFirst: [
          (draftYear: 1, overallPick: uY1R2.overallPick, expectedOwner: _user),
        ],
        futurePicksFromSecond: const [
          (
            draftYear: 2,
            round: 1,
            originalOwner: TeamId('team-3'),
            expectedOwner: TeamId('team-3'),
          ),
        ],
      );
      c = PlayerTradeService.buildCandidate(c, p2);

      final ctrl = await _controllerFor(c);
      await _pumpTeamTab(tester, ctrl, size: const Size(390, 844));
      await _openDraftAssets(tester);

      // Multiple acquired R1 picks in Year 2 (user owns team-1, team-2, team-3 R1s):
      final y2r1 = find.byKey(const ValueKey('draft-assets-y2-r1'));
      expect(
        find.descendant(
          of: y2r1,
          matching: find.textContaining('1ST ROUND (3 held)'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-pick-2-r1-team-2')),
          matching: find.textContaining('Acquired pick'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-pick-2-r1-team-2')),
          matching: find.text('Already traded this season'),
        ),
        findsOneWidget,
      );

      // Empty rounds for Year 3 R1 & R2, plus Traded Away rows shown below:
      expect(
        find.byKey(const ValueKey('draft-assets-y3-r1-empty')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('draft-assets-y3-r2-empty')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-pick-3-r1-team-1')),
          matching: find.textContaining('Traded away'),
        ),
        findsOneWidget,
      );

      // Summary counts reconcile: R1 owned = 4 + 2 - 1 = 5; R2 owned = 4 + 1 - 2 = 3; Traded away = 3.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r1')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-r2')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('draft-assets-summary-traded')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
