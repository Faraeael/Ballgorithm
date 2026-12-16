import '../models/contract_financials.dart';
import '../models/facility_state.dart';
import '../models/guaranteed_liability.dart';
import '../models/ids.dart';
import '../models/league.dart';
import '../models/player_contract.dart';
import '../models/release_ledger.dart';
import '../models/rookie_contract.dart';
import '../models/rookie_signing_ledger.dart';
import '../models/roster_category.dart';
import '../models/staff_commitment.dart';
import '../models/team_finances.dart';
import '../validation/validation_result.dart';
import 'financial_rules.dart';

/// The authoritative financial aggregate of one career.
///
/// One active [PlayerContract] per rostered player, one [ContractFinancials]
/// schedule per contract, one [TeamFinances] per franchise, plus explicit staff
/// and facility commitments. No other class may own salary money.
final class CareerFinances {
  CareerFinances._({
    required Map<String, PlayerContract> contracts,
    required Map<String, ContractFinancials> schedules,
    required Map<String, TeamFinances> teamFinances,
    required Map<String, StaffCommitment> staffCommitments,
    required Map<String, FacilityState> facilityByKey,
    required Map<String, GuaranteedLiability> guaranteedLiabilities,
    required Map<String, int> debtByTeam,
  }) : contracts = Map.unmodifiable(contracts),
       schedules = Map.unmodifiable(schedules),
       teamFinances = Map.unmodifiable(teamFinances),
       staffCommitments = Map.unmodifiable(staffCommitments),
       facilities = Map.unmodifiable(facilityByKey),
       guaranteedLiabilities = Map.unmodifiable(guaranteedLiabilities),
       debtByTeam = Map.unmodifiable(debtByTeam);

  factory CareerFinances({
    required Iterable<PlayerContract> contracts,
    required Iterable<ContractFinancials> schedules,
    required Iterable<TeamFinances> teamFinances,
    required Iterable<StaffCommitment> staffCommitments,
    required Iterable<FacilityState> facilities,
    Iterable<GuaranteedLiability> guaranteedLiabilities = const [],
    Map<String, int> debtByTeam = const {},
  }) {
    final issues = <ValidationIssue>[];
    final contractsById = <String, PlayerContract>{};
    for (final contract in contracts) {
      if (contractsById.containsKey(contract.id)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.contractDuplicate,
            path: 'finances.contracts',
            message: 'duplicate contract id ${contract.id}',
          ),
        );
      }
      contractsById[contract.id] = contract;
    }
    final schedulesById = <String, ContractFinancials>{};
    for (final schedule in schedules) {
      if (schedulesById.containsKey(schedule.contractId)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialDuplicate,
            path: 'finances.schedules',
            message: 'duplicate schedule for contract ${schedule.contractId}',
          ),
        );
      }
      schedulesById[schedule.contractId] = schedule;
    }
    final teamsById = <String, TeamFinances>{};
    for (final finances in teamFinances) {
      if (teamsById.containsKey(finances.teamId.value)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.teamFinances',
            message: 'duplicate finances for team ${finances.teamId.value}',
          ),
        );
      }
      teamsById[finances.teamId.value] = finances;
    }
    final staffById = <String, StaffCommitment>{};
    for (final staff in staffCommitments) {
      if (staffById.containsKey(staff.id)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialDuplicate,
            path: 'finances.staffCommitments',
            message: 'duplicate staff commitment ${staff.id}',
          ),
        );
      }
      staffById[staff.id] = staff;
    }
    final facilityByKey = <String, FacilityState>{};
    for (final facility in facilities) {
      final key = facilityKey(facility.teamId, facility.kind);
      if (facilityByKey.containsKey(key)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialDuplicate,
            path: 'finances.facilities',
            message:
                'duplicate ${facility.kind.jsonValue} facility for team '
                '${facility.teamId.value}',
          ),
        );
      }
      facilityByKey[key] = facility;
    }
    final liabilitiesById = <String, GuaranteedLiability>{};
    final seenLiabilityContracts = <String>{};
    for (final liability in guaranteedLiabilities) {
      if (liabilitiesById.containsKey(liability.id) ||
          !seenLiabilityContracts.add(liability.originalContractId)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialDuplicate,
            path: 'finances.guaranteedLiabilities',
            message:
                'duplicate guaranteed liability ${liability.id} / '
                '${liability.originalContractId}',
          ),
        );
      }
      liabilitiesById[liability.id] = liability;
    }
    final normalizedDebt = <String, int>{};
    for (final key in debtByTeam.keys.toList()..sort()) {
      final debt = debtByTeam[key]!;
      if (key.trim().isEmpty) {
        issues.add(
          const ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.debtByTeam',
            message: 'debtByTeam key must not be empty',
          ),
        );
      }
      if (debt < 0 || debt > FinancialRules.maximumBalance) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.moneyInvalid,
            path: 'finances.debtByTeam',
            message:
                'franchise debt for $key must be 0..${FinancialRules.maximumBalance}, got $debt',
          ),
        );
      }
      if (debt > 0) {
        normalizedDebt[key] = debt;
      }
    }
    ValidationResult(issues).throwIfInvalid();
    return CareerFinances._(
      contracts: contractsById,
      schedules: schedulesById,
      teamFinances: teamsById,
      staffCommitments: staffById,
      facilityByKey: facilityByKey,
      guaranteedLiabilities: liabilitiesById,
      debtByTeam: normalizedDebt,
    );
  }

  factory CareerFinances.fromJson(Map<String, dynamic> json) {
    final schemaVersion = json['schemaVersion'];
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > FinancialRules.financialSchemaVersion) {
      throw FormatException(
        'Unsupported financial schema version: $schemaVersion '
        '(supported: 1..${FinancialRules.financialSchemaVersion})',
      );
    }
    List<dynamic> requireList(String key) {
      final raw = json[key];
      if (raw is! List) {
        throw FormatException('Missing or invalid $key in finances');
      }
      return raw;
    }

    T parse<T>(
      Object? raw,
      T Function(Map<String, dynamic>) parser,
      String key,
    ) {
      if (raw is! Map<String, dynamic>) {
        throw FormatException('Malformed $key entry in finances');
      }
      return parser(raw);
    }

    final List<GuaranteedLiability> guaranteedLiabilities;
    final Map<String, int> debtByTeam;
    if (schemaVersion >= 2) {
      guaranteedLiabilities = [
        for (final raw in requireList('guaranteedLiabilities'))
          parse(raw, GuaranteedLiability.fromJson, 'guaranteedLiabilities'),
      ];
      final rawDebt = json['debtByTeam'];
      if (rawDebt is! Map<String, dynamic>) {
        throw const FormatException(
          'Missing or invalid debtByTeam in finances',
        );
      }
      debtByTeam = <String, int>{};
      for (final entry in rawDebt.entries) {
        if (entry.value is! int) {
          throw const FormatException('Malformed debtByTeam entry in finances');
        }
        final amount = entry.value as int;
        if (amount < 0 || amount > FinancialRules.maximumBalance) {
          throw FormatException(
            'Invalid debtByTeam amount $amount for ${entry.key}',
          );
        }
        debtByTeam[entry.key] = amount;
      }
    } else {
      if (json.containsKey('guaranteedLiabilities') ||
          json.containsKey('debtByTeam')) {
        throw const FormatException(
          'guaranteedLiabilities/debtByTeam not supported in financial schema v1',
        );
      }
      guaranteedLiabilities = const [];
      debtByTeam = const {};
    }

    return CareerFinances(
      contracts: [
        for (final raw in requireList('contracts'))
          parse(raw, PlayerContract.fromJson, 'contracts'),
      ],
      schedules: [
        for (final raw in requireList('schedules'))
          parse(raw, ContractFinancials.fromJson, 'schedules'),
      ],
      teamFinances: [
        for (final raw in requireList('teamFinances'))
          parse(raw, TeamFinances.fromJson, 'teamFinances'),
      ],
      staffCommitments: [
        for (final raw in requireList('staffCommitments'))
          parse(raw, StaffCommitment.fromJson, 'staffCommitments'),
      ],
      facilities: [
        for (final raw in requireList('facilities'))
          parse(raw, FacilityState.fromJson, 'facilities'),
      ],
      guaranteedLiabilities: guaranteedLiabilities,
      debtByTeam: debtByTeam,
    );
  }

  final Map<String, PlayerContract> contracts;
  final Map<String, ContractFinancials> schedules;
  final Map<String, TeamFinances> teamFinances;
  final Map<String, StaffCommitment> staffCommitments;

  /// Keyed by `facilityKey(teamId, kind)`.
  final Map<String, FacilityState> facilities;

  /// Durable guaranteed salary obligations for retired players.
  final Map<String, GuaranteedLiability> guaranteedLiabilities;

  /// Durable non-negative franchise debt balances, keyed by `teamId.value`.
  final Map<String, int> debtByTeam;

  int debtFor(TeamId teamId) => debtByTeam[teamId.value] ?? 0;

  static String facilityKey(TeamId teamId, FacilityKind kind) =>
      '${teamId.value}:${kind.jsonValue}';

  TeamFinances financesFor(TeamId teamId) =>
      teamFinances[teamId.value] ??
      (throw StateError('Missing finances for team ${teamId.value}'));

  static bool telemetryEnabled = false;
  static int telemetryContractForPlayer = 0;

  late final Map<String, PlayerContract> _contractsByPlayerId =
      _buildContractsByPlayerId();

  Map<String, PlayerContract> _buildContractsByPlayerId() {
    final map = <String, PlayerContract>{};
    for (final contract in contracts.values) {
      final existing = map[contract.playerId.value];
      if (existing == null || contract.startYear < existing.startYear) {
        map[contract.playerId.value] = contract;
      }
    }
    return Map.unmodifiable(map);
  }

  PlayerContract? contractForPlayer(PlayerId playerId) {
    if (telemetryEnabled) telemetryContractForPlayer++;
    return _contractsByPlayerId[playerId.value];
  }

  List<PlayerContract> contractsForPlayer(PlayerId playerId) {
    final list = contracts.values.where((c) => c.playerId == playerId).toList()
      ..sort((a, b) => a.startYear.compareTo(b.startYear));
    return List.unmodifiable(list);
  }

  PlayerContract? futureExtensionForPlayer(PlayerId playerId, int currentYear) {
    for (final contract in contractsForPlayer(playerId)) {
      if (contract.startYear > currentYear) return contract;
    }
    return null;
  }

  ContractFinancials? scheduleFor(String contractId) => schedules[contractId];

  Iterable<ContractFinancials> schedulesForTeam(TeamId teamId) =>
      schedules.values.where((schedule) => schedule.teamId == teamId);

  int activeStandardPayrollFor(TeamId teamId, int year) =>
      schedulesForTeam(teamId)
          .where((schedule) {
            final contract = contracts[schedule.contractId];
            return contract != null &&
                contract.category == RosterCategory.standard;
          })
          .fold<int>(
            0,
            (sum, schedule) => sum + (schedule.salaryForYear(year) ?? 0),
          );

  int guaranteedLiabilityCapFor(TeamId teamId, int year) =>
      guaranteedLiabilities.values
          .where(
            (liability) =>
                liability.teamId == teamId &&
                liability.originalCategory == RosterCategory.standard,
          )
          .fold<int>(
            0,
            (sum, liability) => sum + liability.salaryForYear(year),
          );

  int guaranteedLiabilityCashFor(TeamId teamId, int year) =>
      guaranteedLiabilities.values
          .where((liability) => liability.teamId == teamId)
          .fold<int>(
            0,
            (sum, liability) => sum + liability.salaryForYear(year),
          );

  int capPayrollFor(TeamId teamId, int year) =>
      activeStandardPayrollFor(teamId, year) +
      guaranteedLiabilityCapFor(teamId, year);

  int twoWayPayrollFor(TeamId teamId, int year) => schedulesForTeam(teamId)
      .where((schedule) {
        final contract = contracts[schedule.contractId];
        return contract != null && contract.category == RosterCategory.twoWay;
      })
      .fold<int>(
        0,
        (sum, schedule) => sum + (schedule.salaryForYear(year) ?? 0),
      );

  int cashPayrollFor(TeamId teamId, int year) =>
      activeStandardPayrollFor(teamId, year) +
      twoWayPayrollFor(teamId, year) +
      guaranteedLiabilityCashFor(teamId, year);

  int operatingCommitmentsFor(TeamId teamId) {
    var total = 0;
    for (final staff in staffCommitments.values) {
      if (staff.teamId == teamId) total += staff.annualCost;
    }
    for (final facility in facilities.values) {
      if (facility.teamId == teamId) total += facility.maintenancePerYear;
    }
    return total;
  }

  int projectedEndOfSeasonCash(TeamId teamId, int year) {
    final finances = financesFor(teamId);
    return finances.cash +
        finances.revenueBaseline -
        cashPayrollFor(teamId, year) -
        operatingCommitmentsFor(teamId);
  }

  /// Cross-record validation against the career state that owns this money.
  void validate({
    required League league,
    required RookieSigningLedger rookieSigningLedger,
    required int currentYear,
    Map<String, int> hardshipCapReliefByTeam = const {},
    Map<String, int> emergencyCapReliefByTeam = const {},
    Map<String, TeamId> tradeSigningTeams = const {},
    bool allowRolloverDeficit = false,
    ReleaseLedger? releaseLedger,
  }) {
    final issues = <ValidationIssue>[];
    final teamsById = {for (final team in league.teams) team.id.value: team};
    for (final entry in hardshipCapReliefByTeam.entries) {
      if (!teamsById.containsKey(entry.key) ||
          entry.value < 1 ||
          entry.value > FinancialRules.maximumGrandfatheredEmergencyOverage) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.hardshipCapRelief',
            message: 'invalid hardship relief for team ${entry.key}',
          ),
        );
      }
    }
    for (final entry in emergencyCapReliefByTeam.entries) {
      if (!teamsById.containsKey(entry.key) ||
          entry.value < 1 ||
          entry.value > 15 * 1200) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.emergencyCapRelief',
            message: 'invalid emergency receipt relief for team ${entry.key}',
          ),
        );
      }
    }

    void checkRecord(Iterable<ValidationIssue> recordIssues) =>
        issues.addAll(recordIssues);

    final contractsByPlayer = <String, List<PlayerContract>>{};
    for (final contract in contracts.values) {
      checkRecord(contract.validationIssues());
      contractsByPlayer
          .putIfAbsent(contract.playerId.value, () => <PlayerContract>[])
          .add(contract);
    }
    for (final entry in contractsByPlayer.entries) {
      final list = entry.value
        ..sort((a, b) => a.startYear.compareTo(b.startYear));
      for (var i = 1; i < list.length; i++) {
        final prev = list[i - 1];
        final curr = list[i];
        if (prev.startYear + prev.durationYears > curr.startYear) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.contractDuplicate,
              path: 'finances.contracts',
              message:
                  'player ${entry.key} has overlapping contracts '
                  '${prev.id} and ${curr.id}',
            ),
          );
        }
      }
    }
    for (final schedule in schedules.values) {
      checkRecord(schedule.validationIssues());
      if (!contracts.containsKey(schedule.contractId)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleMissing,
            path: 'finances.schedules',
            message: 'schedule ${schedule.contractId} has no matching contract',
          ),
        );
      }
    }
    for (final finances in teamFinances.values) {
      checkRecord(finances.validationIssues());
    }
    for (final staff in staffCommitments.values) {
      checkRecord(staff.validationIssues());
      if (!staff.isActiveIn(currentYear)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.staffInvalid,
            path: 'finances.staffCommitments',
            message:
                'staff commitment ${staff.id} is not active in year '
                '$currentYear',
          ),
        );
      }
    }
    for (final facility in facilities.values) {
      checkRecord(facility.validationIssues());
    }
    final activePlayerIds = {
      for (final c in contracts.values) c.playerId.value,
    };
    for (final liability in guaranteedLiabilities.values) {
      checkRecord(liability.validationIssues());
      if (!teamsById.containsKey(liability.teamId.value)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.guaranteedLiabilities',
            message:
                'guaranteed liability ${liability.id} references unknown team '
                '${liability.teamId.value}',
          ),
        );
      }
      if (contracts.containsKey(liability.originalContractId) ||
          (liability.origin == LiabilityOrigin.retirement &&
              activePlayerIds.contains(liability.playerId.value))) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialDuplicate,
            path: 'finances.guaranteedLiabilities',
            message:
                'guaranteed liability ${liability.id} duplicates active '
                'contract ${liability.originalContractId}',
          ),
        );
      }
    }
    for (final entry in debtByTeam.entries) {
      if (!teamsById.containsKey(entry.key)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.debtByTeam',
            message: 'debt entry references unknown team ${entry.key}',
          ),
        );
      }
      if (entry.value < 0 || entry.value > FinancialRules.maximumBalance) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.moneyInvalid,
            path: 'finances.debtByTeam',
            message: 'invalid debt ${entry.value} for team ${entry.key}',
          ),
        );
      }
      final tf = teamFinances[entry.key];
      if (entry.value > 0 && tf != null && tf.cash > 0) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.moneyInvalid,
            path: 'finances.debtByTeam',
            message:
                'team ${entry.key} cannot hold both positive cash and debt',
          ),
        );
      }
    }

    for (final team in league.teams) {
      if (!teamFinances.containsKey(team.id.value)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.teamFinances',
            message: 'missing finances for team ${team.id.value}',
          ),
        );
      }
    }
    for (final teamId in teamFinances.keys) {
      if (!teamsById.containsKey(teamId)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.teamFinances',
            message: 'finances reference unknown team $teamId',
          ),
        );
      }
    }
    for (final staff in staffCommitments.values) {
      if (!teamsById.containsKey(staff.teamId.value)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.staffInvalid,
            path: 'finances.staffCommitments',
            message:
                'staff commitment references unknown team '
                '${staff.teamId.value}',
          ),
        );
      }
    }
    for (final facility in facilities.values) {
      if (!teamsById.containsKey(facility.teamId.value)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.facilityInvalid,
            path: 'finances.facilities',
            message:
                'facility references unknown team '
                '${facility.teamId.value}',
          ),
        );
      }
    }

    // Roster ownership: exactly one active contract per player.
    final contractByPlayer = <String, List<PlayerContract>>{};
    for (final contract in contracts.values) {
      (contractByPlayer[contract.playerId.value] ??= []).add(contract);
    }
    final rosterCategoryByPlayer = <String, RosterCategory>{};
    final rosterTeamByPlayer = <String, TeamId>{};
    for (final team in league.teams) {
      for (final player in team.players) {
        rosterCategoryByPlayer[player.id.value] = team.roster.categoryOf(
          player.id,
        );
        rosterTeamByPlayer[player.id.value] = team.id;
      }
    }
    for (final playerId in rosterCategoryByPlayer.keys) {
      final candidates = (contractByPlayer[playerId] ?? const [])
          .where((contract) => contract.isActiveIn(currentYear))
          .toList();
      if (candidates.length != 1) {
        issues.add(
          ValidationIssue(
            code: candidates.isEmpty
                ? ValidationCode.contractMissing
                : ValidationCode.contractDuplicate,
            path: 'finances.contracts',
            message:
                'player $playerId must have exactly one active contract '
                'in year $currentYear, found ${candidates.length}',
          ),
        );
      }
    }
    for (final entry in contractByPlayer.entries) {
      final hasActiveContract = entry.value.any(
        (contract) => contract.isActiveIn(currentYear),
      );
      if (hasActiveContract && !rosterCategoryByPlayer.containsKey(entry.key)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialOwnershipMismatch,
            path: 'finances.contracts',
            message:
                'active contract for player ${entry.key} outside any roster',
          ),
        );
      }
    }

    final ledgerByPlayer = {
      for (final contract in rookieSigningLedger.contracts.values)
        contract.playerId.value: contract,
    };
    final ledgerByRookieId = {
      for (final contract in rookieSigningLedger.contracts.values)
        contract.id: contract,
    };
    final linkedRookieContracts = <String>{};

    for (final contract in contracts.values) {
      final playerId = contract.playerId.value;
      final rosterTeam = rosterTeamByPlayer[playerId];
      final rosterCategory = rosterCategoryByPlayer[playerId];
      final schedule = schedules[contract.id];
      if (schedule == null) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleMissing,
            path: 'finances.schedules',
            message: 'contract ${contract.id} has no financial schedule',
          ),
        );
        continue;
      }
      if (rosterTeam == null || rosterCategory == null) {
        continue;
      }
      if (contract.teamId != rosterTeam) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialOwnershipMismatch,
            path: 'finances.contracts',
            message:
                'contract ${contract.id} team ${contract.teamId.value} does '
                'not match roster team ${rosterTeam.value}',
          ),
        );
      }
      if (contract.category != rosterCategory) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialOwnershipMismatch,
            path: 'finances.contracts',
            message:
                'contract ${contract.id} category ${contract.category.jsonValue} '
                'does not match roster category ${rosterCategory.jsonValue}',
          ),
        );
      }
      if (contract.source == ContractSource.extension &&
          contract.startYear > currentYear) {
        final playerContracts = contractsByPlayer[playerId] ?? const [];
        final hasValidActive = playerContracts.any(
          (active) =>
              active.id != contract.id &&
              active.isActiveIn(currentYear) &&
              active.startYear + active.durationYears == contract.startYear,
        );
        if (!hasValidActive) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.contractInvalid,
              path: 'finances.contracts',
              message:
                  'future extension ${contract.id} must immediately follow '
                  'an active contract in year $currentYear',
            ),
          );
        }
      } else if (!contract.isActiveIn(currentYear)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.contractInvalid,
            path: 'finances.contracts',
            message:
                'contract ${contract.id} is not active in year $currentYear',
          ),
        );
      }
      if (schedule.playerId != contract.playerId ||
          schedule.teamId != contract.teamId ||
          schedule.source != contract.source) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialOwnershipMismatch,
            path: 'finances.schedules',
            message:
                'schedule ${schedule.contractId} metadata does not match '
                'its contract',
          ),
        );
      }
      if (contract.category == RosterCategory.standard &&
          (schedule.guaranteedYears < 1 ||
              schedule.guaranteedYears > schedule.annualSalaries.length)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleInvalid,
            path: 'finances.schedules',
            message:
                'standard contract ${contract.id} guaranteedYears must be in '
                '1..${schedule.annualSalaries.length}, '
                'got ${schedule.guaranteedYears}',
          ),
        );
      }
      if (schedule.durationYears != contract.durationYears ||
          schedule.signedYear != contract.startYear) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleInvalid,
            path: 'finances.schedules',
            message:
                'schedule ${schedule.contractId} length/start year does not '
                'match contract duration/start year',
          ),
        );
      }
      if (contract.category == RosterCategory.standard &&
          schedule.guaranteedYears != schedule.durationYears) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleInvalid,
            path: 'finances.schedules',
            message: 'v1 requires full guarantees for ${schedule.contractId}',
          ),
        );
      }
      _validateSalaries(
        issues: issues,
        contract: contract,
        schedule: schedule,
        rookieContract: ledgerByPlayer[playerId],
      );
      if (contract.source == ContractSource.rookie) {
        final rookieId = contract.rookieContractId;
        final rookie = rookieId == null ? null : ledgerByRookieId[rookieId];
        if (rookie == null) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.rookieLinkMismatch,
              path: 'finances.contracts',
              message:
                  'rookie contract ${contract.id} has no matching historical '
                  'RookieContract',
            ),
          );
        } else {
          linkedRookieContracts.add(rookie.id);
          if (rookie.playerId != contract.playerId ||
              rookie.teamId !=
                  (tradeSigningTeams[contract.id] ?? contract.teamId) ||
              rookie.category != contract.category ||
              rookie.startYear != contract.startYear ||
              rookie.durationYears != contract.durationYears) {
            issues.add(
              ValidationIssue(
                code: ValidationCode.rookieLinkMismatch,
                path: 'finances.contracts',
                message:
                    'rookie contract ${contract.id} does not preserve '
                    'RookieContract ${rookie.id}',
              ),
            );
          }
        }
      }
    }

    for (final rookie in rookieSigningLedger.contracts.values) {
      if (rookie.startYear > currentYear) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.rookieLinkMismatch,
            path: 'finances.contracts',
            message:
                'signed RookieContract ${rookie.id} starts in future year '
                '${rookie.startYear} > $currentYear',
          ),
        );
        continue;
      }
      final isStillActive =
          currentYear >= rookie.startYear &&
          currentYear < rookie.startYear + rookie.durationYears;
      final wasReleased =
          releaseLedger?.records.any(
            (r) =>
                r.playerId == rookie.playerId &&
                r.seasonYear >= rookie.startYear,
          ) ??
          false;
      if (isStillActive &&
          !wasReleased &&
          !linkedRookieContracts.contains(rookie.id)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.rookieLinkMismatch,
            path: 'finances.contracts',
            message:
                'signed RookieContract ${rookie.id} has no linked '
                'PlayerContract',
          ),
        );
      }
    }

    for (final team in league.teams) {
      final finances = teamFinances[team.id.value];
      if (finances == null) continue;
      if (finances.season != currentYear) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.financialTeamInvalid,
            path: 'finances.teamFinances',
            message:
                'team ${team.id.value} finances season ${finances.season} '
                'does not match career year $currentYear',
          ),
        );
      }
      final capPayroll = capPayrollFor(team.id, currentYear);
      final hardshipRelief = hardshipCapReliefByTeam[team.id.value] ?? 0;
      final emergencyRelief = emergencyCapReliefByTeam[team.id.value] ?? 0;
      if (finances.capGrandfathered) {
        if (hardshipRelief >
            FinancialRules.maximumGrandfatheredEmergencyOverage) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.capBreach,
              path: 'finances.hardshipCapRelief',
              message: 'grandfathered emergency relief exceeds 1600 CU',
            ),
          );
        }
        final allowedGrandfatheredCap =
            finances.grandfatheredPayroll +
            (hardshipRelief > 0
                ? hardshipRelief
                : FinancialRules.maximumReliefOverage) +
            emergencyRelief;
        if (capPayroll > allowedGrandfatheredCap) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.capBreach,
              path: 'finances.teamFinances',
              message:
                  'team ${team.id.value} grandfathered payroll $capPayroll '
                  'exceeds authorized limit $allowedGrandfatheredCap',
            ),
          );
        }
      } else {
        if (finances.capException + hardshipRelief >
            FinancialRules.maximumCombinedHardshipOverage) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.capBreach,
              path: 'finances.hardshipCapRelief',
              message: 'combined cap overage exceeds 1000 CU',
            ),
          );
        }
        if (capPayroll >
            FinancialRules.salaryCap +
                finances.capException +
                hardshipRelief +
                emergencyRelief) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.capBreach,
              path: 'finances.teamFinances',
              message:
                  'team ${team.id.value} cap payroll $capPayroll '
                  'exceeds cap ${FinancialRules.salaryCap} plus '
                  'relief ${finances.capException + hardshipRelief + emergencyRelief}',
            ),
          );
        }
      }
      final twoWayPayroll = twoWayPayrollFor(team.id, currentYear);
      final cashPayroll =
          capPayroll +
          twoWayPayroll +
          guaranteedLiabilityCashFor(team.id, currentYear) -
          guaranteedLiabilityCapFor(team.id, currentYear);
      final operating = operatingCommitmentsFor(team.id);
      if (operating > finances.operatingBudget) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.budgetBreach,
            path: 'finances.teamFinances',
            message:
                'team ${team.id.value} operating commitments $operating '
                'exceed budget ${finances.operatingBudget}',
          ),
        );
      }
      final projected =
          finances.cash -
          debtFor(team.id) +
          finances.revenueBaseline -
          cashPayroll -
          operating;
      if (!allowRolloverDeficit && projected < 0) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.cashInsufficient,
            path: 'finances.teamFinances',
            message:
                'team ${team.id.value} projected year-$currentYear cash '
                '$projected is negative',
          ),
        );
      }
    }

    ValidationResult(issues).throwIfInvalid();
  }

  void _validateSalaries({
    required List<ValidationIssue> issues,
    required PlayerContract contract,
    required ContractFinancials schedule,
    required RookieContract? rookieContract,
  }) {
    final salaries = schedule.annualSalaries;
    if (contract.category == RosterCategory.twoWay) {
      for (var i = 0; i < salaries.length; i++) {
        if (salaries[i] != FinancialRules.twoWaySalary) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.scheduleInvalid,
              path: 'finances.schedules',
              message:
                  'two-way salary ${salaries[i]} in ${schedule.contractId} '
                  'must be ${FinancialRules.twoWaySalary}',
            ),
          );
        }
      }
    } else {
      for (var i = 0; i < salaries.length; i++) {
        if (salaries[i] < FinancialRules.minimumSalary ||
            salaries[i] > FinancialRules.maximumSalary) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.salaryOutOfBounds,
              path: 'finances.schedules',
              message:
                  'salary ${salaries[i]} in ${schedule.contractId} is outside '
                  '${FinancialRules.minimumSalary}..'
                  '${FinancialRules.maximumSalary}',
            ),
          );
        }
      }
      for (var i = 1; i < salaries.length; i++) {
        final expectedRaise = FinancialRules.raiseStandardSalary(
          salaries[i - 1],
        );
        if (salaries[i] != expectedRaise) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.scheduleInvalid,
              path: 'finances.schedules',
              message:
                  'salary year ${i + 1} in ${schedule.contractId} must apply '
                  'the 5% raise ($expectedRaise)',
            ),
          );
        }
      }
    }

    if (contract.source == ContractSource.legacy) {
      if (contract.durationYears > 2) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.contractInvalid,
            path: 'finances.contracts',
            message:
                'legacy contract ${contract.id} duration must be 1 or 2, '
                'got ${contract.durationYears}',
          ),
        );
      }
      if (contract.category == RosterCategory.standard &&
          !FinancialRules.legacyBootstrapSalaries.contains(salaries.first)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleInvalid,
            path: 'finances.schedules',
            message:
                'legacy contract ${contract.id} year one salary '
                '${salaries.first} is not an approved bootstrap value',
          ),
        );
      }
    }

    if (contract.source == ContractSource.rookie && rookieContract != null) {
      final expected = contract.category == RosterCategory.twoWay
          ? FinancialRules.twoWaySchedule(contract.durationYears)
          : FinancialRules.standardSchedule(
              FinancialRules.rookieSalaryForPick(rookieContract.overallPick),
              contract.durationYears,
            );
      if (expected.length != salaries.length) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.scheduleInvalid,
            path: 'finances.schedules',
            message:
                'schedule ${schedule.contractId} must contain '
                '${expected.length} years',
          ),
        );
      } else {
        for (var i = 0; i < expected.length; i++) {
          if (expected[i] != salaries[i]) {
            issues.add(
              ValidationIssue(
                code: ValidationCode.scheduleInvalid,
                path: 'finances.schedules',
                message:
                    'salary year ${i + 1} in ${schedule.contractId} must be '
                    '${expected[i]}, got ${salaries[i]}',
              ),
            );
          }
        }
      }
    }
  }

  /// Deterministic canonical JSON: every list is sorted by its stable key.
  Map<String, Object?> toJson() {
    final contractList = contracts.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final scheduleList = schedules.values.toList()
      ..sort((a, b) => a.contractId.compareTo(b.contractId));
    final teamList = teamFinances.values.toList()
      ..sort((a, b) => a.teamId.value.compareTo(b.teamId.value));
    final staffList = staffCommitments.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final facilityList = facilities.values.toList()
      ..sort((a, b) {
        final byTeam = a.teamId.value.compareTo(b.teamId.value);
        return byTeam != 0 ? byTeam : a.kind.index.compareTo(b.kind.index);
      });
    final liabilityList = guaranteedLiabilities.values.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final sortedDebtKeys = debtByTeam.keys.toList()..sort();
    return {
      'schemaVersion': FinancialRules.financialSchemaVersion,
      'teamFinances': [for (final entry in teamList) entry.toJson()],
      'contracts': [for (final entry in contractList) entry.toJson()],
      'schedules': [for (final entry in scheduleList) entry.toJson()],
      'staffCommitments': [for (final entry in staffList) entry.toJson()],
      'facilities': [for (final entry in facilityList) entry.toJson()],
      'guaranteedLiabilities': [
        for (final entry in liabilityList) entry.toJson(),
      ],
      'debtByTeam': {for (final key in sortedDebtKeys) key: debtByTeam[key]!},
    };
  }
}
