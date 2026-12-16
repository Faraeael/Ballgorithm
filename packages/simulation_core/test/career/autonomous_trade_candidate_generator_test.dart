import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';

import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

GmCareer _marketCareer({
  required int seed,
  required FranchiseSituation situation,
  int completedRounds = 10,
}) {
  final career = preFreeAgencyOffseason(seed: seed, situation: situation);
  final scheduled = scheduledSeason(clearOffseason(career));
  return completedRegularSeasonThrough(
    scheduled,
    completedRounds: completedRounds,
  );
}

GmCareer _marketCareerWithRosterSurplus() {
  final opening = preFreeAgencyOffseason(
    seed: 41022,
    situation: FranchiseSituation.tanking,
  );
  final rebuilding =
      TradeFranchiseAssessmentService.assessLeague(opening)
          .where(
            (assessment) =>
                assessment.strategy == FranchiseTradeStrategy.rebuilding,
          )
          .toList()
        ..sort((a, b) => a.rosterOverall.compareTo(b.rosterOverall));
  final freeAgents = opening.freeAgentPool.entries.toList()
    ..sort(
      (a, b) => a.player.attributes.overallRating.compareTo(
        b.player.attributes.overallRating,
      ),
    );
  final acquired = const FreeAgentAcquisitionService().acquire(
    career: opening,
    teamId: rebuilding.first.teamId,
    freeAgentId: freeAgents.first.id,
    category: RosterCategory.standard,
    durationYears: 1,
    agreedFirstYearSalary: FinancialRules.minimumSalary,
  );
  return completedRegularSeasonThrough(
    scheduledSeason(
      clearOffseason(
        acquired.copyWith(
          aiContractCheckpoints: [
            for (final kind in AiContractCheckpointKind.values)
              AiContractCheckpoint(
                seasonYear: acquired.currentYear,
                kind: kind,
                disposition: AiContractCheckpointDisposition.skippedByMigration,
              ),
          ],
        ),
      ),
    ),
    completedRounds: 10,
  );
}

GmCareer _completeDraft(GmCareer career) {
  const draft = DraftExecutionService();
  var next = career.draftExecutionState.isNotStarted
      ? draft.startDraft(career)
      : career;
  while (!next.draftExecutionState.isCompleted) {
    if (next.draftExecutionState.isHumanTurn(
      order: next.draftOrder,
      userTeamId: next.userFranchiseId,
    )) {
      final prospect = next.draftExecutionState
          .availableProspects(next.draftClass)
          .first;
      next = draft.makeHumanSelection(career: next, prospectId: prospect.id);
    } else {
      next = draft.executeAiSelection(next);
    }
  }
  return next;
}

GmCareer _signCompletedRookies(GmCareer career) {
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  var next = aiSigning.initialize(career);
  while (aiSigning.pendingRights(next).isNotEmpty) {
    next = aiSigning.applyNextDecision(next);
  }
  for (final rights in next.unsignedDraftRights) {
    if (rights.owningTeamId != next.userFranchiseId) continue;
    if (next.userTeam.roster.standardCount < RosterRules.maxOffseasonStandard) {
      next = signing.signDraftedRookie(
        career: next,
        teamId: next.userFranchiseId,
        prospectId: rights.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  return next;
}

GmCareer _followingSeasonMarket(GmCareer firstSeason) {
  final completed = completeSeason(firstSeason);
  final rolledOver = const SeasonRolloverService()
      .prepareArchiveAndRollover(current: completed)
      .rolloverResult
      .nextCareer;
  final drafted = _signCompletedRookies(_completeDraft(rolledOver));
  final marketComplete = clearOffseason(drafted);
  return completedRegularSeasonThrough(
    scheduledSeason(marketComplete),
    completedRounds: 10,
  );
}

AutonomousTradeCandidateGenerationResult _generate(
  GmCareer career, {
  required int completedRound,
  int? marketRound,
  AutonomousTradeCandidateBudget budget =
      const AutonomousTradeCandidateBudget(),
  AutonomousTradeCandidateTimingObserver? onTiming,
}) {
  return AutonomousTradeCandidateGenerator.generate(
    career: career,
    market: AutonomousTradeMarketContext(
      seasonYear: career.currentYear,
      completedRound: marketRound ?? completedRound,
    ),
    assessments: TradeFranchiseAssessmentService.assessLeague(career),
    budget: budget,
    onTiming: onTiming,
  );
}

void main() {
  group('AutonomousTradeCandidateGenerator', () {
    test(
      'boundedly discovers deterministic read-only prospective packages',
      () {
        final career = _marketCareer(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        );
        final before = GmCareerCodec.encode(career);
        final first = _generate(career, completedRound: 10);
        final second = _generate(career, completedRound: 10);
        final reloaded = _generate(
          GmCareerCodec.decode(before),
          completedRound: 10,
        );
        expect(
          first.candidates.map((candidate) => candidate.toJson()).toList(),
          reloaded.candidates.map((candidate) => candidate.toJson()).toList(),
        );
        expect(
          first.candidates.map((candidate) => candidate.toJson()).toList(),
          second.candidates.map((candidate) => candidate.toJson()).toList(),
        );
        expect(
          first.shortlist.map((candidate) => candidate.canonicalId).toList(),
          second.shortlist.map((candidate) => candidate.canonicalId).toList(),
        );
        expect(GmCareerCodec.encode(career), before);
        expect(first.candidates, isNotEmpty);
        expect(first.diagnostics.marketEligible, isTrue);
        expect(first.diagnostics.initiatorsConsidered, 29);
        expect(first.diagnostics.partnerTeamsScanned, 29 * 28);
        expect(first.diagnostics.partnersSelected, lessThanOrEqualTo(29 * 3));
        expect(
          first.diagnostics.packageVariantsAttempted,
          lessThanOrEqualTo(first.diagnostics.partnersSelected * 2),
        );
        expect(first.diagnostics.partnerTeamsScanned, lessThanOrEqualTo(812));
        expect(first.diagnostics.partnersSelected, lessThanOrEqualTo(87));
        expect(
          first.diagnostics.packageVariantsAttempted,
          lessThanOrEqualTo(174),
        );
        expect(first.diagnostics.packagesGenerated, lessThanOrEqualTo(174));
        expect(
          first.diagnostics.uniqueProspectivePackages,
          first.candidates.length,
        );
        expect(first.diagnostics.shortlistSize, first.shortlist.length);
        expect(first.shortlist.length, 12);
        expect(first.candidates.length, greaterThan(12));
        expect(first.diagnostics.duplicatePackagesRemoved, greaterThan(0));
        final reversedDiscoveries = first.diagnostics.duplicateDiscoveries
            .where(
              (duplicate) =>
                  duplicate.retainedInitiator ==
                      duplicate.duplicateCounterparty &&
                  duplicate.retainedCounterparty ==
                      duplicate.duplicateInitiator,
            )
            .toList();
        expect(reversedDiscoveries, isNotEmpty);
        final duplicate = reversedDiscoveries.first;
        final retained = first.candidates.singleWhere(
          (candidate) => candidate.canonicalId == duplicate.canonicalId,
        );
        final proposal = retained.proposal;
        final reversed = PlayerTradeProposal(
          careerId: proposal.careerId,
          seasonYear: proposal.seasonYear,
          expectedTradeCount: proposal.expectedTradeCount,
          firstTeam: proposal.secondTeam,
          secondTeam: proposal.firstTeam,
          fromFirst: proposal.fromSecond,
          fromSecond: proposal.fromFirst,
          futurePicksFromFirst: proposal.futurePicksFromSecond,
          futurePicksFromSecond: proposal.futurePicksFromFirst,
        );
        final canonicalDigest =
            proposal.firstTeam.value.compareTo(proposal.secondTeam.value) > 0
            ? TradeOfferService.canonicalProposalDigest(reversed)
            : TradeOfferService.canonicalProposalDigest(proposal);
        expect(canonicalDigest, duplicate.canonicalId);
        final initiatingRanks = {
          for (
            var index = 0;
            index < first.diagnostics.initiatingOrder.length;
            index++
          )
            first.diagnostics.initiatingOrder[index]: index,
        };
        expect(
          initiatingRanks[duplicate.retainedInitiator],
          lessThan(initiatingRanks[duplicate.duplicateInitiator]!),
        );
        expect(
          first.candidates.map((candidate) => candidate.canonicalId).toSet(),
          hasLength(first.candidates.length),
        );
        final identitiesByPair = <String, Set<String>>{};
        for (final candidate in first.candidates) {
          final participants = [
            candidate.initiatingTeamId.value,
            candidate.counterpartyTeamId.value,
          ]..sort();
          identitiesByPair
              .putIfAbsent(participants.join(':'), () => <String>{})
              .add(candidate.canonicalId);
        }
        expect(
          identitiesByPair.values.any((identities) => identities.length > 1),
          isTrue,
        );
        expect(
          first.shortlist.map((candidate) => candidate.canonicalId).toSet(),
          hasLength(first.shortlist.length),
        );
        expect(
          first.diagnostics.duplicatePackagesRemoved,
          first.diagnostics.duplicateDiscoveries.length,
        );
        expect(
          first.shortlist
              .where(
                (candidate) =>
                    candidate.source ==
                    AutonomousTradeCandidateSource.needsDriven,
              )
              .length,
          lessThanOrEqualTo(8),
        );
        expect(
          first.candidates.any(
            (candidate) =>
                candidate.source == AutonomousTradeCandidateSource.needsDriven,
          ),
          isTrue,
        );
        expect(
          first.candidates.any(
            (candidate) =>
                candidate.source ==
                AutonomousTradeCandidateSource.opportunityDriven,
          ),
          isTrue,
        );
        final strategyByTeam = {
          for (final assessment in TradeFranchiseAssessmentService.assessLeague(
            career,
          ))
            assessment.teamId: assessment.strategy,
        };
        bool isRebuildingOpportunity(AutonomousTradeCandidate candidate) =>
            candidate.source ==
                AutonomousTradeCandidateSource.opportunityDriven &&
            strategyByTeam[candidate.initiatingTeamId] ==
                FranchiseTradeStrategy.rebuilding;
        expect(first.candidates.any(isRebuildingOpportunity), isTrue);
        expect(first.shortlist.any(isRebuildingOpportunity), isTrue);
        expect(
          first.diagnostics.templateCounts.keys,
          contains(AutonomousTradePackageTemplate.playerForPlayer),
        );
        expect(
          first.diagnostics.templateCounts.keys,
          contains(AutonomousTradePackageTemplate.playerAndFuturePickForPlayer),
        );

        const retainedTemplates = {
          AutonomousTradePackageTemplate.playerForPlayer,
          AutonomousTradePackageTemplate.playerForFutureFirstRoundPick,
          AutonomousTradePackageTemplate.playerForFutureSecondRoundPick,
          AutonomousTradePackageTemplate.playerForMultipleFuturePicks,
          AutonomousTradePackageTemplate.playerAndFuturePickForPlayer,
        };
        expect(
          first.candidates.every(
            (candidate) => retainedTemplates.contains(candidate.template),
          ),
          isTrue,
        );
        expect(
          first.candidates.every(
            (candidate) =>
                candidate.proposal.futurePicksFromFirst.isEmpty ||
                candidate.proposal.futurePicksFromSecond.isEmpty,
          ),
          isTrue,
        );

        final aiTeamIds = career.league.teams
            .where((team) => team.id != career.userFranchiseId)
            .map((team) => team.id)
            .toSet();
        for (final candidate in first.candidates) {
          final proposal = candidate.proposal;
          expect(aiTeamIds, contains(candidate.initiatingTeamId));
          expect(aiTeamIds, contains(candidate.counterpartyTeamId));
          expect(aiTeamIds, contains(proposal.firstTeam));
          expect(aiTeamIds, contains(proposal.secondTeam));
          final firstCount =
              proposal.fromFirst.length + proposal.futurePicksFromFirst.length;
          final secondCount =
              proposal.fromSecond.length +
              proposal.futurePicksFromSecond.length;
          expect(firstCount, inInclusiveRange(1, 2));
          expect(secondCount, inInclusiveRange(1, 2));
          expect(firstCount + secondCount, lessThanOrEqualTo(4));
          expect(
            candidate.state,
            anyOf(
              AutonomousTradeCandidateState.generated,
              AutonomousTradeCandidateState
                  .shortlistedAwaitingAuthoritativeValidation,
            ),
          );
          expect(proposal.expectedTradeCount, career.tradeHistory.length);
          for (final asset in proposal.fromFirst) {
            final contract = career.finances.contractForPlayer(asset.playerId);
            expect(contract?.teamId, proposal.firstTeam);
            expect(contract?.id, asset.contractId);
          }
          for (final asset in proposal.fromSecond) {
            final contract = career.finances.contractForPlayer(asset.playerId);
            expect(contract?.teamId, proposal.secondTeam);
            expect(contract?.id, asset.contractId);
          }
          for (final asset in proposal.futurePicksFromFirst) {
            expect(
              career.futureDraftPicks
                  .pickFor(
                    draftYear: asset.draftYear,
                    round: asset.round,
                    originalOwnerTeamId: asset.originalOwner,
                  )
                  ?.currentOwnerTeamId,
              proposal.firstTeam,
            );
          }
          for (final asset in proposal.futurePicksFromSecond) {
            expect(
              career.futureDraftPicks
                  .pickFor(
                    draftYear: asset.draftYear,
                    round: asset.round,
                    originalOwnerTeamId: asset.originalOwner,
                  )
                  ?.currentOwnerTeamId,
              proposal.secondTeam,
            );
          }
        }
        final shortlistedInitiators = first.shortlist
            .map((candidate) => candidate.initiatingTeamId)
            .toSet();
        expect(shortlistedInitiators.length, first.shortlist.length);
      },
    );
    test('objective-free rebuilding franchise can explore future firsts', () {
      final career = _marketCareerWithRosterSurplus();
      final assessments = TradeFranchiseAssessmentService.assessLeague(career);
      final rebuilding = assessments.firstWhere(
        (assessment) =>
            assessment.strategy == FranchiseTradeStrategy.rebuilding &&
            assessment.objectives.isEmpty &&
            career.league.teams
                    .firstWhere((team) => team.id == assessment.teamId)
                    .roster
                    .standardCount ==
                RosterRules.maxRegularSeasonStandard,
      );
      final result = AutonomousTradeCandidateGenerator.generate(
        career: career,
        market: AutonomousTradeMarketContext(
          seasonYear: career.currentYear,
          completedRound: 10,
        ),
        assessments: assessments,
        budget: const AutonomousTradeCandidateBudget(),
      );
      final rebuildingFirstCandidates = result.candidates.where(
        (candidate) =>
            candidate.initiatingTeamId == rebuilding.teamId &&
            candidate.source ==
                AutonomousTradeCandidateSource.opportunityDriven &&
            [
              AutonomousTradePackageTemplate.playerForFutureFirstRoundPick,
              AutonomousTradePackageTemplate.playerForMultipleFuturePicks,
            ].contains(candidate.template) &&
            candidate.proposal.futurePicksFromSecond.any(
              (pick) => pick.round == 1,
            ),
      );

      expect(rebuilding.objectives, isEmpty);
      expect(rebuildingFirstCandidates, isNotEmpty);
      final multiPickPackages = rebuildingFirstCandidates.toList();
      expect(
        multiPickPackages.every(
          (candidate) =>
              candidate.template ==
              AutonomousTradePackageTemplate.playerForMultipleFuturePicks,
        ),
        isTrue,
      );
      for (final candidate in multiPickPackages) {
        final picks = candidate.proposal.futurePicksFromSecond;
        expect(picks, hasLength(2));
        expect(
          picks
              .map(
                (pick) =>
                    '${pick.draftYear}:r${pick.round}:${pick.originalOwner.value}',
              )
              .toSet(),
          hasLength(2),
        );
        expect(picks.map((pick) => pick.round).toSet(), {1, 2});
        expect(
          picks.every(
            (pick) =>
                career.futureDraftPicks
                        .pickFor(
                          draftYear: pick.draftYear,
                          round: pick.round,
                          originalOwnerTeamId: pick.originalOwner,
                        )
                        ?.currentOwnerTeamId ==
                    candidate.counterpartyTeamId &&
                pick.expectedOwner == candidate.counterpartyTeamId,
          ),
          isTrue,
        );
      }
      final partnerId = multiPickPackages.first.counterpartyTeamId;
      final partnerFirsts = career.futureDraftPicks.picks
          .where(
            (pick) =>
                pick.round == 1 &&
                pick.currentOwnerTeamId == partnerId &&
                pick.draftYear > career.currentYear,
          )
          .toList();
      final humanFirsts = [
        for (final pick in partnerFirsts)
          career.futureDraftPicks.pickFor(
            draftYear: pick.draftYear,
            round: 1,
            originalOwnerTeamId: career.userFranchiseId,
          )!,
      ];
      final exchanged = PlayerTradeService.buildCandidate(
        career,
        PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: career.userFranchiseId,
          secondTeam: partnerId,
          futurePicksFromFirst: humanFirsts
              .map(
                (pick) => (
                  draftYear: pick.draftYear,
                  round: pick.round,
                  originalOwner: pick.originalOwnerTeamId,
                  expectedOwner: pick.currentOwnerTeamId,
                ),
              )
              .toList(),
          futurePicksFromSecond: partnerFirsts
              .map(
                (pick) => (
                  draftYear: pick.draftYear,
                  round: pick.round,
                  originalOwner: pick.originalOwnerTeamId,
                  expectedOwner: pick.currentOwnerTeamId,
                ),
              )
              .toList(),
        ),
      );
      final tradedPartnerAssessment =
          TradeFranchiseAssessmentService.assessTeam(exchanged, partnerId);
      expect(
        tradedPartnerAssessment.draftAssets
            .where(
              (pick) =>
                  pick.round == 1 && pick.draftYear > exchanged.currentYear,
            )
            .every((pick) => pick.alreadyTransferredThisSeason),
        isTrue,
      );
      final secondRoundResult = _generate(exchanged, completedRound: 10);
      final secondRoundPackages = secondRoundResult.candidates.where(
        (candidate) =>
            candidate.initiatingTeamId == rebuilding.teamId &&
            candidate.counterpartyTeamId == partnerId &&
            candidate.template ==
                AutonomousTradePackageTemplate.playerForFutureSecondRoundPick,
      );
      expect(secondRoundPackages, isNotEmpty);
      for (final candidate in secondRoundPackages) {
        expect(candidate.proposal.futurePicksFromSecond, hasLength(1));
        expect(candidate.proposal.futurePicksFromSecond.single.round, 2);
        expect(
          candidate.proposal.futurePicksFromSecond.single.expectedOwner,
          partnerId,
        );
      }

      final partnerSeconds = career.futureDraftPicks.picks
          .where(
            (pick) =>
                pick.round == 2 &&
                pick.currentOwnerTeamId == partnerId &&
                pick.draftYear > career.currentYear,
          )
          .toList();
      final humanSeconds = [
        for (final pick in partnerSeconds)
          career.futureDraftPicks.pickFor(
            draftYear: pick.draftYear,
            round: 2,
            originalOwnerTeamId: career.userFranchiseId,
          )!,
      ];
      final exchangedSeconds = PlayerTradeService.buildCandidate(
        career,
        PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: career.userFranchiseId,
          secondTeam: partnerId,
          futurePicksFromFirst: humanSeconds
              .map(
                (pick) => (
                  draftYear: pick.draftYear,
                  round: pick.round,
                  originalOwner: pick.originalOwnerTeamId,
                  expectedOwner: pick.currentOwnerTeamId,
                ),
              )
              .toList(),
          futurePicksFromSecond: partnerSeconds
              .map(
                (pick) => (
                  draftYear: pick.draftYear,
                  round: pick.round,
                  originalOwner: pick.originalOwnerTeamId,
                  expectedOwner: pick.currentOwnerTeamId,
                ),
              )
              .toList(),
        ),
      );
      final firstRoundResult = _generate(exchangedSeconds, completedRound: 10);
      expect(
        firstRoundResult.candidates.any(
          (candidate) =>
              candidate.initiatingTeamId == rebuilding.teamId &&
              candidate.counterpartyTeamId == partnerId &&
              candidate.template ==
                  AutonomousTradePackageTemplate.playerForFutureFirstRoundPick,
        ),
        isTrue,
      );
      expect(
        result.shortlist.map((candidate) => candidate.canonicalId),
        contains(rebuildingFirstCandidates.first.canonicalId),
      );
      expect(
        rebuildingFirstCandidates.first.state,
        AutonomousTradeCandidateState
            .shortlistedAwaitingAuthoritativeValidation,
      );
    });

    test('rejects a closed trade window without scanning candidates', () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
        completedRounds: 56,
      );
      final result = _generate(career, completedRound: 56);

      expect(result.diagnostics.marketEligible, isFalse);
      expect(
        result.diagnostics.marketRejection,
        AutonomousTradeMarketRejection.closedTradeWindow,
      );
      expect(result.candidates, isEmpty);
      expect(result.shortlist, isEmpty);
    });

    test('honors a zero initiation budget without scanning partners', () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      final before = GmCareerCodec.encode(career);
      final result = _generate(
        career,
        completedRound: 10,
        budget: const AutonomousTradeCandidateBudget(maxInitiators: 0),
      );

      expect(result.diagnostics.marketEligible, isTrue);
      expect(result.diagnostics.initiatorsConsidered, 0);
      expect(result.diagnostics.partnerTeamsScanned, 0);
      expect(result.candidates, isEmpty);
      expect(result.shortlist, isEmpty);
      expect(result.diagnostics.packagesGenerated, 0);
      expect(result.diagnostics.shortlistSize, 0);
      expect(GmCareerCodec.encode(career), before);
    });

    test('rejects unsupported checkpoint before scanning candidates', () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      final result = _generate(career, completedRound: 10, marketRound: 11);

      expect(result.diagnostics.marketEligible, isFalse);
      expect(
        result.diagnostics.marketRejection,
        AutonomousTradeMarketRejection.unsupportedCheckpoint,
      );
      expect(result.diagnostics.partnerTeamsScanned, 0);
      expect(result.candidates, isEmpty);
      expect(result.shortlist, isEmpty);
    });
    test('rotates initiating priority across all approved checkpoints', () {
      final scheduled = scheduledSeason(
        clearOffseason(
          preFreeAgencyOffseason(
            seed: 20261028,
            situation: FranchiseSituation.tanking,
          ),
        ),
      );
      final ids =
          scheduled.league.teams
              .where((team) => team.id != scheduled.userFranchiseId)
              .map((team) => team.id)
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value));
      final starts = <TeamId>[];
      for (final checkpoint
          in AutonomousTradeMarketContext.approvedCheckpoints) {
        final career = completedRegularSeasonThrough(
          scheduled,
          completedRounds: checkpoint,
        );
        final result = _generate(
          career,
          completedRound: checkpoint,
          budget: const AutonomousTradeCandidateBudget(maxInitiators: 1),
        );
        final repeated = _generate(
          career,
          completedRound: checkpoint,
          budget: const AutonomousTradeCandidateBudget(maxInitiators: 1),
        );
        final offset =
            (career.currentYear +
                AutonomousTradeMarketContext.approvedCheckpoints.indexOf(
                  checkpoint,
                )) %
            ids.length;
        expect(result.diagnostics.marketEligible, isTrue);
        expect(result.diagnostics.initiatingOrder, [ids[offset]]);
        expect(
          repeated.diagnostics.initiatingOrder,
          result.diagnostics.initiatingOrder,
        );
        starts.add(result.diagnostics.initiatingOrder.single);
      }

      expect(starts.toSet(), hasLength(6));
    });
    test('rotating priority breaks equivalent shortlist ties', () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      const budget = AutonomousTradeCandidateBudget(
        maxShortlist: 1,
        maxNeedsShortlist: 0,
        maxOpportunityShortlist: 1,
      );
      final first = _generate(career, completedRound: 10, budget: budget);
      final repeated = _generate(career, completedRound: 10, budget: budget);
      final strategyByTeam = {
        for (final assessment in TradeFranchiseAssessmentService.assessLeague(
          career,
        ))
          assessment.teamId: assessment.strategy,
      };
      final selected = first.shortlist.single;
      expect(selected.source, AutonomousTradeCandidateSource.opportunityDriven);
      final equivalents = first.candidates.where(
        (candidate) =>
            candidate.source == selected.source &&
            candidate.managementObjective == selected.managementObjective &&
            candidate.screeningEvidence.length ==
                selected.screeningEvidence.length &&
            strategyByTeam[candidate.initiatingTeamId] ==
                strategyByTeam[selected.initiatingTeamId],
      );
      expect(equivalents.length, greaterThan(1));
      expect(
        equivalents
            .map((candidate) => candidate.initiatingTeamId)
            .toSet()
            .length,
        greaterThan(1),
      );
      final rotatedRank = {
        for (
          var index = 0;
          index < first.diagnostics.initiatingOrder.length;
          index++
        )
          first.diagnostics.initiatingOrder[index]: index,
      };
      final bestEquivalentRank = equivalents
          .map((candidate) => rotatedRank[candidate.initiatingTeamId]!)
          .reduce((a, b) => a < b ? a : b);
      expect(rotatedRank[selected.initiatingTeamId], bestEquivalentRank);
      expect(repeated.shortlist.single.canonicalId, selected.canonicalId);
    });

    test(
      'screens acquired pick provenance after a recorded same-season trade',
      () {
        final career = _marketCareer(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        );
        final receivingTeam = career.league.teams
            .firstWhere((team) => team.id != career.userFranchiseId)
            .id;
        final originalOwner = career.userFranchiseId;
        final acquiredPick = career.futureDraftPicks.picks.firstWhere(
          (pick) =>
              pick.draftYear == career.currentYear + 1 &&
              pick.round == 1 &&
              pick.originalOwnerTeamId == originalOwner,
        );
        final returnPick = career.futureDraftPicks.picks.firstWhere(
          (pick) =>
              pick.draftYear == career.currentYear + 1 &&
              pick.round == 2 &&
              pick.originalOwnerTeamId == receivingTeam,
        );
        final inventory = career.futureDraftPicks.transferBatch([
          (
            logicalId: acquiredPick.logicalId,
            fromTeamId: originalOwner,
            toTeamId: receivingTeam,
          ),
          (
            logicalId: returnPick.logicalId,
            fromTeamId: receivingTeam,
            toTeamId: originalOwner,
          ),
        ]);
        final receipt = TradeRecord(
          seasonYear: career.currentYear,
          sequence: 1,
          phase: CareerPhase.regularSeason,
          completedRounds: 10,
          firstTeam: receivingTeam,
          secondTeam: originalOwner,
          assets: [
            TradeAssetTransfer.futurePick(
              draftYear: acquiredPick.draftYear,
              round: acquiredPick.round,
              originalOwner: acquiredPick.originalOwnerTeamId,
              from: originalOwner,
              to: receivingTeam,
            ),
            TradeAssetTransfer.futurePick(
              draftYear: returnPick.draftYear,
              round: returnPick.round,
              originalOwner: returnPick.originalOwnerTeamId,
              from: receivingTeam,
              to: originalOwner,
            ),
          ],
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
        );
        final afterHumanTrade = career.copyWith(
          futureDraftPicks: inventory,
          tradeHistory: [receipt],
        );
        final acquiredAssessment =
            TradeFranchiseAssessmentService.assessTeam(
              afterHumanTrade,
              receivingTeam,
            ).draftAssets.singleWhere(
              (asset) => asset.logicalId == acquiredPick.logicalId,
            );
        expect(acquiredAssessment.originalOwner, originalOwner);
        expect(acquiredAssessment.currentOwner, receivingTeam);
        expect(acquiredAssessment.alreadyTransferredThisSeason, isTrue);
        expect(acquiredAssessment.assetScreenEligible, isFalse);

        final result = _generate(afterHumanTrade, completedRound: 10);
        expect(
          result
              .diagnostics
              .assetScreenRejections[AutonomousTradeAssetScreenRejection
              .futurePickAlreadyTransferredThisSeason],
          greaterThan(0),
        );
        for (final candidate in result.candidates) {
          final offeredPicks = [
            ...candidate.proposal.futurePicksFromFirst,
            ...candidate.proposal.futurePicksFromSecond,
          ];
          expect(
            offeredPicks.any(
              (pick) =>
                  pick.draftYear == acquiredPick.draftYear &&
                  pick.round == acquiredPick.round &&
                  pick.originalOwner == originalOwner,
            ),
            isFalse,
          );
        }
      },
    );
    test(
      'generates a prior-season acquired pick after supported rollover',
      () {
        final firstSeason = _marketCareer(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        );
        final acquiredBy = firstSeason.league.teams.firstWhere(
          (team) => team.id != firstSeason.userFranchiseId,
        );
        final draftYear = firstSeason.currentYear + 2;
        final humanPick = firstSeason.futureDraftPicks.pickFor(
          draftYear: draftYear,
          round: 1,
          originalOwnerTeamId: firstSeason.userFranchiseId,
        )!;
        final acquiredPick = firstSeason.futureDraftPicks.pickFor(
          draftYear: draftYear,
          round: 1,
          originalOwnerTeamId: acquiredBy.id,
        )!;
        final trade = PlayerTradeService.buildCandidate(
          firstSeason,
          PlayerTradeProposal(
            careerId: firstSeason.id,
            seasonYear: firstSeason.currentYear,
            expectedTradeCount: firstSeason.tradeHistory.length,
            firstTeam: firstSeason.userFranchiseId,
            secondTeam: acquiredBy.id,
            futurePicksFromFirst: [
              (
                draftYear: humanPick.draftYear,
                round: humanPick.round,
                originalOwner: humanPick.originalOwnerTeamId,
                expectedOwner: humanPick.currentOwnerTeamId,
              ),
            ],
            futurePicksFromSecond: [
              (
                draftYear: acquiredPick.draftYear,
                round: acquiredPick.round,
                originalOwner: acquiredPick.originalOwnerTeamId,
                expectedOwner: acquiredPick.currentOwnerTeamId,
              ),
            ],
          ),
        );
        final sameSeasonAssessment =
            TradeFranchiseAssessmentService.assessTeam(
              trade,
              acquiredBy.id,
            ).draftAssets.singleWhere(
              (pick) =>
                  pick.logicalId ==
                  'logicalPick:$draftYear:r1:${firstSeason.userFranchiseId.value}',
            );
        expect(sameSeasonAssessment.acquired, isTrue);
        expect(sameSeasonAssessment.alreadyTransferredThisSeason, isTrue);
        expect(sameSeasonAssessment.assetScreenEligible, isFalse);
        final sameSeasonResult = _generate(trade, completedRound: 10);
        expect(
          sameSeasonResult
              .diagnostics
              .assetScreenRejections[AutonomousTradeAssetScreenRejection
              .futurePickAlreadyTransferredThisSeason],
          greaterThan(0),
        );
        expect(
          sameSeasonResult.candidates.any(
            (candidate) =>
                [
                  ...candidate.proposal.futurePicksFromFirst,
                  ...candidate.proposal.futurePicksFromSecond,
                ].any(
                  (pick) =>
                      pick.draftYear == draftYear &&
                      pick.round == 1 &&
                      pick.originalOwner == firstSeason.userFranchiseId &&
                      pick.expectedOwner == acquiredBy.id,
                ),
          ),
          isFalse,
        );

        final nextSeason = _followingSeasonMarket(trade);
        final logicalId =
            'logicalPick:$draftYear:r1:${firstSeason.userFranchiseId.value}';
        final assessedPick = TradeFranchiseAssessmentService.assessTeam(
          nextSeason,
          acquiredBy.id,
        ).draftAssets.singleWhere((pick) => pick.logicalId == logicalId);

        expect(nextSeason.currentYear, firstSeason.currentYear + 1);
        expect(assessedPick.originalOwner, firstSeason.userFranchiseId);
        expect(assessedPick.currentOwner, acquiredBy.id);
        expect(assessedPick.draftYear, draftYear);
        expect(assessedPick.round, 1);
        expect(assessedPick.acquired, isTrue);
        expect(assessedPick.alreadyTransferredThisSeason, isFalse);
        expect(assessedPick.assetScreenEligible, isTrue);

        final firstSeasonOrder = _generate(
          firstSeason,
          completedRound: 10,
          budget: const AutonomousTradeCandidateBudget(maxInitiators: 1),
        ).diagnostics.initiatingOrder;
        final nextSeasonOrder = _generate(
          nextSeason,
          completedRound: 10,
          budget: const AutonomousTradeCandidateBudget(maxInitiators: 1),
        ).diagnostics.initiatingOrder;
        expect(firstSeasonOrder, isNot(nextSeasonOrder));
        final result = _generate(nextSeason, completedRound: 10);
        expect(result.diagnostics.marketEligible, isTrue);
        expect(
          result.candidates.any(
            (candidate) =>
                [
                  ...candidate.proposal.futurePicksFromFirst,
                  ...candidate.proposal.futurePicksFromSecond,
                ].any(
                  (pick) =>
                      pick.draftYear == draftYear &&
                      pick.round == 1 &&
                      pick.originalOwner == firstSeason.userFranchiseId &&
                      pick.expectedOwner == acquiredBy.id,
                ),
          ),
          isTrue,
        );
        for (final candidate in result.candidates) {
          expect(
            candidate.initiatingTeamId,
            isNot(firstSeason.userFranchiseId),
          );
          expect(
            candidate.counterpartyTeamId,
            isNot(firstSeason.userFranchiseId),
          );
        }
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
    test('screens prospect identifiers by authoritative contract state', () {
      final career = _marketCareer(
        seed: 20261028,
        situation: FranchiseSituation.tanking,
      );
      final assessments = TradeFranchiseAssessmentService.assessLeague(career);
      final contractedProspect = career.league.teams
          .where((team) => team.id != career.userFranchiseId)
          .expand((team) => team.roster.standardPlayers)
          .firstWhere((player) => player.id.value.startsWith('prospect-'));
      final contract = career.finances.contractForPlayer(contractedProspect.id);
      expect(contract, isNotNull);
      final ownerAssessment = assessments.singleWhere(
        (assessment) => assessment.teamId == contract!.teamId,
      );
      final assessedPlayer = ownerAssessment.players.singleWhere(
        (player) => player.playerId == contractedProspect.id,
      );
      expect(assessedPlayer.individualEligibility, isNull);
      expect(assessedPlayer.assetScreenEligible, isTrue);

      expect(
        ownerAssessment.draftRights.any(
          (right) => right.prospectId == contractedProspect.id,
        ),
        isFalse,
      );

      final result = AutonomousTradeCandidateGenerator.generate(
        career: career,
        market: AutonomousTradeMarketContext(
          seasonYear: career.currentYear,
          completedRound: 10,
        ),
        assessments: assessments,
        budget: const AutonomousTradeCandidateBudget(),
      );
      final expectedDeferredRights = assessments.fold<int>(
        0,
        (total, assessment) => total + assessment.draftRights.length,
      );
      expect(
        result
            .diagnostics
            .assetScreenRejections[AutonomousTradeAssetScreenRejection
            .draftRightsDeferred],
        expectedDeferredRights,
      );
      expect(result.diagnostics.marketEligible, isTrue);
    });
  });
}
