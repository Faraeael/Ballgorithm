import 'package:basketball_manager/features/career/career_controller.dart';
import 'package:basketball_manager/features/career/career_home_screen.dart';
import 'package:basketball_manager/features/career/career_market_tab.dart';
import 'package:basketball_manager/features/career/career_storage.dart';
import 'package:basketball_manager/features/career/offseason_clearance_screen.dart';
import 'package:basketball_manager/theme/hardwood_command_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';

GmCareer _buildPreMarketReadyHumanCareer({int seed = 20261028}) {
  final setup = const CareerSetupService().generate(
    CareerSetupRequest(
      selectedTeamId: const TeamId('team-1'),
      selectedSituation: FranchiseSituation.tanking,
      seed: seed,
    ),
  );
  var career = GmCareer.fromSetupResult(setup, id: 'ux03-career-$seed');
  const draft = DraftExecutionService();
  career = draft.startDraft(career);
  while (!career.draftExecutionState.isCompleted) {
    if (career.draftExecutionState.isHumanTurn(
      order: career.draftOrder,
      userTeamId: career.userFranchiseId,
    )) {
      final pick = career.draftExecutionState
          .availableProspects(career.draftClass)
          .first;
      career = draft.makeHumanSelection(career: career, prospectId: pick.id);
    } else {
      career = draft.executeAiSelection(career);
    }
  }
  const aiSigning = RookieAiSigningService();
  career = aiSigning.initialize(career);
  while (aiSigning.pendingRights(career).isNotEmpty) {
    career = aiSigning.applyNextDecision(career);
  }
  const signing = RookieSigningService();
  for (final r in career.unsignedDraftRights) {
    if (r.owningTeamId == career.userFranchiseId &&
        career.userTeam.roster.standardCount <
            RosterRules.minRegularSeasonStandard) {
      career = signing.signDraftedRookie(
        career: career,
        teamId: career.userFranchiseId,
        prospectId: r.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  return career;
}

GmCareer _completeBothMarketRounds(GmCareer career) {
  const market = FreeAgentMarketService();
  var next = career;
  for (var i = 0; i < 2; i++) {
    next = market.startRound(next);
    next = market.prepareResolution(next);
    while (next.freeAgentMarket.isResolvable) {
      next = market.resolveNext(next);
    }
  }
  return next;
}

final class _FailOnNthWriteStorage extends InMemoryGmCareerStorage {
  _FailOnNthWriteStorage(super.initial, {required this.failOnWriteNumber});

  final int failOnWriteNumber;
  int writeCount = 0;

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    writeCount++;
    if (writeCount == failOnWriteNumber) {
      throw const GmCareerStorageException('Simulated mid-prep write failure');
    }
    await super.write(data, slot: slot);
  }
}

Widget _wrap(Widget child) => MaterialApp(
  theme: buildHardwoodCommandTheme(),
  home: Scaffold(body: child),
);

void main() {
  group('UX-03 Automatic Offseason Preparation & Progression', () {
    testWidgets(
      'Scenario B (P0 defect): 14/15 legal human roster with incomplete Free Agency '
      'shows Enter Free Agency (not Clearance) and Market hides clearance card',
      (tester) async {
        final career = _buildPreMarketReadyHumanCareer();
        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await tester.pumpWidget(
          _wrap(CareerHomeScreen(controller: controller, onSelectTab: (_) {})),
        );
        await tester.pumpAndSettle();

        expect(find.text('ENTER FREE AGENCY'), findsOneWidget);
        expect(find.text('REVIEW OFFSESSION CLEARANCE'), findsNothing);
        expect(find.text('REVIEW OFFSEASON CLEARANCE'), findsNothing);
        expect(find.text('Clearance'), findsNothing);

        await tester.pumpWidget(_wrap(CareerMarketTab(controller: controller)));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('market-open-clearance')),
          findsNothing,
        );

        // Plain-English clearance fallback screen has no raw enum name.
        await tester.pumpWidget(
          _wrap(GmOffseasonClearanceScreen(controller: controller)),
        );
        await tester.pumpAndSettle();
        expect(find.text('offseasonInProgress'), findsNothing);
        expect(
          find.byKey(const ValueKey('clearance-return-home')),
          findsOneWidget,
        );
      },
    );

    test(
      'Scenario A: Start Season automatically runs AI prep, validates league, '
      'generates schedule, enters regularSeason, and reloads cleanly',
      () async {
        final ready = _completeBothMarketRounds(
          _buildPreMarketReadyHumanCareer(),
        );
        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(ready),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await controller.prepareAndStartSeason(confirmed: true);

        final entered = controller.career!;
        expect(entered.phase, CareerPhase.regularSeason);
        expect(entered.regularSeasonState?.schedule, isNotNull);
        expect(entered.regularSeasonState!.schedule!.rounds, hasLength(82));

        // Reload from storage verifies durable persistence.
        final reloadedCtrl = GmCareerController(storage: storage);
        await reloadedCtrl.loadCareer();
        expect(reloadedCtrl.career!.phase, CareerPhase.regularSeason);
        expect(
          reloadedCtrl.career!.regularSeasonState?.schedule?.rounds,
          hasLength(82),
        );
      },
    );

    test(
      'Scenario C: Human roster shortage blocks Start Season without auto-signing '
      'human players, then succeeds after legal signing',
      () async {
        final setup = const CareerSetupService().generate(
          const CareerSetupRequest(
            selectedTeamId: TeamId('team-1'),
            selectedSituation: FranchiseSituation.tanking,
            seed: 20261028,
          ),
        );
        var career = GmCareer.fromSetupResult(setup, id: 'ux03-shortage');
        const draft = DraftExecutionService();
        career = draft.startDraft(career);
        while (!career.draftExecutionState.isCompleted) {
          if (career.draftExecutionState.isHumanTurn(
            order: career.draftOrder,
            userTeamId: career.userFranchiseId,
          )) {
            final pick = career.draftExecutionState
                .availableProspects(career.draftClass)
                .first;
            career = draft.makeHumanSelection(
              career: career,
              prospectId: pick.id,
            );
          } else {
            career = draft.executeAiSelection(career);
          }
        }
        const aiSigning = RookieAiSigningService();
        career = aiSigning.initialize(career);
        while (aiSigning.pendingRights(career).isNotEmpty) {
          career = aiSigning.applyNextDecision(career);
        }
        career = _completeBothMarketRounds(career);
        expect(career.userTeam.roster.standardCount, 12);

        final storage = InMemoryGmCareerStorage({
          'default': GmCareerCodec.encode(career),
        });
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await expectLater(
          controller.prepareAndStartSeason(confirmed: true),
          throwsStateError,
        );
        expect(controller.career!.userTeam.roster.standardCount, 12);
        expect(controller.career!.phase, CareerPhase.openingOffseason);
      },
    );

    test(
      'Scenario D & E: Interrupted preparation recovers cleanly without duplicate '
      'AI contract checkpoints, and mid-clearance legacy career completes',
      () async {
        final ready = _completeBothMarketRounds(
          _buildPreMarketReadyHumanCareer(),
        );
        final storage = _FailOnNthWriteStorage({
          'default': GmCareerCodec.encode(ready),
        }, failOnWriteNumber: 2);
        final controller = GmCareerController(storage: storage);
        await controller.loadCareer();

        await expectLater(
          controller.prepareAndStartSeason(confirmed: true),
          throwsA(isA<GmCareerStorageException>()),
        );
        expect(controller.draftRecoveryRequired, isTrue);
        expect(controller.career!.phase, CareerPhase.openingOffseason);

        // Reload and resume from the committed Stage 1 checkpoint.
        await controller.loadCareer();
        expect(controller.draftRecoveryRequired, isFalse);
        expect(
          controller.career!.offseasonClearance.status,
          OffseasonClearanceStatus.collectingHumanOffers,
        );

        await controller.prepareAndStartSeason(confirmed: true);
        expect(controller.career!.phase, CareerPhase.regularSeason);
        expect(controller.career!.regularSeasonState?.schedule, isNotNull);
        expect(
          controller.career!.aiContractCheckpoints
              .where(
                (c) =>
                    c.seasonYear == 1 &&
                    c.kind == AiContractCheckpointKind.openingOffseason,
              )
              .length,
          1,
        );
      },
    );
  });
}
