import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/incoming_trade_offer_coordinator.dart'
    show processIncomingTradeCheckpointWithNoCandidatesForTesting;
import 'package:simulation_core/src/career/trade_service.dart'
    show PlayerTradeService;
import 'package:simulation_core/src/career/trade_valuation.dart'
    show TradeValuationService;
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

late GmCareer _careerWithOffers;
late List<IncomingTradeCandidate> _candidates;
late GmCareer _careerBeforeOffers;

IncomingTradeCandidate _candidateForOffer(IncomingTradeOffer offer) =>
    _candidates.firstWhere((candidate) {
      if (candidate.candidate.initiatingTeamId != offer.proposingTeamId) {
        return false;
      }
      final evaluation = IncomingTradeOfferService.evaluate(
        _careerBeforeOffers,
        candidate,
      );
      return evaluation.accepted &&
          jsonEncode(
                evaluation.assets.map((asset) => asset.toJson()).toList(),
              ) ==
              jsonEncode(offer.assets.map((asset) => asset.toJson()).toList());
    });

bool _assetsOverlap(
  List<TradeAssetTransfer> first,
  List<TradeAssetTransfer> second,
) => first.any(
  (a) => second.any(
    (b) =>
        a.canonicalKey == b.canonicalKey ||
        a.logicalPickId != null && a.logicalPickId == b.logicalPickId,
  ),
);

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
    final atRound10 = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 10,
    );
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          atRound10,
          maxTransactionsPerMarket: 0,
        ).career;
    _careerBeforeOffers = afterAiMarket;
    final market = IncomingTradeOfferCoordinator.processCompletedRound(
      afterAiMarket,
    );
    _careerWithOffers = market.career;
    _candidates = market.generation!.candidates;
  });

  test(
    'human acceptance revalidates AI willingness and commits atomically',
    () {
      final offer = _careerWithOffers.incomingTradeOffers.first;
      final before = _careerWithOffers;
      final accepted = IncomingTradeOfferService.accept(before, offer.id);
      expect(accepted.status, IncomingTradeOfferStatus.accepted);
      expect(
        accepted.career.tradeHistory,
        hasLength(before.tradeHistory.length + 1),
      );

      final resolved = accepted.career.incomingTradeOffers.singleWhere(
        (candidate) => candidate.id == offer.id,
      );
      final receipt = accepted.career.tradeHistory.last;
      expect(resolved.status, IncomingTradeOfferStatus.accepted);
      expect(resolved.transactionReceiptId, receipt.id);
      expect(receipt.origin, TradeRecordOrigin.aiOfferedHumanAccepted);
      expect(receipt.initiatingTeamId, offer.proposingTeamId);
      expect(receipt.authorizingHumanTeamId, before.userFranchiseId);
      expect(receipt.incomingOfferId, offer.id);
      expect(receipt.incomingOfferMarketContext, offer.originatingMarket);
      expect(receipt.marketContext, isNull);
      expect(receipt.completedRounds, 10);
      expect(
        receipt.assets.map((asset) => asset.toJson()).toList(),
        offer.assets.map((asset) => asset.toJson()).toList(),
      );
      expect(receipt.aiParticipationCountsFor(offer.proposingTeamId), isTrue);
      expect(receipt.aiParticipationCountsFor(before.userFranchiseId), isFalse);
      expect(
        receipt.aiParticipationCountsForMarket(
          offer.proposingTeamId,
          offer.originatingMarket,
        ),
        isTrue,
      );
      expect(identical(before, accepted.career), isFalse);
      expect(before.tradeHistory, isEmpty);

      for (final asset in receipt.assets) {
        if (asset.kind == TradeAssetKind.player) {
          expect(
            accepted.career.finances.contractForPlayer(asset.playerId!)!.teamId,
            asset.to,
          );
        }
      }
      final reloaded = GmCareerCodec.decode(
        GmCareerCodec.encode(accepted.career),
      );
      expect(
        GmCareerCodec.encode(reloaded),
        GmCareerCodec.encode(accepted.career),
      );
      expect(
        () => IncomingTradeOfferService.accept(reloaded, offer.id),
        throwsA(isA<StateError>()),
      );
    },
  );
  test(
    'AI execution accounting includes both autonomous and human-approved offers',
    () {
      final scheduled = scheduledSeason(
        clearOffseason(
          preFreeAgencyOffseason(
            seed: 20261028,
            situation: FranchiseSituation.tanking,
          ),
        ),
      );
      final autonomousCareer = completedRegularSeasonThrough(
        scheduled,
        completedRounds: 10,
      );
      final autonomousReceipt =
          AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
            autonomousCareer,
          ).executedReceipts.single;
      final incomingOffer = _careerWithOffers.incomingTradeOffers.first;
      final acceptedReceipt = IncomingTradeOfferService.accept(
        _careerWithOffers,
        incomingOffer.id,
      ).career.tradeHistory.last;
      final receipts = [autonomousReceipt, acceptedReceipt];

      expect(autonomousReceipt.origin, TradeRecordOrigin.autonomous);
      expect(acceptedReceipt.origin, TradeRecordOrigin.aiOfferedHumanAccepted);
      expect(
        receipts
            .where(
              (receipt) =>
                  receipt.aiParticipationCountsFor(receipt.initiatingTeamId!),
            )
            .length,
        2,
      );
      expect(
        acceptedReceipt.aiParticipationCountsFor(
          _careerWithOffers.userFranchiseId,
        ),
        isFalse,
      );
      expect(
        acceptedReceipt.aiParticipationCountsForMarket(
          incomingOffer.proposingTeamId,
          incomingOffer.originatingMarket,
        ),
        isTrue,
      );
    },
  );

  test(
    'incoming acceptance rejects a proposer already used at its checkpoint',
    () {
      GmCareer? limitedCareer;
      IncomingTradeOffer? limitedOffer;
      for (var seed = 20261028; seed < 20261040; seed++) {
        final atRound10 = completedRegularSeasonThrough(
          scheduledSeason(
            clearOffseason(
              preFreeAgencyOffseason(
                seed: seed,
                situation: FranchiseSituation.tanking,
              ),
            ),
          ),
          completedRounds: 10,
        );
        final offerCareer = IncomingTradeOfferCoordinator.processCompletedRound(
          AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
            atRound10,
            maxTransactionsPerMarket: 0,
          ).career,
        ).career;
        final autonomous =
            AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
              atRound10,
              maxTransactionsPerMarket: 3,
            ).career;
        final matchingOffer = offerCareer.incomingTradeOffers
            .where(
              (offer) => autonomous.tradeHistory.any(
                (receipt) =>
                    receipt.aiParticipationCountsFor(offer.proposingTeamId) &&
                    receipt.aiParticipationCountsForMarket(
                      offer.proposingTeamId,
                      offer.originatingMarket,
                    ),
              ),
            )
            .firstOrNull;
        if (matchingOffer == null) continue;
        limitedCareer = autonomous.copyWith(
          incomingTradeOffers: offerCareer.incomingTradeOffers,
          incomingTradeOfferCheckpoints:
              offerCareer.incomingTradeOfferCheckpoints,
        );
        limitedOffer = matchingOffer;
        break;
      }
      expect(limitedOffer, isNotNull);
      final career = limitedCareer!;
      final offer = limitedOffer!;
      final result = IncomingTradeOfferService.accept(career, offer.id);
      expect(result.status, IncomingTradeOfferStatus.invalidated);
      expect(
        result.career.incomingTradeOffers
            .singleWhere((candidate) => candidate.id == offer.id)
            .resolutionReason,
        IncomingTradeOfferResolutionReason.transactionLimitReached,
      );
      expect(
        result.career.tradeHistory.map((record) => record.id),
        career.tradeHistory.map((record) => record.id),
      );
    },
  );

  test(
    'incoming acceptance rejects a proposer with two persisted season receipts',
    () {
      final sourceOffer = _careerWithOffers.incomingTradeOffers.first;
      final proposer = sourceOffer.proposingTeamId;
      var career = completedRegularSeasonThrough(
        _careerWithOffers,
        completedRounds: 20,
      );
      career = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
        career,
        maxTransactionsPerMarket: 0,
      ).career;
      career = completedRegularSeasonThrough(career, completedRounds: 30);
      career = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
        career,
        maxTransactionsPerMarket: 0,
      ).career;
      final counterparty = career.league.teams
          .firstWhere(
            (team) => team.id != proposer && team.id != career.userFranchiseId,
          )
          .id;
      final firstPicks = [
        career.futureDraftPicks.pickFor(
          draftYear: career.currentYear + 1,
          round: 2,
          originalOwnerTeamId: proposer,
        )!,
        career.futureDraftPicks.pickFor(
          draftYear: career.currentYear + 2,
          round: 2,
          originalOwnerTeamId: counterparty,
        )!,
      ];
      final secondPicks = [
        career.futureDraftPicks.pickFor(
          draftYear: career.currentYear + 3,
          round: 2,
          originalOwnerTeamId: proposer,
        )!,
        career.futureDraftPicks.pickFor(
          draftYear: career.currentYear + 4,
          round: 2,
          originalOwnerTeamId: counterparty,
        )!,
      ];
      TradeRecord receipt(int round, List<FutureDraftPick> picks) {
        final context = AutonomousTradeMarketContext(
          seasonYear: career.currentYear,
          completedRound: round,
        );
        return TradeRecord(
          seasonYear: career.currentYear,
          sequence: career.tradeHistory.length + (round == 10 ? 1 : 2),
          phase: CareerPhase.regularSeason,
          completedRounds: round,
          firstTeam: proposer,
          secondTeam: counterparty,
          assets: [
            TradeAssetTransfer.futurePick(
              draftYear: picks[0].draftYear,
              round: picks[0].round,
              originalOwner: picks[0].originalOwnerTeamId,
              from: proposer,
              to: counterparty,
            ),
            TradeAssetTransfer.futurePick(
              draftYear: picks[1].draftYear,
              round: picks[1].round,
              originalOwner: picks[1].originalOwnerTeamId,
              from: counterparty,
              to: proposer,
            ),
          ],
          firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
          origin: TradeRecordOrigin.autonomous,
          initiatingTeamId: proposer,
          marketContext: context,
        );
      }

      final receipts = [receipt(10, firstPicks), receipt(20, secondPicks)];
      final transferredInventory = career.futureDraftPicks.transferBatch([
        for (final pick in [firstPicks[0], secondPicks[0]])
          (
            logicalId: pick.logicalId,
            fromTeamId: proposer,
            toTeamId: counterparty,
          ),
        for (final pick in [firstPicks[1], secondPicks[1]])
          (
            logicalId: pick.logicalId,
            fromTeamId: counterparty,
            toTeamId: proposer,
          ),
      ]);
      career = career.copyWith(
        futureDraftPicks: transferredInventory,
        tradeHistory: [...career.tradeHistory, ...receipts],
      );
      final thirdOffer = IncomingTradeOffer.pending(
        careerId: career.id,
        proposingTeamId: proposer,
        recipientTeamId: career.userFranchiseId,
        seasonYear: career.currentYear,
        createdCompletedRound: 30,
        assets: sourceOffer.assets,
        historicalAssets: sourceOffer.historicalAssets,
      );
      career = career.copyWith(
        incomingTradeOffers: [...career.incomingTradeOffers, thirdOffer],
        incomingTradeOfferCheckpoints: [
          ...career.incomingTradeOfferCheckpoints,
          IncomingTradeOfferCheckpoint(
            context: AutonomousTradeMarketContext(
              seasonYear: career.currentYear,
              completedRound: 30,
            ),
            disposition: IncomingTradeOfferCheckpointDisposition.processed,
          ),
        ],
      );

      expect(
        career.tradeHistory.where(
          (record) => record.aiParticipationCountsFor(proposer),
        ),
        hasLength(2),
      );
      expect(
        career.tradeHistory.any(
          (record) => record.aiParticipationCountsForMarket(
            proposer,
            thirdOffer.originatingMarket,
          ),
        ),
        isFalse,
      );
      final result = IncomingTradeOfferService.accept(career, thirdOffer.id);
      expect(result.status, IncomingTradeOfferStatus.invalidated);
      expect(
        result.career.incomingTradeOffers
            .singleWhere((offer) => offer.id == thirdOffer.id)
            .resolutionReason,
        IncomingTradeOfferResolutionReason.transactionLimitReached,
      );
      expect(
        result.career.tradeHistory.map((record) => record.id),
        career.tradeHistory.map((record) => record.id),
      );
    },
  );

  test('human may accept despite a rejecting human-side valuation', () {
    final offer = _careerWithOffers.incomingTradeOffers.firstWhere((offer) {
      final candidate = _candidateForOffer(offer);
      final preview = PlayerTradeService.buildCandidate(
        _careerBeforeOffers,
        candidate.candidate.proposal,
      );
      final evaluation = TradeValuationService.diagnoseV2(
        _careerBeforeOffers,
        candidate.candidate.proposal,
        preview,
        evaluatingTeamId: _careerBeforeOffers.userFranchiseId,
        context: TradeEvaluationContext.forCareer(_careerBeforeOffers),
      );
      return !evaluation.valuation.accepted;
    });
    final accepted = IncomingTradeOfferService.accept(
      _careerWithOffers,
      offer.id,
    );
    expect(accepted.status, IncomingTradeOfferStatus.accepted);
  });
  test('incoming acceptance rejects a live cash-reserve shortfall', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final finances = _careerWithOffers.finances;
    final transactionTeams = [
      _careerWithOffers.userFranchiseId,
      offer.proposingTeamId,
    ];
    TeamId? constrainedTeamId;
    var payrollDelta = 0;
    for (final teamId in transactionTeams) {
      var teamDelta = 0;
      for (final asset in offer.assets) {
        if (asset.kind != TradeAssetKind.player) continue;
        final schedule = finances.scheduleFor(asset.contractId!)!;
        final salary = schedule.salaryForYear(_careerWithOffers.currentYear)!;
        if (asset.to == teamId) {
          teamDelta += salary;
        } else if (asset.from == teamId) {
          teamDelta -= salary;
        }
      }
      if (teamDelta > 0) {
        constrainedTeamId = teamId;
        payrollDelta = teamDelta;
        break;
      }
    }
    expect(constrainedTeamId, isNotNull);
    final teamId = constrainedTeamId!;
    final rosterTeam = _careerWithOffers.league.teams.singleWhere(
      (team) => team.id == teamId,
    );
    final reserve = PlayerTradeService.minimumRosterReserve(
      rosterTeam.roster.standardCount,
    );
    final preTradeCash = payrollDelta + reserve - 1;
    expect(preTradeCash, greaterThanOrEqualTo(0));
    final beforePayroll = finances.cashPayrollFor(
      teamId,
      _careerWithOffers.currentYear,
    );
    final originalMoney = finances.financesFor(teamId);
    final updatedMoney = TeamFinances(
      teamId: originalMoney.teamId,
      operatingBudget: originalMoney.operatingBudget,
      cash: 0,
      revenueBaseline:
          beforePayroll +
          finances.operatingCommitmentsFor(teamId) +
          preTradeCash,
      season: originalMoney.season,
      capGrandfathered: originalMoney.capGrandfathered,
      grandfatheredPayroll: originalMoney.grandfatheredPayroll,
      capException: originalMoney.capException,
    );
    final debt = {...finances.debtByTeam}..remove(teamId.value);
    final constrainedFinances = CareerFinances(
      contracts: finances.contracts.values,
      schedules: finances.schedules.values,
      teamFinances: [
        for (final teamMoney in finances.teamFinances.values)
          if (teamMoney.teamId == teamId) updatedMoney else teamMoney,
      ],
      staffCommitments: finances.staffCommitments.values,
      facilities: finances.facilities.values,
      guaranteedLiabilities: finances.guaranteedLiabilities.values,
      debtByTeam: debt,
    );
    final constrainedCareer = _careerWithOffers.copyWith(
      finances: constrainedFinances,
    );

    final result = IncomingTradeOfferService.accept(
      constrainedCareer,
      offer.id,
    );
    expect(result.status, IncomingTradeOfferStatus.invalidated);
    expect(
      result.career.incomingTradeOffers
          .singleWhere((candidate) => candidate.id == offer.id)
          .resolutionReason,
      IncomingTradeOfferResolutionReason.structurallyInvalid,
    );
    expect(result.career.tradeHistory, same(constrainedCareer.tradeHistory));
  });

  test('incoming acceptance rejects a stale persisted contract identity', () {
    final original = _careerWithOffers.incomingTradeOffers.first;
    final playerAsset = original.assets.firstWhere(
      (asset) => asset.kind == TradeAssetKind.player,
    );
    final assets = [
      for (final asset in original.assets)
        if (asset.canonicalKey == playerAsset.canonicalKey)
          TradeAssetTransfer.player(
            playerId: playerAsset.playerId!,
            contractId: '${playerAsset.contractId}-replaced',
            from: playerAsset.from,
            to: playerAsset.to,
            startYear: playerAsset.startYear!,
            endYear: playerAsset.endYear!,
            termsDigest: playerAsset.termsDigest!,
          )
        else
          asset,
    ]..sort(TradeRecord.compareAssets);
    final staleOffer = IncomingTradeOffer.pending(
      careerId: original.careerId,
      proposingTeamId: original.proposingTeamId,
      recipientTeamId: original.recipientTeamId,
      seasonYear: original.seasonYear,
      createdCompletedRound: 20,
      assets: assets,
      historicalAssets: original.historicalAssets,
    );
    final atRound20 = completedRegularSeasonThrough(
      _careerWithOffers,
      completedRounds: 20,
    );
    final career = atRound20.copyWith(
      incomingTradeOffers: [...atRound20.incomingTradeOffers, staleOffer],
      incomingTradeOfferCheckpoints: [
        ...atRound20.incomingTradeOfferCheckpoints,
        IncomingTradeOfferCheckpoint(
          context: AutonomousTradeMarketContext(
            seasonYear: atRound20.currentYear,
            completedRound: 20,
          ),
          disposition: IncomingTradeOfferCheckpointDisposition.processed,
        ),
      ],
    );

    final result = IncomingTradeOfferService.accept(career, staleOffer.id);
    expect(result.status, IncomingTradeOfferStatus.invalidated);
    expect(
      result.career.incomingTradeOffers
          .singleWhere((current) => current.id == staleOffer.id)
          .resolutionReason,
      IncomingTradeOfferResolutionReason.assetUnavailable,
    );
    expect(
      result.career.tradeHistory.map((record) => record.id),
      career.tradeHistory.map((record) => record.id),
    );
  });

  test('incoming acceptance preserves the Stepien safeguard', () {
    final source = _careerWithOffers.incomingTradeOffers.firstWhere(
      (offer) =>
          offer.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == offer.proposingTeamId,
          ) &&
          offer.assets.any(
            (asset) =>
                asset.kind == TradeAssetKind.player &&
                asset.from == offer.recipientTeamId,
          ),
    );
    final atRound20 = completedRegularSeasonThrough(
      _careerWithOffers,
      completedRounds: 20,
    );
    final userTeam = atRound20.userFranchiseId;
    final proposer = source.proposingTeamId;
    final firstPick = atRound20.futureDraftPicks.pickFor(
      draftYear: atRound20.currentYear + 1,
      round: 1,
      originalOwnerTeamId: userTeam,
    )!;
    final secondPick = atRound20.futureDraftPicks.pickFor(
      draftYear: atRound20.currentYear + 2,
      round: 1,
      originalOwnerTeamId: userTeam,
    )!;
    final assets = [
      for (final asset in source.assets)
        if (asset.kind == TradeAssetKind.player) asset,
      TradeAssetTransfer.futurePick(
        draftYear: firstPick.draftYear,
        round: firstPick.round,
        originalOwner: firstPick.originalOwnerTeamId,
        from: userTeam,
        to: proposer,
      ),
      TradeAssetTransfer.futurePick(
        draftYear: secondPick.draftYear,
        round: secondPick.round,
        originalOwner: secondPick.originalOwnerTeamId,
        from: userTeam,
        to: proposer,
      ),
    ]..sort(TradeRecord.compareAssets);
    final sourceSnapshots = {
      for (final snapshot in source.historicalAssets)
        snapshot.assetKey: snapshot,
    };
    final offer = IncomingTradeOffer.pending(
      careerId: atRound20.id,
      proposingTeamId: proposer,
      recipientTeamId: userTeam,
      seasonYear: atRound20.currentYear,
      createdCompletedRound: 20,
      assets: assets,
      historicalAssets: [
        for (final asset in assets)
          sourceSnapshots[asset.canonicalKey] ??
              IncomingTradeAssetSnapshot(
                assetKey: asset.canonicalKey,
                displayName: '${asset.draftYear} R${asset.round} pick',
                details: 'Original franchise ${asset.originalOwner!.value}',
              ),
      ],
    );
    final career = atRound20.copyWith(
      incomingTradeOffers: [...atRound20.incomingTradeOffers, offer],
      incomingTradeOfferCheckpoints: [
        ...atRound20.incomingTradeOfferCheckpoints,
        IncomingTradeOfferCheckpoint(
          context: AutonomousTradeMarketContext(
            seasonYear: atRound20.currentYear,
            completedRound: 20,
          ),
          disposition: IncomingTradeOfferCheckpointDisposition.processed,
        ),
      ],
    );
    final proposal = PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: proposer,
      secondTeam: userTeam,
      fromFirst: [
        for (final asset in assets)
          if (asset.kind == TradeAssetKind.player && asset.from == proposer)
            (playerId: asset.playerId!, contractId: asset.contractId!),
      ],
      fromSecond: [
        for (final asset in assets)
          if (asset.kind == TradeAssetKind.player && asset.from == userTeam)
            (playerId: asset.playerId!, contractId: asset.contractId!),
      ],
      futurePicksFromSecond: [
        for (final asset in assets)
          if (asset.kind == TradeAssetKind.futurePick)
            (
              draftYear: asset.draftYear!,
              round: asset.round!,
              originalOwner: asset.originalOwner!,
              expectedOwner: userTeam,
            ),
      ],
    );
    expect(
      () => PlayerTradeService.buildCandidate(career, proposal),
      throwsA(
        isA<PlayerTradeRejected>().having(
          (error) => error.reason,
          'reason',
          PlayerTradeRejection.stepienRule,
        ),
      ),
    );
    final result = IncomingTradeOfferService.accept(career, offer.id);
    expect(result.status, IncomingTradeOfferStatus.invalidated);
    expect(
      result.career.incomingTradeOffers
          .singleWhere((candidate) => candidate.id == offer.id)
          .resolutionReason,
      IncomingTradeOfferResolutionReason.structurallyInvalid,
    );
    expect(
      result.career.tradeHistory.map((record) => record.id),
      career.tradeHistory.map((record) => record.id),
    );
  });

  test('changed AI-side value invalidates offer without executing', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final playerAsset = offer.assets.firstWhere(
      (asset) =>
          asset.kind == TradeAssetKind.player &&
          asset.from == offer.proposingTeamId,
    );
    final proposer = _careerWithOffers.league.teams.singleWhere(
      (team) => team.id == offer.proposingTeamId,
    );
    final player = proposer.players.singleWhere(
      (candidate) => candidate.id == playerAsset.playerId,
    );
    final boosted = Player(
      id: player.id,
      firstName: player.firstName,
      lastName: player.lastName,
      position: player.position,
      attributes: PlayerAttributes(
        insideScoring: 100,
        midrange: 100,
        threePoint: 100,
        freeThrow: 100,
        passing: 100,
        ballHandling: 100,
        perimeterDefense: 100,
        interiorDefense: 100,
        rebounding: 100,
        athleticism: 100,
        stamina: 100,
        basketballIQ: 100,
      ),
    );
    final updatedTeam = proposer.copyWith(
      roster: Roster([
        for (final current in proposer.players)
          if (current.id == player.id) boosted else current,
      ], categories: proposer.roster.categories),
    );
    final league = League.create(
      id: _careerWithOffers.league.id,
      name: _careerWithOffers.league.name,
      config: _careerWithOffers.league.config,
      teams: [
        for (final team in _careerWithOffers.league.teams)
          if (team.id == proposer.id) updatedTeam else team,
      ],
      enforceRosterSize: false,
    );
    final changedCareer = _careerWithOffers.copyWith(league: league);
    final result = IncomingTradeOfferService.accept(changedCareer, offer.id);
    expect(result.status, IncomingTradeOfferStatus.invalidated);
    expect(
      result.career.incomingTradeOffers
          .singleWhere((current) => current.id == offer.id)
          .resolutionReason,
      IncomingTradeOfferResolutionReason.proposerNoLongerAccepts,
    );
    expect(result.career.tradeHistory, same(changedCareer.tradeHistory));
  });

  test('decline changes only offer history and rejects duplicate commands', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final before = _careerWithOffers;
    final declined = IncomingTradeOfferService.decline(before, offer.id);
    final resolved = declined.career.incomingTradeOffers.singleWhere(
      (candidate) => candidate.id == offer.id,
    );
    expect(resolved.status, IncomingTradeOfferStatus.declined);
    expect(
      resolved.resolutionReason,
      IncomingTradeOfferResolutionReason.humanDeclined,
    );
    expect(identical(declined.career.league, before.league), isTrue);
    expect(identical(declined.career.finances, before.finances), isTrue);
    expect(identical(declined.career.draftOrder, before.draftOrder), isTrue);
    expect(declined.career.tradeHistory, same(before.tradeHistory));
    expect(
      () => IncomingTradeOfferService.decline(declined.career, offer.id),
      throwsA(isA<StateError>()),
    );
    expect(
      () => IncomingTradeOfferService.accept(before, 'incoming-unknown'),
      throwsA(isA<StateError>()),
    );
  });

  test('acceptance at Round 13 uses Round 10 limit and fresh state', () {
    var career = _careerWithOffers;
    final offer = career.incomingTradeOffers.first;
    for (var round = 11; round <= 13; round++) {
      career = const RegularSeasonRoundService().simulateNextRound(
        career,
        expectedRoundNumber: round,
      );
    }
    expect(
      career.incomingTradeOffers.singleWhere((o) => o.id == offer.id).isPending,
      isTrue,
    );
    final accepted = IncomingTradeOfferService.accept(career, offer.id);
    final receipt = accepted.career.tradeHistory.last;
    expect(receipt.completedRounds, 13);
    expect(receipt.incomingOfferMarketContext, offer.originatingMarket);
    expect(
      receipt.aiParticipationCountsForMarket(
        offer.proposingTeamId,
        AutonomousTradeMarketContext(
          seasonYear: career.currentYear,
          completedRound: 13,
        ),
      ),
      isFalse,
    );
  });

  test('unchanged pending AI package cannot use human trade quote', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final candidate = _candidateForOffer(offer);
    final quote = TradeOfferService.evaluate(
      _careerWithOffers,
      candidate.candidate.proposal,
    );
    expect(quote.status, TradeOfferStatus.illegal);
    expect(
      quote.legalReason,
      PlayerTradeRejection.incomingOfferRequiresAcceptance,
    );
  });
  test('reversed unchanged AI package cannot use human trade quote', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final proposal = _candidateForOffer(offer).candidate.proposal;
    final reversed = PlayerTradeProposal(
      careerId: proposal.careerId,
      seasonYear: proposal.seasonYear,
      expectedTradeCount: proposal.expectedTradeCount,
      firstTeam: proposal.secondTeam,
      secondTeam: proposal.firstTeam,
      fromFirst: proposal.fromSecond,
      fromSecond: proposal.fromFirst,
      picksFromFirst: proposal.picksFromSecond,
      picksFromSecond: proposal.picksFromFirst,
      rightsFromFirst: proposal.rightsFromSecond,
      rightsFromSecond: proposal.rightsFromFirst,
      futurePicksFromFirst: proposal.futurePicksFromSecond,
      futurePicksFromSecond: proposal.futurePicksFromFirst,
    );
    final quote = TradeOfferService.evaluate(_careerWithOffers, reversed);
    expect(quote.status, TradeOfferStatus.illegal);
    expect(
      quote.legalReason,
      PlayerTradeRejection.incomingOfferRequiresAcceptance,
    );
  });

  test('accepted offer invalidates any overlapping pending proposals', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final others = _careerWithOffers.incomingTradeOffers
        .where((candidate) => candidate.id != offer.id)
        .toList();
    final overlaps = {
      for (final other in others)
        other.id: _assetsOverlap(offer.assets, other.assets),
    };
    final accepted = IncomingTradeOfferService.accept(
      _careerWithOffers,
      offer.id,
    );
    expect(
      accepted.career.incomingTradeOffers
          .singleWhere((candidate) => candidate.id == offer.id)
          .status,
      IncomingTradeOfferStatus.accepted,
    );
    for (final other in others) {
      expect(
        accepted.career.incomingTradeOffers
            .singleWhere((candidate) => candidate.id == other.id)
            .status,
        overlaps[other.id]!
            ? IncomingTradeOfferStatus.invalidated
            : IncomingTradeOfferStatus.pending,
      );
    }
  });

  test('modified human package invalidates overlapping pending offer', () {
    final offer = _careerWithOffers.incomingTradeOffers.first;
    final candidate = _candidateForOffer(offer).candidate;
    final extraPick = _careerWithOffers.futureDraftPicks
        .forCurrentOwner(offer.proposingTeamId)
        .firstWhere(
          (pick) =>
              pick.round == 2 &&
              !candidate.proposal.futurePicksFromFirst.any(
                (asset) =>
                    asset.draftYear == pick.draftYear &&
                    asset.round == pick.round &&
                    asset.originalOwner == pick.originalOwnerTeamId,
              ),
        );
    final proposal = PlayerTradeProposal(
      careerId: candidate.proposal.careerId,
      seasonYear: candidate.proposal.seasonYear,
      expectedTradeCount: candidate.proposal.expectedTradeCount,
      firstTeam: candidate.proposal.firstTeam,
      secondTeam: candidate.proposal.secondTeam,
      fromFirst: candidate.proposal.fromFirst,
      fromSecond: candidate.proposal.fromSecond,
      picksFromFirst: candidate.proposal.picksFromFirst,
      picksFromSecond: candidate.proposal.picksFromSecond,
      rightsFromFirst: candidate.proposal.rightsFromFirst,
      rightsFromSecond: candidate.proposal.rightsFromSecond,
      futurePicksFromFirst: [
        ...candidate.proposal.futurePicksFromFirst,
        (
          draftYear: extraPick.draftYear,
          round: extraPick.round,
          originalOwner: extraPick.originalOwnerTeamId,
          expectedOwner: extraPick.currentOwnerTeamId,
        ),
      ],
      futurePicksFromSecond: candidate.proposal.futurePicksFromSecond,
    );
    final preview = PlayerTradeService.buildCandidate(
      _careerWithOffers,
      proposal,
    );
    final invalidated = preview.incomingTradeOffers.singleWhere(
      (current) => current.id == offer.id,
    );
    expect(invalidated.status, IncomingTradeOfferStatus.invalidated);
    expect(preview.tradeHistory.last.origin, TradeRecordOrigin.human);
  });
  test('a first-time zero-offer market is processed exactly once', () {
    final scheduled = scheduledSeason(
      clearOffseason(
        preFreeAgencyOffseason(
          seed: 20261028,
          situation: FranchiseSituation.tanking,
        ),
      ),
    );
    final atRound10 = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 10,
    );
    final afterAiMarket =
        AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
          atRound10,
          maxTransactionsPerMarket: 0,
        ).career;
    final result = processIncomingTradeCheckpointWithNoCandidatesForTesting(
      afterAiMarket,
    );
    expect(result.checkpointProcessed, isTrue);
    expect(result.offersCreated, 0);
    expect(result.generation, isNull);
    expect(
      result.career.incomingTradeOfferCheckpoints.last.disposition,
      IncomingTradeOfferCheckpointDisposition.processed,
    );
    final reloaded = GmCareerCodec.decode(GmCareerCodec.encode(result.career));
    final replay = IncomingTradeOfferCoordinator.processCompletedRound(
      reloaded,
    );
    expect(replay.offersCreated, 0);
    expect(GmCareerCodec.encode(replay.career), GmCareerCodec.encode(reloaded));
  });
  test('incoming acceptance invalidates roster-overflow proposals', () {
    final opening = preFreeAgencyOffseason(
      seed: 20261028,
      situation: FranchiseSituation.tanking,
    );
    final human = opening.userFranchiseId;
    final freeAgents = opening.freeAgentPool.entries.toList()
      ..sort(
        (a, b) => a.player.attributes.overallRating.compareTo(
          b.player.attributes.overallRating,
        ),
      );
    final signed = FreeAgentAcquisitionService().acquire(
      career: opening,
      teamId: human,
      freeAgentId: freeAgents.first.id,
      category: RosterCategory.standard,
      durationYears: 1,
      agreedFirstYearSalary: FinancialRules.minimumSalary,
    );
    final scheduled = scheduledSeason(clearOffseason(signed));
    final atRound10 = completedRegularSeasonThrough(
      scheduled,
      completedRounds: 10,
    );
    final career = AutonomousTradeMarketCoordinator.processEligibleCheckpoint(
      atRound10,
      maxTransactionsPerMarket: 0,
    ).career;
    expect(
      career.league.teams
          .singleWhere((team) => team.id == human)
          .roster
          .standardCount,
      15,
    );

    final proposer = career.league.teams.firstWhere(
      (team) =>
          team.id != human &&
          team.players
                  .where(
                    (player) =>
                        team.roster.categoryOf(player.id) ==
                            RosterCategory.standard &&
                        career.finances.contractForPlayer(player.id) != null,
                  )
                  .length >=
              2,
    );
    final proposerPlayers = proposer.players
        .where(
          (player) =>
              proposer.roster.categoryOf(player.id) ==
                  RosterCategory.standard &&
              career.finances.contractForPlayer(player.id) != null,
        )
        .take(2)
        .toList();
    final humanPlayer = career.league.teams
        .singleWhere((team) => team.id == human)
        .players
        .firstWhere(
          (player) =>
              career.league.teams
                      .singleWhere((team) => team.id == human)
                      .roster
                      .categoryOf(player.id) ==
                  RosterCategory.standard &&
              career.finances.contractForPlayer(player.id) != null,
        );
    TradeAssetTransfer transfer(Player player, TeamId from, TeamId to) {
      final contract = career.finances.contractForPlayer(player.id)!;
      final schedule = career.finances.scheduleFor(contract.id)!;
      return TradeAssetTransfer.player(
        playerId: player.id,
        contractId: contract.id,
        from: from,
        to: to,
        startYear: contract.startYear,
        endYear: contract.startYear + contract.durationYears - 1,
        termsDigest: TradeRecord.termsDigest(contract, schedule),
      );
    }

    final assets = [
      for (final player in proposerPlayers)
        transfer(player, proposer.id, human),
      transfer(humanPlayer, human, proposer.id),
    ]..sort(TradeRecord.compareAssets);
    final offer = IncomingTradeOffer.pending(
      careerId: career.id,
      proposingTeamId: proposer.id,
      recipientTeamId: human,
      seasonYear: career.currentYear,
      createdCompletedRound: 10,
      assets: assets,
      historicalAssets: [
        for (final asset in assets)
          IncomingTradeAssetSnapshot(
            assetKey: asset.canonicalKey,
            displayName: asset.playerId!.value,
            details: asset.contractId!,
          ),
      ],
    );
    final checkpoint = AutonomousTradeMarketContext(
      seasonYear: career.currentYear,
      completedRound: 10,
    );
    final withOffer = career.copyWith(
      incomingTradeOffers: [offer],
      incomingTradeOfferCheckpoints: [
        IncomingTradeOfferCheckpoint(
          context: checkpoint,
          disposition: IncomingTradeOfferCheckpointDisposition.processed,
        ),
      ],
    );

    expect(
      () => PlayerTradeService.buildCandidate(
        withOffer,
        PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: proposer.id,
          secondTeam: human,
          fromFirst: [
            for (final player in proposerPlayers)
              (
                playerId: player.id,
                contractId: career.finances.contractForPlayer(player.id)!.id,
              ),
          ],
          fromSecond: [
            (
              playerId: humanPlayer.id,
              contractId: career.finances.contractForPlayer(humanPlayer.id)!.id,
            ),
          ],
        ),
      ),
      throwsA(
        isA<PlayerTradeRejected>().having(
          (error) => error.reason,
          'reason',
          PlayerTradeRejection.rosterLimit,
        ),
      ),
    );
    final result = IncomingTradeOfferService.accept(withOffer, offer.id);
    expect(result.status, IncomingTradeOfferStatus.invalidated);
    expect(
      result.career.incomingTradeOffers.single.resolutionReason,
      IncomingTradeOfferResolutionReason.structurallyInvalid,
    );
    expect(result.career.tradeHistory, same(withOffer.tradeHistory));
  });
}
