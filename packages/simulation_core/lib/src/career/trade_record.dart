import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/contract_financials.dart';
import '../models/ids.dart';
import '../models/player_contract.dart';
import 'career_phase.dart';
import 'autonomous_trade_market.dart';

enum TradeAssetKind { player, pick, rights, futurePick }

enum TradeRecordOrigin {
  legacyUnknown,
  human,
  autonomous,
  aiOfferedHumanAccepted,
}

/// Canonical history for one moved asset. Current ownership remains elsewhere.
final class TradeAssetTransfer {
  const TradeAssetTransfer._({
    required this.kind,
    required this.from,
    required this.to,
    this.playerId,
    this.contractId,
    this.startYear,
    this.endYear,
    this.termsDigest,
    this.draftYear,
    this.round,
    this.overallPick,
    this.originalOwner,
  });

  const TradeAssetTransfer.player({
    required PlayerId playerId,
    required String contractId,
    required TeamId from,
    required TeamId to,
    required int startYear,
    required int endYear,
    required String termsDigest,
  }) : this._(
         kind: TradeAssetKind.player,
         playerId: playerId,
         contractId: contractId,
         from: from,
         to: to,
         startYear: startYear,
         endYear: endYear,
         termsDigest: termsDigest,
       );

  const TradeAssetTransfer.pick({
    required int draftYear,
    required int overallPick,
    required TeamId originalOwner,
    required TeamId from,
    required TeamId to,
  }) : this._(
         kind: TradeAssetKind.pick,
         draftYear: draftYear,
         overallPick: overallPick,
         originalOwner: originalOwner,
         from: from,
         to: to,
       );

  const TradeAssetTransfer.rights({
    required PlayerId prospectId,
    required int draftYear,
    required int overallPick,
    required TeamId originalOwner,
    required TeamId from,
    required TeamId to,
  }) : this._(
         kind: TradeAssetKind.rights,
         playerId: prospectId,
         draftYear: draftYear,
         overallPick: overallPick,
         originalOwner: originalOwner,
         from: from,
         to: to,
       );

  const TradeAssetTransfer.futurePick({
    required int draftYear,
    required int round,
    required TeamId originalOwner,
    required TeamId from,
    required TeamId to,
  }) : this._(
         kind: TradeAssetKind.futurePick,
         draftYear: draftYear,
         round: round,
         originalOwner: originalOwner,
         from: from,
         to: to,
       );

  final TradeAssetKind kind;
  final TeamId from;
  final TeamId to;
  final PlayerId? playerId;
  final String? contractId;
  final int? startYear;
  final int? endYear;
  final String? termsDigest;
  final int? draftYear;
  final int? round;
  final int? overallPick;
  final TeamId? originalOwner;

  String get canonicalKey => switch (kind) {
    TradeAssetKind.player => 'player:${playerId!.value}',
    TradeAssetKind.pick => 'pick:$draftYear:$overallPick',
    TradeAssetKind.rights => 'rights:$draftYear:${playerId!.value}',
    TradeAssetKind.futurePick =>
      'futurePick:$draftYear:r$round:${originalOwner!.value}',
  };

  /// Logical pick identity shared across future-pick and materialized-pick lifecycles.
  String? get logicalPickId => switch (kind) {
    TradeAssetKind.futurePick =>
      'logicalPick:$draftYear:r$round:${originalOwner!.value}',
    TradeAssetKind.pick =>
      'logicalPick:$draftYear:r${overallPick! <= 30 ? 1 : 2}:${originalOwner!.value}',
    _ => null,
  };

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'from': from.value,
    'to': to.value,
    if (kind == TradeAssetKind.player) ...{
      'playerId': playerId!.value,
      'contractId': contractId,
      'startYear': startYear,
      'endYear': endYear,
      'termsDigest': termsDigest,
    },
    if (kind == TradeAssetKind.pick || kind == TradeAssetKind.rights) ...{
      if (kind == TradeAssetKind.rights) 'playerId': playerId!.value,
      'draftYear': draftYear,
      'overallPick': overallPick,
      'originalOwner': originalOwner!.value,
    },
    if (kind == TradeAssetKind.futurePick) ...{
      'draftYear': draftYear,
      'round': round,
      'originalOwner': originalOwner!.value,
    },
  };

  factory TradeAssetTransfer.fromJson(Map<String, dynamic> json) {
    final kind = TradeAssetKind.values.firstWhere(
      (e) => e.name == json['kind'],
      orElse: () => throw const FormatException('Unknown trade asset kind'),
    );
    final from = TeamId(_requiredString(json, 'from'));
    final to = TeamId(_requiredString(json, 'to'));
    switch (kind) {
      case TradeAssetKind.player:
        return TradeAssetTransfer.player(
          playerId: PlayerId(_requiredString(json, 'playerId')),
          contractId: _requiredString(json, 'contractId'),
          from: from,
          to: to,
          startYear: _requiredInt(json, 'startYear'),
          endYear: _requiredInt(json, 'endYear'),
          termsDigest: _requiredString(json, 'termsDigest'),
        );
      case TradeAssetKind.pick:
        return TradeAssetTransfer.pick(
          draftYear: _requiredInt(json, 'draftYear'),
          overallPick: _requiredInt(json, 'overallPick'),
          originalOwner: TeamId(_requiredString(json, 'originalOwner')),
          from: from,
          to: to,
        );
      case TradeAssetKind.rights:
        return TradeAssetTransfer.rights(
          prospectId: PlayerId(_requiredString(json, 'playerId')),
          draftYear: _requiredInt(json, 'draftYear'),
          overallPick: _requiredInt(json, 'overallPick'),
          originalOwner: TeamId(_requiredString(json, 'originalOwner')),
          from: from,
          to: to,
        );
      case TradeAssetKind.futurePick:
        if (json.containsKey('overallPick') ||
            json.containsKey('pickInRound') ||
            json.containsKey('playerId') ||
            json.containsKey('contractId')) {
          throw const FormatException(
            'Future-pick trade asset cannot contain slot or player fields',
          );
        }
        final draftYear = _requiredInt(json, 'draftYear');
        final round = _requiredInt(json, 'round');
        if (draftYear < 1 || (round != 1 && round != 2)) {
          throw const FormatException('Invalid future-pick trade asset');
        }
        return TradeAssetTransfer.futurePick(
          draftYear: draftYear,
          round: round,
          originalOwner: TeamId(_requiredString(json, 'originalOwner')),
          from: from,
          to: to,
        );
    }
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Malformed trade asset field $key');
    }
    return value;
  }

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! int) {
      throw FormatException('Malformed trade asset field $key');
    }
    return value;
  }
}

typedef PlayerTradeTransfer = ({
  PlayerId playerId,
  String contractId,
  TeamId from,
  TeamId to,
  int startYear,
  int endYear,
  String termsDigest,
});

typedef TradePayrollImpact = ({int capPayrollDelta, int cashPayrollDelta});

final class TradeRecord {
  TradeRecord({
    required this.seasonYear,
    required this.sequence,
    this.phase = CareerPhase.openingOffseason,
    this.completedRounds,
    required this.firstTeam,
    required this.secondTeam,
    Iterable<PlayerTradeTransfer> transfers = const [],
    Iterable<TradeAssetTransfer>? assets,
    required this.firstTeamImpact,
    this.origin = TradeRecordOrigin.legacyUnknown,
    this.initiatingTeamId,
    this.marketContext,
    this.incomingOfferId,
    this.incomingOfferMarketContext,
    this.authorizingHumanTeamId,
  }) : assets = List.unmodifiable(
         (assets ??
                 transfers.map(
                   (t) => TradeAssetTransfer.player(
                     playerId: t.playerId,
                     contractId: t.contractId,
                     from: t.from,
                     to: t.to,
                     startYear: t.startYear,
                     endYear: t.endYear,
                     termsDigest: t.termsDigest,
                   ),
                 ))
             .toList()
           ..sort(compareAssets),
       ) {
    validate();
  }

  static const int lastRegularSeasonTradeRound = 55;
  static const int maxAiInitiatedTransactionsPerFranchisePerSeason = 2;
  final int seasonYear;
  final int sequence;
  final CareerPhase phase;
  final int? completedRounds;
  final TeamId firstTeam;
  final TeamId secondTeam;
  final List<TradeAssetTransfer> assets;
  final TradeRecordOrigin origin;
  final TeamId? initiatingTeamId;
  final AutonomousTradeMarketContext? marketContext;
  final String? incomingOfferId;
  final AutonomousTradeMarketContext? incomingOfferMarketContext;
  final TeamId? authorizingHumanTeamId;
  List<PlayerTradeTransfer> get transfers => [
    for (final a in assets)
      if (a.kind == TradeAssetKind.player)
        (
          playerId: a.playerId!,
          contractId: a.contractId!,
          from: a.from,
          to: a.to,
          startYear: a.startYear!,
          endYear: a.endYear!,
          termsDigest: a.termsDigest!,
        ),
  ];

  final TradePayrollImpact firstTeamImpact;
  String get id => 'trade-$seasonYear-$sequence';

  TeamId? get aiPrimaryParticipant => switch (origin) {
    TradeRecordOrigin.autonomous => firstTeam,
    TradeRecordOrigin.aiOfferedHumanAccepted => initiatingTeamId,
    TradeRecordOrigin.legacyUnknown || TradeRecordOrigin.human => null,
  };

  TeamId? get aiSecondaryParticipant =>
      origin == TradeRecordOrigin.autonomous ? secondTeam : null;

  bool aiParticipationCountsFor(TeamId teamId) =>
      aiPrimaryParticipant == teamId || aiSecondaryParticipant == teamId;

  bool aiParticipationCountsForMarket(
    TeamId teamId,
    AutonomousTradeMarketContext context,
  ) =>
      aiParticipationCountsFor(teamId) &&
      (origin == TradeRecordOrigin.autonomous
          ? marketContext == context
          : incomingOfferMarketContext == context);

  static int compareAssets(TradeAssetTransfer a, TradeAssetTransfer b) {
    final byKind = a.kind.index.compareTo(b.kind.index);
    return byKind != 0 ? byKind : a.canonicalKey.compareTo(b.canonicalKey);
  }

  void validate() {
    final validContext =
        phase == CareerPhase.openingOffseason && completedRounds == null ||
        phase == CareerPhase.regularSeason &&
            completedRounds != null &&
            completedRounds! >= 0 &&
            completedRounds! <= lastRegularSeasonTradeRound;
    if (seasonYear < 1 ||
        sequence < 1 ||
        !validContext ||
        firstTeam == secondTeam ||
        assets.isEmpty ||
        assets.map((a) => a.canonicalKey).toSet().length != assets.length ||
        assets.any(
          (a) =>
              a.from == a.to ||
              !((a.from == firstTeam && a.to == secondTeam) ||
                  (a.from == secondTeam && a.to == firstTeam)),
        ) ||
        !assets.any((a) => a.from == firstTeam) ||
        !assets.any((a) => a.from == secondTeam)) {
      throw FormatException('Invalid trade receipt $id');
    }
    switch (origin) {
      case TradeRecordOrigin.legacyUnknown:
        if (initiatingTeamId != null ||
            marketContext != null ||
            incomingOfferId != null ||
            incomingOfferMarketContext != null ||
            authorizingHumanTeamId != null) {
          throw FormatException('Invalid legacy provenance in $id');
        }
      case TradeRecordOrigin.human:
        if (initiatingTeamId == null ||
            marketContext != null ||
            incomingOfferId != null ||
            incomingOfferMarketContext != null ||
            authorizingHumanTeamId != null ||
            (initiatingTeamId != firstTeam && initiatingTeamId != secondTeam)) {
          throw FormatException('Invalid human provenance in $id');
        }
      case TradeRecordOrigin.autonomous:
        if (initiatingTeamId == null ||
            marketContext == null ||
            incomingOfferId != null ||
            incomingOfferMarketContext != null ||
            authorizingHumanTeamId != null ||
            (initiatingTeamId != firstTeam && initiatingTeamId != secondTeam) ||
            marketContext!.seasonYear != seasonYear ||
            phase != CareerPhase.regularSeason ||
            completedRounds != marketContext!.completedRound) {
          throw FormatException('Invalid autonomous provenance in $id');
        }
        marketContext!.validate();
      case TradeRecordOrigin.aiOfferedHumanAccepted:
        if (initiatingTeamId != firstTeam ||
            authorizingHumanTeamId != secondTeam ||
            incomingOfferId == null ||
            !RegExp(r'^incoming-[0-9a-f]{64}$').hasMatch(incomingOfferId!) ||
            incomingOfferMarketContext == null ||
            marketContext != null ||
            phase != CareerPhase.regularSeason ||
            completedRounds == null ||
            seasonYear != incomingOfferMarketContext!.seasonYear ||
            completedRounds! < incomingOfferMarketContext!.completedRound) {
          throw FormatException('Invalid incoming-offer provenance in $id');
        }
        incomingOfferMarketContext!.validate();
    }
    final sorted = assets.toList()..sort(compareAssets);
    for (var i = 0; i < assets.length; i++) {
      if (compareAssets(assets[i], sorted[i]) != 0) {
        throw FormatException('Noncanonical trade assets in $id');
      }
    }
    final playerIds = <PlayerId>{};
    final contractIds = <String>{};
    for (final a in assets) {
      if (a.kind == TradeAssetKind.player) {
        if (a.playerId == null ||
            a.contractId == null ||
            a.startYear == null ||
            a.endYear == null ||
            a.termsDigest == null ||
            a.startYear! < 1 ||
            a.startYear! > seasonYear ||
            a.endYear! < seasonYear ||
            a.endYear! - a.startYear! >= PlayerContract.maxDurationYears ||
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(a.termsDigest!)) {
          throw FormatException('Invalid player asset in $id');
        }
        if (!playerIds.add(a.playerId!) || !contractIds.add(a.contractId!)) {
          throw FormatException(
            'Duplicate player or contract in trade receipt $id',
          );
        }
      } else if (a.kind == TradeAssetKind.futurePick) {
        if (a.draftYear == null ||
            a.draftYear! <= seasonYear ||
            a.draftYear! > seasonYear + 4 ||
            (a.round != 1 && a.round != 2) ||
            a.originalOwner == null ||
            a.overallPick != null ||
            a.playerId != null) {
          throw FormatException('Invalid future-pick asset in $id');
        }
      } else if (a.draftYear == null ||
          a.draftYear! > seasonYear ||
          (a.kind == TradeAssetKind.pick &&
              (a.draftYear != seasonYear ||
                  phase == CareerPhase.regularSeason)) ||
          a.overallPick == null ||
          a.overallPick! < 1 ||
          a.overallPick! > 60 ||
          a.originalOwner == null) {
        throw FormatException('Invalid draft asset in $id');
      } else if (a.kind == TradeAssetKind.rights &&
          !playerIds.add(a.playerId!)) {
        throw FormatException('Duplicate player identity in trade receipt $id');
      }
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'seasonYear': seasonYear,
    'sequence': sequence,
    'phase': phase.jsonValue,
    'completedRounds': completedRounds,
    'firstTeam': firstTeam.value,
    'secondTeam': secondTeam.value,
    'firstTeamImpact': {
      'capPayrollDelta': firstTeamImpact.capPayrollDelta,
      'cashPayrollDelta': firstTeamImpact.cashPayrollDelta,
    },
    'assets': [for (final asset in assets) asset.toJson()],
    'origin': origin.name,
    'initiatingTeamId': initiatingTeamId?.value,
    'marketContext': marketContext?.toJson(),
    if (incomingOfferId != null) 'incomingOfferId': incomingOfferId,
    if (incomingOfferMarketContext != null)
      'incomingOfferMarketContext': incomingOfferMarketContext!.toJson(),
    if (authorizingHumanTeamId != null)
      'authorizingHumanTeamId': authorizingHumanTeamId!.value,
  };

  factory TradeRecord.fromJson(
    Map<String, dynamic> json, {
    int schemaVersion = 33,
  }) {
    final year = json['seasonYear'];
    final sequence = json['sequence'];
    final impact = json['firstTeamImpact'];
    final rawAssets = json['assets'];
    final CareerPhase phase;
    final int? completedRounds;
    if (schemaVersion >= 30) {
      final rawPhase = json['phase'];
      final rawRounds = json['completedRounds'];
      if (rawPhase is! String ||
          !json.containsKey('completedRounds') ||
          (rawRounds != null && rawRounds is! int)) {
        throw const FormatException('Malformed trade receipt context');
      }
      phase = CareerPhase.fromJson(rawPhase);
      completedRounds = rawRounds as int?;
    } else {
      if (json.containsKey('phase') || json.containsKey('completedRounds')) {
        throw const FormatException('Invalid legacy trade receipt context');
      }
      phase = CareerPhase.openingOffseason;
      completedRounds = null;
    }
    final TradeRecordOrigin origin;
    final TeamId? initiatingTeamId;
    final AutonomousTradeMarketContext? marketContext;
    String? incomingOfferId;
    AutonomousTradeMarketContext? incomingOfferMarketContext;
    TeamId? authorizingHumanTeamId;
    if (schemaVersion >= 32) {
      final rawOrigin = json['origin'];
      final rawInitiator = json['initiatingTeamId'];
      final rawMarket = json['marketContext'];
      if (!json.containsKey('origin') ||
          !json.containsKey('initiatingTeamId') ||
          !json.containsKey('marketContext') ||
          rawOrigin is! String ||
          rawInitiator != null && rawInitiator is! String ||
          rawMarket != null && rawMarket is! Map<String, dynamic>) {
        throw const FormatException('Malformed trade receipt provenance');
      }
      final parsedOrigin = TradeRecordOrigin.values
          .where((value) => value.name == rawOrigin)
          .firstOrNull;
      if (parsedOrigin == null) {
        throw const FormatException('Unknown trade receipt origin');
      }
      if (schemaVersion < 33 &&
          parsedOrigin == TradeRecordOrigin.aiOfferedHumanAccepted) {
        throw const FormatException(
          'AI offer receipt provenance requires career schema v33',
        );
      }
      origin = parsedOrigin;
      initiatingTeamId = rawInitiator == null
          ? null
          : TeamId(rawInitiator as String);
      marketContext = rawMarket == null
          ? null
          : AutonomousTradeMarketContext.fromJson(
              rawMarket as Map<String, dynamic>,
            );
      const incomingKeys = [
        'incomingOfferId',
        'incomingOfferMarketContext',
        'authorizingHumanTeamId',
      ];
      if (schemaVersion >= 33 &&
          origin == TradeRecordOrigin.aiOfferedHumanAccepted) {
        final rawIncomingId = json['incomingOfferId'];
        final rawIncomingMarket = json['incomingOfferMarketContext'];
        final rawAuthorizer = json['authorizingHumanTeamId'];
        if (rawIncomingId is! String ||
            rawIncomingMarket is! Map<String, dynamic> ||
            rawAuthorizer is! String) {
          throw const FormatException(
            'Malformed incoming-offer receipt provenance',
          );
        }
        incomingOfferId = rawIncomingId;
        incomingOfferMarketContext = AutonomousTradeMarketContext.fromJson(
          rawIncomingMarket,
        );
        authorizingHumanTeamId = TeamId(rawAuthorizer);
      } else if (incomingKeys.any(json.containsKey)) {
        throw const FormatException(
          'Unexpected incoming-offer receipt provenance',
        );
      }
    } else {
      if (json.containsKey('origin') ||
          json.containsKey('initiatingTeamId') ||
          json.containsKey('marketContext') ||
          json.containsKey('incomingOfferId') ||
          json.containsKey('incomingOfferMarketContext') ||
          json.containsKey('authorizingHumanTeamId')) {
        throw const FormatException(
          'Trade provenance is not supported before career schema v32',
        );
      }
      origin = TradeRecordOrigin.legacyUnknown;
      initiatingTeamId = null;
      marketContext = null;
    }
    if (year is! int ||
        sequence is! int ||
        impact is! Map<String, dynamic> ||
        impact['capPayrollDelta'] is! int ||
        impact['cashPayrollDelta'] is! int ||
        rawAssets is! List) {
      throw const FormatException('Malformed trade receipt');
    }
    final assets = [
      for (final raw in rawAssets)
        if (raw is Map<String, dynamic>)
          TradeAssetTransfer.fromJson(raw)
        else
          throw const FormatException('Malformed trade asset'),
    ];
    if (schemaVersion < 31 &&
        assets.any((a) => a.kind == TradeAssetKind.futurePick)) {
      throw const FormatException(
        'Future-pick trade assets require career schema v31',
      );
    }
    final sorted = assets.toList()..sort(TradeRecord.compareAssets);
    for (var i = 0; i < assets.length; i++) {
      if (TradeRecord.compareAssets(assets[i], sorted[i]) != 0) {
        throw const FormatException('Trade assets are not canonical');
      }
    }
    final result = TradeRecord(
      seasonYear: year,
      sequence: sequence,
      phase: phase,
      completedRounds: completedRounds,
      firstTeam: TeamId(_requiredString(json, 'firstTeam')),
      secondTeam: TeamId(_requiredString(json, 'secondTeam')),
      assets: assets,
      firstTeamImpact: (
        capPayrollDelta: impact['capPayrollDelta'] as int,
        cashPayrollDelta: impact['cashPayrollDelta'] as int,
      ),
      origin: origin,
      initiatingTeamId: initiatingTeamId,
      marketContext: marketContext,
      incomingOfferId: incomingOfferId,
      incomingOfferMarketContext: incomingOfferMarketContext,
      authorizingHumanTeamId: authorizingHumanTeamId,
    );
    return result;
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Malformed trade receipt field $key');
    }
    return value;
  }

  static String termsDigest(
    PlayerContract contract,
    ContractFinancials schedule,
  ) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            contract.id,
            contract.playerId.value,
            contract.category.jsonValue,
            contract.startYear,
            contract.durationYears,
            contract.source.jsonValue,
            contract.rookieContractId,
            schedule.signedYear,
            schedule.guaranteedYears,
            schedule.annualSalaries,
          ]),
        ),
      )
      .toString();
}
