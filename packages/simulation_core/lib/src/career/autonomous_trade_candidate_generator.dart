import 'dart:math' as math;

import '../models/ids.dart';
import '../models/player.dart';
import '../models/position.dart';
import '../models/roster_rules.dart';
import '../models/team.dart';
import 'autonomous_trade_market.dart';
import 'incoming_trade_offer.dart';
import 'career_phase.dart';
import 'gm_career.dart';
import 'trade_api.dart';
import 'trade_franchise_assessment.dart';
import 'trade_service.dart';
import 'trade_window.dart';
import 'trade_record.dart';
import 'trade_valuation.dart';

enum AutonomousTradeCandidateSource { needsDriven, opportunityDriven }

enum AutonomousTradePackageTemplate {
  playerForPlayer,
  playerForFutureFirstRoundPick,
  playerForFutureSecondRoundPick,
  playerForMultipleFuturePicks,
  playerAndFuturePickForPlayer,
}

enum AutonomousTradeCandidateState {
  generated,
  shortlistedAwaitingAuthoritativeValidation,
}

enum AutonomousTradeCandidateSignal {
  matchesManagementObjective,
  positionalCoverageOpportunity,
  startingQualityOpportunity,
  rotationQualityOpportunity,
  youngProductivePlayer,
  meaningfulStarterUpgrade,
  contractEfficiencyOpportunity,
  futureFirstRoundOpportunity,
  futureSecondRoundOpportunity,
  counterpartyNeedMatch,
  draftAssetCompensation,
}

enum AutonomousTradeCandidateGenerationStage {
  assetScreening,
  partnerDiscovery,
  packageConstruction,
  canonicalDeduplication,
  shortlistSelection,
}

enum AutonomousTradeMarketRejection {
  wrongSeason,
  notRegularSeason,
  unsupportedCheckpoint,
  careerRoundMismatch,
  closedTradeWindow,
}

enum AutonomousTradeAssetScreenRejection {
  playerAlreadyTransferredThisSeason,
  playerIneligible,
  playerMissingContract,
  futurePickAlreadyTransferredThisSeason,
  futurePickUnavailable,
  materializedPickDeferred,
  draftRightsDeferred,
}

enum AutonomousTradePackageScreenRejection {
  noComplementaryPartner,
  noDefensibleTemplate,
  stalePlayerEligibility,
  staleFuturePickOwnership,
  duplicateAsset,
  unsupportedAsset,
  invalidAssetCount,
  belowMinimumRosterDepth,
  humanFranchiseParticipant,
  unrelatedAssetOwner,
}

typedef AutonomousTradeCandidateTimingObserver =
    void Function(
      AutonomousTradeCandidateGenerationStage stage,
      int elapsedMicroseconds,
    );

/// Explicit deterministic search limits. Limits cannot exceed T02 policy.
final class AutonomousTradeCandidateBudget {
  const AutonomousTradeCandidateBudget({
    this.maxInitiators = 29,
    this.maxPartnersPerInitiator = 3,
    this.maxVariantsPerPartner = 2,
    this.maxGeneratedPackages = 174,
    this.maxShortlist = 12,
    this.maxNeedsShortlist = 8,
    this.maxOpportunityShortlist = 4,
  });

  final int maxInitiators;
  final int maxPartnersPerInitiator;
  final int maxVariantsPerPartner;
  final int maxGeneratedPackages;
  final int maxShortlist;
  final int maxNeedsShortlist;
  final int maxOpportunityShortlist;

  void validate() {
    if (maxInitiators < 0 ||
        maxInitiators > 29 ||
        maxPartnersPerInitiator < 0 ||
        maxPartnersPerInitiator > 3 ||
        maxVariantsPerPartner < 0 ||
        maxVariantsPerPartner > 2 ||
        maxGeneratedPackages < 0 ||
        maxGeneratedPackages > 174 ||
        maxShortlist < 0 ||
        maxShortlist > 12 ||
        maxNeedsShortlist < 0 ||
        maxNeedsShortlist > 8 ||
        maxOpportunityShortlist < 0 ||
        maxOpportunityShortlist > 4) {
      throw ArgumentError('Candidate budgets exceed approved T02 limits');
    }
  }
}

/// One prospective AI-to-AI package. It is not structurally validated.
final class AutonomousTradeCandidate {
  const AutonomousTradeCandidate._({
    required this.canonicalId,
    required this.initiatingTeamId,
    required this.counterpartyTeamId,
    required this.proposal,
    required this.source,
    required this.template,
    required this.managementObjective,
    required this.counterpartyObjective,
    required this.screeningEvidence,
    required this.market,
    required this.stablePriority,
    required this.state,
  });

  final String canonicalId;
  final TeamId initiatingTeamId;
  final TeamId counterpartyTeamId;
  final PlayerTradeProposal proposal;
  final AutonomousTradeCandidateSource source;
  final AutonomousTradePackageTemplate template;
  final TradeManagementObjective? managementObjective;
  final TradeManagementObjective? counterpartyObjective;
  final List<AutonomousTradeCandidateSignal> screeningEvidence;
  final AutonomousTradeMarketContext market;
  final int stablePriority;
  final AutonomousTradeCandidateState state;

  bool get isShortlisted =>
      state ==
      AutonomousTradeCandidateState.shortlistedAwaitingAuthoritativeValidation;

  bool get requiresPackageLevelStepienValidation =>
      proposal.futurePicksFromFirst.any((pick) => pick.round == 1) ||
      proposal.futurePicksFromSecond.any((pick) => pick.round == 1);

  static Map<String, Object?> _pickJson(FutureDraftPickTradeAsset pick) => {
    'draftYear': pick.draftYear,
    'round': pick.round,
    'originalOwner': pick.originalOwner.value,
    'currentOwner': pick.expectedOwner.value,
  };

  Map<String, Object?> toJson() => {
    'canonicalId': canonicalId,
    'initiatingTeamId': initiatingTeamId.value,
    'counterpartyTeamId': counterpartyTeamId.value,
    'proposalId': canonicalId,
    'firstTeamId': proposal.firstTeam.value,
    'secondTeamId': proposal.secondTeam.value,
    'playersFromFirst': proposal.fromFirst
        .map(
          (asset) => {
            'playerId': asset.playerId.value,
            'contractId': asset.contractId,
          },
        )
        .toList(),
    'playersFromSecond': proposal.fromSecond
        .map(
          (asset) => {
            'playerId': asset.playerId.value,
            'contractId': asset.contractId,
          },
        )
        .toList(),
    'futurePicksFromFirst': proposal.futurePicksFromFirst
        .map(_pickJson)
        .toList(),
    'futurePicksFromSecond': proposal.futurePicksFromSecond
        .map(_pickJson)
        .toList(),
    'source': source.name,
    'template': template.name,
    'managementObjective': managementObjective?.name,
    'counterpartyObjective': counterpartyObjective?.name,
    'screeningEvidence': screeningEvidence.map((e) => e.name).toList(),
    'market': market.toJson(),
    'stablePriority': stablePriority,
    'state': state.name,
    'requiresPackageLevelStepienValidation':
        requiresPackageLevelStepienValidation,
  };

  AutonomousTradeCandidate _withState(
    AutonomousTradeCandidateState nextState,
  ) => AutonomousTradeCandidate._(
    canonicalId: canonicalId,
    initiatingTeamId: initiatingTeamId,
    counterpartyTeamId: counterpartyTeamId,
    proposal: proposal,
    source: source,
    template: template,
    managementObjective: managementObjective,
    counterpartyObjective: counterpartyObjective,
    screeningEvidence: screeningEvidence,
    market: market,
    stablePriority: stablePriority,
    state: nextState,
  );
}

/// Records the first and duplicate directional discoveries of one package.
final class AutonomousTradeCandidateDuplicate {
  const AutonomousTradeCandidateDuplicate({
    required this.canonicalId,
    required this.retainedInitiator,
    required this.retainedCounterparty,
    required this.duplicateInitiator,
    required this.duplicateCounterparty,
  });

  final String canonicalId;
  final TeamId retainedInitiator;
  final TeamId retainedCounterparty;
  final TeamId duplicateInitiator;
  final TeamId duplicateCounterparty;

  Map<String, Object?> toJson() => {
    'canonicalId': canonicalId,
    'retainedInitiator': retainedInitiator.value,
    'retainedCounterparty': retainedCounterparty.value,
    'duplicateInitiator': duplicateInitiator.value,
    'duplicateCounterparty': duplicateCounterparty.value,
  };
}

/// Bounded work and rejection counts for one read-only market search.
final class AutonomousTradeCandidateDiagnostics {
  AutonomousTradeCandidateDiagnostics({
    required this.marketEligible,
    required this.marketRejection,
    required this.initiatorsConsidered,
    required this.partnerTeamsScanned,
    required this.partnersSelected,
    required this.packageVariantsAttempted,
    required this.packagesGenerated,
    required this.duplicatePackagesRemoved,
    required this.uniqueProspectivePackages,
    required this.shortlistSize,
    required this.budgetExhausted,
    required Iterable<TeamId> initiatingOrder,
    required Iterable<AutonomousTradeCandidateDuplicate> duplicateDiscoveries,
    required Map<AutonomousTradeAssetScreenRejection, int>
    assetScreenRejections,
    required Map<AutonomousTradePackageScreenRejection, int>
    packageScreenRejections,
    required Map<AutonomousTradePackageTemplate, int> templateCounts,
    required Map<AutonomousTradeCandidateSource, int> sourceCounts,
    required Map<TeamId, int> shortlistByInitiator,
  }) : initiatingOrder = List.unmodifiable(initiatingOrder),
       duplicateDiscoveries = List.unmodifiable(duplicateDiscoveries),
       assetScreenRejections = Map.unmodifiable(assetScreenRejections),
       packageScreenRejections = Map.unmodifiable(packageScreenRejections),
       templateCounts = Map.unmodifiable(templateCounts),
       sourceCounts = Map.unmodifiable(sourceCounts),
       shortlistByInitiator = Map.unmodifiable(shortlistByInitiator);

  final bool marketEligible;
  final AutonomousTradeMarketRejection? marketRejection;
  final int initiatorsConsidered;
  final int partnerTeamsScanned;
  final int partnersSelected;
  final int packageVariantsAttempted;
  final int packagesGenerated;
  final int duplicatePackagesRemoved;
  final int uniqueProspectivePackages;
  final int shortlistSize;
  final bool budgetExhausted;
  final List<TeamId> initiatingOrder;
  final List<AutonomousTradeCandidateDuplicate> duplicateDiscoveries;
  final Map<AutonomousTradeAssetScreenRejection, int> assetScreenRejections;
  final Map<AutonomousTradePackageScreenRejection, int> packageScreenRejections;
  final Map<AutonomousTradePackageTemplate, int> templateCounts;
  final Map<AutonomousTradeCandidateSource, int> sourceCounts;
  final Map<TeamId, int> shortlistByInitiator;

  Map<String, Object?> toJson() => {
    'marketEligible': marketEligible,
    'marketRejection': marketRejection?.name,
    'initiatorsConsidered': initiatorsConsidered,
    'partnerTeamsScanned': partnerTeamsScanned,
    'partnersSelected': partnersSelected,
    'packageVariantsAttempted': packageVariantsAttempted,
    'packagesGenerated': packagesGenerated,
    'duplicatePackagesRemoved': duplicatePackagesRemoved,
    'uniqueProspectivePackages': uniqueProspectivePackages,
    'shortlistSize': shortlistSize,
    'budgetExhausted': budgetExhausted,
    'initiatingOrder': initiatingOrder.map((team) => team.value).toList(),
    'duplicateDiscoveries': [
      for (final duplicate in duplicateDiscoveries) duplicate.toJson(),
    ],
    'assetScreenRejections': _enumCounts(assetScreenRejections),
    'packageScreenRejections': _enumCounts(packageScreenRejections),
    'templateCounts': _enumCounts(templateCounts),
    'sourceCounts': _enumCounts(sourceCounts),
    'shortlistByInitiator': {
      for (final entry in shortlistByInitiator.entries)
        entry.key.value: entry.value,
    },
  };
}

final class AutonomousTradeCandidateGenerationResult {
  AutonomousTradeCandidateGenerationResult({
    required Iterable<AutonomousTradeCandidate> candidates,
    required Iterable<AutonomousTradeCandidate> shortlist,
    required this.diagnostics,
  }) : candidates = List.unmodifiable(candidates),
       shortlist = List.unmodifiable(shortlist);

  /// All unique, cheaply screened prospective packages in stable priority order.
  final List<AutonomousTradeCandidate> candidates;

  /// Global shortlist. Every entry still awaits T03 authoritative validation.
  final List<AutonomousTradeCandidate> shortlist;
  final AutonomousTradeCandidateDiagnostics diagnostics;
}

/// Generates bounded prospective packages; never validates or executes trades.
abstract final class AutonomousTradeCandidateGenerator {
  static const int maxAssetsPerFranchise = 2;
  static const int maxAssetsPerPackage = 4;
  static const int _maximumShortlist = 12;

  static AutonomousTradeCandidateGenerationResult generate({
    required GmCareer career,
    required AutonomousTradeMarketContext market,
    required Iterable<TradeFranchiseAssessment> assessments,
    required AutonomousTradeCandidateBudget budget,
    AutonomousTradeCandidateTimingObserver? onTiming,
    TradeEvaluationContext? context,
  }) {
    budget.validate();
    final evalContext = context ?? TradeEvaluationContext.forCareer(career);
    evalContext.assertValidFor(career);
    final aiTeams =
        career.league.teams
            .where((team) => team.id != career.userFranchiseId)
            .toList()
          ..sort((a, b) => a.id.value.compareTo(b.id.value));
    final assessmentByTeam = <TeamId, TradeFranchiseAssessment>{};
    for (final assessment in assessments) {
      if (assessment.teamId == career.userFranchiseId ||
          assessmentByTeam.containsKey(assessment.teamId)) {
        throw ArgumentError('Assessments must contain each AI franchise once');
      }
      assessmentByTeam[assessment.teamId] = assessment;
    }
    if (assessmentByTeam.length != aiTeams.length ||
        aiTeams.any((team) => !assessmentByTeam.containsKey(team.id))) {
      throw ArgumentError('Assessments must cover every non-user franchise');
    }

    final marketRejection = _marketRejection(career, market);
    if (marketRejection != null) {
      return _emptyResult(marketRejection: marketRejection);
    }
    if (aiTeams.length != 29) {
      throw StateError('T02 candidate generation requires 30-team careers');
    }

    final assetRejections = <AutonomousTradeAssetScreenRejection, int>{};
    void rejectAsset(AutonomousTradeAssetScreenRejection reason) {
      assetRejections.update(reason, (count) => count + 1, ifAbsent: () => 1);
    }

    final rankSnapshot = evalContext.rankSnapshot;
    final profileWatch = _startWatch(onTiming);
    final views = <TeamId, _TeamView>{};
    final teamById = {for (final team in career.league.teams) team.id: team};
    for (final team in aiTeams) {
      final assessment = assessmentByTeam[team.id]!;
      if (!assessment.tradeWindow.isOpen ||
          assessment.tradeWindow.completedRounds != market.completedRound) {
        throw ArgumentError(
          'Assessments must match the live market checkpoint',
        );
      }
      views[team.id] = _buildTeamView(
        career,
        teamById[team.id]!,
        assessment,
        rejectAsset,
        evalContext,
      );
    }
    _finishWatch(
      profileWatch,
      AutonomousTradeCandidateGenerationStage.assetScreening,
      onTiming,
    );

    final seasonTradesByTeam = <TeamId, int>{};
    for (final record in career.tradeHistory) {
      if (record.seasonYear != career.currentYear) continue;
      final primary = record.aiPrimaryParticipant;
      final secondary = record.aiSecondaryParticipant;
      if (primary != null) {
        seasonTradesByTeam.update(
          primary,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
      }
      if (secondary != null) {
        seasonTradesByTeam.update(
          secondary,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
      }
    }
    final eligibleAiTeams = aiTeams
        .where(
          (team) =>
              (seasonTradesByTeam[team.id] ?? 0) < 2 &&
              team.roster.standardCount >= RosterRules.minRegularSeasonStandard,
        )
        .toList();

    final initiatingOrder = _rotatedOrder(eligibleAiTeams, market);
    final initiatorLimit = budget.maxInitiators.clamp(
      0,
      initiatingOrder.length,
    );
    final selectedInitiators = initiatingOrder.take(initiatorLimit).toList();
    final initiatingRank = {
      for (var i = 0; i < initiatingOrder.length; i++) initiatingOrder[i].id: i,
    };
    final partnerScreenRejections =
        <AutonomousTradePackageScreenRejection, int>{};
    void rejectPackage(AutonomousTradePackageScreenRejection reason) {
      partnerScreenRejections.update(
        reason,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    final selectedPartners = <({TeamId initiator, _Partner partner})>[];
    var partnerTeamsScanned = 0;
    final discoveryWatch = _startWatch(onTiming);
    for (final initiator in selectedInitiators) {
      final initiatorView = views[initiator.id]!;
      final partners = <_Partner>[];
      for (final possible in eligibleAiTeams) {
        if (possible.id == initiator.id) continue;
        partnerTeamsScanned++;
        final possibleView = views[possible.id]!;
        final fit = _partnerFit(initiatorView, possibleView);
        if (fit > 0) {
          partners.add(
            _Partner(
              view: possibleView,
              fit: fit,
              rotationRank: initiatingRank[possible.id]!,
            ),
          );
        }
      }
      if (partners.isEmpty) {
        rejectPackage(
          AutonomousTradePackageScreenRejection.noComplementaryPartner,
        );
      }
      partners.sort((a, b) {
        final byFit = b.fit.compareTo(a.fit);
        if (byFit != 0) return byFit;
        final byRotation = a.rotationRank.compareTo(b.rotationRank);
        if (byRotation != 0) return byRotation;
        return a.view.assessment.teamId.value.compareTo(
          b.view.assessment.teamId.value,
        );
      });
      selectedPartners.addAll(
        partners
            .take(budget.maxPartnersPerInitiator)
            .map((partner) => (initiator: initiator.id, partner: partner)),
      );
    }
    _finishWatch(
      discoveryWatch,
      AutonomousTradeCandidateGenerationStage.partnerDiscovery,
      onTiming,
    );

    final rawCandidates = <AutonomousTradeCandidate>[];
    final screenByCanonicalId =
        <String, ({bool bothAccepted, bool bothSafe, int minMargin})>{};
    final templateCounts = <AutonomousTradePackageTemplate, int>{};
    final sourceCounts = <AutonomousTradeCandidateSource, int>{};
    var packageVariantsAttempted = 0;
    var budgetExhausted = false;
    final constructionWatch = _startWatch(onTiming);
    for (final pair in selectedPartners) {
      if (packageVariantsAttempted >= budget.maxGeneratedPackages) {
        budgetExhausted = true;
        break;
      }
      final initiator = views[pair.initiator]!;
      final partner = pair.partner.view;
      final plans = _packagePlans(
        career,
        rankSnapshot,
        initiator,
        partner,
        budget.maxVariantsPerPartner,
        evalContext,
      );
      if (plans.isEmpty) {
        rejectPackage(
          AutonomousTradePackageScreenRejection.noDefensibleTemplate,
        );
        continue;
      }
      var variantsForPartner = 0;
      for (final plan in plans) {
        if (variantsForPartner >= budget.maxVariantsPerPartner ||
            packageVariantsAttempted >= budget.maxGeneratedPackages) {
          budgetExhausted = true;
          break;
        }
        packageVariantsAttempted++;
        variantsForPartner++;
        final built = _buildCandidate(
          career: career,
          market: market,
          initiator: initiator,
          partner: partner,
          plan: plan,
        );
        final candidate = built.candidate;
        if (candidate == null) {
          rejectPackage(built.rejection!);
          continue;
        }
        rawCandidates.add(candidate);
        screenByCanonicalId[candidate.canonicalId] = (
          bothAccepted: plan.bothAccepted,
          bothSafe: plan.bothSafe,
          minMargin: plan.minMargin,
        );
        templateCounts.update(
          candidate.template,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        sourceCounts.update(
          candidate.source,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    _finishWatch(
      constructionWatch,
      AutonomousTradeCandidateGenerationStage.packageConstruction,
      onTiming,
    );

    final dedupWatch = _startWatch(onTiming);
    final canonical = <String, AutonomousTradeCandidate>{};
    final duplicateDiscoveries = <AutonomousTradeCandidateDuplicate>[];
    for (final candidate in rawCandidates) {
      final retained = canonical[candidate.canonicalId];
      if (retained != null) {
        duplicateDiscoveries.add(
          AutonomousTradeCandidateDuplicate(
            canonicalId: candidate.canonicalId,
            retainedInitiator: retained.initiatingTeamId,
            retainedCounterparty: retained.counterpartyTeamId,
            duplicateInitiator: candidate.initiatingTeamId,
            duplicateCounterparty: candidate.counterpartyTeamId,
          ),
        );
      } else {
        canonical[candidate.canonicalId] = candidate;
      }
    }
    final duplicatePackagesRemoved = duplicateDiscoveries.length;
    final unique = canonical.values.toList()
      ..sort(
        (a, b) => _compareCandidates(a, b, initiatingRank, screenByCanonicalId),
      );
    final prioritized = [
      for (var i = 0; i < unique.length; i++) _withPriority(unique[i], i + 1),
    ];
    _finishWatch(
      dedupWatch,
      AutonomousTradeCandidateGenerationStage.canonicalDeduplication,
      onTiming,
    );

    final shortlistWatch = _startWatch(onTiming);
    final selected = _selectShortlist(
      prioritized,
      budget,
      assessmentByTeam,
      market,
      screenByCanonicalId,
    );
    final selectedIds = {
      for (final candidate in selected) candidate.canonicalId,
    };
    final candidates = [
      for (final candidate in prioritized)
        candidate._withState(
          selectedIds.contains(candidate.canonicalId)
              ? AutonomousTradeCandidateState
                    .shortlistedAwaitingAuthoritativeValidation
              : AutonomousTradeCandidateState.generated,
        ),
    ];
    final candidateById = {
      for (final candidate in candidates) candidate.canonicalId: candidate,
    };
    final shortlist = [
      for (final candidate in selected) candidateById[candidate.canonicalId]!,
    ];
    final shortlistByInitiator = <TeamId, int>{};
    for (final candidate in shortlist) {
      shortlistByInitiator.update(
        candidate.initiatingTeamId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    _finishWatch(
      shortlistWatch,
      AutonomousTradeCandidateGenerationStage.shortlistSelection,
      onTiming,
    );

    return AutonomousTradeCandidateGenerationResult(
      candidates: candidates,
      shortlist: shortlist,
      diagnostics: AutonomousTradeCandidateDiagnostics(
        marketEligible: true,
        marketRejection: null,
        initiatorsConsidered: selectedInitiators.length,
        partnerTeamsScanned: partnerTeamsScanned,
        partnersSelected: selectedPartners.length,
        packageVariantsAttempted: packageVariantsAttempted,
        packagesGenerated: rawCandidates.length,
        duplicatePackagesRemoved: duplicatePackagesRemoved,
        uniqueProspectivePackages: unique.length,
        shortlistSize: shortlist.length,
        duplicateDiscoveries: duplicateDiscoveries,
        budgetExhausted: budgetExhausted,
        initiatingOrder: selectedInitiators.map((team) => team.id),
        assetScreenRejections: assetRejections,
        packageScreenRejections: partnerScreenRejections,
        templateCounts: templateCounts,
        sourceCounts: sourceCounts,
        shortlistByInitiator: shortlistByInitiator,
      ),
    );
  }

  static AutonomousTradeMarketRejection? _marketRejection(
    GmCareer career,
    AutonomousTradeMarketContext market,
  ) {
    if (market.seasonYear != career.currentYear) {
      return AutonomousTradeMarketRejection.wrongSeason;
    }
    if (career.phase != CareerPhase.regularSeason) {
      return AutonomousTradeMarketRejection.notRegularSeason;
    }
    final window = CareerTradeWindowPolicy.evaluate(career);
    if (!window.isOpen) return AutonomousTradeMarketRejection.closedTradeWindow;
    if (!AutonomousTradeMarketContext.approvedCheckpoints.contains(
      market.completedRound,
    )) {
      return AutonomousTradeMarketRejection.unsupportedCheckpoint;
    }
    if (career.regularSeasonState?.completedRounds != market.completedRound) {
      return AutonomousTradeMarketRejection.careerRoundMismatch;
    }
    return null;
  }

  static _TeamView _buildTeamView(
    GmCareer career,
    Team team,
    TradeFranchiseAssessment assessment,
    void Function(AutonomousTradeAssetScreenRejection) rejectAsset,
    TradeEvaluationContext evalContext,
  ) {
    final playerAssessments = {
      for (final player in assessment.players) player.playerId: player,
    };
    final players = <_PlayerOption>[];
    for (final player in team.roster.standardPlayers) {
      final playerAssessment = playerAssessments[player.id];
      if (playerAssessment == null) continue;
      final contract = career.finances.contractForPlayer(player.id);
      if (playerAssessment.alreadyTransferredThisSeason) {
        rejectAsset(
          AutonomousTradeAssetScreenRejection
              .playerAlreadyTransferredThisSeason,
        );
        continue;
      }
      if (playerAssessment.individualEligibility != null ||
          !playerAssessment.assetScreenEligible) {
        rejectAsset(AutonomousTradeAssetScreenRejection.playerIneligible);
        continue;
      }
      if (contract == null ||
          contract.teamId != team.id ||
          contract.id.isEmpty) {
        rejectAsset(AutonomousTradeAssetScreenRejection.playerMissingContract);
        continue;
      }
      if (PlayerTradeService.playerAssetEligibility(
            career,
            fromTeamId: team.id,
            playerId: player.id,
            expectedContractId: contract.id,
          ) !=
          null) {
        rejectAsset(AutonomousTradeAssetScreenRejection.playerIneligible);
        continue;
      }
      players.add(
        _PlayerOption(
          asset: (playerId: player.id, contractId: contract.id),
          player: player,
          assessment: playerAssessment,
        ),
      );
    }
    players.sort((a, b) {
      final byOverall = b.player.attributes.overallRating.compareTo(
        a.player.attributes.overallRating,
      );
      if (byOverall != 0) return byOverall;
      return a.player.id.value.compareTo(b.player.id.value);
    });

    final futurePicks = <_PickOption>[];
    for (final _ in assessment.draftRights) {
      rejectAsset(AutonomousTradeAssetScreenRejection.draftRightsDeferred);
    }
    for (final pick in assessment.draftAssets) {
      if (pick.materializedOverallPick != null) {
        rejectAsset(
          AutonomousTradeAssetScreenRejection.materializedPickDeferred,
        );
        continue;
      }
      if (pick.alreadyTransferredThisSeason) {
        rejectAsset(
          AutonomousTradeAssetScreenRejection
              .futurePickAlreadyTransferredThisSeason,
        );
        continue;
      }
      if (!pick.assetScreenEligible ||
          pick.currentOwner != team.id ||
          pick.draftYear <= career.currentYear ||
          (pick.round != 1 && pick.round != 2)) {
        rejectAsset(AutonomousTradeAssetScreenRejection.futurePickUnavailable);
        continue;
      }
      final inventoryPick = career.futureDraftPicks.pickFor(
        draftYear: pick.draftYear,
        round: pick.round,
        originalOwnerTeamId: pick.originalOwner,
      );
      if (inventoryPick == null ||
          inventoryPick.currentOwnerTeamId != team.id) {
        rejectAsset(AutonomousTradeAssetScreenRejection.futurePickUnavailable);
        continue;
      }
      futurePicks.add(
        _PickOption(
          asset: (
            draftYear: pick.draftYear,
            round: pick.round,
            originalOwner: pick.originalOwner,
            expectedOwner: team.id,
          ),
          assessment: pick,
        ),
      );
    }
    futurePicks.sort(_comparePicks);
    final authRot = evalContext.rotationFor(team.id);
    final topTwoStarterIds = {for (final p in authRot.starters.take(2)) p.id};
    final starterIds = {for (final p in authRot.starters) p.id};
    final authoritativeStartingOverallByPosition = {
      for (final p in authRot.starters) p.position: p.attributes.overallRating,
    };
    return _TeamView(
      teamId: team.id,
      team: team,
      assessment: assessment,
      players: players,
      futurePicks: futurePicks,
      standardRosterCount: team.roster.standardCount,
      topTwoStarterIds: topTwoStarterIds,
      starterIds: starterIds,
      authoritativeStartingOverallByPosition:
          authoritativeStartingOverallByPosition,
    );
  }

  static int _partnerFit(_TeamView initiator, _TeamView partner) {
    final partnerPlayersForInitiator = _matchingPlayersFor(
      initiator,
      partner,
      preferExpendable: false,
    );
    final initiatorPlayersForPartner = _matchingPlayersFor(
      partner,
      initiator,
      preferExpendable: true,
    );
    final partnerPickForInitiator = _bestWantedPick(initiator, partner);
    final initiatorPickForPartner = _bestWantedPick(partner, initiator);
    final mutualPlayerInterest =
        partnerPlayersForInitiator.isNotEmpty &&
        initiatorPlayersForPartner.isNotEmpty;
    final playerForPick =
        (initiatorPlayersForPartner.isNotEmpty &&
            partnerPickForInitiator != null) ||
        (partnerPlayersForInitiator.isNotEmpty &&
            initiatorPickForPartner != null);
    if (!mutualPlayerInterest && !playerForPick) return 0;
    return (mutualPlayerInterest ? 8 : 0) + (playerForPick ? 4 : 0);
  }

  static List<_PackagePlan> _packagePlans(
    GmCareer career,
    ({TradeProjectionRankSource source, Map<String, int> ranks}) rankSnapshot,
    _TeamView initiator,
    _TeamView partner,
    int maxVariants,
    TradeEvaluationContext evalContext, {
    int? maxVariantsConsidered,
    bool proposerOnlyScreening = false,
    void Function(_PackagePlan plan)? onPlanScreened,
  }) {
    var variantsConsidered = 0;
    final outgoingOptions = _matchingPlayersFor(
      partner,
      initiator,
      preferExpendable: true,
    );
    final incomingOptions = _matchingPlayersFor(
      initiator,
      partner,
      preferExpendable: false,
    );
    final partnerFirst = _bestPick(partner, 1);
    final partnerSecond = _bestPick(partner, 2);
    final initiatorFirst = _bestPick(initiator, 1);
    final initiatorSecond = _bestPick(initiator, 2);
    final rawPlans = <_PackagePlan>[];

    bool isYoungCore(_TeamView owner, _PlayerOption opt) {
      final age = opt.assessment.age;
      final isTopThree = owner.players
          .take(3)
          .any((p) => p.player.id == opt.player.id);
      return age != null && age <= 23 && isTopThree;
    }

    _PackagePlan scorePlan(_PackagePlan base) {
      if (maxVariantsConsidered != null &&
          variantsConsidered >= maxVariantsConsidered) {
        return base._withScreen(
          bothAccepted: false,
          bothSafe: false,
          minMargin: -999,
          screened: false,
        );
      }
      variantsConsidered++;
      final outPlayers = <Player>[
        if (base.initiatingPlayer != null) base.initiatingPlayer!.option.player,
      ];
      final inPlayers = <Player>[
        if (base.counterpartyPlayer != null)
          base.counterpartyPlayer!.option.player,
      ];
      final outPicks = <FutureDraftPickTradeAsset>[
        if (base.initiatingPick != null) base.initiatingPick!.asset,
      ];
      final inPicks = [for (final p in base.counterpartyPicks) p.asset];
      final proposal = PlayerTradeProposal(
        careerId: career.id,
        seasonYear: career.currentYear,
        expectedTradeCount: career.tradeHistory.length,
        firstTeam: initiator.teamId,
        secondTeam: partner.teamId,
        fromFirst: [
          if (base.initiatingPlayer != null)
            base.initiatingPlayer!.option.asset,
        ],
        fromSecond: [
          if (base.counterpartyPlayer != null)
            base.counterpartyPlayer!.option.asset,
        ],
        futurePicksFromFirst: outPicks,
        futurePicksFromSecond: inPicks,
      );
      final initScreen = TradeValuationService.screenPackageSide(
        career: career,
        teamBefore: initiator.team,
        proposal: proposal,
        outgoingPlayers: outPlayers,
        incomingPlayers: inPlayers,
        rankSnapshot: rankSnapshot,
        context: evalContext,
      );
      final cpScreen = proposerOnlyScreening
          ? null
          : TradeValuationService.screenPackageSide(
              career: career,
              teamBefore: partner.team,
              proposal: proposal,
              outgoingPlayers: inPlayers,
              incomingPlayers: outPlayers,
              rankSnapshot: rankSnapshot,
              context: evalContext,
            );
      final initSafe =
          initScreen.reason != TradeEvaluationReason.missingNaturalPosition &&
          initScreen.reason != TradeEvaluationReason.eliteReplacement &&
          initScreen.reason != TradeEvaluationReason.guaranteeBurden;
      final cpSafe =
          cpScreen == null ||
          (cpScreen.reason != TradeEvaluationReason.missingNaturalPosition &&
              cpScreen.reason != TradeEvaluationReason.eliteReplacement &&
              cpScreen.reason != TradeEvaluationReason.guaranteeBurden);
      final screened = base._withScreen(
        bothAccepted: proposerOnlyScreening
            ? initScreen.passedSafeguards
            : initScreen.passedSafeguards && cpScreen!.passedSafeguards,
        bothSafe: proposerOnlyScreening ? initSafe : initSafe && cpSafe,
        minMargin: proposerOnlyScreening
            ? initScreen.margin
            : math.min(initScreen.margin, cpScreen!.margin),
      );
      onPlanScreened?.call(screened);
      return screened;
    }

    // 1. Player-for-player and minimal-compensation player+pick-for-player
    final effectiveOutgoingForPick = outgoingOptions.isNotEmpty
        ? outgoingOptions
        : (initiator.assessment.strategy == FranchiseTradeStrategy.contending &&
              incomingOptions.isNotEmpty &&
              (partner.wantsSecondRound || partner.wantsFirstRound))
        ? [
            for (final opt
                in initiator.players
                    .where(
                      (p) =>
                          !initiator.topTwoStarterIds.contains(p.player.id) &&
                          !isYoungCore(initiator, p),
                    )
                    .toList()
                  ..sort((a, b) {
                    final aStart = initiator.starterIds.contains(a.player.id)
                        ? 1
                        : 0;
                    final bStart = initiator.starterIds.contains(b.player.id)
                        ? 1
                        : 0;
                    if (aStart != bStart) return aStart.compareTo(bStart);
                    final byOvr = a.player.attributes.overallRating.compareTo(
                      b.player.attributes.overallRating,
                    );
                    if (byOvr != 0) return byOvr;
                    return a.player.id.value.compareTo(b.player.id.value);
                  }))
              _PlayerFit(opt, (
                objective: null,
                evidence: const <AutonomousTradeCandidateSignal>[],
              )),
          ].take(2).toList()
        : const <_PlayerFit>[];

    for (final outFit in outgoingOptions.take(4)) {
      for (final inFit in incomingOptions.take(4)) {
        final outOvr = outFit.option.player.attributes.overallRating;
        final inOvr = inFit.option.player.attributes.overallRating;
        final outTopTwo = initiator.topTwoStarterIds.contains(
          outFit.option.player.id,
        );
        final inTopTwo = partner.topTwoStarterIds.contains(
          inFit.option.player.id,
        );
        if (outTopTwo && inOvr < outOvr - 5) continue;
        if (inTopTwo && outOvr < inOvr - 5) continue;

        rawPlans.add(
          scorePlan(
            _PackagePlan(
              template: AutonomousTradePackageTemplate.playerForPlayer,
              initiatingPlayer: outFit,
              counterpartyPlayer: inFit,
              initiatingPick: null,
              counterpartyPicks: const [],
              initiatingInterest: inFit.interest,
              counterpartyInterest: outFit.interest,
            ),
          ),
        );
      }
    }

    for (final outFit in effectiveOutgoingForPick.take(4)) {
      for (final inFit in incomingOptions.take(4)) {
        final outOvr = outFit.option.player.attributes.overallRating;
        final inOvr = inFit.option.player.attributes.overallRating;
        final outTopTwo = initiator.topTwoStarterIds.contains(
          outFit.option.player.id,
        );
        final inTopTwo = partner.topTwoStarterIds.contains(
          inFit.option.player.id,
        );
        if (outTopTwo && inOvr < outOvr - 5) continue;
        if (inTopTwo && outOvr < inOvr - 5) continue;

        // Only append a pick when non-rebuilding initiator acquires a clear upgrade,
        // preferring R2 before R1 and never blindly appending R1.
        final ovrUpgrade = inOvr - outOvr;
        final canAddPick =
            initiator.assessment.strategy !=
                FranchiseTradeStrategy.rebuilding &&
            (initiator.assessment.strategy !=
                    FranchiseTradeStrategy.contending ||
                !isYoungCore(initiator, outFit.option) ||
                ovrUpgrade >= 3);
        if (canAddPick &&
            ovrUpgrade >= 1 &&
            partner.wantsSecondRound &&
            initiatorSecond != null) {
          final pickInterest = _pickInterest(partner, 2);
          if (pickInterest != null) {
            rawPlans.add(
              scorePlan(
                _PackagePlan(
                  template: AutonomousTradePackageTemplate
                      .playerAndFuturePickForPlayer,
                  initiatingPlayer: outFit,
                  counterpartyPlayer: inFit,
                  initiatingPick: initiatorSecond,
                  counterpartyPicks: const [],
                  initiatingInterest: inFit.interest,
                  counterpartyInterest: outFit.interest,
                  supplementalCounterpartyInterest: pickInterest,
                ),
              ),
            );
          }
        }
        if (canAddPick &&
            ovrUpgrade >= 3 &&
            partner.wantsFirstRound &&
            initiatorFirst != null) {
          final pickInterest = _pickInterest(partner, 1);
          if (pickInterest != null) {
            rawPlans.add(
              scorePlan(
                _PackagePlan(
                  template: AutonomousTradePackageTemplate
                      .playerAndFuturePickForPlayer,
                  initiatingPlayer: outFit,
                  counterpartyPlayer: inFit,
                  initiatingPick: initiatorFirst,
                  counterpartyPicks: const [],
                  initiatingInterest: inFit.interest,
                  counterpartyInterest: outFit.interest,
                  supplementalCounterpartyInterest: pickInterest,
                ),
              ),
            );
          }
        }
      }
    }

    // 1b. Contender reverse pick-for-player when roster has open slot
    if (initiator.assessment.strategy == FranchiseTradeStrategy.contending &&
        initiator.standardRosterCount < RosterRules.maxRegularSeasonStandard &&
        partner.assessment.strategy == FranchiseTradeStrategy.rebuilding &&
        partner.standardRosterCount > RosterRules.minRegularSeasonStandard) {
      for (final inFit in incomingOptions.take(2)) {
        if (isYoungCore(partner, inFit.option)) continue;
        final inTopTwo = partner.topTwoStarterIds.contains(
          inFit.option.player.id,
        );
        if (!inTopTwo &&
            partner.wantsSecondRound &&
            _pickInterest(partner, 2) != null &&
            initiatorSecond != null) {
          rawPlans.add(
            scorePlan(
              _PackagePlan(
                template: AutonomousTradePackageTemplate
                    .playerForFutureSecondRoundPick,
                initiatingPlayer: null,
                counterpartyPlayer: inFit,
                initiatingPick: initiatorSecond,
                counterpartyPicks: const [],
                initiatingInterest: inFit.interest,
                counterpartyInterest: _pickInterest(partner, 2),
              ),
            ),
          );
        }
        if (partner.wantsFirstRound &&
            _pickInterest(partner, 1) != null &&
            initiatorFirst != null) {
          rawPlans.add(
            scorePlan(
              _PackagePlan(
                template: AutonomousTradePackageTemplate
                    .playerForFutureFirstRoundPick,
                initiatingPlayer: null,
                counterpartyPlayer: inFit,
                initiatingPick: initiatorFirst,
                counterpartyPicks: const [],
                initiatingInterest: inFit.interest,
                counterpartyInterest: _pickInterest(partner, 1),
              ),
            ),
          );
        }
      }
    }

    // 2. Rebuilding / veteran departure for picks (protecting young core and top-2)
    for (final outFit in outgoingOptions.take(4)) {
      final outTopTwo = initiator.topTwoStarterIds.contains(
        outFit.option.player.id,
      );
      final youngCore = isYoungCore(initiator, outFit.option);
      if (!outTopTwo &&
          !youngCore &&
          initiator.wantsSecondRound &&
          _pickInterest(initiator, 2) != null &&
          partnerSecond != null) {
        rawPlans.add(
          scorePlan(
            _PackagePlan(
              template:
                  AutonomousTradePackageTemplate.playerForFutureSecondRoundPick,
              initiatingPlayer: outFit,
              counterpartyPlayer: null,
              initiatingPick: null,
              counterpartyPicks: [partnerSecond],
              initiatingInterest: _pickInterest(initiator, 2),
              counterpartyInterest: outFit.interest,
            ),
          ),
        );
      }
      if ((!outTopTwo ||
              initiator.assessment.strategy ==
                  FranchiseTradeStrategy.rebuilding) &&
          !youngCore &&
          initiator.wantsFirstRound &&
          _pickInterest(initiator, 1) != null &&
          partnerFirst != null) {
        rawPlans.add(
          scorePlan(
            _PackagePlan(
              template:
                  AutonomousTradePackageTemplate.playerForFutureFirstRoundPick,
              initiatingPlayer: outFit,
              counterpartyPlayer: null,
              initiatingPick: null,
              counterpartyPicks: [partnerFirst],
              initiatingInterest: _pickInterest(initiator, 1),
              counterpartyInterest: outFit.interest,
            ),
          ),
        );
      }
      if ((!outTopTwo ||
              initiator.assessment.strategy ==
                  FranchiseTradeStrategy.rebuilding) &&
          !youngCore &&
          initiator.wantsFirstRound &&
          _pickInterest(initiator, 1) != null &&
          partnerFirst != null &&
          partnerSecond != null) {
        rawPlans.add(
          scorePlan(
            _PackagePlan(
              template:
                  AutonomousTradePackageTemplate.playerForMultipleFuturePicks,
              initiatingPlayer: outFit,
              counterpartyPlayer: null,
              initiatingPick: null,
              counterpartyPicks: [partnerFirst, partnerSecond],
              initiatingInterest: _pickInterest(initiator, 1),
              counterpartyInterest: outFit.interest,
            ),
          ),
        );
      }
    }

    rawPlans.sort((a, b) {
      if (a.bothAccepted != b.bothAccepted) return a.bothAccepted ? -1 : 1;
      if (a.bothSafe != b.bothSafe) return a.bothSafe ? -1 : 1;
      final byMargin = b.minMargin.compareTo(a.minMargin);
      if (byMargin != 0) return byMargin;
      return a.template.index.compareTo(b.template.index);
    });
    final rankedPlans = rawPlans.where((plan) => plan.screened).toList();
    if (maxVariants >= 2 &&
        initiator.assessment.strategy == FranchiseTradeStrategy.rebuilding &&
        initiator.standardRosterCount > RosterRules.minRegularSeasonStandard) {
      final first = rankedPlans.firstOrNull;
      final pickReturn =
          rankedPlans
              .where(
                (p) =>
                    p.template ==
                    AutonomousTradePackageTemplate.playerForMultipleFuturePicks,
              )
              .firstOrNull ??
          rankedPlans
              .where(
                (p) =>
                    p.template ==
                    AutonomousTradePackageTemplate
                        .playerForFutureFirstRoundPick,
              )
              .firstOrNull ??
          rankedPlans
              .where(
                (p) =>
                    p.template ==
                    AutonomousTradePackageTemplate
                        .playerForFutureSecondRoundPick,
              )
              .firstOrNull;
      if (first != null &&
          pickReturn != null &&
          first.template != pickReturn.template) {
        return [first, pickReturn];
      }
    }
    return rankedPlans.take(maxVariants).toList();
  }

  static _CandidateBuild _buildCandidate({
    required GmCareer career,
    required AutonomousTradeMarketContext market,
    required _TeamView initiator,
    required _TeamView partner,
    required _PackagePlan plan,
    bool allowHumanParticipant = false,
  }) {
    _CandidateBuild reject(AutonomousTradePackageScreenRejection reason) =>
        (candidate: null, rejection: reason);
    if (!allowHumanParticipant &&
        (initiator.teamId == career.userFranchiseId ||
            partner.teamId == career.userFranchiseId)) {
      return reject(
        AutonomousTradePackageScreenRejection.humanFranchiseParticipant,
      );
    }
    if (initiator.teamId == partner.teamId) {
      return reject(AutonomousTradePackageScreenRejection.unrelatedAssetOwner);
    }
    final initiatorPlayers = <PlayerTradeAsset>[
      if (plan.initiatingPlayer != null) plan.initiatingPlayer!.option.asset,
    ];
    final partnerPlayers = <PlayerTradeAsset>[
      if (plan.counterpartyPlayer != null)
        plan.counterpartyPlayer!.option.asset,
    ];
    final initiatorPicks = <FutureDraftPickTradeAsset>[
      if (plan.initiatingPick != null) plan.initiatingPick!.asset,
    ];
    final partnerPicks = [...plan.counterpartyPicks.map((pick) => pick.asset)];
    final firstAssetCount = initiatorPlayers.length + initiatorPicks.length;
    final secondAssetCount = partnerPlayers.length + partnerPicks.length;
    if (firstAssetCount == 0 ||
        secondAssetCount == 0 ||
        firstAssetCount > maxAssetsPerFranchise ||
        secondAssetCount > maxAssetsPerFranchise ||
        firstAssetCount + secondAssetCount > maxAssetsPerPackage) {
      return reject(AutonomousTradePackageScreenRejection.invalidAssetCount);
    }
    if (initiator.standardRosterCount -
                initiatorPlayers.length +
                partnerPlayers.length <
            RosterRules.minRegularSeasonStandard ||
        partner.standardRosterCount -
                partnerPlayers.length +
                initiatorPlayers.length <
            RosterRules.minRegularSeasonStandard) {
      return reject(
        AutonomousTradePackageScreenRejection.belowMinimumRosterDepth,
      );
    }
    final identities = <String>{};
    for (final player in [...initiatorPlayers, ...partnerPlayers]) {
      if (!identities.add('player:${player.playerId.value}') ||
          !identities.add('contract:${player.contractId}')) {
        return reject(AutonomousTradePackageScreenRejection.duplicateAsset);
      }
    }
    for (final entry in [
      for (final pick in initiatorPicks) (pick, initiator.teamId),
      for (final pick in partnerPicks) (pick, partner.teamId),
    ]) {
      final (pick, expectedOwner) = entry;
      final logical = _logicalPickId(pick);
      if (!identities.add(logical)) {
        return reject(AutonomousTradePackageScreenRejection.duplicateAsset);
      }
      final current = career.futureDraftPicks.pickFor(
        draftYear: pick.draftYear,
        round: pick.round,
        originalOwnerTeamId: pick.originalOwner,
      );
      if (current == null ||
          current.currentOwnerTeamId != expectedOwner ||
          pick.expectedOwner != expectedOwner ||
          current.draftYear <= career.currentYear ||
          (current.round != 1 && current.round != 2)) {
        return reject(
          AutonomousTradePackageScreenRejection.staleFuturePickOwnership,
        );
      }
    }
    if (initiatorPlayers.any(
          (asset) =>
              PlayerTradeService.playerAssetEligibility(
                career,
                fromTeamId: initiator.teamId,
                playerId: asset.playerId,
                expectedContractId: asset.contractId,
              ) !=
              null,
        ) ||
        partnerPlayers.any(
          (asset) =>
              PlayerTradeService.playerAssetEligibility(
                career,
                fromTeamId: partner.teamId,
                playerId: asset.playerId,
                expectedContractId: asset.contractId,
              ) !=
              null,
        )) {
      return reject(
        AutonomousTradePackageScreenRejection.stalePlayerEligibility,
      );
    }
    if (initiatorPlayers.any((asset) {
          final contract = career.finances.contractForPlayer(asset.playerId);
          return contract?.teamId != initiator.teamId ||
              contract?.id != asset.contractId;
        }) ||
        partnerPlayers.any((asset) {
          final contract = career.finances.contractForPlayer(asset.playerId);
          return contract?.teamId != partner.teamId ||
              contract?.id != asset.contractId;
        })) {
      return reject(AutonomousTradePackageScreenRejection.unrelatedAssetOwner);
    }
    final proposal = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: initiator.teamId,
      secondTeam: partner.teamId,
      fromFirst: initiatorPlayers,
      fromSecond: partnerPlayers,
      futurePicksFromFirst: initiatorPicks,
      futurePicksFromSecond: partnerPicks,
    );
    final objective = plan.initiatingInterest?.objective;
    final evidence = <AutonomousTradeCandidateSignal>{
      ...?plan.initiatingInterest?.evidence,
      ...?plan.counterpartyInterest?.evidence,
      ...?plan.supplementalCounterpartyInterest?.evidence,
      if (objective != null)
        AutonomousTradeCandidateSignal.matchesManagementObjective,
      if (plan.counterpartyInterest != null)
        AutonomousTradeCandidateSignal.counterpartyNeedMatch,
      if (initiatorPicks.isNotEmpty || partnerPicks.isNotEmpty)
        AutonomousTradeCandidateSignal.draftAssetCompensation,
    }.toList()..sort((a, b) => a.index.compareTo(b.index));
    final candidate = AutonomousTradeCandidate._(
      canonicalId: _canonicalDigest(proposal),
      initiatingTeamId: initiator.teamId,
      counterpartyTeamId: partner.teamId,
      proposal: proposal,
      source: objective == null
          ? AutonomousTradeCandidateSource.opportunityDriven
          : AutonomousTradeCandidateSource.needsDriven,
      template: plan.template,
      managementObjective: objective,
      counterpartyObjective:
          plan.counterpartyInterest?.objective ??
          plan.supplementalCounterpartyInterest?.objective,
      screeningEvidence: List.unmodifiable(evidence),
      market: market,
      stablePriority: 0,
      state: AutonomousTradeCandidateState.generated,
    );
    return (candidate: candidate, rejection: null);
  }

  static List<_PlayerFit> _matchingPlayersFor(
    _TeamView receiver,
    _TeamView offeredBy, {
    required bool preferExpendable,
  }) {
    final matches = <_PlayerFit>[];
    for (final player in offeredBy.players) {
      final fit = _playerInterest(receiver, player);
      if (fit != null) matches.add(_PlayerFit(player, fit));
    }
    if (preferExpendable) {
      matches.sort((a, b) {
        final aTopTwo = offeredBy.topTwoStarterIds.contains(a.option.player.id)
            ? 1
            : 0;
        final bTopTwo = offeredBy.topTwoStarterIds.contains(b.option.player.id)
            ? 1
            : 0;
        if (aTopTwo != bTopTwo) return aTopTwo.compareTo(bTopTwo);
        final aYoungCore =
            (a.option.assessment.age ?? 99) <= 23 &&
                offeredBy.players
                    .take(3)
                    .any((p) => p.player.id == a.option.player.id)
            ? 1
            : 0;
        final bYoungCore =
            (b.option.assessment.age ?? 99) <= 23 &&
                offeredBy.players
                    .take(3)
                    .any((p) => p.player.id == b.option.player.id)
            ? 1
            : 0;
        if (aYoungCore != bYoungCore) return aYoungCore.compareTo(bYoungCore);
        final aVet = a.option.assessment.veteran ? 0 : 1;
        final bVet = b.option.assessment.veteran ? 0 : 1;
        if (aVet != bVet) return aVet.compareTo(bVet);
        final byOvr = a.option.player.attributes.overallRating.compareTo(
          b.option.player.attributes.overallRating,
        );
        if (byOvr != 0) return byOvr;
        return a.option.player.id.value.compareTo(b.option.player.id.value);
      });
    }
    return matches;
  }

  static _StrategicInterest? _playerInterest(
    _TeamView receiver,
    _PlayerOption option,
  ) {
    final position = option.player.position;
    final quality = receiver.assessment.positionQuality[position];
    if (quality == null) return null;
    final overall = option.player.attributes.overallRating;
    for (final objective in receiver.assessment.objectives) {
      switch (objective) {
        case TradeManagementObjective.improvePositionalCoverage:
          if (quality.naturalDepth <= 1 &&
              overall >= receiver.assessment.rosterOverall) {
            return (
              objective: objective,
              evidence: const [
                AutonomousTradeCandidateSignal.positionalCoverageOpportunity,
              ],
            );
          }
        case TradeManagementObjective.improveStartingLineup:
          final authStart =
              receiver.authoritativeStartingOverallByPosition[position];
          final threshold = quality.startingQualityBelowLeague
              ? math.max(
                  quality.leagueMedianOverall ?? 0,
                  authStart ?? quality.startingOverall ?? 0,
                )
              : (authStart ?? quality.startingOverall);
          if (threshold != null && overall > threshold) {
            return (
              objective: objective,
              evidence: const [
                AutonomousTradeCandidateSignal.startingQualityOpportunity,
              ],
            );
          }
        case TradeManagementObjective.improveRotation:
          final rotation = quality.rotationOverall;
          if (rotation != null && overall > rotation) {
            return (
              objective: objective,
              evidence: const [
                AutonomousTradeCandidateSignal.rotationQualityOpportunity,
              ],
            );
          }
        case TradeManagementObjective.acquireYoungProduction:
          if (option.assessment.youngProductive) {
            return (
              objective: objective,
              evidence: const [
                AutonomousTradeCandidateSignal.youngProductivePlayer,
              ],
            );
          }
        case TradeManagementObjective.improveContractEfficiency:
          final lowerCommitment = receiver.assessment.players.any(
            (current) =>
                current.position == position &&
                current.salary != null &&
                option.assessment.salary != null &&
                current.salary! > option.assessment.salary! &&
                current.contractYearsRemaining != null &&
                option.assessment.contractYearsRemaining != null &&
                current.contractYearsRemaining! >=
                    option.assessment.contractYearsRemaining!,
          );
          if (lowerCommitment && overall >= receiver.assessment.rosterOverall) {
            return (
              objective: objective,
              evidence: const [
                AutonomousTradeCandidateSignal.contractEfficiencyOpportunity,
              ],
            );
          }
        case TradeManagementObjective.acquireFirstRoundCapital:
        case TradeManagementObjective.preserveFutureFlexibility:
        case TradeManagementObjective.considerVeteranDeparture:
        case TradeManagementObjective.protectPlayableRosterDepth:
          break;
      }
    }

    if (receiver.assessment.strategy == FranchiseTradeStrategy.contending &&
        quality.startingOverall != null &&
        overall >= quality.startingOverall! + 5) {
      return (
        objective: null,
        evidence: const [
          AutonomousTradeCandidateSignal.meaningfulStarterUpgrade,
        ],
      );
    }
    if ((receiver.assessment.strategy == FranchiseTradeStrategy.middle ||
            receiver.assessment.strategy ==
                FranchiseTradeStrategy.rebuilding) &&
        option.assessment.youngProductive) {
      return (
        objective: null,
        evidence: const [AutonomousTradeCandidateSignal.youngProductivePlayer],
      );
    }
    return null;
  }

  static _StrategicInterest? _pickInterest(_TeamView receiver, int round) {
    final objective = round == 1
        ? receiver.assessment.objectives
              .where(
                (value) =>
                    value == TradeManagementObjective.acquireFirstRoundCapital,
              )
              .firstOrNull
        : receiver.assessment.objectives
              .where(
                (value) =>
                    value == TradeManagementObjective.considerVeteranDeparture,
              )
              .firstOrNull;
    if (round == 1 && receiver.wantsFirstRound) {
      return (
        objective: objective,
        evidence: const [
          AutonomousTradeCandidateSignal.futureFirstRoundOpportunity,
        ],
      );
    }
    if (round == 2 && receiver.wantsSecondRound) {
      return (
        objective: objective,
        evidence: const [
          AutonomousTradeCandidateSignal.futureSecondRoundOpportunity,
        ],
      );
    }
    return null;
  }

  static _PickOption? _bestWantedPick(_TeamView receiver, _TeamView offeredBy) {
    for (final round in [1, 2]) {
      if (_pickInterest(receiver, round) == null) continue;
      final pick = _bestPick(offeredBy, round);
      if (pick != null) return pick;
    }
    return null;
  }

  static _PickOption? _bestPick(_TeamView view, int round) =>
      view.futurePicks.where((pick) => pick.asset.round == round).firstOrNull;

  static int _comparePicks(_PickOption a, _PickOption b) {
    final byRound = a.asset.round.compareTo(b.asset.round);
    if (byRound != 0) return byRound;
    final byBand = (a.assessment.qualityBand?.index ?? 99).compareTo(
      b.assessment.qualityBand?.index ?? 99,
    );
    if (byBand != 0) return byBand;
    final byYear = a.asset.draftYear.compareTo(b.asset.draftYear);
    if (byYear != 0) return byYear;
    return _logicalPickId(a.asset).compareTo(_logicalPickId(b.asset));
  }

  static List<Team> _rotatedOrder(
    List<Team> teams,
    AutonomousTradeMarketContext m,
  ) {
    final sorted = teams.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
    final offset = (m.seasonYear + m.checkpointOrdinal) % sorted.length;
    return [...sorted.skip(offset), ...sorted.take(offset)];
  }

  static int _compareCandidates(
    AutonomousTradeCandidate a,
    AutonomousTradeCandidate b,
    Map<TeamId, int> initiatingRank,
    Map<String, ({bool bothAccepted, bool bothSafe, int minMargin})>
    screenByCanonicalId,
  ) {
    final bySource = a.source.index.compareTo(b.source.index);
    if (bySource != 0) return bySource;
    final byObjective = _objectiveRank(
      a.managementObjective,
    ).compareTo(_objectiveRank(b.managementObjective));
    if (byObjective != 0) return byObjective;
    final byEvidence = b.screeningEvidence.length.compareTo(
      a.screeningEvidence.length,
    );
    if (byEvidence != 0) return byEvidence;
    final byInitiator = initiatingRank[a.initiatingTeamId]!.compareTo(
      initiatingRank[b.initiatingTeamId]!,
    );
    if (byInitiator != 0) return byInitiator;
    final sa = screenByCanonicalId[a.canonicalId];
    final sb = screenByCanonicalId[b.canonicalId];
    if (sa != null && sb != null) {
      if (sa.bothAccepted != sb.bothAccepted) {
        return sa.bothAccepted ? -1 : 1;
      }
      if (sa.bothSafe != sb.bothSafe) {
        return sa.bothSafe ? -1 : 1;
      }
      final byMargin = sb.minMargin.compareTo(sa.minMargin);
      if (byMargin != 0) return byMargin;
    }
    final byCounterparty = initiatingRank[a.counterpartyTeamId]!.compareTo(
      initiatingRank[b.counterpartyTeamId]!,
    );
    if (byCounterparty != 0) return byCounterparty;
    final byTemplate = a.template.index.compareTo(b.template.index);
    if (byTemplate != 0) return byTemplate;
    return a.canonicalId.compareTo(b.canonicalId);
  }

  static List<AutonomousTradeCandidate> _selectShortlist(
    List<AutonomousTradeCandidate> candidates,
    AutonomousTradeCandidateBudget budget,
    Map<TeamId, TradeFranchiseAssessment> assessments,
    AutonomousTradeMarketContext market,
    Map<String, ({bool bothAccepted, bool bothSafe, int minMargin})>
    screenByCanonicalId,
  ) {
    final maxShortlist = budget.maxShortlist.clamp(0, _maximumShortlist);
    final selected = <AutonomousTradeCandidate>[];
    final usedInitiators = <TeamId>{};
    final usedTeams = <TeamId>{};
    final preferAccepted = maxShortlist > 1;
    void add(AutonomousTradeCandidate candidate) {
      selected.add(candidate);
      usedInitiators.add(candidate.initiatingTeamId);
      usedTeams
        ..add(candidate.initiatingTeamId)
        ..add(candidate.counterpartyTeamId);
    }

    final passes = <(bool requireAccepted, bool requireDisjointTeams)>[
      if (preferAccepted) (true, true),
      if (preferAccepted) (true, false),
      (false, true),
      (false, false),
    ];

    void takeNeeds(int limit) {
      var taken = 0;
      for (final (requireAccepted, requireDisjointTeams) in passes) {
        for (final candidate in candidates) {
          if (taken >= limit || selected.length >= maxShortlist) break;
          if (candidate.source != AutonomousTradeCandidateSource.needsDriven ||
              usedInitiators.contains(candidate.initiatingTeamId)) {
            continue;
          }
          if (requireAccepted &&
              !(screenByCanonicalId[candidate.canonicalId]?.bothAccepted ??
                  false)) {
            continue;
          }
          if (requireDisjointTeams &&
              (usedTeams.contains(candidate.initiatingTeamId) ||
                  usedTeams.contains(candidate.counterpartyTeamId))) {
            continue;
          }
          add(candidate);
          taken++;
        }
      }
    }

    void takeOpportunities(int limit) {
      var taken = 0;
      final strategies = FranchiseTradeStrategy.values;
      final offset =
          (market.seasonYear + market.checkpointOrdinal) % strategies.length;
      final strategyOrder = [
        ...strategies.skip(offset),
        ...strategies.take(offset),
      ];
      for (final (requireAccepted, requireDisjointTeams) in passes) {
        while (taken < limit && selected.length < maxShortlist) {
          var addedThisPass = false;
          for (final strategy in strategyOrder) {
            if (taken >= limit || selected.length >= maxShortlist) break;
            final candidate = candidates
                .where(
                  (item) =>
                      item.source ==
                          AutonomousTradeCandidateSource.opportunityDriven &&
                      assessments[item.initiatingTeamId]!.strategy ==
                          strategy &&
                      !usedInitiators.contains(item.initiatingTeamId) &&
                      (!requireAccepted ||
                          (screenByCanonicalId[item.canonicalId]
                                  ?.bothAccepted ??
                              false)) &&
                      (!requireDisjointTeams ||
                          (!usedTeams.contains(item.initiatingTeamId) &&
                              !usedTeams.contains(item.counterpartyTeamId))),
                )
                .firstOrNull;
            if (candidate == null) continue;
            add(candidate);
            taken++;
            addedThisPass = true;
          }
          if (!addedThisPass) break;
        }
      }
    }

    takeNeeds(budget.maxNeedsShortlist);
    takeOpportunities(budget.maxOpportunityShortlist);
    for (final (requireAccepted, requireDisjointTeams) in passes) {
      for (final candidate in candidates) {
        if (selected.length >= maxShortlist) break;
        if (usedInitiators.contains(candidate.initiatingTeamId)) continue;
        if (requireAccepted &&
            !(screenByCanonicalId[candidate.canonicalId]?.bothAccepted ??
                false)) {
          continue;
        }
        if (requireDisjointTeams &&
            (usedTeams.contains(candidate.initiatingTeamId) ||
                usedTeams.contains(candidate.counterpartyTeamId))) {
          continue;
        }
        add(candidate);
      }
    }
    return selected;
  }

  static AutonomousTradeCandidate _withPriority(
    AutonomousTradeCandidate candidate,
    int priority,
  ) => AutonomousTradeCandidate._(
    canonicalId: candidate.canonicalId,
    initiatingTeamId: candidate.initiatingTeamId,
    counterpartyTeamId: candidate.counterpartyTeamId,
    proposal: candidate.proposal,
    source: candidate.source,
    template: candidate.template,
    managementObjective: candidate.managementObjective,
    counterpartyObjective: candidate.counterpartyObjective,
    screeningEvidence: candidate.screeningEvidence,
    market: candidate.market,
    stablePriority: priority,
    state: candidate.state,
  );

  static String _canonicalDigest(PlayerTradeProposal proposal) {
    final reversed =
        proposal.firstTeam.value.compareTo(proposal.secondTeam.value) > 0;
    final canonical = reversed
        ? PlayerTradeProposal(
            careerId: proposal.careerId,
            seasonYear: proposal.seasonYear,
            expectedTradeCount: proposal.expectedTradeCount,
            firstTeam: proposal.secondTeam,
            secondTeam: proposal.firstTeam,
            fromFirst: proposal.fromSecond,
            fromSecond: proposal.fromFirst,
            futurePicksFromFirst: proposal.futurePicksFromSecond,
            futurePicksFromSecond: proposal.futurePicksFromFirst,
          )
        : proposal;
    return TradeOfferService.canonicalProposalDigest(canonical);
  }

  static AutonomousTradeCandidateGenerationResult _emptyResult({
    required AutonomousTradeMarketRejection marketRejection,
  }) => AutonomousTradeCandidateGenerationResult(
    candidates: const [],
    shortlist: const [],
    diagnostics: AutonomousTradeCandidateDiagnostics(
      marketEligible: false,
      marketRejection: marketRejection,
      initiatorsConsidered: 0,
      partnerTeamsScanned: 0,
      partnersSelected: 0,
      packageVariantsAttempted: 0,
      packagesGenerated: 0,
      duplicatePackagesRemoved: 0,
      uniqueProspectivePackages: 0,
      shortlistSize: 0,
      budgetExhausted: false,
      duplicateDiscoveries: const [],
      initiatingOrder: const [],
      assetScreenRejections: const {},
      packageScreenRejections: const {},
      templateCounts: const {},
      sourceCounts: const {},
      shortlistByInitiator: const {},
    ),
  );

  static int _objectiveRank(TradeManagementObjective? objective) =>
      objective?.index ?? 999;

  static String _logicalPickId(FutureDraftPickTradeAsset pick) =>
      'logicalPick:${pick.draftYear}:r${pick.round}:${pick.originalOwner.value}';

  static Stopwatch? _startWatch(
    AutonomousTradeCandidateTimingObserver? observer,
  ) {
    if (observer == null) return null;
    return Stopwatch()..start();
  }

  static void _finishWatch(
    Stopwatch? watch,
    AutonomousTradeCandidateGenerationStage stage,
    AutonomousTradeCandidateTimingObserver? observer,
  ) {
    if (watch == null || observer == null) return;
    watch.stop();
    observer(stage, watch.elapsedMicroseconds);
  }
}

final class _TeamView {
  const _TeamView({
    required this.teamId,
    required this.team,
    required this.assessment,
    required this.players,
    required this.futurePicks,
    required this.standardRosterCount,
    required this.topTwoStarterIds,
    required this.starterIds,
    required this.authoritativeStartingOverallByPosition,
  });

  final TeamId teamId;
  final Team team;
  final TradeFranchiseAssessment assessment;
  final List<_PlayerOption> players;
  final List<_PickOption> futurePicks;
  final int standardRosterCount;
  final Set<PlayerId> topTwoStarterIds;
  final Set<PlayerId> starterIds;
  final Map<Position, int> authoritativeStartingOverallByPosition;

  bool get wantsFirstRound =>
      assessment.strategy == FranchiseTradeStrategy.rebuilding ||
      assessment.objectives.contains(
        TradeManagementObjective.acquireFirstRoundCapital,
      );

  bool get wantsSecondRound =>
      assessment.strategy == FranchiseTradeStrategy.rebuilding ||
      assessment.objectives.contains(
        TradeManagementObjective.considerVeteranDeparture,
      );
}

final class _PlayerOption {
  const _PlayerOption({
    required this.asset,
    required this.player,
    required this.assessment,
  });

  final PlayerTradeAsset asset;
  final Player player;
  final TradePlayerAssessment assessment;
}

final class _PickOption {
  const _PickOption({required this.asset, required this.assessment});

  final FutureDraftPickTradeAsset asset;
  final TradeDraftAssetAssessment assessment;
}

final class _Partner {
  const _Partner({
    required this.view,
    required this.fit,
    required this.rotationRank,
  });

  final _TeamView view;
  final int fit;
  final int rotationRank;
}

typedef _StrategicInterest = ({
  TradeManagementObjective? objective,
  List<AutonomousTradeCandidateSignal> evidence,
});

typedef _CandidateBuild = ({
  AutonomousTradeCandidate? candidate,
  AutonomousTradePackageScreenRejection? rejection,
});

final class _PlayerFit {
  const _PlayerFit(this.option, this.interest);

  final _PlayerOption option;
  final _StrategicInterest interest;
}

final class _PackagePlan {
  _PackagePlan({
    required this.template,
    required this.initiatingPlayer,
    required this.counterpartyPlayer,
    required this.initiatingPick,
    required this.counterpartyPicks,
    required this.initiatingInterest,
    required this.counterpartyInterest,
    this.supplementalCounterpartyInterest,
    this.bothAccepted = false,
    this.bothSafe = false,
    this.minMargin = -999,
    this.screened = true,
  });

  final AutonomousTradePackageTemplate template;
  final _PlayerFit? initiatingPlayer;
  final _PlayerFit? counterpartyPlayer;
  final _PickOption? initiatingPick;
  final List<_PickOption> counterpartyPicks;
  final _StrategicInterest? initiatingInterest;
  final _StrategicInterest? counterpartyInterest;
  final _StrategicInterest? supplementalCounterpartyInterest;
  final bool bothAccepted;
  final bool bothSafe;
  final int minMargin;
  final bool screened;

  _PackagePlan _withScreen({
    required bool bothAccepted,
    required bool bothSafe,
    required int minMargin,
    bool screened = true,
  }) => _PackagePlan(
    template: template,
    initiatingPlayer: initiatingPlayer,
    counterpartyPlayer: counterpartyPlayer,
    initiatingPick: initiatingPick,
    counterpartyPicks: counterpartyPicks,
    initiatingInterest: initiatingInterest,
    counterpartyInterest: counterpartyInterest,
    supplementalCounterpartyInterest: supplementalCounterpartyInterest,
    bothAccepted: bothAccepted,
    bothSafe: bothSafe,
    minMargin: minMargin,
    screened: screened,
  );
}

Map<String, int> _enumCounts<T extends Enum>(Map<T, int> counts) => {
  for (final entry in counts.entries) entry.key.name: entry.value,
};

final class IncomingTradeCandidateBudget {
  const IncomingTradeCandidateBudget({
    this.maxProposersAssessed = 29,
    this.maxVariantsPerProposer = 16,
    this.maxRetainedPerProposer = 2,
    this.maxCandidateAttempts = 58,
    this.maxShortlist = 6,
  });

  final int maxProposersAssessed;
  final int maxVariantsPerProposer;
  final int maxRetainedPerProposer;
  final int maxCandidateAttempts;
  final int maxShortlist;

  void validate() {
    if (maxProposersAssessed < 0 ||
        maxProposersAssessed > 29 ||
        maxVariantsPerProposer < 0 ||
        maxVariantsPerProposer > 16 ||
        maxRetainedPerProposer < 0 ||
        maxRetainedPerProposer > 2 ||
        maxCandidateAttempts < 0 ||
        maxCandidateAttempts > 58 ||
        maxShortlist < 0 ||
        maxShortlist > 6) {
      throw ArgumentError('Incoming offer budgets exceed approved T02 limits');
    }
  }
}

final class IncomingTradeCandidate {
  const IncomingTradeCandidate({
    required this.candidate,
    required this.proposerAcceptedScreen,
    required this.proposerSafeScreen,
    required this.screeningMargin,
  });

  final AutonomousTradeCandidate candidate;
  final bool proposerAcceptedScreen;
  final bool proposerSafeScreen;
  final int screeningMargin;
}

final class IncomingTradeCandidateDiagnostics {
  IncomingTradeCandidateDiagnostics({
    required this.proposersAssessed,
    required this.eligibleProposers,
    required this.variantsConsidered,
    required Map<TeamId, int> variantsConsideredByProposer,
    required this.candidateAttempts,
    required this.candidatesGenerated,
    required this.duplicatePackagesRemoved,
    required this.shortlistSize,
    required this.budgetExhausted,
    required Map<AutonomousTradePackageTemplate, int> templateCounts,
    required Map<FranchiseTradeStrategy, int> strategyCandidateCounts,
    required Map<AutonomousTradeAssetScreenRejection, int>
    assetScreenRejections,
  }) : variantsConsideredByProposer = Map.unmodifiable(
         variantsConsideredByProposer,
       ),
       templateCounts = Map.unmodifiable(templateCounts),
       strategyCandidateCounts = Map.unmodifiable(strategyCandidateCounts),
       assetScreenRejections = Map.unmodifiable(assetScreenRejections);

  final int proposersAssessed;
  final int eligibleProposers;
  final int variantsConsidered;
  final Map<TeamId, int> variantsConsideredByProposer;
  final int candidateAttempts;
  final int candidatesGenerated;
  final int duplicatePackagesRemoved;
  final int shortlistSize;
  final bool budgetExhausted;
  final Map<AutonomousTradePackageTemplate, int> templateCounts;
  final Map<FranchiseTradeStrategy, int> strategyCandidateCounts;
  final Map<AutonomousTradeAssetScreenRejection, int> assetScreenRejections;
}

final class IncomingTradeCandidateGenerationResult {
  IncomingTradeCandidateGenerationResult({
    required Iterable<IncomingTradeCandidate> candidates,
    required Iterable<IncomingTradeCandidate> shortlist,
    required this.diagnostics,
    this.ineligibleReason,
  }) : candidates = List.unmodifiable(candidates),
       shortlist = List.unmodifiable(shortlist);

  final List<IncomingTradeCandidate> candidates;
  final List<IncomingTradeCandidate> shortlist;
  final IncomingTradeCandidateDiagnostics diagnostics;
  final String? ineligibleReason;
}

/// Builds bounded AI-to-human proposals without changing trade-history state.
abstract final class IncomingTradeCandidateGenerator {
  static IncomingTradeCandidateGenerationResult generate({
    required GmCareer career,
    required AutonomousTradeMarketContext market,
    required Iterable<TradeFranchiseAssessment> assessments,
    required TradeFranchiseAssessment recipientAssessment,
    required IncomingTradeCandidateBudget budget,
    TradeEvaluationContext? context,
  }) {
    budget.validate();
    final evalContext = context ?? TradeEvaluationContext.forCareer(career);
    evalContext.assertValidFor(career);
    market.validate();

    IncomingTradeCandidateGenerationResult empty(String reason) =>
        IncomingTradeCandidateGenerationResult(
          candidates: const [],
          shortlist: const [],
          diagnostics: IncomingTradeCandidateDiagnostics(
            proposersAssessed: 0,
            eligibleProposers: 0,
            variantsConsidered: 0,
            variantsConsideredByProposer: const {},
            candidateAttempts: 0,
            candidatesGenerated: 0,
            duplicatePackagesRemoved: 0,
            shortlistSize: 0,
            budgetExhausted: false,
            templateCounts: const {},
            strategyCandidateCounts: const {},
            assetScreenRejections: const {},
          ),
          ineligibleReason: reason,
        );

    final completedRound = career.regularSeasonState?.completedRounds;
    if (career.phase != CareerPhase.regularSeason ||
        career.currentYear != market.seasonYear ||
        completedRound != market.completedRound ||
        !AutonomousTradeMarketContext.approvedCheckpoints.contains(
          market.completedRound,
        ) ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen) {
      return empty('ineligibleCheckpoint');
    }
    if (career.incomingTradeOfferCheckpoints.any(
      (checkpoint) => checkpoint.key == market.key,
    )) {
      return empty('checkpointAlreadyProcessed');
    }
    if (!career.autonomousTradeMarketCheckpoints.any(
      (checkpoint) =>
          checkpoint.key == market.key &&
          checkpoint.disposition == AutonomousTradeMarketDisposition.completed,
    )) {
      return empty('autonomousMarketNotCompleted');
    }
    if (recipientAssessment.teamId != career.userFranchiseId) {
      throw ArgumentError(
        'Recipient assessment must belong to human franchise',
      );
    }

    final aiTeams =
        career.league.teams
            .where((team) => team.id != career.userFranchiseId)
            .toList()
          ..sort((a, b) => a.id.value.compareTo(b.id.value));
    if (aiTeams.length != 29) {
      throw StateError('Incoming offer generation requires 30-team careers');
    }
    final assessmentByTeam = <TeamId, TradeFranchiseAssessment>{};
    for (final assessment in assessments) {
      if (assessment.teamId == career.userFranchiseId ||
          assessmentByTeam.containsKey(assessment.teamId)) {
        throw ArgumentError('AI assessments must contain unique franchises');
      }
      assessmentByTeam[assessment.teamId] = assessment;
    }
    if (assessmentByTeam.length != 29 ||
        aiTeams.any((team) => !assessmentByTeam.containsKey(team.id))) {
      throw ArgumentError('AI assessments must cover all 29 proposing teams');
    }
    if (career.incomingTradeOffers.where((offer) => offer.isPending).length >=
        IncomingTradeOffer.maximumPendingOffers) {
      return empty('pendingCapacityFull');
    }

    final seasonTradesByTeam = <TeamId, int>{};
    final checkpointTeamsUsed = <TeamId>{};
    for (final record in career.tradeHistory) {
      if (record.seasonYear != career.currentYear) continue;
      final primary = record.aiPrimaryParticipant;
      final secondary = record.aiSecondaryParticipant;
      if (primary != null) {
        seasonTradesByTeam.update(
          primary,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        if (record.aiParticipationCountsForMarket(primary, market)) {
          checkpointTeamsUsed.add(primary);
        }
      }
      if (secondary != null) {
        seasonTradesByTeam.update(
          secondary,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
        if (record.aiParticipationCountsForMarket(secondary, market)) {
          checkpointTeamsUsed.add(secondary);
        }
      }
    }

    final assetScreenRejections = <AutonomousTradeAssetScreenRejection, int>{};
    void rejectAsset(AutonomousTradeAssetScreenRejection reason) {
      assetScreenRejections.update(
        reason,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    final teamById = {for (final team in career.league.teams) team.id: team};
    final recipientView = AutonomousTradeCandidateGenerator._buildTeamView(
      career,
      teamById[career.userFranchiseId]!,
      recipientAssessment,
      rejectAsset,
      evalContext,
    );
    final proposerOrder = AutonomousTradeCandidateGenerator._rotatedOrder(
      aiTeams,
      market,
    ).take(budget.maxProposersAssessed).toList();
    final proposerRank = {
      for (var i = 0; i < proposerOrder.length; i++) proposerOrder[i].id: i,
    };
    final candidatesById = <String, IncomingTradeCandidate>{};
    final templateCounts = <AutonomousTradePackageTemplate, int>{};
    final strategyCandidateCounts = <FranchiseTradeStrategy, int>{};
    var eligibleProposers = 0;
    var variantsConsidered = 0;
    final variantsByProposer = <TeamId, int>{};
    var candidateAttempts = 0;
    var duplicatePackagesRemoved = 0;
    var budgetExhausted = false;

    for (final proposer in proposerOrder) {
      final assessment = assessmentByTeam[proposer.id]!;
      if (proposer.roster.standardCount <
              RosterRules.minRegularSeasonStandard ||
          (seasonTradesByTeam[proposer.id] ?? 0) >=
              TradeRecord.maxAiInitiatedTransactionsPerFranchisePerSeason ||
          checkpointTeamsUsed.contains(proposer.id)) {
        continue;
      }
      eligibleProposers++;
      final proposerView = AutonomousTradeCandidateGenerator._buildTeamView(
        career,
        proposer,
        assessment,
        rejectAsset,
        evalContext,
      );
      final screenedPlans = <_PackagePlan>[];
      final plans = AutonomousTradeCandidateGenerator._packagePlans(
        career,
        evalContext.rankSnapshot,
        proposerView,
        recipientView,
        budget.maxRetainedPerProposer,
        evalContext,
        maxVariantsConsidered: budget.maxVariantsPerProposer,
        proposerOnlyScreening: true,
        onPlanScreened: (plan) {
          variantsByProposer.update(
            proposer.id,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
          variantsConsidered++;
          templateCounts.update(
            plan.template,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
          screenedPlans.add(plan);
        },
      );
      for (final plan in plans) {
        if (candidateAttempts >= budget.maxCandidateAttempts) {
          budgetExhausted = true;
          break;
        }
        candidateAttempts++;
        final built = AutonomousTradeCandidateGenerator._buildCandidate(
          career: career,
          market: market,
          initiator: proposerView,
          partner: recipientView,
          plan: plan,
          allowHumanParticipant: true,
        );
        final candidate = built.candidate;
        if (candidate == null) continue;
        final prior = candidatesById[candidate.canonicalId];
        if (prior != null) {
          duplicatePackagesRemoved++;
          continue;
        }
        final screenPlan = screenedPlans.firstWhere(
          (screened) => identical(screened, plan),
        );
        candidatesById[candidate.canonicalId] = IncomingTradeCandidate(
          candidate: candidate,
          proposerAcceptedScreen: screenPlan.bothAccepted,
          proposerSafeScreen: screenPlan.bothSafe,
          screeningMargin: screenPlan.minMargin,
        );
        strategyCandidateCounts.update(
          assessment.strategy,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      if (budgetExhausted) break;
    }

    final candidates = candidatesById.values.toList()
      ..sort((a, b) {
        final ac = a.candidate;
        final bc = b.candidate;
        final bySource = ac.source.index.compareTo(bc.source.index);
        if (bySource != 0) return bySource;
        final byObjective =
            AutonomousTradeCandidateGenerator._objectiveRank(
              ac.managementObjective,
            ).compareTo(
              AutonomousTradeCandidateGenerator._objectiveRank(
                bc.managementObjective,
              ),
            );
        if (byObjective != 0) return byObjective;
        final byEvidence = bc.screeningEvidence.length.compareTo(
          ac.screeningEvidence.length,
        );
        if (byEvidence != 0) return byEvidence;
        if (a.proposerAcceptedScreen != b.proposerAcceptedScreen) {
          return a.proposerAcceptedScreen ? -1 : 1;
        }
        if (a.proposerSafeScreen != b.proposerSafeScreen) {
          return a.proposerSafeScreen ? -1 : 1;
        }
        final byMargin = b.screeningMargin.compareTo(a.screeningMargin);
        if (byMargin != 0) return byMargin;
        final byProposer = proposerRank[ac.initiatingTeamId]!.compareTo(
          proposerRank[bc.initiatingTeamId]!,
        );
        if (byProposer != 0) return byProposer;
        final byTemplate = ac.template.index.compareTo(bc.template.index);
        return byTemplate != 0
            ? byTemplate
            : ac.canonicalId.compareTo(bc.canonicalId);
      });
    final shortlist = <IncomingTradeCandidate>[];
    final shortlistedProposers = <TeamId>{};
    for (final candidate in candidates) {
      if (shortlist.length >= budget.maxShortlist) break;
      if (!shortlistedProposers.add(candidate.candidate.initiatingTeamId)) {
        continue;
      }
      shortlist.add(candidate);
    }
    return IncomingTradeCandidateGenerationResult(
      candidates: candidates,
      shortlist: shortlist,
      diagnostics: IncomingTradeCandidateDiagnostics(
        variantsConsideredByProposer: variantsByProposer,
        proposersAssessed: proposerOrder.length,
        eligibleProposers: eligibleProposers,
        variantsConsidered: variantsConsidered,
        candidateAttempts: candidateAttempts,
        candidatesGenerated: candidates.length,
        duplicatePackagesRemoved: duplicatePackagesRemoved,
        shortlistSize: shortlist.length,
        budgetExhausted: budgetExhausted,
        templateCounts: templateCounts,
        strategyCandidateCounts: strategyCandidateCounts,
        assetScreenRejections: assetScreenRejections,
      ),
    );
  }
}
