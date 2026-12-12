import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/ids.dart';
import 'autonomous_trade_market.dart';
import 'career_phase.dart';
import 'trade_record.dart';

/// Lifecycle state for an AI proposal addressed to the human franchise.
enum IncomingTradeOfferStatus {
  pending,
  accepted,
  declined,
  expired,
  invalidated,
  superseded,
}

enum IncomingTradeOfferResolutionReason {
  humanDeclined,
  ageBoundaryReached,
  tradeWindowClosed,
  assetUnavailable,
  structurallyInvalid,
  proposerNoLongerAccepts,
  transactionLimitReached,
  counterofferExecuted,
}

enum IncomingTradeOfferCheckpointDisposition { processed, skippedByMigration }

/// Immutable presentation data retained after an asset changes ownership.
final class IncomingTradeAssetSnapshot {
  const IncomingTradeAssetSnapshot({
    required this.assetKey,
    required this.displayName,
    required this.details,
  });

  final String assetKey;
  final String displayName;
  final String details;

  void validate() {
    if (assetKey.trim().isEmpty ||
        displayName.trim().isEmpty ||
        details.trim().isEmpty) {
      throw const FormatException('Malformed incoming offer asset snapshot');
    }
  }

  Map<String, Object?> toJson() => {
    'assetKey': assetKey,
    'displayName': displayName,
    'details': details,
  };

  factory IncomingTradeAssetSnapshot.fromJson(Map<String, dynamic> json) {
    final assetKey = json['assetKey'];
    final displayName = json['displayName'];
    final details = json['details'];
    if (assetKey is! String || displayName is! String || details is! String) {
      throw const FormatException('Malformed incoming offer asset snapshot');
    }
    return IncomingTradeAssetSnapshot(
      assetKey: assetKey,
      displayName: displayName,
      details: details,
    );
  }
}

/// Persisted AI offer identity and lifecycle; it carries no execution authority.
final class IncomingTradeOffer {
  IncomingTradeOffer({
    required this.id,
    required this.careerId,
    required this.proposalDigest,
    required this.firstTeam,
    required this.secondTeam,
    required this.proposingTeamId,
    required this.recipientTeamId,
    required this.seasonYear,
    required this.createdCompletedRound,
    required this.originatingMarket,
    required this.expiresAfterCompletedRound,
    required Iterable<TradeAssetTransfer> assets,
    required Iterable<IncomingTradeAssetSnapshot> historicalAssets,
    required this.status,
    this.resolvedSeasonYear,
    this.resolvedCompletedRound,
    this.resolutionReason,
    this.transactionReceiptId,
  }) : assets = List.unmodifiable(assets),
       historicalAssets = List.unmodifiable(historicalAssets) {
    validate();
  }

  static const int maximumPendingOffers = 5;
  static const int maximumNewOffersPerCheckpoint = 3;
  static const int maximumOffersPerProposerPerCheckpoint = 1;

  final String id;
  final String careerId;
  final String proposalDigest;
  final TeamId firstTeam;
  final TeamId secondTeam;
  final TeamId proposingTeamId;
  final TeamId recipientTeamId;
  final int seasonYear;
  final int createdCompletedRound;
  final AutonomousTradeMarketContext originatingMarket;
  final int expiresAfterCompletedRound;
  final List<TradeAssetTransfer> assets;
  final List<IncomingTradeAssetSnapshot> historicalAssets;
  final IncomingTradeOfferStatus status;
  final int? resolvedSeasonYear;
  final int? resolvedCompletedRound;
  final IncomingTradeOfferResolutionReason? resolutionReason;
  final String? transactionReceiptId;

  bool get isPending => status == IncomingTradeOfferStatus.pending;

  bool get isResolved => !isPending;

  factory IncomingTradeOffer.pending({
    required String careerId,
    required TeamId proposingTeamId,
    required TeamId recipientTeamId,
    required int seasonYear,
    required int createdCompletedRound,
    required Iterable<TradeAssetTransfer> assets,
    required Iterable<IncomingTradeAssetSnapshot> historicalAssets,
  }) {
    final canonicalAssets = assets.toList()..sort(TradeRecord.compareAssets);
    final market = AutonomousTradeMarketContext(
      seasonYear: seasonYear,
      completedRound: createdCompletedRound,
    );
    final firstTeam = proposingTeamId;
    final secondTeam = recipientTeamId;
    final digest = proposalDigestFor(
      careerId: careerId,
      seasonYear: seasonYear,
      firstTeam: firstTeam,
      secondTeam: secondTeam,
      assets: canonicalAssets,
    );
    return IncomingTradeOffer(
      id: idFor(careerId, market, proposingTeamId, digest),
      careerId: careerId,
      proposalDigest: digest,
      firstTeam: firstTeam,
      secondTeam: secondTeam,
      proposingTeamId: proposingTeamId,
      recipientTeamId: recipientTeamId,
      seasonYear: seasonYear,
      createdCompletedRound: createdCompletedRound,
      originatingMarket: market,
      expiresAfterCompletedRound: createdCompletedRound + 5,
      assets: canonicalAssets,
      historicalAssets: historicalAssets,
      status: IncomingTradeOfferStatus.pending,
    );
  }

  static String proposalDigestFor({
    required String careerId,
    required int seasonYear,
    required TeamId firstTeam,
    required TeamId secondTeam,
    required Iterable<TradeAssetTransfer> assets,
  }) {
    final canonicalAssets = assets.toList()..sort(TradeRecord.compareAssets);
    return sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'careerId': careerId,
              'seasonYear': seasonYear,
              'firstTeam': firstTeam.value,
              'secondTeam': secondTeam.value,
              'assets': [for (final asset in canonicalAssets) asset.toJson()],
            }),
          ),
        )
        .toString();
  }

  static String idFor(
    String careerId,
    AutonomousTradeMarketContext market,
    TeamId proposingTeamId,
    String proposalDigest,
  ) =>
      'incoming-${sha256.convert(utf8.encode(jsonEncode([careerId, market.key, proposingTeamId.value, proposalDigest])))}';

  IncomingTradeOffer resolve({
    required IncomingTradeOfferStatus status,
    required int seasonYear,
    required int completedRound,
    IncomingTradeOfferResolutionReason? reason,
    String? transactionReceiptId,
  }) {
    if (!isPending) {
      throw const FormatException('Incoming trade offer is already resolved');
    }
    return IncomingTradeOffer(
      id: id,
      careerId: careerId,
      proposalDigest: proposalDigest,
      firstTeam: firstTeam,
      secondTeam: secondTeam,
      proposingTeamId: proposingTeamId,
      recipientTeamId: recipientTeamId,
      seasonYear: this.seasonYear,
      createdCompletedRound: createdCompletedRound,
      originatingMarket: originatingMarket,
      expiresAfterCompletedRound: expiresAfterCompletedRound,
      assets: assets,
      historicalAssets: historicalAssets,
      status: status,
      resolvedSeasonYear: seasonYear,
      resolvedCompletedRound: completedRound,
      resolutionReason: reason,
      transactionReceiptId: transactionReceiptId,
    );
  }

  void validate() {
    originatingMarket.validate();
    if (careerId.trim().isEmpty ||
        seasonYear < 1 ||
        originatingMarket.seasonYear != seasonYear ||
        originatingMarket.completedRound != createdCompletedRound ||
        createdCompletedRound < 1 ||
        expiresAfterCompletedRound != createdCompletedRound + 5 ||
        firstTeam != proposingTeamId ||
        secondTeam != recipientTeamId ||
        proposingTeamId == recipientTeamId ||
        assets.isEmpty ||
        assets.map((asset) => asset.canonicalKey).toSet().length !=
            assets.length ||
        historicalAssets.length != assets.length ||
        proposalDigest !=
            proposalDigestFor(
              careerId: careerId,
              seasonYear: seasonYear,
              firstTeam: firstTeam,
              secondTeam: secondTeam,
              assets: assets,
            ) ||
        id !=
            idFor(
              careerId,
              originatingMarket,
              proposingTeamId,
              proposalDigest,
            )) {
      throw const FormatException('Invalid incoming trade offer identity');
    }
    final sorted = assets.toList()..sort(TradeRecord.compareAssets);
    for (var i = 0; i < assets.length; i++) {
      if (TradeRecord.compareAssets(assets[i], sorted[i]) != 0) {
        throw const FormatException('Incoming offer assets are not canonical');
      }
      final snapshot = historicalAssets[i];
      snapshot.validate();
      if (snapshot.assetKey != assets[i].canonicalKey) {
        throw const FormatException(
          'Incoming offer snapshot does not match its asset',
        );
      }
    }
    // Reuse receipt asset validation without checking current ownership.
    TradeRecord(
      seasonYear: seasonYear,
      sequence: 1,
      phase: CareerPhase.regularSeason,
      completedRounds: createdCompletedRound,
      firstTeam: firstTeam,
      secondTeam: secondTeam,
      assets: assets,
      firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
    );
    final unresolved =
        resolvedSeasonYear == null &&
        resolvedCompletedRound == null &&
        resolutionReason == null &&
        transactionReceiptId == null;
    if (isPending) {
      if (!unresolved) {
        throw const FormatException(
          'Pending incoming offer has resolution data',
        );
      }
      return;
    }
    if (resolvedSeasonYear == null ||
        resolvedCompletedRound == null ||
        resolvedSeasonYear! < seasonYear ||
        resolvedCompletedRound! < 0 ||
        (resolvedSeasonYear == seasonYear &&
            resolvedCompletedRound! < createdCompletedRound) ||
        resolvedReasonInvalid) {
      throw const FormatException('Invalid incoming offer resolution');
    }
    if ((status == IncomingTradeOfferStatus.accepted ||
            status == IncomingTradeOfferStatus.superseded) !=
        (transactionReceiptId != null && transactionReceiptId!.isNotEmpty)) {
      throw const FormatException(
        'Incoming offer receipt association does not match status',
      );
    }
  }

  bool get resolvedReasonInvalid => switch (status) {
    IncomingTradeOfferStatus.pending => true,
    IncomingTradeOfferStatus.accepted => resolutionReason != null,
    IncomingTradeOfferStatus.declined =>
      resolutionReason != IncomingTradeOfferResolutionReason.humanDeclined,
    IncomingTradeOfferStatus.expired =>
      resolutionReason !=
              IncomingTradeOfferResolutionReason.ageBoundaryReached &&
          resolutionReason !=
              IncomingTradeOfferResolutionReason.tradeWindowClosed,
    IncomingTradeOfferStatus.invalidated =>
      resolutionReason == null ||
          resolutionReason ==
              IncomingTradeOfferResolutionReason.humanDeclined ||
          resolutionReason ==
              IncomingTradeOfferResolutionReason.ageBoundaryReached ||
          resolutionReason ==
              IncomingTradeOfferResolutionReason.tradeWindowClosed ||
          resolutionReason ==
              IncomingTradeOfferResolutionReason.counterofferExecuted,
    IncomingTradeOfferStatus.superseded =>
      resolutionReason !=
          IncomingTradeOfferResolutionReason.counterofferExecuted,
  };

  bool hasSameTermsAs(IncomingTradeOffer other) =>
      jsonEncode(_immutableJson()) == jsonEncode(other._immutableJson());

  bool hasSameResolutionAs(IncomingTradeOffer other) =>
      status == other.status &&
      resolvedSeasonYear == other.resolvedSeasonYear &&
      resolvedCompletedRound == other.resolvedCompletedRound &&
      resolutionReason == other.resolutionReason &&
      transactionReceiptId == other.transactionReceiptId;

  Map<String, Object?> _immutableJson() => {
    'id': id,
    'careerId': careerId,
    'proposalDigest': proposalDigest,
    'firstTeam': firstTeam.value,
    'secondTeam': secondTeam.value,
    'proposingTeamId': proposingTeamId.value,
    'recipientTeamId': recipientTeamId.value,
    'seasonYear': seasonYear,
    'createdCompletedRound': createdCompletedRound,
    'originatingMarket': originatingMarket.toJson(),
    'expiresAfterCompletedRound': expiresAfterCompletedRound,
    'assets': [for (final asset in assets) asset.toJson()],
    'historicalAssets': [for (final asset in historicalAssets) asset.toJson()],
  };

  Map<String, Object?> toJson() => {
    ..._immutableJson(),
    'status': status.name,
    'resolvedSeasonYear': resolvedSeasonYear,
    'resolvedCompletedRound': resolvedCompletedRound,
    'resolutionReason': resolutionReason?.name,
    'transactionReceiptId': transactionReceiptId,
  };

  factory IncomingTradeOffer.fromJson(Map<String, dynamic> json) {
    final rawAssets = json['assets'];
    final rawSnapshots = json['historicalAssets'];
    final rawMarket = json['originatingMarket'];
    if (rawAssets is! List ||
        rawSnapshots is! List ||
        rawMarket is! Map<String, dynamic>) {
      throw const FormatException('Malformed incoming trade offer');
    }
    final status = IncomingTradeOfferStatus.values
        .where((value) => value.name == json['status'])
        .firstOrNull;
    if (status == null) {
      throw const FormatException('Unknown incoming offer status');
    }
    final reasonValue = json['resolutionReason'];
    final reason = reasonValue == null
        ? null
        : IncomingTradeOfferResolutionReason.values
              .where((value) => value.name == reasonValue)
              .firstOrNull;
    if (reasonValue != null && reason == null) {
      throw const FormatException('Unknown incoming offer resolution reason');
    }
    final resolvedSeasonYear = json['resolvedSeasonYear'];
    final resolvedCompletedRound = json['resolvedCompletedRound'];
    if ((resolvedSeasonYear != null && resolvedSeasonYear is! int) ||
        (resolvedCompletedRound != null && resolvedCompletedRound is! int)) {
      throw const FormatException('Malformed incoming offer resolution');
    }
    return IncomingTradeOffer(
      id: _requiredString(json, 'id'),
      careerId: _requiredString(json, 'careerId'),
      proposalDigest: _requiredString(json, 'proposalDigest'),
      firstTeam: TeamId(_requiredString(json, 'firstTeam')),
      secondTeam: TeamId(_requiredString(json, 'secondTeam')),
      proposingTeamId: TeamId(_requiredString(json, 'proposingTeamId')),
      recipientTeamId: TeamId(_requiredString(json, 'recipientTeamId')),
      seasonYear: _requiredInt(json, 'seasonYear'),
      createdCompletedRound: _requiredInt(json, 'createdCompletedRound'),
      originatingMarket: AutonomousTradeMarketContext.fromJson(rawMarket),
      expiresAfterCompletedRound: _requiredInt(
        json,
        'expiresAfterCompletedRound',
      ),
      assets: [
        for (final asset in rawAssets)
          if (asset is Map<String, dynamic>)
            TradeAssetTransfer.fromJson(asset)
          else
            throw const FormatException('Malformed incoming offer asset'),
      ],
      historicalAssets: [
        for (final snapshot in rawSnapshots)
          if (snapshot is Map<String, dynamic>)
            IncomingTradeAssetSnapshot.fromJson(snapshot)
          else
            throw const FormatException('Malformed incoming asset snapshot'),
      ],
      status: status,
      resolvedSeasonYear: resolvedSeasonYear as int?,
      resolvedCompletedRound: resolvedCompletedRound as int?,
      resolutionReason: reason,
      transactionReceiptId: json['transactionReceiptId'] as String?,
    );
  }

  static List<IncomingTradeOffer> retainCurrentAndPreviousSeason({
    required Iterable<IncomingTradeOffer> offers,
    required int currentSeason,
  }) {
    if (currentSeason < 1) {
      throw ArgumentError.value(currentSeason, 'currentSeason');
    }
    return List.unmodifiable([
      for (final offer in offers)
        if (offer.isPending ||
            (offer.resolvedSeasonYear ?? offer.seasonYear) >= currentSeason - 1)
          offer,
    ]);
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Malformed incoming offer field $key');
    }
    return value;
  }

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! int) {
      throw FormatException('Malformed incoming offer field $key');
    }
    return value;
  }
}

/// Durable incoming-offer checkpoint completion, including empty markets.
final class IncomingTradeOfferCheckpoint {
  const IncomingTradeOfferCheckpoint({
    required this.context,
    required this.disposition,
  });

  final AutonomousTradeMarketContext context;
  final IncomingTradeOfferCheckpointDisposition disposition;

  String get key => context.key;

  void validate() => context.validate();

  Map<String, Object?> toJson() => {
    'context': context.toJson(),
    'disposition': disposition.name,
  };

  factory IncomingTradeOfferCheckpoint.fromJson(Map<String, dynamic> json) {
    final rawContext = json['context'];
    final rawDisposition = json['disposition'];
    if (rawContext is! Map<String, dynamic> || rawDisposition is! String) {
      throw const FormatException('Malformed incoming offer checkpoint');
    }
    final disposition = IncomingTradeOfferCheckpointDisposition.values
        .where((value) => value.name == rawDisposition)
        .firstOrNull;
    if (disposition == null) {
      throw const FormatException('Unknown incoming offer checkpoint status');
    }
    return IncomingTradeOfferCheckpoint(
      context: AutonomousTradeMarketContext.fromJson(rawContext),
      disposition: disposition,
    );
  }

  static List<IncomingTradeOfferCheckpoint> migrationSkips({
    required int seasonYear,
    required int? completedRounds,
  }) {
    if (completedRounds == null) return const [];
    return List.unmodifiable([
      for (final round in AutonomousTradeMarketContext.approvedCheckpoints)
        if (round <= completedRounds)
          IncomingTradeOfferCheckpoint(
            context: AutonomousTradeMarketContext(
              seasonYear: seasonYear,
              completedRound: round,
            ),
            disposition:
                IncomingTradeOfferCheckpointDisposition.skippedByMigration,
          ),
    ]);
  }
}
