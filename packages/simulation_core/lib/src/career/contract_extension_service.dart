import '../finance/financial_rules.dart';
import '../finance/financial_transactions.dart';
import '../models/extension_offer_ledger.dart';
import '../models/free_agent.dart';
import '../models/free_agent_acquisition.dart';
import '../models/ids.dart';
import '../models/player_contract.dart';
import '../models/roster_category.dart';
import '../models/team.dart';
import 'career_phase.dart';
import 'free_agent_market_value_service.dart';
import 'gm_career.dart';

/// Projected financial impact for one season covered by a proposed extension.
final class ExtensionYearlyProjection {
  const ExtensionYearlyProjection({
    required this.seasonYear,
    required this.existingCapPayroll,
    required this.existingTwoWayPayroll,
    required this.existingCashPayroll,
    required this.proposedSalary,
    required this.projectedCapPayroll,
    required this.projectedCashPayroll,
    required this.capRoomRemaining,
  });

  final int seasonYear;
  final int existingCapPayroll;
  final int existingTwoWayPayroll;
  final int existingCashPayroll;
  final int proposedSalary;
  final int projectedCapPayroll;
  final int projectedCashPayroll;
  final int capRoomRemaining;
}

/// Non-mutating evaluation and projection of a proposed contract extension.
final class ExtensionOfferPreview {
  ExtensionOfferPreview({
    required this.isEligible,
    required this.isFinanciallyLegal,
    required this.playerAccepts,
    required this.reasonCode,
    required this.explanation,
    required this.teamId,
    required this.playerId,
    required this.activeContractId,
    required this.category,
    required this.careerYear,
    required this.phase,
    required this.extensionStartYear,
    required this.additionalYears,
    required this.firstYearSalary,
    required List<int> annualSalaries,
    required this.remainingAttempts,
    required List<ExtensionYearlyProjection> projections,
    this.valuation,
  }) : annualSalaries = List.unmodifiable(annualSalaries),
       projections = List.unmodifiable(projections);

  final bool isEligible;
  final bool isFinanciallyLegal;
  final bool playerAccepts;
  final String reasonCode;
  final String explanation;
  final TeamId teamId;
  final PlayerId playerId;
  final String? activeContractId;
  final RosterCategory? category;
  final int careerYear;
  final CareerPhase phase;
  final int? extensionStartYear;
  final int additionalYears;
  final int firstYearSalary;
  final List<int> annualSalaries;
  final int remainingAttempts;
  final List<ExtensionYearlyProjection> projections;
  final MarketValuation? valuation;
}

enum ExtensionSubmissionOutcome { accepted, rejectedByPlayer, invalidOrStale }

/// Authoritative result of submitting a contract extension offer.
final class ExtensionSubmissionResult {
  const ExtensionSubmissionResult({
    required this.outcome,
    required this.reasonCode,
    required this.explanation,
    required this.career,
    required this.preview,
    this.attempt,
    this.acceptedContract,
  });

  final ExtensionSubmissionOutcome outcome;
  final String reasonCode;
  final String explanation;
  final GmCareer career;
  final ExtensionOfferPreview preview;
  final ExtensionOfferAttempt? attempt;
  final PlayerContract? acceptedContract;
}

/// Pure, deterministic domain service for sequential contract extensions.
///
/// Extensions append a separate non-overlapping [ContractSource.extension]
/// contract beginning immediately after the active contract expires.
final class ContractExtensionService {
  const ContractExtensionService({
    this.market = const FreeAgentMarketValueService(),
  });

  final FreeAgentMarketValueService market;

  ExtensionOfferPreview prepareOffer({
    required GmCareer career,
    required TeamId teamId,
    required PlayerId playerId,
    required int additionalYears,
    required int firstYearSalary,
  }) {
    ExtensionOfferPreview reject(
      String code,
      String explanation, {
      String? activeContractId,
      RosterCategory? category,
      int? extensionStartYear,
      List<int> annualSalaries = const [],
      List<ExtensionYearlyProjection> projections = const [],
      MarketValuation? valuation,
      bool eligible = false,
      bool financiallyLegal = false,
    }) {
      return ExtensionOfferPreview(
        isEligible: eligible,
        isFinanciallyLegal: financiallyLegal,
        playerAccepts: false,
        reasonCode: code,
        explanation: explanation,
        teamId: teamId,
        playerId: playerId,
        activeContractId: activeContractId,
        category: category,
        careerYear: career.currentYear,
        phase: career.phase,
        extensionStartYear: extensionStartYear,
        additionalYears: additionalYears,
        firstYearSalary: firstYearSalary,
        annualSalaries: annualSalaries,
        remainingAttempts: career.extensionOfferLedger.remainingAttempts(
          playerId,
          career.currentYear,
        ),
        projections: projections,
        valuation: valuation,
      );
    }

    if (career.phase != CareerPhase.openingOffseason &&
        career.phase != CareerPhase.regularSeason) {
      return reject(
        'ineligiblePhase',
        'Contract extensions are only permitted in opening offseason or regular season.',
      );
    }

    Team? team;
    for (final t in career.league.teams) {
      if (t.id == teamId) {
        team = t;
        break;
      }
    }
    if (team == null) {
      return reject('unknownTeam', 'Franchise does not exist.');
    }

    final player = team.players.where((p) => p.id == playerId).firstOrNull;
    if (player == null) {
      return reject(
        'notOnRoster',
        'Player is not an active member of the requesting franchise.',
      );
    }

    final activeContract = career.finances.contractForPlayer(playerId);
    if (activeContract == null || activeContract.teamId != teamId) {
      return reject(
        'notContracted',
        'Player does not have an active contract with this franchise.',
      );
    }

    if (activeContract.category != RosterCategory.standard &&
        activeContract.category != RosterCategory.twoWay) {
      return reject(
        'unsupportedCategory',
        'Only standard and two-way contracts are eligible for extensions.',
        activeContractId: activeContract.id,
        category: activeContract.category,
      );
    }

    final isHardship = career.freeAgentPool.acquisitions.entries.values.any(
      (a) =>
          a.contractId == activeContract.id &&
          a.origin == AcquisitionOrigin.hardship,
    );
    final isEmergency =
        career.emergencySettlement?.offers.any(
          (o) =>
              o.playerId == playerId &&
              o.seasonYear == career.currentYear &&
              o.teamId == teamId,
        ) ??
        false;
    if (isHardship || isEmergency) {
      return reject(
        'hardshipExcluded',
        'Hardship and emergency contracts are not eligible for extensions.',
        activeContractId: activeContract.id,
        category: activeContract.category,
      );
    }

    final finalYear =
        activeContract.startYear + activeContract.durationYears - 1;
    if (career.currentYear != finalYear) {
      return reject(
        'notInFinalYear',
        'Extensions are only eligible during the final year of the active contract.',
        activeContractId: activeContract.id,
        category: activeContract.category,
      );
    }

    if (career.finances.futureExtensionForPlayer(
          playerId,
          career.currentYear,
        ) !=
        null) {
      return reject(
        'extensionAlreadySigned',
        'Player already has a signed future contract extension.',
        activeContractId: activeContract.id,
        category: activeContract.category,
      );
    }

    if (career.extensionOfferLedger.remainingAttempts(
          playerId,
          career.currentYear,
        ) <=
        0) {
      return reject(
        'attemptsExhausted',
        'Maximum of ${ExtensionOfferLedger.maxAttemptsPerPlayerPerSeason} extension offers reached this season.',
        activeContractId: activeContract.id,
        category: activeContract.category,
      );
    }

    final extensionStartYear =
        activeContract.startYear + activeContract.durationYears;
    final category = activeContract.category;
    final maxDuration = FinancialRules.maxDurationForCategory(category);
    if (additionalYears < PlayerContract.minDurationYears ||
        additionalYears > maxDuration) {
      return reject(
        'invalidDuration',
        'Extension duration must be 1..$maxDuration years for ${category.jsonValue}.',
        activeContractId: activeContract.id,
        category: category,
        extensionStartYear: extensionStartYear,
        eligible: true,
      );
    }

    final List<int> salaries;
    if (category == RosterCategory.twoWay) {
      if (firstYearSalary != FinancialRules.twoWaySalary) {
        return reject(
          'invalidSalary',
          'Two-way extension salary must be ${FinancialRules.twoWaySalary} CU.',
          activeContractId: activeContract.id,
          category: category,
          extensionStartYear: extensionStartYear,
          eligible: true,
        );
      }
      salaries = FinancialRules.twoWaySchedule(additionalYears);
    } else {
      if (firstYearSalary < FinancialRules.minimumSalary ||
          firstYearSalary > FinancialRules.maximumSalary) {
        return reject(
          'invalidSalary',
          'Standard extension salary must be ${FinancialRules.minimumSalary}..${FinancialRules.maximumSalary} CU.',
          activeContractId: activeContract.id,
          category: category,
          extensionStartYear: extensionStartYear,
          eligible: true,
        );
      }
      salaries = FinancialRules.standardSchedule(
        firstYearSalary,
        additionalYears,
      );
      for (var i = 0; i < salaries.length; i++) {
        if (salaries[i] > FinancialRules.maximumSalary) {
          return reject(
            'invalidSalary',
            'Extension year ${i + 1} salary (${salaries[i]} CU) exceeds ${FinancialRules.maximumSalary} CU.',
            activeContractId: activeContract.id,
            category: category,
            extensionStartYear: extensionStartYear,
            eligible: true,
          );
        }
      }
    }

    // Multi-year financial commitment validation across every covered year.
    final projections = <ExtensionYearlyProjection>[];
    String? financialFailureCode;
    String? financialFailureMsg;
    for (var i = 0; i < salaries.length; i++) {
      final y = extensionStartYear + i;
      final proposed = salaries[i];
      final existingCap = career.finances.capPayrollFor(teamId, y);
      final existingTwoWay = career.finances.twoWayPayrollFor(teamId, y);
      final existingCash = career.finances.cashPayrollFor(teamId, y);
      final projectedCap = category == RosterCategory.standard
          ? existingCap + proposed
          : existingCap;
      final projectedCash = existingCash + proposed;
      final capRoomRemaining = FinancialRules.salaryCap - projectedCap;
      projections.add(
        ExtensionYearlyProjection(
          seasonYear: y,
          existingCapPayroll: existingCap,
          existingTwoWayPayroll: existingTwoWay,
          existingCashPayroll: existingCash,
          proposedSalary: proposed,
          projectedCapPayroll: projectedCap,
          projectedCashPayroll: projectedCash,
          capRoomRemaining: capRoomRemaining,
        ),
      );
      if (financialFailureCode == null &&
          category == RosterCategory.standard &&
          projectedCap > FinancialRules.salaryCap) {
        financialFailureCode = 'capExceededInYear$y';
        financialFailureMsg =
            'Projected Season $y cap payroll ($projectedCap CU) exceeds the ${FinancialRules.salaryCap} CU salary cap.';
      }
    }

    if (financialFailureCode != null) {
      return reject(
        financialFailureCode,
        financialFailureMsg!,
        activeContractId: activeContract.id,
        category: category,
        extensionStartYear: extensionStartYear,
        annualSalaries: salaries,
        projections: projections,
        eligible: true,
      );
    }

    // Deterministic public-only player willingness evaluation.
    final profile = career.careerProfiles.forPlayer(playerId)!;
    final publicView = PublicFreeAgentView(
      id: player.id,
      firstName: player.firstName,
      lastName: player.lastName,
      position: player.position,
      age: profile.age,
      attributes: player.attributes,
      overallRating: player.attributes.overallRating,
    );

    if (category == RosterCategory.twoWay) {
      if (publicView.overallRating >= 68 || publicView.age >= 27) {
        return reject(
          'inappropriateCategory',
          'Player seeks a standard contract rather than a two-way extension.',
          activeContractId: activeContract.id,
          category: category,
          extensionStartYear: extensionStartYear,
          annualSalaries: salaries,
          projections: projections,
          eligible: true,
          financiallyLegal: true,
        );
      }
      return ExtensionOfferPreview(
        isEligible: true,
        isFinanciallyLegal: true,
        playerAccepts: true,
        reasonCode: 'accepted',
        explanation: 'Player accepts the two-way contract extension.',
        teamId: teamId,
        playerId: playerId,
        activeContractId: activeContract.id,
        category: category,
        careerYear: career.currentYear,
        phase: career.phase,
        extensionStartYear: extensionStartYear,
        additionalYears: additionalYears,
        firstYearSalary: firstYearSalary,
        annualSalaries: salaries,
        remainingAttempts: career.extensionOfferLedger.remainingAttempts(
          playerId,
          career.currentYear,
        ),
        projections: projections,
      );
    }

    final valuation = market.estimate(publicView);
    final preferred = valuation.preferredDurationYears;
    final maxAllowedDuration = (preferred + 1).clamp(
      PlayerContract.minDurationYears,
      PlayerContract.maxDurationYears,
    );
    final minAllowedDuration = (preferred - 1).clamp(
      PlayerContract.minDurationYears,
      PlayerContract.maxDurationYears,
    );
    if (additionalYears < minAllowedDuration ||
        additionalYears > maxAllowedDuration) {
      return reject(
        'unfavorableDuration',
        'Player prefers a $preferred-year extension (offered $additionalYears years).',
        activeContractId: activeContract.id,
        category: category,
        extensionStartYear: extensionStartYear,
        annualSalaries: salaries,
        projections: projections,
        valuation: valuation,
        eligible: true,
        financiallyLegal: true,
      );
    }

    final requiredMin = additionalYears > preferred
        ? valuation.estimatedAnnualSalary
        : valuation.acceptableMinimum;
    if (firstYearSalary < requiredMin) {
      return reject(
        'salaryTooLow',
        'Proposed salary ($firstYearSalary CU) is below player demand ($requiredMin CU).',
        activeContractId: activeContract.id,
        category: category,
        extensionStartYear: extensionStartYear,
        annualSalaries: salaries,
        projections: projections,
        valuation: valuation,
        eligible: true,
        financiallyLegal: true,
      );
    }

    return ExtensionOfferPreview(
      isEligible: true,
      isFinanciallyLegal: true,
      playerAccepts: true,
      reasonCode: 'accepted',
      explanation: 'Player accepts the contract extension.',
      teamId: teamId,
      playerId: playerId,
      activeContractId: activeContract.id,
      category: category,
      careerYear: career.currentYear,
      phase: career.phase,
      extensionStartYear: extensionStartYear,
      additionalYears: additionalYears,
      firstYearSalary: firstYearSalary,
      annualSalaries: salaries,
      remainingAttempts: career.extensionOfferLedger.remainingAttempts(
        playerId,
        career.currentYear,
      ),
      projections: projections,
      valuation: valuation,
    );
  }

  ExtensionSubmissionResult submitOffer({
    required GmCareer career,
    required TeamId teamId,
    required PlayerId playerId,
    required int additionalYears,
    required int firstYearSalary,
    required String expectedActiveContractId,
    required String submissionId,
  }) {
    if (career.extensionOfferLedger.hasSubmissionId(submissionId)) {
      final preview = prepareOffer(
        career: career,
        teamId: teamId,
        playerId: playerId,
        additionalYears: additionalYears,
        firstYearSalary: firstYearSalary,
      );
      return ExtensionSubmissionResult(
        outcome: ExtensionSubmissionOutcome.invalidOrStale,
        reasonCode: 'duplicateSubmission',
        explanation:
            'Extension offer submissionId $submissionId was already processed.',
        career: career,
        preview: preview,
      );
    }

    final preview = prepareOffer(
      career: career,
      teamId: teamId,
      playerId: playerId,
      additionalYears: additionalYears,
      firstYearSalary: firstYearSalary,
    );

    if (preview.activeContractId != expectedActiveContractId) {
      return ExtensionSubmissionResult(
        outcome: ExtensionSubmissionOutcome.invalidOrStale,
        reasonCode: 'staleContract',
        explanation: 'Active contract changed before extension submission.',
        career: career,
        preview: preview,
      );
    }

    if (!preview.isEligible || !preview.isFinanciallyLegal) {
      return ExtensionSubmissionResult(
        outcome: ExtensionSubmissionOutcome.invalidOrStale,
        reasonCode: preview.reasonCode,
        explanation: preview.explanation,
        career: career,
        preview: preview,
      );
    }

    if (!preview.playerAccepts) {
      final attempt = ExtensionOfferAttempt(
        submissionId: submissionId,
        seasonYear: career.currentYear,
        playerId: playerId,
        offeringTeamId: teamId,
        activeContractId: preview.activeContractId!,
        additionalYears: additionalYears,
        firstYearSalary: firstYearSalary,
        outcome: ExtensionAttemptOutcome.rejected,
        reasonCode: preview.reasonCode,
      );
      final nextCareer = career.copyWith(
        extensionOfferLedger: career.extensionOfferLedger.recordAttempt(
          attempt,
        ),
      );
      return ExtensionSubmissionResult(
        outcome: ExtensionSubmissionOutcome.rejectedByPlayer,
        reasonCode: preview.reasonCode,
        explanation: preview.explanation,
        career: nextCareer,
        preview: preview,
        attempt: attempt,
      );
    }

    final extensionContract = PlayerContract(
      id: PlayerContract.idFor(playerId, preview.extensionStartYear!),
      playerId: playerId,
      teamId: teamId,
      category: preview.category!,
      startYear: preview.extensionStartYear!,
      durationYears: additionalYears,
      source: ContractSource.extension,
    );
    final nextFinances = FinancialTransactions.addContract(
      finances: career.finances,
      contract: extensionContract,
      annualSalaries: preview.annualSalaries,
      guaranteedYears: preview.category == RosterCategory.twoWay
          ? 0
          : preview.annualSalaries.length,
    );
    final attempt = ExtensionOfferAttempt(
      submissionId: submissionId,
      seasonYear: career.currentYear,
      playerId: playerId,
      offeringTeamId: teamId,
      activeContractId: preview.activeContractId!,
      additionalYears: additionalYears,
      firstYearSalary: firstYearSalary,
      outcome: ExtensionAttemptOutcome.accepted,
      reasonCode: preview.reasonCode,
      acceptedContractId: extensionContract.id,
    );
    final nextCareer = career.copyWith(
      finances: nextFinances,
      extensionOfferLedger: career.extensionOfferLedger.recordAttempt(attempt),
    );
    return ExtensionSubmissionResult(
      outcome: ExtensionSubmissionOutcome.accepted,
      reasonCode: preview.reasonCode,
      explanation: preview.explanation,
      career: nextCareer,
      preview: preview,
      attempt: attempt,
      acceptedContract: extensionContract,
    );
  }
}
