import '../career/career_phase.dart';

enum AiContractCheckpointKind {
  openingOffseason('openingOffseason'),
  round30('round30'),
  round50('round50');

  const AiContractCheckpointKind(this.jsonValue);

  final String jsonValue;

  static AiContractCheckpointKind fromJson(String raw) {
    for (final value in values) {
      if (value.jsonValue == raw) return value;
    }
    throw FormatException('Unknown AiContractCheckpointKind: $raw');
  }
}

enum AiContractCheckpointDisposition {
  completed('completed'),
  skippedByMigration('skippedByMigration');

  const AiContractCheckpointDisposition(this.jsonValue);

  final String jsonValue;

  static AiContractCheckpointDisposition fromJson(String raw) {
    for (final value in values) {
      if (value.jsonValue == raw) return value;
    }
    throw FormatException('Unknown AiContractCheckpointDisposition: $raw');
  }
}

/// Durable checkpoint marker for autonomous AI contract management (schema v35).
final class AiContractCheckpoint {
  const AiContractCheckpoint({
    required this.seasonYear,
    required this.kind,
    required this.disposition,
    this.extensionsAccepted = 0,
    this.releasesAccepted = 0,
  });

  factory AiContractCheckpoint.fromJson(Map<String, dynamic> json) {
    final seasonYear = json['seasonYear'];
    final kind = json['kind'];
    final disposition = json['disposition'];
    final extensionsAccepted = json['extensionsAccepted'] ?? 0;
    final releasesAccepted = json['releasesAccepted'] ?? 0;
    if (seasonYear is! int ||
        kind is! String ||
        disposition is! String ||
        extensionsAccepted is! int ||
        releasesAccepted is! int) {
      throw const FormatException('Malformed AiContractCheckpoint JSON');
    }
    return AiContractCheckpoint(
      seasonYear: seasonYear,
      kind: AiContractCheckpointKind.fromJson(kind),
      disposition: AiContractCheckpointDisposition.fromJson(disposition),
      extensionsAccepted: extensionsAccepted,
      releasesAccepted: releasesAccepted,
    )..validate();
  }

  final int seasonYear;
  final AiContractCheckpointKind kind;
  final AiContractCheckpointDisposition disposition;
  final int extensionsAccepted;
  final int releasesAccepted;

  String get key => '$seasonYear:${kind.jsonValue}';

  void validate() {
    if (seasonYear < 1) {
      throw FormatException(
        'AiContractCheckpoint seasonYear must be >= 1, got $seasonYear',
      );
    }
    if (extensionsAccepted < 0 || releasesAccepted < 0) {
      throw const FormatException(
        'AiContractCheckpoint counts must be non-negative',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'seasonYear': seasonYear,
    'kind': kind.jsonValue,
    'disposition': disposition.jsonValue,
    'extensionsAccepted': extensionsAccepted,
    'releasesAccepted': releasesAccepted,
  };

  /// Marks already-passed current-season checkpoints when migrating < v35 saves.
  static List<AiContractCheckpoint> migrationSkips({
    required int seasonYear,
    required CareerPhase phase,
    required int? completedRounds,
    required bool clearanceStarted,
  }) {
    final skips = <AiContractCheckpoint>[];
    if (phase == CareerPhase.openingOffseason) {
      if (clearanceStarted) {
        skips.add(
          AiContractCheckpoint(
            seasonYear: seasonYear,
            kind: AiContractCheckpointKind.openingOffseason,
            disposition: AiContractCheckpointDisposition.skippedByMigration,
          ),
        );
      }
      return List.unmodifiable(skips);
    }
    skips.add(
      AiContractCheckpoint(
        seasonYear: seasonYear,
        kind: AiContractCheckpointKind.openingOffseason,
        disposition: AiContractCheckpointDisposition.skippedByMigration,
      ),
    );
    final rounds = completedRounds ?? 0;
    if (phase != CareerPhase.regularSeason || rounds >= 30) {
      skips.add(
        AiContractCheckpoint(
          seasonYear: seasonYear,
          kind: AiContractCheckpointKind.round30,
          disposition: AiContractCheckpointDisposition.skippedByMigration,
        ),
      );
    }
    if (phase != CareerPhase.regularSeason || rounds >= 50) {
      skips.add(
        AiContractCheckpoint(
          seasonYear: seasonYear,
          kind: AiContractCheckpointKind.round50,
          disposition: AiContractCheckpointDisposition.skippedByMigration,
        ),
      );
    }
    return List.unmodifiable(skips);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiContractCheckpoint &&
          other.seasonYear == seasonYear &&
          other.kind == kind &&
          other.disposition == disposition &&
          other.extensionsAccepted == extensionsAccepted &&
          other.releasesAccepted == releasesAccepted;

  @override
  int get hashCode => Object.hash(
    seasonYear,
    kind,
    disposition,
    extensionsAccepted,
    releasesAccepted,
  );
}
