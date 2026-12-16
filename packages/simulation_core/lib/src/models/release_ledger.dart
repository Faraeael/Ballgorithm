import '../career/career_phase.dart';
import 'ids.dart';
import 'roster_category.dart';

/// Immutable record of one authoritative player release transaction.
final class ReleaseRecord {
  ReleaseRecord({
    required this.releaseId,
    required this.submissionId,
    required this.seasonYear,
    required this.phase,
    required this.completedRounds,
    required this.playerId,
    required this.teamId,
    required this.category,
    required List<String> terminatedContractIds,
    required this.retainedCurrentYearSalary,
    required Map<int, int> retainedFutureGuaranteedByYear,
    required List<String> createdLiabilityIds,
  }) : terminatedContractIds = List.unmodifiable(terminatedContractIds),
       retainedFutureGuaranteedByYear = Map.unmodifiable(
         Map.fromEntries(
           retainedFutureGuaranteedByYear.entries.toList()
             ..sort((a, b) => a.key.compareTo(b.key)),
         ),
       ),
       createdLiabilityIds = List.unmodifiable(createdLiabilityIds) {
    validate();
  }

  factory ReleaseRecord.fromJson(Map<String, dynamic> json) {
    final releaseId = json['releaseId'];
    final submissionId = json['submissionId'];
    final seasonYear = json['seasonYear'];
    final phase = json['phase'];
    final completedRounds = json['completedRounds'];
    final playerId = json['playerId'];
    final teamId = json['teamId'];
    final category = json['category'];
    final rawTerminated = json['terminatedContractIds'];
    final retainedCurrent = json['retainedCurrentYearSalary'];
    final rawFuture = json['retainedFutureGuaranteedByYear'];
    final rawLiabilities = json['createdLiabilityIds'];
    if (releaseId is! String ||
        submissionId is! String ||
        seasonYear is! int ||
        phase is! String ||
        completedRounds is! int ||
        playerId is! String ||
        teamId is! String ||
        category is! String ||
        rawTerminated is! List ||
        retainedCurrent is! int ||
        rawFuture is! Map ||
        rawLiabilities is! List) {
      throw const FormatException('Malformed ReleaseRecord JSON');
    }
    final terminatedContractIds = <String>[];
    for (final rawId in rawTerminated) {
      if (rawId is! String || rawId.trim().isEmpty) {
        throw const FormatException(
          'Malformed terminatedContractIds in ReleaseRecord',
        );
      }
      terminatedContractIds.add(rawId);
    }
    final futureByYear = <int, int>{};
    for (final entry in rawFuture.entries) {
      final year = int.tryParse('${entry.key}');
      final amount = entry.value;
      if (year == null || amount is! int) {
        throw const FormatException(
          'Malformed retainedFutureGuaranteedByYear in ReleaseRecord',
        );
      }
      futureByYear[year] = amount;
    }
    final createdLiabilityIds = <String>[];
    for (final rawId in rawLiabilities) {
      if (rawId is! String || rawId.trim().isEmpty) {
        throw const FormatException(
          'Malformed createdLiabilityIds in ReleaseRecord',
        );
      }
      createdLiabilityIds.add(rawId);
    }
    return ReleaseRecord(
      releaseId: releaseId,
      submissionId: submissionId,
      seasonYear: seasonYear,
      phase: CareerPhase.fromJson(phase),
      completedRounds: completedRounds,
      playerId: PlayerId(playerId),
      teamId: TeamId(teamId),
      category: RosterCategory.fromJson(category),
      terminatedContractIds: terminatedContractIds,
      retainedCurrentYearSalary: retainedCurrent,
      retainedFutureGuaranteedByYear: futureByYear,
      createdLiabilityIds: createdLiabilityIds,
    );
  }

  final String releaseId;
  final String submissionId;
  final int seasonYear;
  final CareerPhase phase;
  final int completedRounds;
  final PlayerId playerId;
  final TeamId teamId;
  final RosterCategory category;
  final List<String> terminatedContractIds;
  final int retainedCurrentYearSalary;
  final Map<int, int> retainedFutureGuaranteedByYear;
  final List<String> createdLiabilityIds;

  void validate() {
    if (releaseId.trim().isEmpty) {
      throw const FormatException('ReleaseRecord releaseId must not be empty');
    }
    if (submissionId.trim().isEmpty) {
      throw const FormatException(
        'ReleaseRecord submissionId must not be empty',
      );
    }
    if (seasonYear < 1) {
      throw FormatException(
        'ReleaseRecord seasonYear must be >= 1, got $seasonYear',
      );
    }
    if (phase != CareerPhase.openingOffseason &&
        phase != CareerPhase.regularSeason) {
      throw FormatException(
        'ReleaseRecord phase must be openingOffseason or regularSeason, '
        'got ${phase.jsonValue}',
      );
    }
    if (completedRounds < 0) {
      throw FormatException(
        'ReleaseRecord completedRounds must be >= 0, got $completedRounds',
      );
    }
    if (category != RosterCategory.standard &&
        category != RosterCategory.twoWay) {
      throw FormatException(
        'ReleaseRecord category must be standard or twoWay, '
        'got ${category.jsonValue}',
      );
    }
    if (terminatedContractIds.isEmpty) {
      throw const FormatException(
        'ReleaseRecord must list at least one terminatedContractId',
      );
    }
    final seenContracts = <String>{};
    for (final contractId in terminatedContractIds) {
      if (contractId.trim().isEmpty || !seenContracts.add(contractId)) {
        throw FormatException(
          'Invalid or duplicate terminatedContractId $contractId',
        );
      }
    }
    if (retainedCurrentYearSalary < 0) {
      throw FormatException(
        'ReleaseRecord retainedCurrentYearSalary must be >= 0, '
        'got $retainedCurrentYearSalary',
      );
    }
    for (final entry in retainedFutureGuaranteedByYear.entries) {
      if (entry.key <= seasonYear || entry.value <= 0) {
        throw FormatException(
          'ReleaseRecord future obligation ${entry.key}:${entry.value} '
          'must be > seasonYear ($seasonYear) and > 0',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'releaseId': releaseId,
    'submissionId': submissionId,
    'seasonYear': seasonYear,
    'phase': phase.jsonValue,
    'completedRounds': completedRounds,
    'playerId': playerId.value,
    'teamId': teamId.value,
    'category': category.jsonValue,
    'terminatedContractIds': terminatedContractIds,
    'retainedCurrentYearSalary': retainedCurrentYearSalary,
    'retainedFutureGuaranteedByYear': {
      for (final entry in retainedFutureGuaranteedByYear.entries)
        '${entry.key}': entry.value,
    },
    'createdLiabilityIds': createdLiabilityIds,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ReleaseRecord ||
        other.releaseId != releaseId ||
        other.submissionId != submissionId ||
        other.seasonYear != seasonYear ||
        other.phase != phase ||
        other.completedRounds != completedRounds ||
        other.playerId != playerId ||
        other.teamId != teamId ||
        other.category != category ||
        other.retainedCurrentYearSalary != retainedCurrentYearSalary ||
        other.terminatedContractIds.length != terminatedContractIds.length ||
        other.createdLiabilityIds.length != createdLiabilityIds.length ||
        other.retainedFutureGuaranteedByYear.length !=
            retainedFutureGuaranteedByYear.length) {
      return false;
    }
    for (var i = 0; i < terminatedContractIds.length; i++) {
      if (other.terminatedContractIds[i] != terminatedContractIds[i]) {
        return false;
      }
    }
    for (var i = 0; i < createdLiabilityIds.length; i++) {
      if (other.createdLiabilityIds[i] != createdLiabilityIds[i]) {
        return false;
      }
    }
    for (final entry in retainedFutureGuaranteedByYear.entries) {
      if (other.retainedFutureGuaranteedByYear[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    releaseId,
    submissionId,
    seasonYear,
    phase,
    completedRounds,
    playerId,
    teamId,
    category,
    retainedCurrentYearSalary,
    Object.hashAll(terminatedContractIds),
    Object.hashAll(createdLiabilityIds),
  );
}

/// Authoritative ledger of player releases in a career (schema v35).
final class ReleaseLedger {
  ReleaseLedger({required List<ReleaseRecord> records})
    : records = List.unmodifiable(records) {
    _validateInternal();
  }

  factory ReleaseLedger.empty() => ReleaseLedger(records: const []);

  factory ReleaseLedger.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'];
    if (rawRecords is! List) {
      throw const FormatException('Malformed ReleaseLedger JSON');
    }
    final parsed = <ReleaseRecord>[];
    for (final raw in rawRecords) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Malformed ReleaseRecord entry');
      }
      parsed.add(ReleaseRecord.fromJson(raw));
    }
    return ReleaseLedger(records: parsed);
  }

  final List<ReleaseRecord> records;

  bool get isEmpty => records.isEmpty;

  bool hasReleaseId(String releaseId) =>
      records.any((record) => record.releaseId == releaseId);

  bool hasSubmissionId(String submissionId) =>
      records.any((record) => record.submissionId == submissionId);

  bool hasTerminatedContract(String contractId) => records.any(
    (record) => record.terminatedContractIds.contains(contractId),
  );

  bool hasReleasedPlayerInSeason(PlayerId playerId, int seasonYear) =>
      records.any(
        (record) =>
            record.playerId == playerId && record.seasonYear == seasonYear,
      );

  /// Same-season re-signing restriction: releasing franchise cannot re-sign
  /// the released player during [seasonYear]. Expires in `seasonYear + 1`.
  bool isRestrictedFromSigning({
    required TeamId teamId,
    required PlayerId playerId,
    required int seasonYear,
  }) => records.any(
    (record) =>
        record.teamId == teamId &&
        record.playerId == playerId &&
        record.seasonYear == seasonYear,
  );

  List<ReleaseRecord> releasesForPlayerInSeason(
    PlayerId playerId,
    int seasonYear,
  ) => [
    for (final record in records)
      if (record.playerId == playerId && record.seasonYear == seasonYear)
        record,
  ];

  ReleaseLedger recordRelease(ReleaseRecord record) {
    if (hasReleaseId(record.releaseId)) {
      throw StateError('Duplicate releaseId: ${record.releaseId}');
    }
    if (hasSubmissionId(record.submissionId)) {
      throw StateError('Duplicate submissionId: ${record.submissionId}');
    }
    return ReleaseLedger(records: [...records, record]);
  }

  void _validateInternal() {
    final seenReleaseIds = <String>{};
    final seenSubmissionIds = <String>{};
    for (final record in records) {
      record.validate();
      if (!seenReleaseIds.add(record.releaseId)) {
        throw FormatException('Duplicate releaseId: ${record.releaseId}');
      }
      if (!seenSubmissionIds.add(record.submissionId)) {
        throw FormatException('Duplicate submissionId: ${record.submissionId}');
      }
    }
  }

  void validate({required int currentYear}) {
    _validateInternal();
    for (final record in records) {
      if (record.seasonYear > currentYear) {
        throw FormatException(
          'ReleaseRecord ${record.releaseId} seasonYear ${record.seasonYear} '
          'exceeds currentYear $currentYear',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'records': [for (final record in records) record.toJson()],
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ReleaseLedger || other.records.length != records.length) {
      return false;
    }
    for (var i = 0; i < records.length; i++) {
      if (other.records[i] != records[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(records);
}
