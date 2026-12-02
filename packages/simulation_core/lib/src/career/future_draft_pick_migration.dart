import 'dart:convert';

import '../models/future_draft_pick_inventory.dart';
import 'gm_career.dart';
import 'gm_career_codec.dart';
import 'trade_record.dart';

/// Deterministic v30 -> v31 migration and staged schema v31 validation helpers.
///
/// Production [GmCareerCodec.currentSchemaVersion] remains v30 until T02 wires
/// draft-completion replenishment and rollover materialization; this module
/// provides the complete deterministic migration and strict v31 validation
/// foundation without consuming simulation PRNG or altering historical data.
abstract final class FutureDraftPickMigration {
  static const int stagedSchemaVersion = 31;

  /// Builds the deterministic initial future-pick inventory for [career].
  ///
  /// Pre-draft and partially completed drafts receive `[Y+1, Y+2, Y+3]`
  /// (180 picks); completed drafts and later phases receive `[Y+1, Y+2, Y+3, Y+4]`
  /// (240 picks). All generated picks initially belong to their original owners.
  static FutureDraftPickInventory inventoryForCareer(GmCareer career) =>
      FutureDraftPickInventory.initialFor(
        currentYear: career.currentYear,
        isDraftCompleted: career.draftExecutionState.isCompleted,
        teamIds: career.league.teams.map((t) => t.id),
      );

  /// Encodes [career] as a canonical staged schema v31 JSON string.
  static String encodeAsSchemaV31(
    GmCareer career, {
    FutureDraftPickInventory? futureDraftPicks,
  }) {
    final resolved =
        futureDraftPicks ??
        career.futureDraftPicks ??
        inventoryForCareer(career);
    FutureDraftPickInventory(
      picks: resolved.picks,
      currentYear: career.currentYear,
      isDraftCompleted: career.draftExecutionState.isCompleted,
      validTeamIds: career.league.teams.map((t) => t.id),
      requireCanonicalOrder: true,
    );
    final baseCareer = career.futureDraftPicks == null
        ? career
        : career.copyWith(futureDraftPicks: null);
    final base =
        jsonDecode(GmCareerCodec.encode(baseCareer)) as Map<String, dynamic>;
    base['schemaVersion'] = stagedSchemaVersion;
    base['futureDraftPicks'] = resolved.toJsonList();
    return jsonEncode(base);
  }

  /// Decodes a v31 payload strictly or deterministically migrates `v1..v30` to v31.
  static ({
    GmCareer career,
    FutureDraftPickInventory futureDraftPicks,
    int sourceSchemaVersion,
  })
  decodeV31OrMigrate(String jsonString) {
    final dynamic raw;
    try {
      raw = jsonDecode(jsonString);
    } catch (e) {
      throw FormatException('Failed to parse career JSON: $e');
    }
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid career JSON format: expected Map');
    }
    final schemaVersion = raw['schemaVersion'];
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > stagedSchemaVersion) {
      throw FormatException(
        'Unsupported career schema version: $schemaVersion '
        '(supported: 1..$stagedSchemaVersion)',
      );
    }

    if (schemaVersion <= 30) {
      final migrated = GmCareerCodec.decode(jsonString);
      final inventory = inventoryForCareer(migrated);
      return (
        career: migrated,
        futureDraftPicks: inventory,
        sourceSchemaVersion: schemaVersion,
      );
    }

    final rawPicks = raw['futureDraftPicks'];
    if (rawPicks is! List<dynamic>) {
      throw const FormatException(
        'Missing or malformed futureDraftPicks in career JSON v31',
      );
    }
    final rawTrades = raw['tradeHistory'];
    if (rawTrades is! List<dynamic>) {
      throw const FormatException('Missing tradeHistory in career JSON v31');
    }
    final v31Trades = [
      for (final entry in rawTrades)
        if (entry is Map<String, dynamic>)
          TradeRecord.fromJson(entry, schemaVersion: stagedSchemaVersion)
        else
          throw const FormatException('Malformed trade receipt'),
    ];
    if (v31Trades.any(
      (r) => r.assets.any((a) => a.kind == TradeAssetKind.futurePick),
    )) {
      throw const FormatException(
        'Future-pick trade receipts are not yet supported on staged T01 careers',
      );
    }
    final v30Base = Map<String, dynamic>.of(raw)
      ..['schemaVersion'] = GmCareerCodec.currentSchemaVersion
      ..remove('futureDraftPicks');
    final baseCareer = GmCareerCodec.decode(jsonEncode(v30Base));
    final inventory = FutureDraftPickInventory.fromJsonList(
      rawPicks,
      currentYear: baseCareer.currentYear,
      isDraftCompleted: baseCareer.draftExecutionState.isCompleted,
      validTeamIds: baseCareer.league.teams.map((t) => t.id),
    );
    final hydrated = GmCareer(
      id: baseCareer.id,
      schemaVersion: GmCareer.currentSchemaVersion,
      generationSeed: baseCareer.generationSeed,
      userFranchiseId: baseCareer.userFranchiseId,
      originalSituation: baseCareer.originalSituation,
      currentYear: baseCareer.currentYear,
      phase: baseCareer.phase,
      league: baseCareer.league,
      careerProfiles: baseCareer.careerProfiles,
      userOpeningDraftPick: baseCareer.userOpeningDraftPick,
      draftOrder: baseCareer.draftOrder,
      draftClass: baseCareer.draftClass,
      draftExecutionState: baseCareer.draftExecutionState,
      rookieSigningLedger: baseCareer.rookieSigningLedger,
      aiRookieSigning: baseCareer.aiRookieSigning,
      freeAgentPool: baseCareer.freeAgentPool,
      freeAgentOffers: baseCareer.freeAgentOffers,
      freeAgentMarket: baseCareer.freeAgentMarket,
      offseasonClearance: baseCareer.offseasonClearance,
      hardshipSettlement: baseCareer.hardshipSettlement,
      emergencySettlement: baseCareer.emergencySettlement,
      finances: baseCareer.finances,
      regularSeasonState: baseCareer.regularSeasonState,
      playInState: baseCareer.playInState,
      playoffState: baseCareer.playoffState,
      seasonHistory: baseCareer.seasonHistory,
      retiredPlayers: baseCareer.retiredPlayers,
      seasonSettlements: baseCareer.seasonSettlements,
      careerDraftRights: baseCareer.careerDraftRights,
      carriedUnsignedProspects: baseCareer.carriedUnsignedProspects,
      marketHistory: baseCareer.marketHistory,
      tradeHistory: [for (final record in baseCareer.tradeHistory) record],
      futureDraftPicks: inventory,
      userRotation: baseCareer.userRotation,
      staff: baseCareer.staff,
    );
    return (
      career: hydrated,
      futureDraftPicks: inventory,
      sourceSchemaVersion: schemaVersion,
    );
  }
}
