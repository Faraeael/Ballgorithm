import 'dart:convert';

import 'package:basketball_manager/features/career/league_transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';

import '../packages/simulation_core/test/support/career_season_fixtures.dart';

(GmCareer, PlayerTradeProposal) _legalAiToHumanTrade(GmCareer career) {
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
  throw StateError('No legal AI-to-human transaction in fixture');
}

void main() {
  test('AI-offer receipt gets dedicated history label and filter', () {
    final career = completedRegularSeasonThrough(
      scheduledSeason(clearOffseason(preFreeAgencyOffseason())),
      completedRounds: 10,
    );
    final (traded, _) = _legalAiToHumanTrade(career);
    final receipt = traded.tradeHistory.last;
    final snapshots = [
      for (final asset in receipt.assets)
        IncomingTradeAssetSnapshot(
          assetKey: asset.canonicalKey,
          displayName: asset.canonicalKey,
          details: 'Historical transaction fixture',
        ),
    ];
    final offer = IncomingTradeOffer.pending(
      careerId: career.id,
      proposingTeamId: receipt.firstTeam,
      recipientTeamId: career.userFranchiseId,
      seasonYear: career.currentYear,
      createdCompletedRound: 10,
      assets: receipt.assets,
      historicalAssets: snapshots,
    );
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
      IncomingTradeOfferCheckpoint(
        context: offer.originatingMarket,
        disposition: IncomingTradeOfferCheckpointDisposition.processed,
      ).toJson(),
    ];

    final persisted = GmCareerCodec.decode(jsonEncode(raw));
    final history = LeagueTransactionHistoryView.fromCareer(persisted);
    final entry = history.entries.single;
    expect(entry.origin, TradeRecordOrigin.aiOfferedHumanAccepted);
    expect(entry.originLabel, 'AI Offer Accepted');
    expect(entry.initiatingTeamId, offer.proposingTeamId);
    expect(
      history.filter(
        const LeagueTransactionFilter(
          origin: LeagueTransactionOriginFilter.aiOfferedHumanAccepted,
        ),
      ),
      [entry],
    );
  });
}
