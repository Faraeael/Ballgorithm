import '../validation/validation_result.dart';
import 'ids.dart';

/// Outcome of one submitted valid contract-extension offer.
enum ExtensionAttemptOutcome {
  accepted('accepted'),
  rejected('rejected');

  const ExtensionAttemptOutcome(this.jsonValue);

  final String jsonValue;

  static ExtensionAttemptOutcome fromJson(String value) => values.firstWhere(
    (outcome) => outcome.jsonValue == value || outcome.name == value,
    orElse: () => throw ArgumentError.value(
      value,
      'outcome',
      'Unknown extension attempt outcome: $value',
    ),
  );
}

/// Immutable ledger record of one submitted contract-extension attempt.
final class ExtensionOfferAttempt {
  ExtensionOfferAttempt({
    required this.submissionId,
    required this.seasonYear,
    required this.playerId,
    required this.offeringTeamId,
    required this.activeContractId,
    required this.additionalYears,
    required this.firstYearSalary,
    required this.outcome,
    required this.reasonCode,
    this.acceptedContractId,
  }) {
    requireValid();
  }

  factory ExtensionOfferAttempt.fromJson(Map<String, dynamic> json) {
    final submissionId = json['submissionId'];
    final seasonYear = json['seasonYear'];
    final playerId = json['playerId'];
    final offeringTeamId = json['offeringTeamId'];
    final activeContractId = json['activeContractId'];
    final additionalYears = json['additionalYears'];
    final firstYearSalary = json['firstYearSalary'];
    final outcome = json['outcome'];
    final reasonCode = json['reasonCode'];
    final acceptedContractId = json['acceptedContractId'];
    if (submissionId is! String ||
        seasonYear is! int ||
        playerId is! String ||
        offeringTeamId is! String ||
        activeContractId is! String ||
        additionalYears is! int ||
        firstYearSalary is! int ||
        outcome is! String ||
        reasonCode is! String ||
        (acceptedContractId != null && acceptedContractId is! String)) {
      throw const FormatException('Malformed ExtensionOfferAttempt JSON');
    }
    return ExtensionOfferAttempt(
      submissionId: submissionId,
      seasonYear: seasonYear,
      playerId: PlayerId(playerId),
      offeringTeamId: TeamId(offeringTeamId),
      activeContractId: activeContractId,
      additionalYears: additionalYears,
      firstYearSalary: firstYearSalary,
      outcome: ExtensionAttemptOutcome.fromJson(outcome),
      reasonCode: reasonCode,
      acceptedContractId: acceptedContractId as String?,
    );
  }

  final String submissionId;
  final int seasonYear;
  final PlayerId playerId;
  final TeamId offeringTeamId;
  final String activeContractId;
  final int additionalYears;
  final int firstYearSalary;
  final ExtensionAttemptOutcome outcome;
  final String reasonCode;
  final String? acceptedContractId;

  List<ValidationIssue> validationIssues() {
    final issues = <ValidationIssue>[];
    if (submissionId.trim().isEmpty ||
        activeContractId.trim().isEmpty ||
        reasonCode.trim().isEmpty) {
      issues.add(
        const ValidationIssue(
          code: ValidationCode.contractInvalid,
          path: 'extensionOfferLedger',
          message: 'extension offer attempt requires non-empty identifiers',
        ),
      );
    }
    if (seasonYear < 1 || additionalYears < 1 || firstYearSalary < 1) {
      issues.add(
        const ValidationIssue(
          code: ValidationCode.contractInvalid,
          path: 'extensionOfferLedger',
          message: 'extension offer attempt has non-positive year or salary',
        ),
      );
    }
    if (outcome == ExtensionAttemptOutcome.accepted &&
        (acceptedContractId == null || acceptedContractId!.trim().isEmpty)) {
      issues.add(
        const ValidationIssue(
          code: ValidationCode.contractInvalid,
          path: 'extensionOfferLedger',
          message: 'accepted extension attempt requires acceptedContractId',
        ),
      );
    }
    if (outcome == ExtensionAttemptOutcome.rejected &&
        acceptedContractId != null) {
      issues.add(
        const ValidationIssue(
          code: ValidationCode.contractInvalid,
          path: 'extensionOfferLedger',
          message:
              'rejected extension attempt must not have acceptedContractId',
        ),
      );
    }
    return issues;
  }

  void requireValid() {
    ValidationResult(validationIssues()).throwIfInvalid();
  }

  Map<String, Object?> toJson() => {
    'submissionId': submissionId,
    'seasonYear': seasonYear,
    'playerId': playerId.value,
    'offeringTeamId': offeringTeamId.value,
    'activeContractId': activeContractId,
    'additionalYears': additionalYears,
    'firstYearSalary': firstYearSalary,
    'outcome': outcome.jsonValue,
    'reasonCode': reasonCode,
    'acceptedContractId': acceptedContractId,
  };
}

/// Authoritative per-season negotiation attempt ledger for contract extensions.
///
/// The three-offer limit follows the player across franchise trades within the
/// same season year.
final class ExtensionOfferLedger {
  ExtensionOfferLedger({Iterable<ExtensionOfferAttempt> attempts = const []})
    : attempts = List.unmodifiable(attempts) {
    validate();
  }

  factory ExtensionOfferLedger.empty() => ExtensionOfferLedger();

  factory ExtensionOfferLedger.fromJson(Map<String, dynamic> json) {
    final rawAttempts = json['attempts'];
    if (rawAttempts is! List) {
      throw const FormatException('Malformed ExtensionOfferLedger JSON');
    }
    return ExtensionOfferLedger(
      attempts: [
        for (final raw in rawAttempts)
          if (raw is Map<String, dynamic>)
            ExtensionOfferAttempt.fromJson(raw)
          else
            throw const FormatException(
              'Malformed ExtensionOfferAttempt entry',
            ),
      ],
    );
  }

  static const int maxAttemptsPerPlayerPerSeason = 3;

  final List<ExtensionOfferAttempt> attempts;

  int attemptsUsedForPlayerInSeason(PlayerId playerId, int seasonYear) {
    var count = 0;
    for (final attempt in attempts) {
      if (attempt.playerId == playerId && attempt.seasonYear == seasonYear) {
        count++;
      }
    }
    return count;
  }

  int remainingAttempts(PlayerId playerId, int seasonYear) {
    final remaining =
        maxAttemptsPerPlayerPerSeason -
        attemptsUsedForPlayerInSeason(playerId, seasonYear);
    return remaining < 0 ? 0 : remaining;
  }

  bool hasSubmissionId(String submissionId) =>
      attempts.any((attempt) => attempt.submissionId == submissionId);

  ExtensionOfferLedger recordAttempt(ExtensionOfferAttempt attempt) {
    if (hasSubmissionId(attempt.submissionId)) {
      throw StateError(
        'Duplicate extension submissionId ${attempt.submissionId}',
      );
    }
    return ExtensionOfferLedger(attempts: [...attempts, attempt]);
  }

  void validate() {
    final seenSubmissionIds = <String>{};
    final countsByPlayerSeason = <String, int>{};
    for (final attempt in attempts) {
      attempt.requireValid();
      if (!seenSubmissionIds.add(attempt.submissionId)) {
        throw FormatException(
          'Duplicate extension submissionId ${attempt.submissionId}',
        );
      }
      final key = '${attempt.playerId.value}:${attempt.seasonYear}';
      final nextCount = (countsByPlayerSeason[key] ?? 0) + 1;
      if (nextCount > maxAttemptsPerPlayerPerSeason) {
        throw FormatException(
          'Extension offer limit ($maxAttemptsPerPlayerPerSeason) exceeded for '
          '$key',
        );
      }
      countsByPlayerSeason[key] = nextCount;
    }
  }

  Map<String, Object?> toJson() => {
    'attempts': [for (final attempt in attempts) attempt.toJson()],
  };
}
