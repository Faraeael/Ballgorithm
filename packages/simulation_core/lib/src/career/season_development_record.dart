import '../models/ids.dart';
import '../models/player_attributes.dart';
import '../models/position.dart';
import 'player_development_service.dart';

/// Authoritative lifecycle population bucket at the time of annual development.
enum DevelopmentPopulation {
  rostered('rostered'),
  freeAgent('freeAgent'),
  unsignedProspect('unsignedProspect');

  const DevelopmentPopulation(this.jsonValue);
  final String jsonValue;

  static DevelopmentPopulation fromJson(String value) => values.firstWhere(
    (e) => e.jsonValue == value || e.name == value,
    orElse: () =>
        throw FormatException('Unknown DevelopmentPopulation: $value'),
  );
}

/// Immutable historical record of one surviving player's annual development
/// for a completed season.
final class PlayerDevelopmentEntry {
  PlayerDevelopmentEntry({
    required this.playerId,
    required this.playerName,
    required this.position,
    required this.population,
    required this.teamId,
    required this.preAgingAge,
    required this.previousAttributes,
    required this.attributeDeltas,
    required this.previousOverall,
    required this.updatedOverall,
    required this.previousPotential,
    required this.updatedPotential,
    required this.isBreakout,
  }) {
    validate();
  }

  factory PlayerDevelopmentEntry.fromDevelopmentResult({
    required String playerName,
    required Position position,
    required DevelopmentPopulation population,
    required TeamId? teamId,
    required PlayerDevelopmentResult result,
  }) => PlayerDevelopmentEntry(
    playerId: result.playerId,
    playerName: playerName,
    position: position,
    population: population,
    teamId: teamId,
    preAgingAge: result.preAgingAge,
    previousAttributes: result.previousAttributes,
    attributeDeltas: result.attributeDeltas,
    previousOverall: result.previousOverallRating,
    updatedOverall: result.updatedOverallRating,
    previousPotential: result.previousPotential,
    updatedPotential: result.updatedPotential,
    isBreakout: result.isBreakoutOutcome,
  );

  factory PlayerDevelopmentEntry.fromJson(Map<String, dynamic> json) {
    final rawPlayerId = json['playerId'];
    final rawPlayerName = json['playerName'];
    final rawPosition = json['position'];
    final rawPopulation = json['population'];
    final rawTeamId = json['teamId'];
    final rawAge = json['preAgingAge'];
    final rawPrevAttrs = json['previousAttributes'];
    final rawDeltas = json['attributeDeltas'];
    final rawPrevOvr = json['previousOverall'];
    final rawNextOvr = json['updatedOverall'];
    final rawPrevPot = json['previousPotential'];
    final rawNextPot = json['updatedPotential'];
    final rawBreakout = json['isBreakout'];

    if (rawPlayerId is! String ||
        rawPlayerName is! String ||
        rawPosition is! String ||
        rawPopulation is! String ||
        (rawTeamId != null && rawTeamId is! String) ||
        rawAge is! int ||
        rawPrevAttrs is! Map<String, dynamic> ||
        rawDeltas is! Map<String, dynamic> ||
        rawPrevOvr is! int ||
        rawNextOvr is! int ||
        rawPrevPot is! int ||
        rawNextPot is! int ||
        rawBreakout is! bool) {
      throw const FormatException('Malformed PlayerDevelopmentEntry JSON');
    }

    final deltas = <String, int>{};
    for (final name in PlayerAttributes.attributeNames) {
      final d = rawDeltas[name];
      if (d is! int) {
        throw FormatException('Missing or non-int attributeDelta for $name');
      }
      deltas[name] = d;
    }

    return PlayerDevelopmentEntry(
      playerId: PlayerId(rawPlayerId),
      playerName: rawPlayerName,
      position: Position.parse(rawPosition),
      population: DevelopmentPopulation.fromJson(rawPopulation),
      teamId: rawTeamId == null ? null : TeamId(rawTeamId),
      preAgingAge: rawAge,
      previousAttributes: PlayerAttributes.fromJson(rawPrevAttrs),
      attributeDeltas: deltas,
      previousOverall: rawPrevOvr,
      updatedOverall: rawNextOvr,
      previousPotential: rawPrevPot,
      updatedPotential: rawNextPot,
      isBreakout: rawBreakout,
    );
  }

  final PlayerId playerId;
  final String playerName;
  final Position position;
  final DevelopmentPopulation population;
  final TeamId? teamId;
  final int preAgingAge;
  final PlayerAttributes previousAttributes;
  final Map<String, int> attributeDeltas;
  final int previousOverall;
  final int updatedOverall;
  final int previousPotential;
  final int updatedPotential;
  final bool isBreakout;

  int get overallDelta => updatedOverall - previousOverall;

  PlayerAttributes reconstructUpdatedAttributes() {
    final prev = previousAttributes.asMap;
    return PlayerAttributes.fromJson({
      for (final name in PlayerAttributes.attributeNames)
        name: prev[name]! + attributeDeltas[name]!,
    });
  }

  void validate() {
    if (playerId.value.trim().isEmpty || playerName.trim().isEmpty) {
      throw const FormatException(
        'PlayerDevelopmentEntry requires non-empty playerId and playerName',
      );
    }
    if (preAgingAge < PlayerDevelopmentService.minSupportedAge ||
        preAgingAge > PlayerDevelopmentService.maxSupportedDevelopmentAge) {
      throw FormatException(
        'PlayerDevelopmentEntry preAgingAge $preAgingAge out of bounds',
      );
    }
    if (previousAttributes.overallRating != previousOverall) {
      throw FormatException(
        'PlayerDevelopmentEntry previousOverall ($previousOverall) does not '
        'match previousAttributes.overallRating (${previousAttributes.overallRating})',
      );
    }
    for (final name in PlayerAttributes.attributeNames) {
      final d = attributeDeltas[name];
      if (d == null ||
          d < PlayerDevelopmentService.minAnnualAttributeDelta ||
          d > PlayerDevelopmentService.maxAnnualAttributeDelta) {
        throw FormatException(
          'PlayerDevelopmentEntry invalid delta $d for $name',
        );
      }
    }
    final updated = reconstructUpdatedAttributes();
    if (updated.overallRating != updatedOverall) {
      throw FormatException(
        'PlayerDevelopmentEntry updatedOverall ($updatedOverall) does not '
        'match reconstructed attributes (${updated.overallRating})',
      );
    }
    if (previousPotential < previousOverall ||
        previousPotential > 100 ||
        updatedPotential < updatedOverall ||
        updatedPotential < previousPotential ||
        updatedPotential > 100) {
      throw const FormatException(
        'PlayerDevelopmentEntry potential bounds violated',
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'playerId': playerId.value,
    'playerName': playerName,
    'position': position.shortName,
    'population': population.jsonValue,
    'teamId': teamId?.value,
    'preAgingAge': preAgingAge,
    'previousAttributes': previousAttributes.toJson(),
    'attributeDeltas': {
      for (final name in PlayerAttributes.attributeNames)
        name: attributeDeltas[name]!,
    },
    'previousOverall': previousOverall,
    'updatedOverall': updatedOverall,
    'previousPotential': previousPotential,
    'updatedPotential': updatedPotential,
    'isBreakout': isBreakout,
  };
}

/// Immutable per-season record of all player development outcomes applied
/// during the rollover from [seasonYear] to `seasonYear + 1`.
final class SeasonDevelopmentRecord {
  SeasonDevelopmentRecord({
    required this.seasonYear,
    required this.policyVersion,
    required List<PlayerDevelopmentEntry> entries,
  }) : entries = List.unmodifiable(
         List<PlayerDevelopmentEntry>.from(entries)
           ..sort((a, b) => a.playerId.value.compareTo(b.playerId.value)),
       ) {
    validate();
  }

  factory SeasonDevelopmentRecord.fromJson(Map<String, dynamic> json) {
    final seasonYear = json['seasonYear'];
    final policyVersion = json['policyVersion'];
    final rawEntries = json['entries'];

    if (seasonYear is! int || policyVersion is! int || rawEntries is! List) {
      throw const FormatException('Malformed SeasonDevelopmentRecord JSON');
    }

    return SeasonDevelopmentRecord(
      seasonYear: seasonYear,
      policyVersion: policyVersion,
      entries: [
        for (final item in rawEntries)
          PlayerDevelopmentEntry.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  final int seasonYear;
  final int policyVersion;
  final List<PlayerDevelopmentEntry> entries;

  void validate() {
    if (seasonYear < 1) {
      throw FormatException(
        'SeasonDevelopmentRecord invalid seasonYear: $seasonYear',
      );
    }
    if (policyVersion != PlayerDevelopmentService.currentPolicyVersion) {
      throw FormatException(
        'Unsupported development policyVersion in history: $policyVersion',
      );
    }
    final seenIds = <String>{};
    for (final entry in entries) {
      entry.validate();
      if (!seenIds.add(entry.playerId.value)) {
        throw FormatException(
          'Duplicate playerId ${entry.playerId.value} in SeasonDevelopmentRecord y$seasonYear',
        );
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'seasonYear': seasonYear,
    'policyVersion': policyVersion,
    'entries': [for (final e in entries) e.toJson()],
  };
}
