/// Canonical identity for one approved regular-season trade-market checkpoint.
final class AutonomousTradeMarketContext {
  const AutonomousTradeMarketContext({
    required this.seasonYear,
    required this.completedRound,
  });

  static const List<int> approvedCheckpoints = [10, 20, 30, 40, 50, 55];

  final int seasonYear;
  final int completedRound;

  int get checkpointOrdinal => approvedCheckpoints.indexOf(completedRound);
  String get key => 'season-$seasonYear-round-$completedRound';

  void validate() {
    if (seasonYear < 1 || checkpointOrdinal < 0) {
      throw const FormatException('Invalid autonomous market checkpoint');
    }
  }

  Map<String, Object?> toJson() => {
    'seasonYear': seasonYear,
    'completedRound': completedRound,
    'key': key,
  };

  factory AutonomousTradeMarketContext.fromJson(Map<String, dynamic> json) {
    final seasonYear = json['seasonYear'];
    final completedRound = json['completedRound'];
    if (seasonYear is! int || completedRound is! int) {
      throw const FormatException('Malformed autonomous market checkpoint');
    }
    final context = AutonomousTradeMarketContext(
      seasonYear: seasonYear,
      completedRound: completedRound,
    );
    context.validate();
    if (json['key'] != context.key) {
      throw const FormatException('Noncanonical autonomous market key');
    }
    return context;
  }

  @override
  bool operator ==(Object other) =>
      other is AutonomousTradeMarketContext &&
      other.seasonYear == seasonYear &&
      other.completedRound == completedRound;

  @override
  int get hashCode => Object.hash(seasonYear, completedRound);
}

enum AutonomousTradeMarketDisposition { completed, skippedByMigration }

/// Durable checkpoint state. Migration skips are not executed market events.
final class AutonomousTradeMarketCheckpoint {
  const AutonomousTradeMarketCheckpoint({
    required this.context,
    required this.disposition,
  });

  final AutonomousTradeMarketContext context;
  final AutonomousTradeMarketDisposition disposition;

  String get key => context.key;

  void validate() => context.validate();

  Map<String, Object?> toJson() => {
    'context': context.toJson(),
    'disposition': disposition.name,
  };

  factory AutonomousTradeMarketCheckpoint.fromJson(Map<String, dynamic> json) {
    final rawContext = json['context'];
    final rawDisposition = json['disposition'];
    if (rawContext is! Map<String, dynamic> || rawDisposition is! String) {
      throw const FormatException('Malformed autonomous market state');
    }
    final disposition = AutonomousTradeMarketDisposition.values
        .where((value) => value.name == rawDisposition)
        .firstOrNull;
    if (disposition == null) {
      throw const FormatException('Unknown autonomous market disposition');
    }
    return AutonomousTradeMarketCheckpoint(
      context: AutonomousTradeMarketContext.fromJson(rawContext),
      disposition: disposition,
    );
  }

  /// Marks only current-season checkpoints already passed by a legacy save.
  static List<AutonomousTradeMarketCheckpoint> migrationSkips({
    required int seasonYear,
    required int? completedRounds,
  }) {
    if (completedRounds == null) return const [];
    return List.unmodifiable([
      for (final round in AutonomousTradeMarketContext.approvedCheckpoints)
        if (round <= completedRounds)
          AutonomousTradeMarketCheckpoint(
            context: AutonomousTradeMarketContext(
              seasonYear: seasonYear,
              completedRound: round,
            ),
            disposition: AutonomousTradeMarketDisposition.skippedByMigration,
          ),
    ]);
  }
}
