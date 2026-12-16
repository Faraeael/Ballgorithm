import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:test/test.dart';

import '../support/career_season_fixtures.dart';

(GmCareer, PlayerTradeProposal) _aiToHumanTrade(GmCareer career) {
  final human = career.userTeam;
  for (final proposer in career.league.teams.where(
    (team) => team.id != human.id,
  )) {
    for (final outgoing in proposer.roster.standardPlayers) {
      for (final incoming in human.roster.standardPlayers) {
        final proposal = PlayerTradeProposal(
          careerId: career.id,
          seasonYear: career.currentYear,
          expectedTradeCount: career.tradeHistory.length,
          firstTeam: proposer.id,
          secondTeam: human.id,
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
        try {
          return (
            PlayerTradeService.buildCandidate(career, proposal),
            proposal,
          );
        } on PlayerTradeRejected catch (error) {
          if (error.reason == PlayerTradeRejection.invalidCareer) rethrow;
        }
      }
    }
  }
  throw StateError('No legal AI-to-human trade in fixture');
}

IncomingTradeOffer _offer(
  GmCareer career,
  Iterable<TradeAssetTransfer> assets, {
  int round = 10,
}) {
  final sorted = assets.toList()..sort(TradeRecord.compareAssets);
  return IncomingTradeOffer.pending(
    careerId: career.id,
    proposingTeamId: sorted.first.from == career.userFranchiseId
        ? sorted.first.to
        : sorted.first.from,
    recipientTeamId: career.userFranchiseId,
    seasonYear: career.currentYear,
    createdCompletedRound: round,
    assets: sorted,
    historicalAssets: [
      for (final asset in sorted)
        IncomingTradeAssetSnapshot(
          assetKey: asset.canonicalKey,
          displayName: asset.canonicalKey,
          details: 'Historical fixture snapshot',
        ),
    ],
  );
}

IncomingTradeOfferCheckpoint _processed(int season, int round) =>
    IncomingTradeOfferCheckpoint(
      context: AutonomousTradeMarketContext(
        seasonYear: season,
        completedRound: round,
      ),
      disposition: IncomingTradeOfferCheckpointDisposition.processed,
    );

void main() {
  late GmCareer career;
  late TradeRecord sourceReceipt;

  setUpAll(() {
    final scheduled = scheduledSeason(clearOffseason(preFreeAgencyOffseason()));
    career = completedRegularSeasonThrough(scheduled, completedRounds: 10);
    sourceReceipt = _aiToHumanTrade(career).$1.tradeHistory.last;
  });

  test(
    'v32 migration initializes empty inbox and skips completed checkpoints',
    () {
      final raw =
          jsonDecode(GmCareerCodec.encode(career)) as Map<String, dynamic>
            ..['schemaVersion'] = 32
            ..remove('incomingTradeOffers')
            ..remove('incomingTradeOfferCheckpoints')
            ..remove('developmentPolicyVersion')
            ..remove('developmentHistory')
            ..remove('extensionOfferLedger')
            ..remove('releaseLedger')
            ..remove('aiContractCheckpoints');
      final migrated = GmCareerCodec.decode(jsonEncode(raw));

      expect(migrated.schemaVersion, 35);
      expect(migrated.incomingTradeOffers, isEmpty);
      expect(
        migrated.incomingTradeOfferCheckpoints.map(
          (checkpoint) => checkpoint.context.completedRound,
        ),
        [10],
      );
      expect(
        migrated.incomingTradeOfferCheckpoints.single.disposition,
        IncomingTradeOfferCheckpointDisposition.skippedByMigration,
      );
      final migratedEncoded = GmCareerCodec.encode(migrated);
      expect(
        GmCareerCodec.encode(GmCareerCodec.decode(migratedEncoded)),
        migratedEncoded,
      );
    },
  );

  test('pending offer round-trips canonically with exact asset directions', () {
    final proposingTeam = sourceReceipt.firstTeam == career.userFranchiseId
        ? sourceReceipt.secondTeam
        : sourceReceipt.firstTeam;
    final futurePick = TradeAssetTransfer.futurePick(
      draftYear: career.currentYear + 1,
      round: 1,
      originalOwner: proposingTeam,
      from: proposingTeam,
      to: career.userFranchiseId,
    );
    final offer = _offer(career, [...sourceReceipt.assets, futurePick]);
    final withOffer = career.copyWith(
      incomingTradeOffers: [offer],
      incomingTradeOfferCheckpoints: [_processed(career.currentYear, 10)],
    );
    final encoded = GmCareerCodec.encode(withOffer);
    final decoded = GmCareerCodec.decode(encoded);
    expect(GmCareerCodec.encode(decoded), encoded);
    expect(decoded.incomingTradeOffers.single.id, offer.id);
    expect(
      decoded.incomingTradeOffers.single.proposalDigest,
      offer.proposalDigest,
    );
    expect(
      decoded.incomingTradeOffers.single.assets.map((asset) => asset.toJson()),
      offer.assets.map((asset) => asset.toJson()),
    );
    expect(
      decoded.incomingTradeOffers.single.historicalAssets.map(
        (snapshot) => snapshot.toJson(),
      ),
      offer.historicalAssets.map((snapshot) => snapshot.toJson()),
    );
    expect(offer.assets.map((asset) => asset.from).toSet(), hasLength(2));
    expect(offer.toJson().keys, isNot(contains('quoteToken')));
    expect(offer.toJson().keys, isNot(contains('authorization')));
    expect(
      decoded.incomingTradeOffers.single.assets.any(
        (asset) =>
            asset.kind == TradeAssetKind.futurePick &&
            asset.originalOwner == proposingTeam,
      ),
      isTrue,
    );
    final (traded, _) = _aiToHumanTrade(career);
    final staleOfferCareer = traded.copyWith(
      incomingTradeOffers: [offer],
      incomingTradeOfferCheckpoints: [_processed(career.currentYear, 10)],
    );
    expect(
      GmCareerCodec.decode(
        GmCareerCodec.encode(staleOfferCareer),
      ).incomingTradeOffers.single.isPending,
      isTrue,
    );
  });

  test('all offer terminal states preserve permitted resolution data', () {
    final offer = _offer(career, sourceReceipt.assets);
    final cases =
        <
          (
            IncomingTradeOfferStatus,
            IncomingTradeOfferResolutionReason?,
            String?,
          )
        >[
          (IncomingTradeOfferStatus.accepted, null, 'trade-1-1'),
          (
            IncomingTradeOfferStatus.declined,
            IncomingTradeOfferResolutionReason.humanDeclined,
            null,
          ),
          (
            IncomingTradeOfferStatus.expired,
            IncomingTradeOfferResolutionReason.ageBoundaryReached,
            null,
          ),
          (
            IncomingTradeOfferStatus.invalidated,
            IncomingTradeOfferResolutionReason.assetUnavailable,
            null,
          ),
          (
            IncomingTradeOfferStatus.superseded,
            IncomingTradeOfferResolutionReason.counterofferExecuted,
            'trade-1-2',
          ),
        ];
    for (final (status, reason, receiptId) in cases) {
      final resolved = offer.resolve(
        status: status,
        seasonYear: 1,
        completedRound: 12,
        reason: reason,
        transactionReceiptId: receiptId,
      );
      final decoded = IncomingTradeOffer.fromJson(resolved.toJson());
      expect(decoded.toJson(), resolved.toJson());
      expect(
        () => decoded.resolve(
          status: IncomingTradeOfferStatus.declined,
          seasonYear: 1,
          completedRound: 13,
          reason: IncomingTradeOfferResolutionReason.humanDeclined,
        ),
        throwsFormatException,
      );
    }
    expect(
      () => IncomingTradeOffer.fromJson({
        ...offer.toJson(),
        'status': IncomingTradeOfferStatus.accepted.name,
        'resolvedSeasonYear': 1,
        'resolvedCompletedRound': 12,
        'resolutionReason': null,
        'transactionReceiptId': null,
      }),
      throwsFormatException,
    );
    expect(
      () => IncomingTradeOffer.pending(
        careerId: career.id,
        proposingTeamId: career.userFranchiseId,
        recipientTeamId: career.userFranchiseId,
        seasonYear: 1,
        createdCompletedRound: 10,
        assets: sourceReceipt.assets,
        historicalAssets: const [],
      ),
      throwsFormatException,
    );
  });

  test('offer identity rejects invalid checkpoint and expiry boundaries', () {
    final offer = _offer(career, sourceReceipt.assets);
    expect(_offer(career, sourceReceipt.assets).id, offer.id);
    expect(
      () => _offer(career, sourceReceipt.assets, round: 11),
      throwsFormatException,
    );
    expect(
      () => IncomingTradeOffer.fromJson({
        ...offer.toJson(),
        'expiresAfterCompletedRound': offer.expiresAfterCompletedRound + 1,
      }),
      throwsFormatException,
    );
  });

  test('career rejects incoming offers with unknown franchise identities', () {
    const ghost = TeamId('team-ghost');
    final assets = [
      const TradeAssetTransfer.futurePick(
        draftYear: 2,
        round: 1,
        originalOwner: ghost,
        from: ghost,
        to: TeamId('team-1'),
      ),
      const TradeAssetTransfer.futurePick(
        draftYear: 2,
        round: 2,
        originalOwner: TeamId('team-1'),
        from: TeamId('team-1'),
        to: ghost,
      ),
    ]..sort(TradeRecord.compareAssets);
    final offer = IncomingTradeOffer.pending(
      careerId: career.id,
      proposingTeamId: ghost,
      recipientTeamId: career.userFranchiseId,
      seasonYear: career.currentYear,
      createdCompletedRound: 10,
      assets: assets,
      historicalAssets: [
        for (final asset in assets)
          IncomingTradeAssetSnapshot(
            assetKey: asset.canonicalKey,
            displayName: asset.canonicalKey,
            details: 'Snapshot',
          ),
      ],
    );
    expect(
      () => career.copyWith(
        incomingTradeOffers: [offer],
        incomingTradeOfferCheckpoints: [_processed(career.currentYear, 10)],
      ),
      throwsFormatException,
    );
  });

  test(
    'migration, duplicate IDs, checkpoint uniqueness and pending cap validate',
    () {
      final offer = _offer(career, sourceReceipt.assets);
      final marker = _processed(career.currentYear, 10);
      expect(
        () => career.copyWith(
          incomingTradeOffers: [offer, offer],
          incomingTradeOfferCheckpoints: [marker],
        ),
        throwsFormatException,
      );
      final alternateOffer = _offer(career, [
        ...sourceReceipt.assets,
        TradeAssetTransfer.futurePick(
          draftYear: career.currentYear + 1,
          round: 1,
          originalOwner: offer.proposingTeamId,
          from: offer.proposingTeamId,
          to: career.userFranchiseId,
        ),
      ]);
      expect(
        () => career.copyWith(
          incomingTradeOffers: [offer, alternateOffer],
          incomingTradeOfferCheckpoints: [marker],
        ),
        throwsFormatException,
      );
      expect(
        () => career.copyWith(incomingTradeOfferCheckpoints: [marker, marker]),
        throwsFormatException,
      );
      final emptyCheckpoint = career.copyWith(
        incomingTradeOfferCheckpoints: [marker],
      );
      expect(
        GmCareerCodec.decode(
          GmCareerCodec.encode(emptyCheckpoint),
        ).incomingTradeOffers,
        isEmpty,
      );
      final sixRounds = [10, 20, 30, 40, 50, 55];
      final sixOffers = [
        for (final round in sixRounds)
          _offer(career, sourceReceipt.assets, round: round),
      ];
      expect(
        () => career.copyWith(
          incomingTradeOffers: sixOffers,
          incomingTradeOfferCheckpoints: [
            for (final round in sixRounds)
              _processed(career.currentYear, round),
          ],
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'accepted AI-origin receipt links offer and counts only its proposer',
    () {
      final (traded, _) = _aiToHumanTrade(career);
      final receipt = traded.tradeHistory.last;
      final offer = _offer(career, receipt.assets);
      final raw =
          jsonDecode(GmCareerCodec.encode(traded)) as Map<String, dynamic>;
      final receiptJson =
          (raw['tradeHistory'] as List).last as Map<String, dynamic>;
      receiptJson
        ..['origin'] = TradeRecordOrigin.aiOfferedHumanAccepted.name
        ..['initiatingTeamId'] = offer.proposingTeamId.value
        ..['incomingOfferId'] = offer.id
        ..['incomingOfferMarketContext'] = offer.originatingMarket.toJson()
        ..['authorizingHumanTeamId'] = career.userFranchiseId.value;
      raw['incomingTradeOffers'] = [
        offer
            .resolve(
              status: IncomingTradeOfferStatus.accepted,
              seasonYear: career.currentYear,
              completedRound: 10,
              transactionReceiptId: receipt.id,
            )
            .toJson(),
      ];
      raw['incomingTradeOfferCheckpoints'] = [
        _processed(career.currentYear, 10).toJson(),
      ];
      final decoded = GmCareerCodec.decode(jsonEncode(raw));
      final acceptedReceipt = decoded.tradeHistory.last;
      expect(acceptedReceipt.origin, TradeRecordOrigin.aiOfferedHumanAccepted);
      expect(acceptedReceipt.incomingOfferId, offer.id);
      expect(
        acceptedReceipt.aiParticipationCountsFor(offer.proposingTeamId),
        isTrue,
      );
      expect(
        acceptedReceipt.aiParticipationCountsFor(career.userFranchiseId),
        isFalse,
      );
      expect(
        acceptedReceipt.aiParticipationCountsForMarket(
          offer.proposingTeamId,
          offer.originatingMarket,
        ),
        isTrue,
      );
      expect(acceptedReceipt.marketContext, isNull);
    },
  );

  test(
    'resolved offer retention never alters permanent transaction records',
    () {
      final (traded, _) = _aiToHumanTrade(career);
      final offer = _offer(career, traded.tradeHistory.single.assets).resolve(
        status: IncomingTradeOfferStatus.declined,
        seasonYear: 1,
        completedRound: 11,
        reason: IncomingTradeOfferResolutionReason.humanDeclined,
      );
      expect(
        IncomingTradeOffer.retainCurrentAndPreviousSeason(
          offers: [offer],
          currentSeason: 3,
        ),
        isEmpty,
      );
      final resolvedInPreviousSeason = _offer(career, sourceReceipt.assets)
          .resolve(
            status: IncomingTradeOfferStatus.declined,
            seasonYear: 2,
            completedRound: 1,
            reason: IncomingTradeOfferResolutionReason.humanDeclined,
          );
      expect(
        IncomingTradeOffer.retainCurrentAndPreviousSeason(
          offers: [resolvedInPreviousSeason],
          currentSeason: 3,
        ),
        [resolvedInPreviousSeason],
      );
      expect(
        GmCareerCodec.decode(
          GmCareerCodec.encode(traded),
        ).tradeHistory.single.toJson(),
        traded.tradeHistory.single.toJson(),
      );
    },
  );
}
