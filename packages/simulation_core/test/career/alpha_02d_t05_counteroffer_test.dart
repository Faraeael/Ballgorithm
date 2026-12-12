import 'package:simulation_core/simulation_core.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

late GmCareer _career;
late IncomingTradeOffer _offer;

void main() {
  setUpAll(() {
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
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          round10,
          maxTransactionsPerMarket: 0,
        ).career;
    _career = IncomingTradeOfferCoordinator.processCompletedRound(
      afterAiMarket,
    ).career;
    _offer = _career.incomingTradeOffers.firstWhere(
      (offer) =>
          offer.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == _career.userFranchiseId,
          ) &&
          offer.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == offer.proposingTeamId,
          ),
    );
  });

  test('unchanged incoming package requires original acceptance flow', () {
    final proposal = _proposalFor(_offer);
    final quote = TradeOfferService.evaluate(_career, proposal);

    expect(quote.status, TradeOfferStatus.illegal);
    expect(
      quote.legalReason,
      PlayerTradeRejection.incomingOfferRequiresAcceptance,
    );
    expect(_offer.isPending, isTrue);
    expect(_career.tradeHistory, isEmpty);
  });

  test('counteroffer quote binds source and fresh AI evaluation', () {
    final sourceProposal = _proposalFor(_offer);
    final unchanged = TradeOfferService.evaluate(
      _career,
      sourceProposal,
      counterofferOfferId: _offer.id,
    );
    expect(unchanged.status, TradeOfferStatus.illegal);
    expect(
      unchanged.legalReason,
      PlayerTradeRejection.incomingOfferRequiresAcceptance,
    );
    expect(unchanged.counterofferOfferId, _offer.id);

    final variants = _modifiedProposals(sourceProposal);
    final evaluated = [
      for (final proposal in variants)
        TradeOfferService.evaluate(
          _career,
          proposal,
          counterofferOfferId: _offer.id,
        ),
    ];
    final rejected = evaluated
        .where((quote) => quote.status == TradeOfferStatus.legalRejected)
        .firstOrNull;
    final acceptedIndex = evaluated.indexWhere(
      (quote) => quote.status == TradeOfferStatus.legalAccepted,
    );

    expect(rejected, isNotNull, reason: 'Need genuine AI rejection evidence');
    expect(acceptedIndex, isNonNegative, reason: 'Need genuine AI acceptance');
    expect(rejected!.counterofferOfferId, _offer.id);

    final rejectedIndex = evaluated.indexOf(rejected);
    final rejectedProposal = variants[rejectedIndex];
    expect(
      () => TradeOfferService.executeAccepted(
        _career,
        rejectedProposal,
        rejected,
      ),
      throwsA(isA<TradeQuoteRejected>()),
    );
    expect(
      () => TradeOfferService.executeAccepted(
        _career,
        variants[acceptedIndex],
        evaluated[acceptedIndex],
      ),
      throwsA(isA<TradeQuoteRejected>()),
      reason: 'A counteroffer quote must not use ordinary human execution',
    );

    final advanced = const RegularSeasonRoundService().simulateNextRound(
      _career,
      expectedRoundNumber: 11,
    );
    expect(
      () => TradeOfferService.executeAcceptedCounteroffer(
        advanced,
        variants[acceptedIndex],
        evaluated[acceptedIndex],
        _offer.id,
      ),
      throwsA(isA<TradeQuoteRejected>()),
    );
    expect(advanced.tradeHistory, hasLength(_career.tradeHistory.length));
    expect(
      advanced.incomingTradeOffers
          .singleWhere((offer) => offer.id == _offer.id)
          .status,
      IncomingTradeOfferStatus.pending,
    );
    final accepted = TradeOfferService.executeAcceptedCounteroffer(
      _career,
      variants[acceptedIndex],
      evaluated[acceptedIndex],
      _offer.id,
    );
    final superseded = accepted.incomingTradeOffers.singleWhere(
      (offer) => offer.id == _offer.id,
    );
    final receipt = accepted.tradeHistory.single;
    expect(superseded.status, IncomingTradeOfferStatus.superseded);
    expect(superseded.transactionReceiptId, receipt.id);
    expect(
      superseded.resolutionReason,
      IncomingTradeOfferResolutionReason.counterofferExecuted,
    );
    expect(receipt.origin, TradeRecordOrigin.human);
    expect(receipt.initiatingTeamId, _career.userFranchiseId);
    expect(receipt.incomingOfferId, isNull);
    expect(receipt.incomingOfferMarketContext, isNull);
    expect(receipt.aiParticipationCountsFor(_offer.proposingTeamId), isFalse);

    final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(accepted));
    expect(GmCareerCodec.encode(reloaded), GmCareerCodec.encode(accepted));
    expect(
      () => TradeOfferService.executeAcceptedCounteroffer(
        reloaded,
        variants[acceptedIndex],
        evaluated[acceptedIndex],
        _offer.id,
      ),
      throwsA(anything),
    );
    expect(_career.tradeHistory, isEmpty);
    expect(_offer.status, IncomingTradeOfferStatus.pending);
  });
  test('modified counteroffer still enforces Stepien eligibility', () {
    final original = _proposalFor(_offer);
    final user = _career.userFranchiseId;
    final firstPick = _career.futureDraftPicks.pickFor(
      draftYear: _career.currentYear + 1,
      round: 1,
      originalOwnerTeamId: user,
    )!;
    final secondPick = _career.futureDraftPicks.pickFor(
      draftYear: _career.currentYear + 2,
      round: 1,
      originalOwnerTeamId: user,
    )!;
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
          draftYear: firstPick.draftYear,
          round: firstPick.round,
          originalOwner: firstPick.originalOwnerTeamId,
          expectedOwner: user,
        ),
        (
          draftYear: secondPick.draftYear,
          round: secondPick.round,
          originalOwner: secondPick.originalOwnerTeamId,
          expectedOwner: user,
        ),
      ],
      futurePicksFromSecond: original.futurePicksFromSecond,
    );
    final quote = TradeOfferService.evaluate(
      _career,
      proposal,
      counterofferOfferId: _offer.id,
    );

    expect(quote.status, TradeOfferStatus.illegal);
    expect(quote.legalReason, PlayerTradeRejection.stepienRule);
    expect(quote.counterofferOfferId, _offer.id);
    expect(_career.tradeHistory, isEmpty);
    expect(_offer.status, IncomingTradeOfferStatus.pending);
  });
  test('modified counteroffer still enforces roster capacity', () {
    final original = _proposalFor(_offer);
    final user = _career.userFranchiseId;
    final proposer = _career.league.teams.singleWhere(
      (team) => team.id == _offer.proposingTeamId,
    );
    final alreadyIncluded = original.fromSecond
        .map((asset) => asset.playerId)
        .toSet();
    final additions = proposer.players.where((player) {
      return !alreadyIncluded.contains(player.id) &&
          proposer.roster.categoryOf(player.id) == RosterCategory.standard &&
          _career.finances.contractForPlayer(player.id) != null;
    }).toList();
    TradeOfferQuote? rosterRejection;
    for (var count = 1; count <= additions.length; count++) {
      final proposal = PlayerTradeProposal(
        careerId: original.careerId,
        seasonYear: original.seasonYear,
        expectedTradeCount: original.expectedTradeCount,
        firstTeam: original.firstTeam,
        secondTeam: original.secondTeam,
        fromFirst: original.fromFirst,
        fromSecond: [
          ...original.fromSecond,
          for (final player in additions.take(count))
            (
              playerId: player.id,
              contractId: _career.finances.contractForPlayer(player.id)!.id,
            ),
        ],
        picksFromFirst: original.picksFromFirst,
        picksFromSecond: original.picksFromSecond,
        rightsFromFirst: original.rightsFromFirst,
        rightsFromSecond: original.rightsFromSecond,
        futurePicksFromFirst: original.futurePicksFromFirst,
        futurePicksFromSecond: original.futurePicksFromSecond,
      );
      final quote = TradeOfferService.evaluate(
        _career,
        proposal,
        counterofferOfferId: _offer.id,
      );
      if (quote.legalReason == PlayerTradeRejection.rosterLimit &&
          quote.legalRejectionTeamId == user) {
        rosterRejection = quote;
        break;
      }
    }

    expect(rosterRejection, isNotNull);
    expect(rosterRejection!.counterofferOfferId, _offer.id);
    expect(_career.tradeHistory, isEmpty);
    expect(_offer.status, IncomingTradeOfferStatus.pending);
  });
  test('modified counteroffer reaches live financial validation', () {
    final original = _proposalFor(_offer);
    final user = _career.userFranchiseId;
    final salaryByContract = {
      for (final contract in _career.finances.contracts.values)
        contract.id: _career.finances
            .scheduleFor(contract.id)!
            .salaryForYear(_career.currentYear)!,
    };
    int salary(String contractId) => salaryByContract[contractId]!;
    var originalCashDelta = 0;
    for (final asset in original.fromFirst) {
      originalCashDelta -= salary(asset.contractId);
    }
    for (final asset in original.fromSecond) {
      originalCashDelta += salary(asset.contractId);
    }
    final userTeam = _career.league.teams.singleWhere(
      (team) => team.id == user,
    );
    final proposerTeam = _career.league.teams.singleWhere(
      (team) => team.id == _offer.proposingTeamId,
    );
    final standardAfter =
        userTeam.roster.standardCount -
        original.fromFirst
            .where(
              (asset) =>
                  userTeam.roster.categoryOf(asset.playerId) ==
                  RosterCategory.standard,
            )
            .length +
        original.fromSecond
            .where(
              (asset) =>
                  proposerTeam.roster.categoryOf(asset.playerId) ==
                  RosterCategory.standard,
            )
            .length;
    final missingStandard =
        RosterRules.minRegularSeasonStandard - standardAfter;
    final reserve = missingStandard > 0
        ? missingStandard * FinancialRules.minimumSalary
        : 0;
    final requiredCash = originalCashDelta + reserve + 1;
    final preTradeCash = requiredCash > 0 ? requiredCash : 0;
    final finances = _career.finances;
    final beforePayroll = finances.cashPayrollFor(user, _career.currentYear);
    final currentMoney = finances.financesFor(user);
    final constrainedMoney = TeamFinances(
      teamId: currentMoney.teamId,
      operatingBudget: currentMoney.operatingBudget,
      cash: 0,
      revenueBaseline:
          beforePayroll + finances.operatingCommitmentsFor(user) + preTradeCash,
      season: currentMoney.season,
      capGrandfathered: currentMoney.capGrandfathered,
      grandfatheredPayroll: currentMoney.grandfatheredPayroll,
      capException: currentMoney.capException,
    );
    final debt = {...finances.debtByTeam}..remove(user.value);
    final constrainedFinances = CareerFinances(
      contracts: finances.contracts.values,
      schedules: finances.schedules.values,
      teamFinances: [
        for (final money in finances.teamFinances.values)
          if (money.teamId == user) constrainedMoney else money,
      ],
      staffCommitments: finances.staffCommitments.values,
      facilities: finances.facilities.values,
      guaranteedLiabilities: finances.guaranteedLiabilities.values,
      debtByTeam: debt,
    );
    final constrainedCareer = _career.copyWith(finances: constrainedFinances);
    IncomingTradeOfferService.validateForCounteroffer(
      constrainedCareer,
      _offer.id,
    );

    final rejected = _modifiedProposals(original)
        .map(
          (proposal) => TradeOfferService.evaluate(
            constrainedCareer,
            proposal,
            counterofferOfferId: _offer.id,
          ),
        )
        .where((quote) => quote.legalReason == PlayerTradeRejection.cashReserve)
        .firstOrNull;

    expect(rejected, isNotNull);
    expect(rejected!.counterofferOfferId, _offer.id);
    expect(rejected.status, TradeOfferStatus.illegal);
    expect(constrainedCareer.tradeHistory, same(_career.tradeHistory));
    expect(
      constrainedCareer.incomingTradeOffers
          .singleWhere((offer) => offer.id == _offer.id)
          .status,
      IncomingTradeOfferStatus.pending,
    );
  });
}

PlayerTradeProposal _proposalFor(IncomingTradeOffer offer) {
  final user = _career.userFranchiseId;
  final proposer = offer.proposingTeamId;
  return PlayerTradeProposal(
    careerId: _career.id,
    seasonYear: _career.currentYear,
    expectedTradeCount: _career.tradeHistory.length,
    firstTeam: user,
    secondTeam: proposer,
    fromFirst: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.player && asset.from == user)
          (playerId: asset.playerId!, contractId: asset.contractId!),
    ],
    fromSecond: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.player && asset.from == proposer)
          (playerId: asset.playerId!, contractId: asset.contractId!),
    ],
    picksFromFirst: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.pick && asset.from == user)
          (
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: user,
          ),
    ],
    picksFromSecond: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.pick && asset.from == proposer)
          (
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: proposer,
          ),
    ],
    rightsFromFirst: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.rights && asset.from == user)
          (
            prospectId: asset.playerId!,
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: user,
          ),
    ],
    rightsFromSecond: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.rights && asset.from == proposer)
          (
            prospectId: asset.playerId!,
            draftYear: asset.draftYear!,
            overallPick: asset.overallPick!,
            expectedOwner: proposer,
          ),
    ],
    futurePicksFromFirst: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.futurePick && asset.from == user)
          (
            draftYear: asset.draftYear!,
            round: asset.round!,
            originalOwner: asset.originalOwner!,
            expectedOwner: user,
          ),
    ],
    futurePicksFromSecond: [
      for (final asset in offer.assets)
        if (asset.kind == TradeAssetKind.futurePick && asset.from == proposer)
          (
            draftYear: asset.draftYear!,
            round: asset.round!,
            originalOwner: asset.originalOwner!,
            expectedOwner: proposer,
          ),
    ],
  );
}

List<PlayerTradeProposal> _modifiedProposals(PlayerTradeProposal original) {
  final user = _career.userFranchiseId;
  final outgoing = original.fromFirst.first;
  final alreadyIncluded = original.fromFirst
      .map((asset) => asset.playerId)
      .toSet();
  final userTeam = _career.league.teams.singleWhere((team) => team.id == user);
  final variants = <PlayerTradeProposal>[];
  for (final player in userTeam.players) {
    if (alreadyIncluded.contains(player.id) ||
        userTeam.roster.categoryOf(player.id) != RosterCategory.standard) {
      continue;
    }
    final contract = _career.finances.contractForPlayer(player.id);
    if (contract == null) continue;
    variants.add(
      PlayerTradeProposal(
        careerId: original.careerId,
        seasonYear: original.seasonYear,
        expectedTradeCount: original.expectedTradeCount,
        firstTeam: original.firstTeam,
        secondTeam: original.secondTeam,
        fromFirst: [
          for (final asset in original.fromFirst)
            if (asset.playerId != outgoing.playerId) asset,
          (playerId: player.id, contractId: contract.id),
        ],
        fromSecond: original.fromSecond,
        picksFromFirst: original.picksFromFirst,
        picksFromSecond: original.picksFromSecond,
        rightsFromFirst: original.rightsFromFirst,
        rightsFromSecond: original.rightsFromSecond,
        futurePicksFromFirst: original.futurePicksFromFirst,
        futurePicksFromSecond: original.futurePicksFromSecond,
      ),
    );
  }
  final includedPicks = original.futurePicksFromFirst
      .map(
        (pick) =>
            '${pick.draftYear}:r${pick.round}:${pick.originalOwner.value}',
      )
      .toSet();
  for (final pick in _career.futureDraftPicks.forCurrentOwner(user)) {
    final key =
        '${pick.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
    if (pick.round != 2 || includedPicks.contains(key)) continue;
    variants.add(
      PlayerTradeProposal(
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
            expectedOwner: user,
          ),
        ],
        futurePicksFromSecond: original.futurePicksFromSecond,
      ),
    );
  }
  return variants;
}
