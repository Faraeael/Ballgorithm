import 'dart:convert';

import '../models/future_draft_pick_inventory.dart';
import 'gm_career.dart';
import 'gm_career_codec.dart';

/// Deterministic v30 -> v31 migration helper retained alongside canonical [GmCareerCodec].
///
/// Production serialization and v1..v30 -> v31 migration are handled directly by
/// [GmCareerCodec] (`currentSchemaVersion == 31`).
abstract final class FutureDraftPickMigration {
  static const int stagedSchemaVersion = GmCareerCodec.currentSchemaVersion;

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

  /// Delegates directly to [GmCareerCodec.encode] (authoritative production v31 serializer).
  @Deprecated('Production schema v31 is active; use GmCareerCodec.encode.')
  static String encodeAsSchemaV31(
    GmCareer career, {
    FutureDraftPickInventory? futureDraftPicks,
  }) => GmCareerCodec.encode(
    futureDraftPicks == null
        ? career
        : career.copyWith(futureDraftPicks: futureDraftPicks),
  );

  /// Delegates directly to [GmCareerCodec.decode] (authoritative production v31 decoder/migrator).
  @Deprecated('Production schema v31 is active; use GmCareerCodec.decode.')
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
    final career = GmCareerCodec.decode(jsonString);
    return (
      career: career,
      futureDraftPicks: career.futureDraftPicks,
      sourceSchemaVersion: schemaVersion as int,
    );
  }
}
