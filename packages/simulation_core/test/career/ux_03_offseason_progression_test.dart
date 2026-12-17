import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

void main() {
  group('UX-03 OffseasonProgressionResolver', () {
    const resolver = OffseasonProgressionResolver();

    test('draft pending -> enterDraft / continueDraft', () {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.tanking,
          seed: 20261028,
        ),
      );
      final initial = GmCareer.fromSetupResult(setup, id: 'ux03-draft');
      final s1 = resolver.evaluate(initial);
      expect(s1.kind, OffseasonNextActionKind.enterDraft);
      expect(s1.draftComplete, isFalse);
      expect(s1.freeAgencyComplete, isFalse);
      expect(s1.ctaLabel, 'Enter Draft');

      final started = const DraftExecutionService().startDraft(initial);
      final s2 = resolver.evaluate(started);
      expect(s2.kind, OffseasonNextActionKind.continueDraft);
      expect(s2.ctaLabel, 'Continue Draft');
    });

    test('P0 regression: 14/15 legal human roster with incomplete Free Agency '
        'must NOT mark Free Agency complete or route to clearance', () {
      final setup = const CareerSetupService().generate(
        const CareerSetupRequest(
          selectedTeamId: TeamId('team-1'),
          selectedSituation: FranchiseSituation.tanking,
          seed: 20261028,
        ),
      );
      var career = GmCareer.fromSetupResult(setup, id: 'ux03-p0-repro');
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
      expect(
        career.userTeam.roster.standardCount,
        greaterThanOrEqualTo(RosterRules.minRegularSeasonStandard),
      );
      expect(
        career.freeAgentMarket.status,
        isNot(FreeAgentMarketStatus.marketComplete),
      );

      final state = resolver.evaluate(career);
      expect(state.freeAgencyComplete, isFalse);
      expect(
        state.kind,
        anyOf(
          OffseasonNextActionKind.enterFreeAgency,
          OffseasonNextActionKind.completeFreeAgency,
        ),
      );
      expect(state.readyToStartSeason, isFalse);
      expect(state.description, isNot(contains('offseasonInProgress')));
    });

    test('completed market + legal human roster -> startSeason', () {
      var ready = preFreeAgencyOffseason(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      const market = FreeAgentMarketService();
      for (var i = 0; i < 2; i++) {
        ready = market.startRound(ready);
        ready = market.prepareResolution(ready);
        while (ready.freeAgentMarket.isResolvable) {
          ready = market.resolveNext(ready);
        }
      }
      final state = resolver.evaluate(ready);
      expect(state.draftComplete, isTrue);
      expect(state.rookieSigningsComplete, isTrue);
      expect(state.freeAgencyComplete, isTrue);
      expect(state.kind, OffseasonNextActionKind.startSeason);
      expect(state.ctaLabel, 'Start Season');
      expect(state.readyToStartSeason, isTrue);
    });
  });
}
