import 'dart:convert';

import 'package:simulation_core/simulation_core.dart';
import 'package:simulation_core/src/career/trade_service.dart';
import 'package:simulation_core/src/career/trade_valuation.dart';

import 'career_season_fixtures.dart';

const _userTeamId = TeamId('team-1');
const _defaultSeed = 20261028;

GmCareer? _cachedY1Regular;
GmCareer? _cachedY2Offseason;
GmCareer? _cachedY2Season;
List<BenchmarkCaseOutcome>? _cachedOutcomes;

final class BenchmarkCaseSpec {
  const BenchmarkCaseSpec({
    required this.caseId,
    required this.group,
    required this.title,
    required this.basketballQuestion,
    required this.before,
    required this.proposal,
    required this.evaluatingTeamId,
    required this.isStructurallyLegal,
    this.expectedStructuralRejection,
    this.note = '',
  });

  final String caseId;
  final String group;
  final String title;
  final String basketballQuestion;
  final GmCareer before;
  final PlayerTradeProposal proposal;
  final TeamId evaluatingTeamId;
  final bool isStructurallyLegal;
  final PlayerTradeRejection? expectedStructuralRejection;
  final String note;
}

final class BenchmarkCaseOutcome {
  const BenchmarkCaseOutcome({
    required this.spec,
    required this.blindScenario,
    required this.engineResult,
  });

  final BenchmarkCaseSpec spec;
  final Map<String, Object?> blindScenario;
  final Map<String, Object?> engineResult;
}

/// Deterministic Year-1 regular season (no seasonHistory -> preSeasonStarterStrength
/// before Round 10, currentRegularSeasonStandings at Round 10+).
GmCareer cachedBaseYear1Season() => _cachedY1Regular ??= buildBenchLeague(
  seed: _defaultSeed,
  userSituation: FranchiseSituation.playIn,
);

/// Deterministic Year-2 opening offseason (pre-draft, prior season history present).
GmCareer cachedBaseYear2Offseason() {
  if (_cachedY2Offseason != null) return _cachedY2Offseason!;
  final y1Done = completeSeason(cachedBaseYear1Season());
  // Preserve pre-ALPHA-04 frozen ALPHA-02B trade-valuation benchmark baseline.
  return _cachedY2Offseason = const SeasonRolloverService()
      .prepareArchiveAndRollover(current: y1Done, applyPlayerDevelopment: false)
      .rolloverResult
      .nextCareer;
}

/// Deterministic Year-2 regular season (post-draft, H = [3, 4, 5, 6],
/// prior Year-1 standings determine strategies and pre-Round-10 pick ranks).
GmCareer cachedBaseYear2Season() {
  if (_cachedY2Season != null) return _cachedY2Season!;
  final y2Pre = cachedBaseYear2Offseason();
  const draft = DraftExecutionService();
  const aiSigning = RookieAiSigningService();
  const signing = RookieSigningService();
  var next = draft.startDraft(y2Pre);
  while (!next.draftExecutionState.isCompleted) {
    if (next.draftExecutionState.isHumanTurn(
      order: next.draftOrder,
      userTeamId: next.userFranchiseId,
    )) {
      final prospect = next.draftExecutionState
          .availableProspects(next.draftClass)
          .first;
      next = draft.makeHumanSelection(career: next, prospectId: prospect.id);
    } else {
      next = draft.executeAiSelection(next);
    }
  }
  next = aiSigning.initialize(next);
  while (aiSigning.pendingRights(next).isNotEmpty) {
    next = aiSigning.applyNextDecision(next);
  }
  for (final rights in next.unsignedDraftRights) {
    if (rights.owningTeamId != next.userFranchiseId) continue;
    if (next.userTeam.roster.standardCount < RosterRules.maxOffseasonStandard) {
      next = signing.signDraftedRookie(
        career: next,
        teamId: next.userFranchiseId,
        prospectId: rights.prospectId,
        category: RosterCategory.standard,
        durationYears: 2,
      );
    }
  }
  next = _skipAiContractCheckpoints(next);
  next = clearOffseason(next);
  return _cachedY2Season = scheduledSeason(next);
}

/// Builds a configurable deterministic league fixture with optional rating, age,
/// contract, and round overrides.
GmCareer buildBenchLeague({
  required int seed,
  FranchiseSituation userSituation = FranchiseSituation.playIn,
  bool completeDraftAndSignings = true,
  bool enterRegularSeason = true,
  int completedRounds = 0,
  Map<String, int> teamBaseOveralls = const {},
  Map<PlayerId, int> customRatings = const {},
  Map<PlayerId, int> customAges = const {},
  Map<String, List<int>> customAnnualSalaries = const {},
  Map<String, int> customGuaranteedYears = const {},
}) {
  var career = !completeDraftAndSignings && !enterRegularSeason
      ? GmCareer.fromSetupResult(
          const CareerSetupService().generate(
            CareerSetupRequest(
              selectedTeamId: _userTeamId,
              selectedSituation: userSituation,
              seed: seed,
            ),
          ),
          id: 'bench-offseason-$seed-${userSituation.name}',
        )
      : preFreeAgencyOffseason(
          teamId: _userTeamId.value,
          seed: seed,
          situation: userSituation,
        );
  if (completeDraftAndSignings) {
    career = clearOffseason(_skipAiContractCheckpoints(career));
  }
  if (enterRegularSeason) {
    career = scheduledSeason(career);
  }
  if (completedRounds > 0) {
    career = completedRegularSeasonThrough(
      career,
      completedRounds: completedRounds,
    );
  }
  if (teamBaseOveralls.isNotEmpty ||
      customRatings.isNotEmpty ||
      customAges.isNotEmpty ||
      customAnnualSalaries.isNotEmpty ||
      customGuaranteedYears.isNotEmpty) {
    career = customizeBenchCareer(
      career,
      teamBaseOveralls: teamBaseOveralls,
      ratings: customRatings,
      ages: customAges,
      salaries: customAnnualSalaries,
      guarantees: customGuaranteedYears,
    );
  }
  return career;
}

GmCareer _skipAiContractCheckpoints(GmCareer career) {
  final existingKeys = {for (final c in career.aiContractCheckpoints) c.key};
  return career.copyWith(
    aiContractCheckpoints: [
      ...career.aiContractCheckpoints,
      for (final kind in AiContractCheckpointKind.values)
        if (!existingKeys.contains('${career.currentYear}:${kind.jsonValue}'))
          AiContractCheckpoint(
            seasonYear: career.currentYear,
            kind: kind,
            disposition: AiContractCheckpointDisposition.skippedByMigration,
          ),
    ],
  );
}

GmCareer customizeBenchCareer(
  GmCareer career, {
  Map<String, int> teamBaseOveralls = const {},
  Map<PlayerId, int> ratings = const {},
  Map<PlayerId, int> ages = const {},
  Map<String, List<int>> salaries = const {},
  Map<String, int> guarantees = const {},
}) {
  int defaultOverallForTeam(TeamId id) {
    if (teamBaseOveralls.containsKey(id.value)) {
      return teamBaseOveralls[id.value]!;
    }
    final numId = int.tryParse(id.value.replaceFirst('team-', '')) ?? 15;
    if (numId <= 8) return 85 - numId;
    if (numId <= 16) return 84 - numId;
    if (numId <= 25) return 83 - numId;
    return 81 - numId;
  }

  final ratingByPlayer = <PlayerId, int>{};
  final updatedTeams = [
    for (final team in career.league.teams)
      team.copyWith(
        roster: Roster([
          for (final player in team.players)
            () {
              final target =
                  ratings[player.id] ??
                  (teamBaseOveralls.isNotEmpty
                      ? defaultOverallForTeam(team.id)
                      : player.attributes.overallRating);
              ratingByPlayer[player.id] = target;
              return Player(
                id: player.id,
                firstName: player.firstName,
                lastName: player.lastName,
                position: player.position,
                attributes: PlayerAttributes(
                  insideScoring: target,
                  midrange: target,
                  threePoint: target,
                  freeThrow: target,
                  passing: target,
                  ballHandling: target,
                  perimeterDefense: target,
                  interiorDefense: target,
                  rebounding: target,
                  athleticism: target,
                  stamina: target,
                  basketballIQ: target,
                ),
              );
            }(),
        ], categories: team.roster.categories),
      ),
  ];

  final updatedProfiles = {
    for (final entry in career.careerProfiles.profiles.entries)
      entry.key: PlayerCareerProfile(
        playerId: entry.value.playerId,
        age: ages[entry.value.playerId] ?? entry.value.age,
        potential:
            (ratingByPlayer[entry.value.playerId] ?? entry.value.potential) >
                entry.value.potential
            ? ratingByPlayer[entry.value.playerId]!
            : entry.value.potential,
        trajectory: entry.value.trajectory,
      ),
  };

  var updated = career.copyWith(
    league: League.create(
      id: career.league.id,
      name: career.league.name,
      config: career.league.config,
      teams: updatedTeams,
      enforceRosterSize: false,
      enforcePositionCoverage: false,
    ),
    careerProfiles: LeagueCareerProfiles(
      schemaVersion: career.careerProfiles.schemaVersion,
      leagueSeed: career.careerProfiles.leagueSeed,
      profiles: updatedProfiles,
    ),
  );
  if (salaries.isNotEmpty || guarantees.isNotEmpty) {
    updated = _applyFinancesOverrides(
      updated,
      customAnnualSalaries: salaries,
      customGuaranteedYears: guarantees,
    );
  }
  return updated;
}

GmCareer _applyFinancesOverrides(
  GmCareer career, {
  Map<String, List<int>> customAnnualSalaries = const {},
  Map<String, int> customGuaranteedYears = const {},
}) {
  final finances = career.finances;
  final overriddenPlayerIds = {
    for (final contract in finances.contracts.values)
      if (customAnnualSalaries.containsKey(contract.id) ||
          customGuaranteedYears.containsKey(contract.id))
        contract.playerId,
  };
  final updatedContracts = <PlayerContract>[];
  final updatedSchedules = <ContractFinancials>[];
  for (final contract in finances.contracts.values) {
    final schedule = finances.scheduleFor(contract.id)!;
    final hasOverride =
        customAnnualSalaries.containsKey(contract.id) ||
        customGuaranteedYears.containsKey(contract.id);
    if (!hasOverride) {
      if (contract.source == ContractSource.extension &&
          overriddenPlayerIds.contains(contract.playerId)) {
        continue;
      }
      updatedContracts.add(contract);
      updatedSchedules.add(schedule);
      continue;
    }
    final requested =
        customAnnualSalaries[contract.id] ?? schedule.annualSalaries;
    final duration = requested.length.clamp(1, 4);
    final annuals = FinancialRules.standardSchedule(requested.first, duration);
    final guaranteedYears = (customGuaranteedYears[contract.id] ?? duration)
        .clamp(1, duration);
    updatedContracts.add(
      PlayerContract(
        id: contract.id,
        playerId: contract.playerId,
        teamId: contract.teamId,
        category: contract.category,
        startYear: career.currentYear,
        durationYears: duration,
        source: ContractSource.freeAgent,
      ),
    );
    updatedSchedules.add(
      ContractFinancials(
        contractId: schedule.contractId,
        playerId: schedule.playerId,
        teamId: schedule.teamId,
        annualSalaries: annuals,
        guaranteedYears: guaranteedYears,
        source: ContractSource.freeAgent,
        signedYear: career.currentYear,
      ),
    );
  }
  return career.copyWith(
    finances: CareerFinances(
      contracts: updatedContracts,
      schedules: updatedSchedules,
      teamFinances: finances.teamFinances.values,
      staffCommitments: finances.staffCommitments.values,
      facilities: finances.facilities.values,
      guaranteedLiabilities: finances.guaranteedLiabilities.values,
      debtByTeam: finances.debtByTeam,
    ),
  );
}

/// Transfers a future pick (`draftYear <= 5`) from its current owner to [newOwner]
/// via valid Year-1 `TradeRecord` provenance on a Year-2 career (`currentYear == 2`).
/// Bundles multiple picks per counterparty automatically to stay within sacrificial R2 slots.
GmCareer transferFuturePick(
  GmCareer career, {
  required int draftYear,
  required int round,
  required TeamId originalOwner,
  required TeamId newOwner,
}) => transferFuturePicksBatch(career, [
  (
    draftYear: draftYear,
    round: round,
    originalOwner: originalOwner,
    newOwner: newOwner,
  ),
]);

GmCareer transferFuturePicksBatch(
  GmCareer career,
  List<({int draftYear, int round, TeamId originalOwner, TeamId newOwner})>
  transfers,
) {
  if (career.currentYear < 2) {
    throw StateError('transferFuturePicksBatch requires currentYear >= 2');
  }
  var picks = career.futureDraftPicks.picks.toList();
  final history = career.tradeHistory.toList();
  final usedKeysY1 = <String>{
    for (final r in history)
      if (r.seasonYear == 1)
        for (final a in r.assets) a.canonicalKey,
  };

  FutureDraftPick findPick(int draftYear, int round, TeamId orig) =>
      picks.firstWhere(
        (p) =>
            p.draftYear == draftYear &&
            p.round == round &&
            p.originalOwnerTeamId == orig,
      );

  void applyPickMove(FutureDraftPick pick, TeamId to) {
    picks = [
      for (final p in picks)
        if (p.logicalId == pick.logicalId) p.transferTo(to) else p,
    ];
  }

  FutureDraftPick? pickUnusedR2OwnedBy(TeamId owner) {
    for (final y in [5, 4, 3]) {
      final candidate = picks
          .where(
            (p) =>
                p.draftYear == y &&
                p.round == 2 &&
                p.originalOwnerTeamId == owner &&
                p.currentOwnerTeamId == owner,
          )
          .firstOrNull;
      if (candidate != null &&
          !usedKeysY1.contains(
            'futurePick:${candidate.draftYear}:r2:${candidate.originalOwnerTeamId.value}',
          )) {
        return candidate;
      }
    }
    return null;
  }

  // Pass 1: move any pick whose currentOwner != _userTeamId to _userTeamId
  // (or directly if currentOwner == newOwner already). Group by currentOwner!
  final toUserBySender = <TeamId, List<FutureDraftPick>>{};
  for (final req in transfers) {
    final p = findPick(req.draftYear, req.round, req.originalOwner);
    if (p.currentOwnerTeamId == req.newOwner) continue;
    if (p.currentOwnerTeamId != _userTeamId) {
      toUserBySender.putIfAbsent(p.currentOwnerTeamId, () => []).add(p);
    }
  }
  for (final entry in toUserBySender.entries) {
    final sender = entry.key;
    final bundle = entry.value;
    final dummy = pickUnusedR2OwnedBy(_userTeamId);
    if (dummy == null) {
      throw StateError(
        'No unused sacrificial R2 remaining on ${_userTeamId.value}',
      );
    }
    final assets = <TradeAssetTransfer>[
      for (final p in bundle)
        TradeAssetTransfer.futurePick(
          draftYear: p.draftYear,
          round: p.round,
          originalOwner: p.originalOwnerTeamId,
          from: sender,
          to: _userTeamId,
        ),
      TradeAssetTransfer.futurePick(
        draftYear: dummy.draftYear,
        round: 2,
        originalOwner: dummy.originalOwnerTeamId,
        from: _userTeamId,
        to: sender,
      ),
    ];
    for (final p in bundle) {
      applyPickMove(p, _userTeamId);
      usedKeysY1.add(
        'futurePick:${p.draftYear}:r${p.round}:${p.originalOwnerTeamId.value}',
      );
    }
    applyPickMove(dummy, sender);
    usedKeysY1.add(
      'futurePick:${dummy.draftYear}:r2:${dummy.originalOwnerTeamId.value}',
    );
    history.add(
      TradeRecord(
        seasonYear: 1,
        sequence: history.length + 1,
        phase: CareerPhase.regularSeason,
        completedRounds: 0,
        firstTeam: _userTeamId,
        secondTeam: sender,
        assets: assets,
        firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
      ),
    );
  }

  // Pass 2: move any pick now on _userTeamId whose target is != _userTeamId. Group by target!
  final fromUserByReceiver = <TeamId, List<FutureDraftPick>>{};
  for (final req in transfers) {
    if (req.newOwner == _userTeamId) continue;
    final p = findPick(req.draftYear, req.round, req.originalOwner);
    if (p.currentOwnerTeamId != req.newOwner) {
      fromUserByReceiver.putIfAbsent(req.newOwner, () => []).add(p);
    }
  }
  for (final entry in fromUserByReceiver.entries) {
    final receiver = entry.key;
    final bundle = entry.value;
    final dummy = pickUnusedR2OwnedBy(receiver);
    if (dummy == null) {
      throw StateError(
        'No unused sacrificial R2 remaining on ${receiver.value}',
      );
    }
    final assets = <TradeAssetTransfer>[
      for (final p in bundle)
        TradeAssetTransfer.futurePick(
          draftYear: p.draftYear,
          round: p.round,
          originalOwner: p.originalOwnerTeamId,
          from: _userTeamId,
          to: receiver,
        ),
      TradeAssetTransfer.futurePick(
        draftYear: dummy.draftYear,
        round: 2,
        originalOwner: dummy.originalOwnerTeamId,
        from: receiver,
        to: _userTeamId,
      ),
    ];
    for (final p in bundle) {
      applyPickMove(p, receiver);
      usedKeysY1.add(
        'futurePick:${p.draftYear}:r${p.round}:${p.originalOwnerTeamId.value}',
      );
    }
    applyPickMove(dummy, _userTeamId);
    usedKeysY1.add(
      'futurePick:${dummy.draftYear}:r2:${dummy.originalOwnerTeamId.value}',
    );
    history.add(
      TradeRecord(
        seasonYear: 1,
        sequence: history.length + 1,
        phase: CareerPhase.regularSeason,
        completedRounds: 0,
        firstTeam: _userTeamId,
        secondTeam: receiver,
        assets: assets,
        firstTeamImpact: (capPayrollDelta: 0, cashPayrollDelta: 0),
      ),
    );
  }

  return career.copyWith(
    futureDraftPicks: FutureDraftPickInventory(picks: picks),
    tradeHistory: history,
  );
}

PlayerTradeAsset _playerAsset(GmCareer career, Player player) => (
  playerId: player.id,
  contractId: career.finances.contractForPlayer(player.id)!.id,
);

FutureDraftPickTradeAsset _futureAsset(
  GmCareer career, {
  required int draftYear,
  required int round,
  required TeamId originalOwner,
}) {
  final pick = career.futureDraftPicks.pickFor(
    draftYear: draftYear,
    round: round,
    originalOwnerTeamId: originalOwner,
  )!;
  return (
    draftYear: draftYear,
    round: round,
    originalOwner: originalOwner,
    expectedOwner: pick.currentOwnerTeamId,
  );
}

Team _team(GmCareer career, TeamId id) =>
    career.league.teams.firstWhere((t) => t.id == id);

Player _nthStandard(GmCareer career, TeamId teamId, int index) {
  final legacy = _team(career, teamId).roster.standardPlayers
      .where(
        (p) =>
            career.finances.contractForPlayer(p.id)?.source ==
            ContractSource.legacy,
      )
      .toList();
  return legacy.length > index
      ? legacy[index]
      : _team(career, teamId).roster.standardPlayers[index];
}

Player _legacyMatchingPos(GmCareer career, TeamId teamId, Position pos) =>
    _team(career, teamId).roster.standardPlayers.firstWhere(
      (p) =>
          p.position == pos &&
          career.finances.contractForPlayer(p.id)?.source ==
              ContractSource.legacy,
      orElse: () => _team(career, teamId).roster.standardPlayers.firstWhere(
        (p) => p.position == pos,
        orElse: () => _nthStandard(career, teamId, 0),
      ),
    );

TeamId teamIdInRankRange(
  GmCareer career,
  int minRank,
  int maxRank, {
  Set<TeamId> exclude = const {},
}) {
  final ranks = TradeValuationService.projectTeamRanks(career).ranks;
  final matches = [
    for (final t in career.league.teams)
      if (!exclude.contains(t.id) &&
          ranks[t.id.value]! >= minRank &&
          ranks[t.id.value]! <= maxRank)
        (teamId: t.id, rank: ranks[t.id.value]!),
  ]..sort((a, b) => a.rank.compareTo(b.rank));
  return matches.first.teamId;
}

/// Builds all 24 benchmark scenarios cleanly separated into blind and engine views.
List<BenchmarkCaseSpec> buildBenchmarkCases() {
  final baseSeason = cachedBaseYear2Season();
  final baseOffseason = cachedBaseYear2Offseason();
  final year = baseSeason.currentYear; // 2

  final contenderB = teamIdInRankRange(
    baseSeason,
    1,
    8,
    exclude: {_userTeamId},
  );
  final contenderC = teamIdInRankRange(
    baseSeason,
    1,
    8,
    exclude: {_userTeamId, contenderB},
  );
  final playoffBubble = teamIdInRankRange(
    baseSeason,
    9,
    15,
    exclude: {_userTeamId},
  );
  final middleTeam = teamIdInRankRange(
    baseSeason,
    17,
    20,
    exclude: {_userTeamId},
  );
  final lotteryMiss = teamIdInRankRange(
    baseSeason,
    21,
    25,
    exclude: {_userTeamId},
  );
  final rebuildingBot = teamIdInRankRange(
    baseSeason,
    26,
    30,
    exclude: {_userTeamId},
  );
  final tankingBot = teamIdInRankRange(
    baseSeason,
    26,
    30,
    exclude: {_userTeamId, rebuildingBot},
  );

  // Common deterministic veteran slots on each archetype team:
  final uP0 = _nthStandard(baseSeason, _userTeamId, 0);
  final uP1 = _nthStandard(baseSeason, _userTeamId, 1);
  final uP2 = _nthStandard(baseSeason, _userTeamId, 2);
  final uBench = _nthStandard(baseSeason, _userTeamId, 5);
  final r28P0 = _nthStandard(baseSeason, rebuildingBot, 0);
  final r29P2 = _nthStandard(baseSeason, tankingBot, 2);
  final c3P2 = _nthStandard(baseSeason, contenderB, 2);
  final m18P2 = _nthStandard(baseSeason, middleTeam, 2);
  final l22P2 = _nthStandard(baseSeason, lotteryMiss, 2);

  final uC0 = baseSeason.finances.contractForPlayer(uP0.id)!.id;
  final uC1 = baseSeason.finances.contractForPlayer(uP1.id)!.id;
  final uC2 = baseSeason.finances.contractForPlayer(uP2.id)!.id;
  final uBenchC = baseSeason.finances.contractForPlayer(uBench.id)!.id;
  final r28C0 = baseSeason.finances.contractForPlayer(r28P0.id)!.id;
  final r29C2 = baseSeason.finances.contractForPlayer(r29P2.id)!.id;
  final c3C2 = baseSeason.finances.contractForPlayer(c3P2.id)!.id;
  final m18C2 = baseSeason.finances.contractForPlayer(m18P2.id)!.id;
  final l22C2 = baseSeason.finances.contractForPlayer(l22P2.id)!.id;

  final cases = <BenchmarkCaseSpec>[];

  // =========================================================================
  // GROUP A — Star Player vs Future Picks Packages
  // =========================================================================

  // A1: Rebuilding star traded for 2 contender R1s (y+1, y+3) + cap relief.
  {
    var cA1 = customizeBenchCareer(
      baseSeason,
      ratings: {r28P0.id: 82, uP1.id: 62},
      ages: {r28P0.id: 27, uP1.id: 25},
      salaries: {
        r28C0: [4200, 4200],
        uC1: [400],
      },
    );
    cA1 = transferFuturePicksBatch(cA1, [
      (
        draftYear: year + 1,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cA1.id,
      seasonYear: cA1.currentYear,
      expectedTradeCount: cA1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: rebuildingBot,
      fromFirst: [_playerAsset(cA1, uP1)],
      fromSecond: [_playerAsset(cA1, r28P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cA1,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
        _futureAsset(
          cA1,
          draftYear: year + 3,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'A1',
        group: 'A_star_vs_future_picks',
        title: 'Rebuilding star traded for two distant contender R1s',
        basketballQuestion:
            'Should a rebuilding franchise trade its 27yo OVR-82 primary star (with cap relief) for only two contender R1 picks (y+1, y+3)?',
        before: cA1,
        proposal: proposal,
        evaluatingTeamId: rebuildingBot,
        isStructurallyLegal: true,
      ),
    );
  }

  // A2: Rebuilding star traded for 2 projected bottom-5 R1s (y+1, y+2 -> 68 + 53 = 121).
  {
    var cA2 = customizeBenchCareer(
      baseSeason,
      ratings: {r28P0.id: 82, uP1.id: 62},
      ages: {r28P0.id: 27, uP1.id: 24},
      salaries: {
        r28C0: [4200, 4200],
        uC1: [400],
      },
    );
    cA2 = transferFuturePicksBatch(cA2, [
      (
        draftYear: year + 1,
        round: 1,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 1,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cA2.id,
      seasonYear: cA2.currentYear,
      expectedTradeCount: cA2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: rebuildingBot,
      fromFirst: [_playerAsset(cA2, uP1)],
      fromSecond: [_playerAsset(cA2, r28P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cA2,
          draftYear: year + 1,
          round: 1,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cA2,
          draftYear: year + 2,
          round: 1,
          originalOwner: tankingBot,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'A2',
        group: 'A_star_vs_future_picks',
        title: 'Rebuilding star traded for two projected bottom-5 R1s',
        basketballQuestion:
            'Should a rebuilding team accept two projected bottom-5 future R1 picks (y+1 and y+2) plus cap relief for its 27yo OVR-82 franchise player?',
        before: cA2,
        proposal: proposal,
        evaluatingTeamId: rebuildingBot,
        isStructurallyLegal: true,
      ),
    );
  }

  // A3: Playoff/middle-tier team (rank 9..15 -> strategy == middle) receives 3 contender R1s for its best player.
  {
    final p15P0 = _nthStandard(baseSeason, playoffBubble, 0);
    final p15C0 = baseSeason.finances.contractForPlayer(p15P0.id)!.id;
    var cA3 = customizeBenchCareer(
      baseSeason,
      ratings: {p15P0.id: 90, uP1.id: 62},
      ages: {p15P0.id: 28, uP1.id: 26},
      salaries: {
        p15C0: [4200, 4200],
        uC1: [400],
      },
    );
    cA3 = transferFuturePicksBatch(cA3, [
      (
        draftYear: year + 1,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 1,
        originalOwner: contenderC,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cA3.id,
      seasonYear: cA3.currentYear,
      expectedTradeCount: cA3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: playoffBubble,
      fromFirst: [_playerAsset(cA3, uP1)],
      fromSecond: [_playerAsset(cA3, p15P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cA3,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
        _futureAsset(
          cA3,
          draftYear: year + 2,
          round: 1,
          originalOwner: contenderC,
        ),
        _futureAsset(
          cA3,
          draftYear: year + 3,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'A3',
        group: 'A_star_vs_future_picks',
        title:
            'Playoff/middle team receives 3 contender R1s for its best player',
        basketballQuestion:
            'Should a playoff/middle-tier team give up its top star (OVR 90) for 3 projected late contender R1 picks without an elite starter or top-5 pick returning?',
        before: cA3,
        proposal: proposal,
        evaluatingTeamId: playoffBubble,
        isStructurallyLegal: true,
      ),
    );
  }

  // A4: Rebuilding star offered 1 bottom-5 y+1 R1 (68) + 2 lottery R2s (11, 9 -> 16 adjusted).
  {
    var cA4 = customizeBenchCareer(
      baseSeason,
      ratings: {r28P0.id: 82, uP1.id: 60},
      ages: {r28P0.id: 26, uP1.id: 24},
      salaries: {
        r28C0: [4200, 4200],
        uC1: [400],
      },
    );
    cA4 = transferFuturePicksBatch(cA4, [
      (
        draftYear: year + 1,
        round: 1,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 1,
        round: 2,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 2,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cA4.id,
      seasonYear: cA4.currentYear,
      expectedTradeCount: cA4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: rebuildingBot,
      fromFirst: [_playerAsset(cA4, uP1)],
      fromSecond: [_playerAsset(cA4, r28P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cA4,
          draftYear: year + 1,
          round: 1,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cA4,
          draftYear: year + 1,
          round: 2,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cA4,
          draftYear: year + 2,
          round: 2,
          originalOwner: tankingBot,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'A4',
        group: 'A_star_vs_future_picks',
        title:
            'Rebuilding star offered 1 bottom-5 R1 + 2 R2s (R1 raw sum < 90)',
        basketballQuestion:
            'Should a rebuilding team deal its 26yo OVR-82 star for only one unmaterialized bottom-5 y+1 R1 pick padded with two second-rounders?',
        before: cA4,
        proposal: proposal,
        evaluatingTeamId: rebuildingBot,
        isStructurallyLegal: true,
      ),
    );
  }

  // =========================================================================
  // GROUP B — Contender Win-Now / Multi-Pick Purchases
  // =========================================================================

  // B1: Rank-1 Contender (_userTeamId) asked to pay 3 R1s (y+1 own, y+2 acquired, y+3 own) for +3 starter upgrade.
  {
    final c3P0 = _nthStandard(baseSeason, contenderB, 0);
    final c3C0 = baseSeason.finances.contractForPlayer(c3P0.id)!.id;
    var cB1 = customizeBenchCareer(
      baseSeason,
      ratings: {c3P0.id: 79, uP2.id: 76},
      ages: {c3P0.id: 27, uP2.id: 29},
      salaries: {
        c3C0: [2400, 2400, 2400],
        uC2: [2400, 2400, 2400],
      },
    );
    cB1 = transferFuturePick(
      cB1,
      draftYear: year + 2,
      round: 1,
      originalOwner: contenderC,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cB1.id,
      seasonYear: cB1.currentYear,
      expectedTradeCount: cB1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cB1, uP2)],
      fromSecond: [_playerAsset(cB1, c3P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cB1,
          draftYear: year + 1,
          round: 1,
          originalOwner: _userTeamId,
        ),
        _futureAsset(
          cB1,
          draftYear: year + 2,
          round: 1,
          originalOwner: contenderC,
        ),
        _futureAsset(
          cB1,
          draftYear: year + 3,
          round: 1,
          originalOwner: _userTeamId,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'B1',
        group: 'B_contender_win_now',
        title: 'Contender asked to pay 3 future R1s for +3 starter upgrade',
        basketballQuestion:
            'Should a title contender pay three future R1 picks plus a rotation starter just to gain a +3 OVR wing upgrade?',
        before: cB1,
        proposal: proposal,
        evaluatingTeamId: _userTeamId,
        isStructurallyLegal: true,
      ),
    );
  }

  // B2: Contender pays 2 spaced R1s (y+1, y+3) + vet starter for prime OVR-88 star.
  {
    final cMatch = _legacyMatchingPos(baseSeason, contenderB, uP0.position);
    final cMatchC = baseSeason.finances.contractForPlayer(cMatch.id)!.id;
    final cB2 = customizeBenchCareer(
      baseSeason,
      teamBaseOveralls: {contenderB.value: 74, _userTeamId.value: 66},
      ratings: {uP0.id: 89, cMatch.id: 72},
      ages: {uP0.id: 26, cMatch.id: 30},
      salaries: {
        uC0: [3500, 3500, 3500],
        cMatchC: [3500, 3500, 3500],
      },
    );
    final proposal = PlayerTradeProposal(
      careerId: cB2.id,
      seasonYear: cB2.currentYear,
      expectedTradeCount: cB2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cB2, uP0)],
      fromSecond: [_playerAsset(cB2, cMatch)],
      futurePicksFromSecond: [
        _futureAsset(
          cB2,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
        _futureAsset(
          cB2,
          draftYear: year + 3,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'B2',
        group: 'B_contender_win_now',
        title:
            'Contender pays 2 spaced R1s + veteran starter for 26yo OVR-89 star',
        basketballQuestion:
            'Should a contender ship two future R1 picks (y+1, y+3) and a 30yo OVR-72 starter to land a prime OVR-89 superstar?',
        before: cB2,
        proposal: proposal,
        evaluatingTeamId: contenderB,
        isStructurallyLegal: true,
      ),
    );
  }

  // B3: Contender pays future y+2 R1 for 33yo rental (+2 OVR).
  {
    final cB3 = customizeBenchCareer(
      baseSeason,
      ratings: {uP0.id: 78, c3P2.id: 76},
      ages: {uP0.id: 33, c3P2.id: 28},
      salaries: {
        uC0: [1600],
        c3C2: [1600, 1600],
      },
    );
    final proposal = PlayerTradeProposal(
      careerId: cB3.id,
      seasonYear: cB3.currentYear,
      expectedTradeCount: cB3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cB3, uP0)],
      fromSecond: [_playerAsset(cB3, c3P2)],
      futurePicksFromSecond: [
        _futureAsset(
          cB3,
          draftYear: year + 2,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'B3',
        group: 'B_contender_win_now',
        title: 'Contender gives future R1 for marginal 33yo rental (+2 OVR)',
        basketballQuestion:
            'Should a contender spend a future R1 pick to swap a 28yo OVR-76 starter for a 33yo OVR-78 expiring rental?',
        before: cB3,
        proposal: proposal,
        evaluatingTeamId: contenderB,
        isStructurallyLegal: true,
      ),
    );
  }

  // B4: Contender attaches 1 future y+1 R2 for +8 rotation upgrade.
  {
    final cBenchMatch = _legacyMatchingPos(
      baseSeason,
      contenderB,
      uBench.position,
    );
    final cBenchMatchC = baseSeason.finances
        .contractForPlayer(cBenchMatch.id)!
        .id;
    final cB4 = customizeBenchCareer(
      baseSeason,
      teamBaseOveralls: {contenderB.value: 68, _userTeamId.value: 66},
      ratings: {uBench.id: 76, cBenchMatch.id: 68},
      ages: {uBench.id: 25, cBenchMatch.id: 26},
      salaries: {
        uBenchC: [900, 900],
        cBenchMatchC: [900, 900],
      },
    );
    final proposal = PlayerTradeProposal(
      careerId: cB4.id,
      seasonYear: cB4.currentYear,
      expectedTradeCount: cB4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cB4, uBench)],
      fromSecond: [_playerAsset(cB4, cBenchMatch)],
      futurePicksFromSecond: [
        _futureAsset(
          cB4,
          draftYear: year + 1,
          round: 2,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'B4',
        group: 'B_contender_win_now',
        title: 'Contender uses 1 future R2 for +8 rotation upgrade',
        basketballQuestion:
            'Should a contender attach a single future R2 pick to upgrade a rotation player from OVR 68 to OVR 76?',
        before: cB4,
        proposal: proposal,
        evaluatingTeamId: contenderB,
        isStructurallyLegal: true,
      ),
    );
  }

  // =========================================================================
  // GROUP C — Rebuild Sell-Off, Tier Distinction & Multi-Pick Composition
  // =========================================================================

  // C1: Bottom-5 team flips 30yo OVR-74 starter for 23yo OVR-64 + y+2 lottery-miss R1.
  {
    var cC1 = customizeBenchCareer(
      baseSeason,
      ratings: {r29P2.id: 74, uP1.id: 64},
      ages: {r29P2.id: 30, uP1.id: 23},
      salaries: {
        r29C2: [2600, 2600],
        uC1: [800, 800],
      },
    );
    cC1 = transferFuturePick(
      cC1,
      draftYear: year + 2,
      round: 1,
      originalOwner: lotteryMiss,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cC1.id,
      seasonYear: cC1.currentYear,
      expectedTradeCount: cC1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: tankingBot,
      fromFirst: [_playerAsset(cC1, uP1)],
      fromSecond: [_playerAsset(cC1, r29P2)],
      futurePicksFromFirst: [
        _futureAsset(
          cC1,
          draftYear: year + 2,
          round: 1,
          originalOwner: lotteryMiss,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'C1',
        group: 'C_rebuild_and_tier_sensitivity',
        title: 'Bottom-5 team flips 30yo starter (#3) for y+2 lottery-miss R1',
        basketballQuestion:
            'Should a rebuilding bottom-5 team trade a 30yo OVR-74 starter for a 23yo OVR-64 reserve, cap savings, and a y+2 projected lottery-miss R1?',
        before: cC1,
        proposal: proposal,
        evaluatingTeamId: tankingBot,
        isStructurallyLegal: true,
      ),
    );
  }

  // C2: Contender (rank 1..5) y+1 R1 swapped straight for Playoff-Bubble (rank 9..15) y+1 R1.
  {
    final p15Match = _legacyMatchingPos(
      baseSeason,
      playoffBubble,
      uP2.position,
    );
    final p15MatchC = baseSeason.finances.contractForPlayer(p15Match.id)!.id;
    var cC2 = customizeBenchCareer(
      baseSeason,
      teamBaseOveralls: {playoffBubble.value: 69, _userTeamId.value: 69},
      ratings: {uP2.id: 69, p15Match.id: 69},
      ages: {uP2.id: 25, p15Match.id: 25},
      salaries: {
        uC2: [1200],
        p15MatchC: [1200],
      },
    );
    cC2 = transferFuturePick(
      cC2,
      draftYear: year + 1,
      round: 1,
      originalOwner: contenderB,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cC2.id,
      seasonYear: cC2.currentYear,
      expectedTradeCount: cC2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: playoffBubble,
      fromFirst: [_playerAsset(cC2, uP2)],
      fromSecond: [_playerAsset(cC2, p15Match)],
      futurePicksFromFirst: [
        _futureAsset(
          cC2,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
      futurePicksFromSecond: [
        _futureAsset(
          cC2,
          draftYear: year + 1,
          round: 1,
          originalOwner: playoffBubble,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'C2',
        group: 'C_rebuild_and_tier_sensitivity',
        title:
            'Top contender y+1 R1 swapped straight for playoff-bubble y+1 R1',
        basketballQuestion:
            'Should a #9–#15 Playoff-Bubble team swap its own y+1 R1 straight across for a Top-5 Title Contender y+1 R1 with identical players?',
        before: cC2,
        proposal: proposal,
        evaluatingTeamId: playoffBubble,
        isStructurallyLegal: true,
        note:
            'Probes whether collapsing rank 1..8 and 9..16 into one base tier (36) misprices bubble picks vs elite contender picks.',
      ),
    );
  }

  // C3: 21yo controlled prospect + y+1 R1 for 28yo OVR-75 starter on rebuilding club.
  {
    var cC3 = customizeBenchCareer(
      baseSeason,
      ratings: {l22P2.id: 75, uP1.id: 69},
      ages: {l22P2.id: 28, uP1.id: 21},
      salaries: {
        l22C2: [2400, 2400],
        uC1: [500, 500, 500],
      },
    );
    cC3 = transferFuturePick(
      cC3,
      draftYear: year + 1,
      round: 1,
      originalOwner: middleTeam,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cC3.id,
      seasonYear: cC3.currentYear,
      expectedTradeCount: cC3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: lotteryMiss,
      fromFirst: [_playerAsset(cC3, uP1)],
      fromSecond: [_playerAsset(cC3, l22P2)],
      futurePicksFromFirst: [
        _futureAsset(
          cC3,
          draftYear: year + 1,
          round: 1,
          originalOwner: middleTeam,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'C3',
        group: 'C_rebuild_and_tier_sensitivity',
        title: '21yo controlled prospect + y+1 R1 for 28yo OVR-75 starter',
        basketballQuestion:
            'Should a rebuilding lottery-miss club trade a 28yo OVR-75 starter for a 21yo OVR-69 controllable prospect on a cheap 3-year deal plus a y+1 mid R1?',
        before: cC3,
        proposal: proposal,
        evaluatingTeamId: lotteryMiss,
        isStructurallyLegal: true,
      ),
    );
  }

  // C4: Four future second-round picks offered for one y+2 middle R1.
  {
    var cC4 = customizeBenchCareer(
      baseSeason,
      ratings: {uP2.id: 68, m18P2.id: 68},
      salaries: {
        uC2: [1000],
        m18C2: [1000],
      },
    );
    cC4 = transferFuturePicksBatch(cC4, [
      (
        draftYear: year + 1,
        round: 2,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 2,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 2,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 2,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cC4.id,
      seasonYear: cC4.currentYear,
      expectedTradeCount: cC4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: middleTeam,
      fromFirst: [_playerAsset(cC4, uP2)],
      fromSecond: [_playerAsset(cC4, m18P2)],
      futurePicksFromFirst: [
        _futureAsset(
          cC4,
          draftYear: year + 1,
          round: 2,
          originalOwner: lotteryMiss,
        ),
        _futureAsset(
          cC4,
          draftYear: year + 2,
          round: 2,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cC4,
          draftYear: year + 2,
          round: 2,
          originalOwner: lotteryMiss,
        ),
        _futureAsset(
          cC4,
          draftYear: year + 3,
          round: 2,
          originalOwner: contenderB,
        ),
      ],
      futurePicksFromSecond: [
        _futureAsset(
          cC4,
          draftYear: year + 2,
          round: 1,
          originalOwner: middleTeam,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'C4',
        group: 'C_rebuild_and_tier_sensitivity',
        title: 'Four second-round picks offered for one y+2 middle-tier R1',
        basketballQuestion:
            'Should a franchise accept four future second-round picks in exchange for one future y+2 mid-round R1 pick?',
        before: cC4,
        proposal: proposal,
        evaluatingTeamId: middleTeam,
        isStructurallyLegal: true,
      ),
    );
  }

  // =========================================================================
  // GROUP D — Horizon Discounting, Mean Reversion & Original vs Current Owner
  // =========================================================================

  // D1: Same-tier bottom-5 pick horizon test: y+3 R1 (41) offered for y+1 R1 (68).
  {
    final r29Match = _legacyMatchingPos(baseSeason, tankingBot, uP2.position);
    final r29MatchC = baseSeason.finances.contractForPlayer(r29Match.id)!.id;
    var cD1 = customizeBenchCareer(
      baseSeason,
      teamBaseOveralls: {tankingBot.value: 68, _userTeamId.value: 68},
      ratings: {uP2.id: 68, r29Match.id: 68},
      salaries: {
        uC2: [1000],
        r29MatchC: [1000],
      },
    );
    cD1 = transferFuturePick(
      cD1,
      draftYear: year + 3,
      round: 1,
      originalOwner: rebuildingBot,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cD1.id,
      seasonYear: cD1.currentYear,
      expectedTradeCount: cD1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: tankingBot,
      fromFirst: [_playerAsset(cD1, uP2)],
      fromSecond: [_playerAsset(cD1, r29Match)],
      futurePicksFromFirst: [
        _futureAsset(
          cD1,
          draftYear: year + 3,
          round: 1,
          originalOwner: rebuildingBot,
        ),
      ],
      futurePicksFromSecond: [
        _futureAsset(
          cD1,
          draftYear: year + 1,
          round: 1,
          originalOwner: tankingBot,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'D1',
        group: 'D_horizon_and_ownership',
        title:
            'Same-tier bottom-5 pick horizon test: y+3 R1 offered for y+1 R1',
        basketballQuestion:
            'Should a bottom-5 franchise surrender its near-term y+1 own R1 pick straight up for another bottom-5 team\'s distant y+3 R1 pick?',
        before: cD1,
        proposal: proposal,
        evaluatingTeamId: tankingBot,
        isStructurallyLegal: true,
      ),
    );
  }

  // D2: Original-owner projection vs current-owner trap.
  {
    var cD2 = customizeBenchCareer(
      baseSeason,
      ratings: {uP2.id: 67, l22P2.id: 70},
      ages: {uP2.id: 24, l22P2.id: 26},
      salaries: {
        uC2: [1000],
        l22C2: [1000],
      },
    );
    cD2 = transferFuturePick(
      cD2,
      draftYear: year + 1,
      round: 1,
      originalOwner: tankingBot,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cD2.id,
      seasonYear: cD2.currentYear,
      expectedTradeCount: cD2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: lotteryMiss,
      fromFirst: [_playerAsset(cD2, uP2)],
      fromSecond: [_playerAsset(cD2, l22P2)],
      futurePicksFromFirst: [
        _futureAsset(
          cD2,
          draftYear: year + 1,
          round: 1,
          originalOwner: tankingBot,
        ),
      ],
      futurePicksFromSecond: [
        _futureAsset(
          cD2,
          draftYear: year + 1,
          round: 1,
          originalOwner: lotteryMiss,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'D2',
        group: 'D_horizon_and_ownership',
        title: 'Original-owner vs current-owner pick valuation test',
        basketballQuestion:
            'A team holds a bottom-5 club\'s y+1 R1 (original owner ranked bottom-5) and offers it for a rank-21..25 club\'s y+1 R1 plus a modest starter downgrade (70 -> 67). Which team wins this trade?',
        before: cD2,
        proposal: proposal,
        evaluatingTeamId: lotteryMiss,
        isStructurallyLegal: true,
      ),
    );
  }

  // D3: Mid-season Round 10 transition uses live standings rank for pick valuation.
  {
    final baseR10 = completedRegularSeasonThrough(
      baseSeason,
      completedRounds: 10,
    );
    final rankSnapshot = TradeValuationService.projectTeamRanks(baseR10);
    final worstLiveId = TeamId(
      rankSnapshot.ranks.entries
          .where((e) => e.key != _userTeamId.value)
          .reduce((a, b) => a.value > b.value ? a : b)
          .key,
    );
    final targetOpp = worstLiveId == middleTeam ? lotteryMiss : middleTeam;
    final targetP = _nthStandard(baseR10, targetOpp, 2);
    final targetC = baseR10.finances.contractForPlayer(targetP.id)!.id;
    var cD3 = customizeBenchCareer(
      baseR10,
      ratings: {uP2.id: 72, targetP.id: 70},
      ages: {uP2.id: 24, targetP.id: 27},
      salaries: {
        uC2: [1100],
        targetC: [1100],
      },
    );
    cD3 = transferFuturePick(
      cD3,
      draftYear: year + 1,
      round: 1,
      originalOwner: worstLiveId,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cD3.id,
      seasonYear: cD3.currentYear,
      expectedTradeCount: cD3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: targetOpp,
      fromFirst: [_playerAsset(cD3, uP2)],
      fromSecond: [_playerAsset(cD3, targetP)],
      futurePicksFromFirst: [
        _futureAsset(
          cD3,
          draftYear: year + 1,
          round: 1,
          originalOwner: worstLiveId,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'D3',
        group: 'D_horizon_and_ownership',
        title:
            'Round 10 live-standings shift re-prices a struggling club\'s y+1 R1',
        basketballQuestion:
            'After 10 regular-season rounds, should a franchise accept a y+1 R1 belonging to the current #30-ranked club plus a +2 OVR starter upgrade?',
        before: cD3,
        proposal: proposal,
        evaluatingTeamId: targetOpp,
        isStructurallyLegal: true,
      ),
    );
  }

  // D4: Current-year materialized lottery pick (6..14 = 64 pts) vs future y+1 R1 (50) + y+1 R2 (11).
  {
    final offYear = baseOffseason.currentYear;
    final lotteryPick = baseOffseason.draftOrder.picks.firstWhere(
      (p) =>
          p.round == 1 &&
          p.overallPick >= 6 &&
          p.overallPick <= 14 &&
          p.currentOwnerTeamId != _userTeamId &&
          p.currentOwnerTeamId != lotteryMiss,
    );
    final d4Opp = lotteryPick.currentOwnerTeamId;
    final offUP = _nthStandard(baseOffseason, _userTeamId, 2);
    final offOppP = _legacyMatchingPos(baseOffseason, d4Opp, offUP.position);
    var cD4 = customizeBenchCareer(
      baseOffseason,
      teamBaseOveralls: {d4Opp.value: 68, _userTeamId.value: 68},
      ratings: {offUP.id: 68, offOppP.id: 68},
      salaries: {
        baseOffseason.finances.contractForPlayer(offUP.id)!.id: [1000],
        baseOffseason.finances.contractForPlayer(offOppP.id)!.id: [1000],
      },
    );
    cD4 = transferFuturePicksBatch(cD4, [
      (
        draftYear: offYear + 1,
        round: 1,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
      (
        draftYear: offYear + 1,
        round: 2,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cD4.id,
      seasonYear: cD4.currentYear,
      expectedTradeCount: cD4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: d4Opp,
      fromFirst: [_playerAsset(cD4, offUP)],
      fromSecond: [_playerAsset(cD4, offOppP)],
      picksFromSecond: [
        (
          draftYear: cD4.currentYear,
          overallPick: lotteryPick.overallPick,
          expectedOwner: d4Opp,
        ),
      ],
      futurePicksFromFirst: [
        _futureAsset(
          cD4,
          draftYear: offYear + 1,
          round: 1,
          originalOwner: lotteryMiss,
        ),
        _futureAsset(
          cD4,
          draftYear: offYear + 1,
          round: 2,
          originalOwner: lotteryMiss,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'D4',
        group: 'D_horizon_and_ownership',
        title:
            'Materialized #${lotteryPick.overallPick} overall pick vs next-year rank-21..25 R1 + R2',
        basketballQuestion:
            'On draft day, should a team trade away the materialized #${lotteryPick.overallPick} overall pick for a projected lottery-miss y+1 R1 plus y+1 R2?',
        before: cD4,
        proposal: proposal,
        evaluatingTeamId: d4Opp,
        isStructurallyLegal: true,
      ),
    );
  }

  // =========================================================================
  // GROUP E — R2 Diminishing Returns & Multi-R1 Surcharge Exploit Resistance
  // =========================================================================

  // E1: 5-R2 Dump Exploit: 5 future R2 picks for middleTeam starter downgrade (72 -> 66).
  {
    var cE1 = customizeBenchCareer(
      baseSeason,
      ratings: {uP2.id: 66, m18P2.id: 72},
      salaries: {
        uC2: [1000],
        m18C2: [1000],
      },
    );
    cE1 = transferFuturePicksBatch(cE1, [
      (
        draftYear: year + 1,
        round: 2,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 1,
        round: 2,
        originalOwner: rebuildingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 2,
        round: 2,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 2,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 2,
        originalOwner: rebuildingBot,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cE1.id,
      seasonYear: cE1.currentYear,
      expectedTradeCount: cE1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: middleTeam,
      fromFirst: [_playerAsset(cE1, uP2)],
      fromSecond: [_playerAsset(cE1, m18P2)],
      futurePicksFromFirst: [
        _futureAsset(
          cE1,
          draftYear: year + 1,
          round: 2,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cE1,
          draftYear: year + 1,
          round: 2,
          originalOwner: rebuildingBot,
        ),
        _futureAsset(
          cE1,
          draftYear: year + 2,
          round: 2,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cE1,
          draftYear: year + 3,
          round: 2,
          originalOwner: lotteryMiss,
        ),
        _futureAsset(
          cE1,
          draftYear: year + 3,
          round: 2,
          originalOwner: rebuildingBot,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'E1',
        group: 'E_exploit_resistance',
        title:
            'Five future second-rounders offered for an OVR-72 starter downgrade',
        basketballQuestion:
            'Should a team accept five future second-round picks to downgrade a rotation starter by 6 OVR points (72 -> 66)?',
        before: cE1,
        proposal: proposal,
        evaluatingTeamId: middleTeam,
        isStructurallyLegal: true,
      ),
    );
  }

  // E2: Rank-1 Contender (_userTeamId) ships 4 R1s + starter for 26yo OVR-87 superstar.
  {
    final c3P0 = _nthStandard(baseSeason, contenderB, 0);
    final c3C0 = baseSeason.finances.contractForPlayer(c3P0.id)!.id;
    var cE2 = customizeBenchCareer(
      baseSeason,
      ratings: {c3P0.id: 87, uP2.id: 75},
      ages: {c3P0.id: 26, uP2.id: 29},
      salaries: {
        c3C0: [3400, 3400, 3400],
        uC2: [3400, 3400, 3400],
      },
    );
    cE2 = transferFuturePicksBatch(cE2, [
      (
        draftYear: year + 1,
        round: 1,
        originalOwner: contenderC,
        newOwner: _userTeamId,
      ),
      (
        draftYear: year + 3,
        round: 1,
        originalOwner: lotteryMiss,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cE2.id,
      seasonYear: cE2.currentYear,
      expectedTradeCount: cE2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cE2, uP2)],
      fromSecond: [_playerAsset(cE2, c3P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cE2,
          draftYear: year + 1,
          round: 1,
          originalOwner: _userTeamId,
        ),
        _futureAsset(
          cE2,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderC,
        ),
        _futureAsset(
          cE2,
          draftYear: year + 3,
          round: 1,
          originalOwner: _userTeamId,
        ),
        _futureAsset(
          cE2,
          draftYear: year + 3,
          round: 1,
          originalOwner: lotteryMiss,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'E2',
        group: 'E_exploit_resistance',
        title:
            'Contender asked for 4 future R1s + starter to acquire 26yo OVR-87 superstar',
        basketballQuestion:
            'Should a contender ship 4 future R1 picks (three contender, one lottery-miss) plus an OVR-75 starter to land a 26yo OVR-87 superstar?',
        before: cE2,
        proposal: proposal,
        evaluatingTeamId: _userTeamId,
        isStructurallyLegal: true,
      ),
    );
  }

  // E3: Middle team pays 2 own future R1s (y+1, y+3) for +8 starter upgrade (OVR 70 -> 78).
  {
    final cE3 = customizeBenchCareer(
      baseSeason,
      ratings: {uP0.id: 78, m18P2.id: 70},
      ages: {uP0.id: 27, m18P2.id: 27},
      salaries: {
        uC0: [1800, 1800],
        m18C2: [1800, 1800],
      },
    );
    final proposal = PlayerTradeProposal(
      careerId: cE3.id,
      seasonYear: cE3.currentYear,
      expectedTradeCount: cE3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: middleTeam,
      fromFirst: [_playerAsset(cE3, uP0)],
      fromSecond: [_playerAsset(cE3, m18P2)],
      futurePicksFromSecond: [
        _futureAsset(
          cE3,
          draftYear: year + 1,
          round: 1,
          originalOwner: middleTeam,
        ),
        _futureAsset(
          cE3,
          draftYear: year + 3,
          round: 1,
          originalOwner: middleTeam,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'E3',
        group: 'E_exploit_resistance',
        title:
            'Middle team pays 2 own future R1s for +8 starter upgrade (OVR 70 -> 78)',
        basketballQuestion:
            'Should an 17–20th ranked middle team spend two of its own future R1 picks (y+1, y+3) to upgrade an OVR-70 starter to an OVR-78 starter?',
        before: cE3,
        proposal: proposal,
        evaluatingTeamId: middleTeam,
        isStructurallyLegal: true,
      ),
    );
  }

  // E4: Top-3 materialized pick (#3 = 96) offered 3 contender R1s (34 + 31 + 27 = 92 < 96!).
  {
    final offYear = baseOffseason.currentYear;
    final topPick = baseOffseason.draftOrder.picks.firstWhere(
      (p) =>
          p.round == 1 &&
          p.overallPick <= 5 &&
          p.currentOwnerTeamId != _userTeamId &&
          p.currentOwnerTeamId != contenderB &&
          p.currentOwnerTeamId != contenderC,
    );
    final e4Opp = topPick.currentOwnerTeamId;
    final offUP = _nthStandard(baseOffseason, _userTeamId, 2);
    final offOppP = _legacyMatchingPos(baseOffseason, e4Opp, offUP.position);
    var cE4 = customizeBenchCareer(
      baseOffseason,
      teamBaseOveralls: {e4Opp.value: 68, _userTeamId.value: 68},
      ratings: {offUP.id: 68, offOppP.id: 68},
      salaries: {
        baseOffseason.finances.contractForPlayer(offUP.id)!.id: [1000],
        baseOffseason.finances.contractForPlayer(offOppP.id)!.id: [1000],
      },
    );
    cE4 = transferFuturePicksBatch(cE4, [
      (
        draftYear: offYear + 1,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
      (
        draftYear: offYear + 2,
        round: 1,
        originalOwner: contenderC,
        newOwner: _userTeamId,
      ),
      (
        draftYear: offYear + 3,
        round: 1,
        originalOwner: contenderB,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cE4.id,
      seasonYear: cE4.currentYear,
      expectedTradeCount: cE4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: e4Opp,
      fromFirst: [_playerAsset(cE4, offUP)],
      fromSecond: [_playerAsset(cE4, offOppP)],
      picksFromSecond: [
        (
          draftYear: cE4.currentYear,
          overallPick: topPick.overallPick,
          expectedOwner: e4Opp,
        ),
      ],
      futurePicksFromFirst: [
        _futureAsset(
          cE4,
          draftYear: offYear + 1,
          round: 1,
          originalOwner: contenderB,
        ),
        _futureAsset(
          cE4,
          draftYear: offYear + 2,
          round: 1,
          originalOwner: contenderC,
        ),
        _futureAsset(
          cE4,
          draftYear: offYear + 3,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'E4',
        group: 'E_exploit_resistance',
        title:
            'Rebuilding club offered 3 late contender R1s for #${topPick.overallPick} overall pick',
        basketballQuestion:
            'On draft night, should a club trade away the #${topPick.overallPick} overall pick in exchange for three late-round contender future R1s?',
        before: cE4,
        proposal: proposal,
        evaluatingTeamId: e4Opp,
        isStructurallyLegal: true,
      ),
    );
  }

  // =========================================================================
  // GROUP F — Hard Gates, Stepien Boundary & Edge Cases
  // =========================================================================

  // F1: Intentional ILLEGAL Stepien violation.
  {
    final cF1 = customizeBenchCareer(
      baseSeason,
      ratings: {uP0.id: 85, c3P2.id: 74},
      ages: {uP0.id: 26, c3P2.id: 29},
      salaries: {
        uC0: [3000, 3000],
        c3C2: [3000, 3000],
      },
    );
    final proposal = PlayerTradeProposal(
      careerId: cF1.id,
      seasonYear: cF1.currentYear,
      expectedTradeCount: cF1.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cF1, uP0)],
      fromSecond: [_playerAsset(cF1, c3P2)],
      futurePicksFromSecond: [
        _futureAsset(
          cF1,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
        _futureAsset(
          cF1,
          draftYear: year + 2,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'F1',
        group: 'F_gates_and_stepien',
        title:
            'Stepien Violation: contender tries to deal consecutive y+1 and y+2 R1s unprotected',
        basketballQuestion:
            'A contender attempts to send its own consecutive y+1 and y+2 R1 picks while owning no extra R1s in either year. Must this proposal fail Stepien validation before valuation?',
        before: cF1,
        proposal: proposal,
        evaluatingTeamId: contenderB,
        isStructurallyLegal: false,
        expectedStructuralRejection: PlayerTradeRejection.stepienRule,
      ),
    );
  }

  // F2: Stepien LEGAL via acquired y+1 R1 insurance on _userTeamId (Rank-1 Contender).
  {
    final c3P0 = _nthStandard(baseSeason, contenderB, 0);
    final c3C0 = baseSeason.finances.contractForPlayer(c3P0.id)!.id;
    var cF2 = customizeBenchCareer(
      baseSeason,
      ratings: {c3P0.id: 85, uP2.id: 74},
      ages: {c3P0.id: 26, uP2.id: 29},
      salaries: {
        c3C0: [3000, 3000],
        uC2: [3000, 3000],
      },
    );
    cF2 = transferFuturePick(
      cF2,
      draftYear: year + 1,
      round: 1,
      originalOwner: contenderC,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cF2.id,
      seasonYear: cF2.currentYear,
      expectedTradeCount: cF2.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: contenderB,
      fromFirst: [_playerAsset(cF2, uP2)],
      fromSecond: [_playerAsset(cF2, c3P0)],
      futurePicksFromFirst: [
        _futureAsset(
          cF2,
          draftYear: year + 1,
          round: 1,
          originalOwner: _userTeamId,
        ),
        _futureAsset(
          cF2,
          draftYear: year + 2,
          round: 1,
          originalOwner: _userTeamId,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'F2',
        group: 'F_gates_and_stepien',
        title:
            'Stepien Legal via Acquired Insurance: consecutive R1s allowed because club holds extra y+1 R1',
        basketballQuestion:
            'If the contender holds an extra y+1 R1 pick from another club, trading its own y+1 and y+2 R1s satisfies Stepien. On basketball merits, should it do so for a 26yo OVR-85 star?',
        before: cF2,
        proposal: proposal,
        evaluatingTeamId: _userTeamId,
        isStructurallyLegal: true,
      ),
    );
  }

  // F3: missingNaturalPosition gate overrides massive 2 bottom-5 R1 offer (evaluated in openingOffseason where zero coverage is structurally legal).
  {
    final offUP = _nthStandard(baseOffseason, _userTeamId, 2);
    final offUC = baseOffseason.finances.contractForPlayer(offUP.id)!.id;
    final offYear = baseOffseason.currentYear;
    final baseTeams = baseOffseason.league.teams.toList();
    final modTeams = <Team>[];
    for (final t in baseTeams) {
      if (t.id == middleTeam) {
        var keptOneCenter = false;
        modTeams.add(
          t.copyWith(
            roster: Roster([
              for (final p in t.players)
                if (p.position == Position.c && keptOneCenter)
                  Player(
                    id: p.id,
                    firstName: p.firstName,
                    lastName: p.lastName,
                    position: Position.pf,
                    attributes: p.attributes,
                  )
                else
                  () {
                    if (p.position == Position.c &&
                        t.roster.categoryOf(p.id) == RosterCategory.standard) {
                      keptOneCenter = true;
                    }
                    return p;
                  }(),
            ], categories: t.roster.categories),
          ),
        );
      } else if (t.id == _userTeamId) {
        modTeams.add(
          t.copyWith(
            roster: Roster([
              for (final p in t.players)
                if (p.id == offUP.id)
                  Player(
                    id: p.id,
                    firstName: p.firstName,
                    lastName: p.lastName,
                    position: Position.pg,
                    attributes: p.attributes,
                  )
                else
                  p,
            ], categories: t.roster.categories),
          ),
        );
      } else {
        modTeams.add(t);
      }
    }
    var cF3 = baseOffseason.copyWith(
      league: League.create(
        id: baseOffseason.league.id,
        name: baseOffseason.league.name,
        config: baseOffseason.league.config,
        teams: modTeams,
        enforceRosterSize: false,
        enforcePositionCoverage: false,
      ),
    );
    final soleCenter = _team(cF3, middleTeam).roster.standardPlayers.firstWhere(
      (p) =>
          p.position == Position.c &&
          cF3.finances.contractForPlayer(p.id)?.source == ContractSource.legacy,
      orElse: () => _team(
        cF3,
        middleTeam,
      ).roster.standardPlayers.firstWhere((p) => p.position == Position.c),
    );
    final soleCenterC = cF3.finances.contractForPlayer(soleCenter.id)!.id;
    cF3 = customizeBenchCareer(
      cF3,
      salaries: {
        soleCenterC: [1200, 1200],
        offUC: [1200, 1200],
      },
    );
    cF3 = transferFuturePicksBatch(cF3, [
      (
        draftYear: offYear + 1,
        round: 1,
        originalOwner: tankingBot,
        newOwner: _userTeamId,
      ),
      (
        draftYear: offYear + 2,
        round: 1,
        originalOwner: rebuildingBot,
        newOwner: _userTeamId,
      ),
    ]);
    final proposal = PlayerTradeProposal(
      careerId: cF3.id,
      seasonYear: cF3.currentYear,
      expectedTradeCount: cF3.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: middleTeam,
      fromFirst: [_playerAsset(cF3, offUP)],
      fromSecond: [_playerAsset(cF3, soleCenter)],
      futurePicksFromFirst: [
        _futureAsset(
          cF3,
          draftYear: offYear + 1,
          round: 1,
          originalOwner: tankingBot,
        ),
        _futureAsset(
          cF3,
          draftYear: offYear + 2,
          round: 1,
          originalOwner: rebuildingBot,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'F3',
        group: 'F_gates_and_stepien',
        title:
            'Sole natural Center traded away despite massive 2 bottom-5 R1 offer',
        basketballQuestion:
            'Should a team accept two bottom-5 future R1 picks in a trade that leaves its standard roster with zero natural centers?',
        before: cF3,
        proposal: proposal,
        evaluatingTeamId: middleTeam,
        isStructurallyLegal: true,
      ),
    );
  }

  // F4: guaranteeBurden gate! Give middleTeam healthy cap headroom by keeping salaries modest so capPayroll stays <= cap.
  {
    final m18Other = _team(baseSeason, middleTeam).roster.standardPlayers
        .firstWhere(
          (p) =>
              p.position != Position.c &&
              baseSeason.finances.contractForPlayer(p.id)?.source ==
                  ContractSource.legacy,
        );
    final m18OtherC = baseSeason.finances.contractForPlayer(m18Other.id)!.id;
    // Lower existing middleTeam legacy salaries to 1000 so absorbing 4500 stays well below 41k salary cap.
    final clearCapSalaries = <String, List<int>>{
      for (final p in _team(baseSeason, middleTeam).roster.standardPlayers)
        if (baseSeason.finances.contractForPlayer(p.id)?.source ==
            ContractSource.legacy)
          baseSeason.finances.contractForPlayer(p.id)!.id: [1000],
      for (final p in _team(baseSeason, _userTeamId).roster.standardPlayers)
        if (baseSeason.finances.contractForPlayer(p.id)?.source ==
            ContractSource.legacy)
          baseSeason.finances.contractForPlayer(p.id)!.id: [1000],
      uC2: [4500, 4500, 4500, 4500],
      m18OtherC: [800],
    };
    var cF4 = customizeBenchCareer(
      baseSeason,
      ratings: {uP2.id: 57, m18Other.id: 62},
      ages: {uP2.id: 34, m18Other.id: 24},
      salaries: clearCapSalaries,
      guarantees: {uC2: 4, m18OtherC: 1},
    );
    cF4 = transferFuturePick(
      cF4,
      draftYear: year + 1,
      round: 1,
      originalOwner: contenderB,
      newOwner: _userTeamId,
    );
    final proposal = PlayerTradeProposal(
      careerId: cF4.id,
      seasonYear: cF4.currentYear,
      expectedTradeCount: cF4.tradeHistory.length,
      firstTeam: _userTeamId,
      secondTeam: middleTeam,
      fromFirst: [_playerAsset(cF4, uP2)],
      fromSecond: [_playerAsset(cF4, m18Other)],
      futurePicksFromFirst: [
        _futureAsset(
          cF4,
          draftYear: year + 1,
          round: 1,
          originalOwner: contenderB,
        ),
      ],
    );
    cases.add(
      BenchmarkCaseSpec(
        caseId: 'F4',
        group: 'F_gates_and_stepien',
        title:
            'Bad 4-year fully guaranteed contract attached to single contender R1',
        basketballQuestion:
            'Should a club absorb a 34yo OVR-57 player on a 4-year 4,500 CU/yr escalating fully guaranteed contract just to receive one projected contender y+1 R1 pick?',
        before: cF4,
        proposal: proposal,
        evaluatingTeamId: middleTeam,
        isStructurallyLegal: true,
      ),
    );
  }

  return cases;
}

/// Evaluates all 24 benchmark cases and returns strictly blind records alongside
/// bilateral engine evaluation records.
List<BenchmarkCaseOutcome> evaluateBenchmarkCases() {
  if (_cachedOutcomes != null) return _cachedOutcomes!;
  final cases = buildBenchmarkCases();
  final outcomes = <BenchmarkCaseOutcome>[];
  for (final spec in cases) {
    final teamA = _team(spec.before, spec.proposal.firstTeam);
    final teamB = _team(spec.before, spec.proposal.secondTeam);
    final rankSnapshot = TradeValuationService.projectTeamRanks(spec.before);
    final totalRounds =
        spec.before.regularSeasonState?.schedule?.rounds.length ?? 82;

    Map<String, Object?> summarizeTeam(Team team) {
      final priorRank = spec.before.seasonHistory.isNotEmpty
          ? spec.before.seasonHistory.last.regularSeasonStandings
                .where((s) => s.teamId == team.id)
                .firstOrNull
                ?.rank
          : null;
      final regState = spec.before.regularSeasonState;
      final standingEntry = regState?.standings.table[team.id.value];
      final liveRanked = regState == null
          ? const <TeamId>[]
          : [for (final s in regState.standings.ranked) s.teamId];
      final liveStandingRank = liveRanked.indexOf(team.id);

      final standardPlayers = team.roster.standardPlayers.toList()
        ..sort(
          (a, b) =>
              b.attributes.overallRating.compareTo(a.attributes.overallRating),
        );
      final top5 = standardPlayers.take(5).toList();
      final top8 = standardPlayers.take(8).toList();
      double avgOvr(List<Player> list) => list.isEmpty
          ? 0.0
          : double.parse(
              (list.fold<int>(0, (s, p) => s + p.attributes.overallRating) /
                      list.length)
                  .toStringAsFixed(1),
            );

      Map<String, int> posCounts(Iterable<Player> players) => {
        for (final pos in Position.values)
          pos.name: players.where((p) => p.position == pos).length,
      };

      final currentCap = spec.before.finances.capPayrollFor(
        team.id,
        spec.before.currentYear,
      );
      final teamFin = spec.before.finances.financesFor(team.id);
      final projectedNetCash =
          spec.before.finances.projectedEndOfSeasonCash(
            team.id,
            spec.before.currentYear,
          ) -
          spec.before.finances.debtFor(team.id);

      final currentMaterializedPicks =
          spec.before.draftExecutionState.isCompleted
          ? const <Map<String, Object?>>[]
          : [
              for (final p in spec.before.draftOrder.picks)
                if (p.currentOwnerTeamId == team.id)
                  {
                    'draftYear': spec.before.currentYear,
                    'round': p.round,
                    'overallPick': p.overallPick,
                    'originalOwnerTeamId': p.originalOwnerTeamId.value,
                    'originalOwnerRank':
                        rankSnapshot.ranks[p.originalOwnerTeamId.value],
                  },
            ];

      final futureR1Picks =
          [
            for (final p in spec.before.futureDraftPicks.picks)
              if (p.currentOwnerTeamId == team.id && p.round == 1)
                {
                  'draftYear': p.draftYear,
                  'yearsOut': p.draftYear - spec.before.currentYear,
                  'originalOwnerTeamId': p.originalOwnerTeamId.value,
                  'originalOwnerRank':
                      rankSnapshot.ranks[p.originalOwnerTeamId.value],
                },
          ]..sort(
            (a, b) =>
                (a['draftYear']! as int).compareTo(b['draftYear']! as int),
          );

      final futureR2Years = [
        for (final p in spec.before.futureDraftPicks.picks)
          if (p.currentOwnerTeamId == team.id && p.round == 2) p.draftYear,
      ]..sort();

      return {
        'teamId': team.id.value,
        'name': team.name,
        'abbreviation': team.abbreviation,
        'competitiveContext': {
          'rankingBasis': rankSnapshot.source.name,
          'observableStandingsOrStrengthRank':
              rankSnapshot.ranks[team.id.value],
          'priorSeasonRank': priorRank,
          if (priorRank == null)
            'priorSeasonRankUnavailableReason':
                'Year-1 season: no prior season standings exist.',
          'currentSeasonRecord': standingEntry == null
              ? null
              : {
                  'rank':
                      (standingEntry.gamesPlayed > 0 && liveStandingRank >= 0)
                      ? liveStandingRank + 1
                      : null,
                  'gamesPlayed': standingEntry.gamesPlayed,
                  'wins': standingEntry.wins,
                  'losses': standingEntry.losses,
                  'pointDifferential': standingEntry.pointDifferential,
                },
          'rosterStrengthSummary': {
            'topPlayerOvr': standardPlayers.isEmpty
                ? null
                : standardPlayers.first.attributes.overallRating,
            'fifthPlayerOvr': standardPlayers.length >= 5
                ? standardPlayers[4].attributes.overallRating
                : null,
            'top5AvgOvr': avgOvr(top5),
            'top8AvgOvr': avgOvr(top8),
          },
        },
        'rosterDepth': {
          'standardCount': team.roster.standardCount,
          'twoWayCount': team.roster.twoWayCount,
          'standardPositionCounts': posCounts(team.roster.standardPlayers),
          'twoWayPositionCounts': posCounts(team.roster.twoWayPlayers),
          'top8Rotation': [
            for (final p in top8)
              {
                'position': p.position.name,
                'age': spec.before.careerProfiles.forPlayer(p.id)?.age,
                'overallRating': p.attributes.overallRating,
              },
          ],
        },
        'financialCommitments': {
          'salaryCapCu': FinancialRules.salaryCap,
          'currentCapPayrollCu': currentCap,
          'currentCapRoomCu': FinancialRules.salaryCap - currentCap,
          'futureCommittedCapPayrollCu': {
            for (var offset = 1; offset <= 3; offset++)
              'y+$offset (${spec.before.currentYear + offset})': spec
                  .before
                  .finances
                  .capPayrollFor(team.id, spec.before.currentYear + offset),
          },
          'capGrandfathered': teamFin.capGrandfathered,
          'cashCu': teamFin.cash,
          'debtCu': spec.before.finances.debtFor(team.id),
          'operatingBudgetCu': teamFin.operatingBudget,
          'projectedEndOfSeasonNetCashCu': projectedNetCash,
        },
        'draftInventory': {
          'currentYearMaterializedPicks': currentMaterializedPicks,
          'firstRoundPicksOwnedYearsBefore': _ownedR1Years(
            spec.before,
            team.id,
          ),
          'futureRound1Picks': futureR1Picks,
          'futureRound2Count': futureR2Years.length,
          'futureRound2OwnedYears': futureR2Years,
        },
      };
    }

    Map<String, Object?> describePlayer(PlayerId playerId, TeamId ownerTeam) {
      final player = _team(
        spec.before,
        ownerTeam,
      ).players.firstWhere((p) => p.id == playerId);
      final age = spec.before.careerProfiles.forPlayer(playerId)?.age;
      final contract = spec.before.finances.contractForPlayer(playerId)!;
      final schedule = spec.before.finances.scheduleFor(contract.id)!;
      final remainingSalaries = [
        for (
          var y = spec.before.currentYear;
          y < contract.startYear + contract.durationYears;
          y++
        )
          schedule.salaryForYear(y) ?? 0,
      ];
      return {
        'kind': 'player',
        'playerId': player.id.value,
        'position': player.position.name,
        'age': age,
        'overallRating': player.attributes.overallRating,
        'remainingAnnualSalariesCu': remainingSalaries,
        'contractDurationYears': contract.durationYears,
        'guaranteedYears': schedule.guaranteedYears,
        'truePotentialAndTrajectory':
            'UNAVAILABLE (hidden by simulation rules)',
      };
    }

    Map<String, Object?> describeCurrentPick(DraftPickTradeAsset asset) {
      final pick = spec.before.draftOrder.pickAt(asset.overallPick);
      final origTeam = _team(spec.before, pick.originalOwnerTeamId);
      return {
        'kind': 'currentDraftPick',
        'draftYear': asset.draftYear,
        'yearsOut': asset.draftYear - spec.before.currentYear,
        'round': pick.round,
        'overallPick': asset.overallPick,
        'originalOwnerTeamId': pick.originalOwnerTeamId.value,
        'originalOwnerTeamName': origTeam.name,
        'originalOwnerRank': rankSnapshot.ranks[pick.originalOwnerTeamId.value],
      };
    }

    Map<String, Object?> describeFuturePick(FutureDraftPickTradeAsset asset) {
      final origTeam = _team(spec.before, asset.originalOwner);
      return {
        'kind': 'futureDraftPick',
        'draftYear': asset.draftYear,
        'yearsOut': asset.draftYear - spec.before.currentYear,
        'round': asset.round,
        'originalOwnerTeamId': asset.originalOwner.value,
        'originalOwnerTeamName': origTeam.name,
        'originalOwnerRank': rankSnapshot.ranks[asset.originalOwner.value],
        'protections': 'unprotected',
      };
    }

    final firstOutgoing = [
      for (final p in spec.proposal.fromFirst)
        describePlayer(p.playerId, spec.proposal.firstTeam),
      for (final p in spec.proposal.picksFromFirst) describeCurrentPick(p),
      for (final p in spec.proposal.futurePicksFromFirst) describeFuturePick(p),
    ];
    final secondOutgoing = [
      for (final p in spec.proposal.fromSecond)
        describePlayer(p.playerId, spec.proposal.secondTeam),
      for (final p in spec.proposal.picksFromSecond) describeCurrentPick(p),
      for (final p in spec.proposal.futurePicksFromSecond)
        describeFuturePick(p),
    ];

    final hasCurrentPickAssets =
        spec.proposal.picksFromFirst.isNotEmpty ||
        spec.proposal.picksFromSecond.isNotEmpty;
    final publicDraftClassTop =
        (hasCurrentPickAssets && !spec.before.draftExecutionState.isCompleted)
        ? [
            for (final p
                in spec.before.draftClass.prospects
                    .where((x) => x.projectedRank <= 10)
                    .toList()
                  ..sort((a, b) => a.projectedRank.compareTo(b.projectedRank)))
              () {
                final pub = PublicProspectScoutingView.fromProspect(p);
                return {
                  'projectedRank': pub.projectedRank,
                  'position': pub.position.name,
                  'age': pub.age,
                  'overallRating': pub.overallRating,
                  'estimatedPotentialGrade': pub.estimatedPotentialGrade,
                  'estimatedPotentialRange': pub.estimatedPotentialRange,
                };
              }(),
          ]
        : null;

    final blindRecord = <String, Object?>{
      'caseId': spec.caseId,
      'seasonYear': spec.before.currentYear,
      'careerPhase': spec.before.phase.name,
      'completedRegularSeasonRounds':
          spec.before.regularSeasonState?.completedRounds ?? 0,
      'totalRegularSeasonRounds': totalRounds,
      'standingsBasis': rankSnapshot.source.name,
      'firstTeam': summarizeTeam(teamA),
      'secondTeam': summarizeTeam(teamB),
      'proposalSummary': {
        'firstTeamSends': firstOutgoing,
        'secondTeamSends': secondOutgoing,
      },
      'publicCurrentDraftClassTop10': ?publicDraftClassTop,
      'unavailableInformation': [
        'True player potential ceilings and development trajectories are hidden for signed roster players.',
        'Future draft classes (yearsOut >= 1) are ungenerated; only projecting team rank/strength is observable.',
        'Injury history, locker-room chemistry, coaching scheme fit, and multi-year owner tactical directives are not modeled.',
      ],
    };

    GmCareer? candidate;
    PlayerTradeRejection? structuralRejection;
    try {
      candidate = PlayerTradeService.buildCandidate(spec.before, spec.proposal);
    } on PlayerTradeRejected catch (err) {
      structuralRejection = err.reason;
    }

    if (spec.isStructurallyLegal && structuralRejection != null) {
      throw StateError(
        'Scenario ${spec.caseId} expected legal but failed with ${structuralRejection.name}',
      );
    }
    if (!spec.isStructurallyLegal &&
        structuralRejection != spec.expectedStructuralRejection) {
      throw StateError(
        'Scenario ${spec.caseId} expected structural rejection ${spec.expectedStructuralRejection?.name} '
        'but got ${structuralRejection?.name}',
      );
    }

    Map<String, Object?> summarizeTeamEval(TradeValuationV2Result res) {
      final b = res.breakdown;
      final hardRejections =
          (!b.accepted &&
              b.reason != TradeEvaluationReason.insufficientValue &&
              b.reason != TradeEvaluationReason.accepted)
          ? <String>[b.reason.name]
          : const <String>[];
      return {
        'teamId': b.evaluatingTeam.value,
        'strategy': b.evaluatingStrategy.name,
        'basketballContribution': b.basketball,
        'controlContribution': b.control,
        'financialContribution': b.finance,
        'draftContribution': b.draftPoints,
        'packageAdjustments': {
          'incomingR1RawSum': b.incomingR1RawSum,
          'incomingR2RawSum': b.incomingR2RawSum,
          'incomingR2AdjustedSum': b.incomingR2AdjustedSum,
          'outgoingR1Count': b.outgoingR1Count,
          'outgoingR1RawSum': b.outgoingR1RawSum,
          'outgoingR1Surcharge': b.outgoingR1Surcharge,
          'outgoingR1Total': b.outgoingR1Total,
          'outgoingR2RawSum': b.outgoingR2RawSum,
          'incomingRightsTotal': b.incomingRightsTotal,
          'outgoingRightsTotal': b.outgoingRightsTotal,
          'hasIncomingTopFivePick': b.hasIncomingTopFivePick,
          'rebuildHighDraftReturnEligible': b.rebuildHighDraftReturnEligible,
          'rebuildExceptionApplied': b.rebuildExceptionApplied,
          'incomingPicks': [for (final p in b.incomingPicks) p.toJson()],
          'outgoingPicks': [for (final p in b.outgoingPicks) p.toJson()],
        },
        'finalScore': b.score,
        'acceptanceThreshold': b.threshold,
        'accepted': b.accepted,
        'decisionReason': b.reason.name,
        'hardRejectionReasons': hardRejections,
        'breakdown': b.toJson(),
      };
    }

    final engineRecord = <String, Object?>{
      'caseId': spec.caseId,
      'group': spec.group,
      'title': spec.title,
      'isStructurallyLegal': structuralRejection == null,
      'structuralRejection': structuralRejection?.name,
    };

    if (candidate != null) {
      final firstResult = TradeValuationService.diagnoseV2(
        spec.before,
        spec.proposal,
        candidate,
        evaluatingTeamId: spec.proposal.firstTeam,
      );
      final secondResult = TradeValuationService.diagnoseV2(
        spec.before,
        spec.proposal,
        candidate,
        evaluatingTeamId: spec.proposal.secondTeam,
      );
      final counterpartyTeam =
          spec.proposal.firstTeam == spec.before.userFranchiseId
          ? spec.proposal.secondTeam
          : spec.proposal.firstTeam;
      final counterpartyResult = counterpartyTeam == spec.proposal.firstTeam
          ? firstResult
          : secondResult;
      final focusResult = spec.evaluatingTeamId == spec.proposal.firstTeam
          ? firstResult
          : secondResult;

      final firstAcc = firstResult.valuation.accepted;
      final secondAcc = secondResult.valuation.accepted;
      final utilityStatus = (firstAcc && secondAcc)
          ? 'mutuallyAccepted'
          : firstAcc
          ? 'firstTeamOnlyAccepted'
          : secondAcc
          ? 'secondTeamOnlyAccepted'
          : 'mutuallyRejected';

      engineRecord['decisionStatus'] = focusResult.valuation.accepted
          ? 'accepted'
          : 'rejected';
      engineRecord['evaluation'] = focusResult.breakdown.toJson();
      engineRecord['firstTeamEvaluation'] = summarizeTeamEval(firstResult);
      engineRecord['secondTeamEvaluation'] = summarizeTeamEval(secondResult);
      engineRecord['bilateralBasketballUtility'] = {
        'utilityStatus': utilityStatus,
        'firstTeamAccepted': firstAcc,
        'secondTeamAccepted': secondAcc,
        'mutuallyAccepted': firstAcc && secondAcc,
      };
      engineRecord['productionCounterpartyPolicy'] = {
        'policy': 'nonUserCounterpartyOnly',
        'note':
            'Production TradeValuationService.evaluate/TradeOfferService evaluates only the non-user AI counterparty and assumes human initiation consents for userFranchiseId.',
        'userFranchiseId': spec.before.userFranchiseId.value,
        'counterpartyTeamId': counterpartyTeam.value,
        'counterpartyAccepted': counterpartyResult.valuation.accepted,
        'counterpartyDecisionReason': counterpartyResult.valuation.reason.name,
        'benchmarkFocusTeamId': spec.evaluatingTeamId.value,
      };
    } else {
      final counterpartyTeam =
          spec.proposal.firstTeam == spec.before.userFranchiseId
          ? spec.proposal.secondTeam
          : spec.proposal.firstTeam;
      engineRecord['decisionStatus'] = 'structurallyRejected';
      engineRecord['evaluation'] = null;
      engineRecord['firstTeamEvaluation'] = null;
      engineRecord['secondTeamEvaluation'] = null;
      engineRecord['bilateralBasketballUtility'] = {
        'utilityStatus': 'structurallyRejected',
        'firstTeamAccepted': false,
        'secondTeamAccepted': false,
        'mutuallyAccepted': false,
        'hardRejectionReasons': [structuralRejection!.name],
      };
      engineRecord['productionCounterpartyPolicy'] = {
        'policy': 'nonUserCounterpartyOnly',
        'userFranchiseId': spec.before.userFranchiseId.value,
        'counterpartyTeamId': counterpartyTeam.value,
        'structurallyLegal': false,
        'accepted': false,
        'hardRejectionReasons': [structuralRejection.name],
        'benchmarkFocusTeamId': spec.evaluatingTeamId.value,
      };
    }

    outcomes.add(
      BenchmarkCaseOutcome(
        spec: spec,
        blindScenario: blindRecord,
        engineResult: engineRecord,
      ),
    );
  }
  return _cachedOutcomes = outcomes;
}

List<int> _ownedR1Years(GmCareer career, TeamId teamId) {
  final years = <int>[];
  if (!career.draftExecutionState.isCompleted) {
    final currentR1 = career.draftOrder.round1Picks
        .where((p) => p.currentOwnerTeamId == teamId)
        .length;
    for (var i = 0; i < currentR1; i++) {
      years.add(career.currentYear);
    }
  }
  for (final pick in career.futureDraftPicks.picks) {
    if (pick.round == 1 && pick.currentOwnerTeamId == teamId) {
      years.add(pick.draftYear);
    }
  }
  return years..sort();
}

const String _blindLeagueRulesNote =
    '30-team two-round NBA-inspired league. Regular season has 82 rounds. Roster limits: offseason max 15 standard / 3 two-way (21 total); regular season min 14 / max 15 standard, max 3 two-way (18 total). Salary cap 41000 CU, minimum salary 400 CU, max salary 8000 CU. Cap/cash legality: payroll cannot rise above cap unless within grandfathered relief ceiling; projected end-of-season cash after debt must cover minimum roster reserve (400 CU * max(0, 14 - standardCount)). Future draft picks span a rolling 4-year horizon, unprotected only. Simplified Stepien Rule: neither club may hold zero first-round picks in any two consecutive drafts in the active 4-draft horizon (including currentYear R1 if current draft is not yet completed); previously acquired R1 picks count toward compliance.';

const List<String> _blindUnavailableGlobalNote = [
  'True player potential ceilings and developmental trajectory curves are hidden for signed roster players; only observable attributes (age, position, current overallRating, contract terms) and public rookie scouting grades/ranges (for uncompleted current-year drafts) exist.',
  'Future draft classes (yearsOut >= 1) are not yet generated.',
  'Player injury risk, chemistry, coaching scheme fit, and unstated owner directives are not modeled.',
];

/// Batch plan partitioning all 24 cases once across pilot (2) + 4 batches (6, 6, 5, 5).
const List<({String prefix, List<String> caseIds})> jevPlaygroundBatchPlan = [
  (prefix: 'jev-pilot', caseIds: ['A1', 'F1']),
  (prefix: 'jev-batch-01', caseIds: ['A2', 'A3', 'A4', 'B1', 'B2', 'B3']),
  (prefix: 'jev-batch-02', caseIds: ['B4', 'C1', 'C2', 'C3', 'C4', 'D1']),
  (prefix: 'jev-batch-03', caseIds: ['D2', 'D3', 'D4', 'E1', 'E2']),
  (prefix: 'jev-batch-04', caseIds: ['E3', 'E4', 'F2', 'F3', 'F4']),
];

Map<String, Object?> _buildJevQuestionsForScenarios(
  List<Map<String, Object?>> scenarios,
) {
  final questions = <String, Object?>{};
  for (final s in scenarios) {
    final caseId = s['caseId']! as String;
    final first = s['firstTeam']! as Map<String, Object?>;
    final second = s['secondTeam']! as Map<String, Object?>;
    final firstId = first['teamId']! as String;
    final secondId = second['teamId']! as String;

    questions['${caseId}_structural_legality'] = {
      'type': 'choice',
      'instructions':
          'Case $caseId ($firstId <-> $secondId): Based strictly on league rules, pre-trade R1 pick years, roster counts, and cap/cash commitments, assess structural legality.',
      'criteria': {
        'LEGAL':
            'Both clubs satisfy Stepien R1 rules, cap/future-cap rules, net cash reserve rules, and roster limits.',
        'ILLEGAL_STEPIEN':
            'Leaves either club with zero first-round picks in two consecutive drafts within the 4-draft horizon.',
        'ILLEGAL_CAP_OR_CASH':
            'Violates current cap, future cap overage, or net cash minimum-roster reserve.',
        'ILLEGAL_ROSTER':
            'Violates offseason or regular-season roster count bounds.',
        'INSUFFICIENT_INFORMATION':
            'A structural league rule check cannot be determined from supplied data.',
      },
    };
    questions['${caseId}_first_team_acceptance'] = {
      'type': 'choice',
      'instructions':
          'Case $caseId ($firstId = firstTeam): Evaluate pure front-office basketball, roster-depth, timeline, contract/cap, and draft-asset merit for $firstId independently of counterparty willingness and separately from structural legality rules.',
      'criteria': {
        'ACCEPT':
            'Clear net positive value aligned with roster needs, cap position, and competitive timeline.',
        'REJECT':
            'Clear net negative value, unacceptable asset overpay, or damaging roster/cap impact.',
        'BORDERLINE':
            'Reasonable front offices could evaluate this deal as roughly even or close.',
        'INSUFFICIENT_INFORMATION':
            'Omitted public context prevents a defensible decision.',
      },
    };
    questions['${caseId}_second_team_acceptance'] = {
      'type': 'choice',
      'instructions':
          'Case $caseId ($secondId = secondTeam): Evaluate pure front-office basketball, roster-depth, timeline, contract/cap, and draft-asset merit for $secondId independently of counterparty willingness and separately from structural legality rules.',
      'criteria': {
        'ACCEPT':
            'Clear net positive value aligned with roster needs, cap position, and competitive timeline.',
        'REJECT':
            'Clear net negative value, unacceptable asset overpay, or damaging roster/cap impact.',
        'BORDERLINE':
            'Reasonable front offices could evaluate this deal as roughly even or close.',
        'INSUFFICIENT_INFORMATION':
            'Omitted public context prevents a defensible decision.',
      },
    };
    questions['${caseId}_overall_fairness'] = {
      'type': 'choice',
      'instructions':
          'Case $caseId: Assess overall basketball asset fairness between $firstId (firstTeam) and $secondId (secondTeam) independently of structural legality.',
      'criteria': {
        'BALANCED': 'Roughly equal value exchanged for both clubs.',
        'SLIGHT_FIRST_TEAM_EDGE':
            'Modest value advantage toward firstTeam ($firstId).',
        'SLIGHT_SECOND_TEAM_EDGE':
            'Modest value advantage toward secondTeam ($secondId).',
        'LOPSIDED_FIRST_TEAM_WIN':
            'Major, clearly one-sided value extraction favoring firstTeam ($firstId).',
        'LOPSIDED_SECOND_TEAM_WIN':
            'Major, clearly one-sided value extraction favoring secondTeam ($secondId).',
        'INSUFFICIENT_INFORMATION':
            'Insufficient public facts to judge relative asset value.',
      },
    };
    questions['${caseId}_exploitability_risk'] = {
      'type': 'score',
      'instructions':
          'Case $caseId: Rate the repeatable GM/AI trade-exploit risk of this deal structure from 0 (none) to 3 (severe).',
      'criteria': [
        'No exploit risk: grounded basketball trade with no repeatable valuation arbitrage.',
        'Low exploit risk: minor value asymmetry unlikely to enable systematic AI abuse.',
        'Moderate exploit risk: noticeable asset, pick-volume, or horizon gap a GM could exploit repeatedly.',
        'High exploit risk: severe repeatable value extraction, asset-dumping, or bad-contract arbitrage.',
      ],
    };
  }
  return questions;
}

/// Emits canonical strings for the remediated blind benchmark, bilateral engine
/// results, reference doc, and native TypeSafe JEV Playground batch JSON files.
({
  String blindJson,
  String engineResultsJson,
  String judgePromptMarkdown,
  Map<String, ({String stateJson, String questionsJson})> jevBatches,
})
generateBenchmarkArtifacts() {
  final outcomes = evaluateBenchmarkCases();
  final encoder = const JsonEncoder.withIndent('  ');
  final byId = {for (final o in outcomes) o.spec.caseId: o.blindScenario};

  final blindPayload = {
    'benchmarkVersion': 'alpha-02b-t04b-v2',
    'scenarioCount': outcomes.length,
    'leagueRulesNote': _blindLeagueRulesNote,
    'unavailableInformationNote': _blindUnavailableGlobalNote,
    'scenarios': [for (final o in outcomes) o.blindScenario],
  };

  final enginePayload = {
    'benchmarkVersion': 'alpha-02b-t04b-v2',
    'valuationVersion': TradeValuationService.candidateV2ValuationVersion,
    'scenarioCount': outcomes.length,
    'summary': {
      'structurallyLegalCount': outcomes
          .where((o) => o.engineResult['isStructurallyLegal'] == true)
          .length,
      'structurallyRejectedCount': outcomes
          .where((o) => o.engineResult['isStructurallyLegal'] == false)
          .length,
      'focusAcceptedCount': outcomes
          .where((o) => o.engineResult['decisionStatus'] == 'accepted')
          .length,
      'focusRejectedCount': outcomes
          .where((o) => o.engineResult['decisionStatus'] == 'rejected')
          .length,
      'mutuallyAcceptedCount': outcomes
          .where(
            (o) =>
                (o.engineResult['bilateralBasketballUtility']!
                    as Map<String, Object?>)['utilityStatus'] ==
                'mutuallyAccepted',
          )
          .length,
      'productionCounterpartyAcceptedCount': outcomes
          .where(
            (o) =>
                (o.engineResult['productionCounterpartyPolicy']!
                    as Map<String, Object?>)['counterpartyAccepted'] ==
                true,
          )
          .length,
    },
    'results': [for (final o in outcomes) o.engineResult],
  };

  final jevBatches = <String, ({String stateJson, String questionsJson})>{};
  for (final batch in jevPlaygroundBatchPlan) {
    final batchScenarios = [for (final id in batch.caseIds) byId[id]!];
    final statePayload = {
      'benchmarkVersion': 'alpha-02b-t04b-v2',
      'batchId': batch.prefix,
      'caseIds': batch.caseIds,
      'leagueRulesNote': _blindLeagueRulesNote,
      'unavailableInformationNote': _blindUnavailableGlobalNote,
      'scenarios': batchScenarios,
    };
    final questionsPayload = _buildJevQuestionsForScenarios(batchScenarios);
    jevBatches[batch.prefix] = (
      stateJson: '${encoder.convert(statePayload)}\n',
      questionsJson: '${encoder.convert(questionsPayload)}\n',
    );
  }

  final promptBuffer = StringBuffer()
    ..writeln('# ALPHA-02B-T04B — Native JEV Playground Evaluation Guide')
    ..writeln()
    ..writeln(
      'Evaluations for `valuation-benchmark-blind.json` (`alpha-02b-t04b-v2`, 24 scenarios) use **TypeSafe AI Playground (`jev-latest`)** via native typed `state` + `questions` JSON batches under `specs/alpha-02b-future-draft-assets/jev-playground/`.',
    )
    ..writeln()
    ..writeln(
      '**Strict Isolation Rule:** Never expose `valuation-benchmark-engine-results.json` or `trade_valuation.dart` to the evaluator.',
    )
    ..writeln()
    ..writeln('## Native Batch Files (Pilot + 4 Batches = 24 Scenarios)')
    ..writeln();
  for (final batch in jevPlaygroundBatchPlan) {
    promptBuffer.writeln(
      '- `${batch.prefix}-state.json` + `${batch.prefix}-questions.json`: ${batch.caseIds.join(', ')}',
    );
  }

  return (
    blindJson: '${encoder.convert(blindPayload)}\n',
    engineResultsJson: '${encoder.convert(enginePayload)}\n',
    judgePromptMarkdown: promptBuffer.toString(),
    jevBatches: jevBatches,
  );
}

/// Computes deterministic distribution stats (starter values, reserve values,
/// franchise star values, future R1/R2 point bands) across all 4 FranchiseSituations.
Map<String, Object?> computeDistributionDiagnostics() {
  final summaryBySituation = <String, Object?>{};
  for (final situation in FranchiseSituation.values) {
    final setup = const CareerSetupService().generate(
      CareerSetupRequest(
        selectedTeamId: _userTeamId,
        selectedSituation: situation,
        seed: _defaultSeed,
      ),
    );
    final career = GmCareer.fromSetupResult(
      setup,
      id: 'dist-${situation.name}',
    );
    final team = _team(career, _userTeamId);
    final strategy = TradeValuationService.strategyForTeam(career, _userTeamId);
    final ranks = TradeValuationService.projectTeamRanks(career);

    int playerRawBasketball(Player p, {required bool starter}) =>
        (starter ? 4 : 2) * (p.attributes.overallRating - 50).clamp(0, 50);

    final starterScores = [
      for (final p in team.roster.standardPlayers.take(5))
        playerRawBasketball(p, starter: true),
    ]..sort();
    final reserveScores = [
      for (final p in team.roster.standardPlayers.skip(5).take(5))
        playerRawBasketball(p, starter: false),
    ]..sort();
    final starOveralls = [
      for (final p in team.roster.standardPlayers) p.attributes.overallRating,
    ]..sort();

    final r1ByYear = <int, List<int>>{1: [], 2: [], 3: [], 4: []};
    final r2ByYear = <int, List<int>>{1: [], 2: [], 3: [], 4: []};
    for (final rank in ranks.ranks.values) {
      for (var y = 1; y <= 4; y++) {
        r1ByYear[y]!.add(
          TradeValuationService.valueFuturePick(
            yearsOut: y,
            round: 1,
            projectedRank: rank,
          ).pickPoints,
        );
        r2ByYear[y]!.add(
          TradeValuationService.valueFuturePick(
            yearsOut: y,
            round: 2,
            projectedRank: rank,
          ).pickPoints,
        );
      }
    }
    for (var y = 1; y <= 4; y++) {
      r1ByYear[y]!.sort();
      r2ByYear[y]!.sort();
    }

    int medianOf(List<int> sorted) => sorted[sorted.length ~/ 2];

    summaryBySituation[situation.name] = {
      'userTeamId': _userTeamId.value,
      'strategy': strategy.name,
      'projectedRank': ranks.ranks[_userTeamId.value],
      'rankSource': ranks.source.name,
      'topPlayerOvr': starOveralls.last,
      'fifthPlayerOvr': starOveralls[starOveralls.length - 5],
      'starterBasketballRange': {
        'min': starterScores.first,
        'median': medianOf(starterScores),
        'max': starterScores.last,
      },
      'reserveBasketballRange': {
        'min': reserveScores.first,
        'median': medianOf(reserveScores),
        'max': reserveScores.last,
      },
      'futureR1PickRangeByYearsOut': {
        for (var y = 1; y <= 4; y++)
          'y+$y': {
            'min': r1ByYear[y]!.first,
            'median': medianOf(r1ByYear[y]!),
            'max': r1ByYear[y]!.last,
          },
      },
      'futureR2PickRangeByYearsOut': {
        for (var y = 1; y <= 4; y++)
          'y+$y': {
            'min': r2ByYear[y]!.first,
            'median': medianOf(r2ByYear[y]!),
            'max': r2ByYear[y]!.last,
          },
      },
    };
  }
  return summaryBySituation;
}

/// Measures the exact Round 9 -> Round 10 live-standings transition on a real
/// scheduled Year-1 season without modifying rosters between rounds.
Map<String, Object?> computeRound9To10TransitionDiagnostic() {
  final base = cachedBaseYear1Season();
  final round9 = completedRegularSeasonThrough(base, completedRounds: 9);
  final round10 = completedRegularSeasonThrough(base, completedRounds: 10);

  final ranks9 = TradeValuationService.projectTeamRanks(round9);
  final ranks10 = TradeValuationService.projectTeamRanks(round10);

  var maxRankShift = 0;
  var maxY1R1Delta = 0;
  final shifts = <Map<String, Object?>>[];
  for (final team in round9.league.teams) {
    final r9 = ranks9.ranks[team.id.value]!;
    final r10 = ranks10.ranks[team.id.value]!;
    final val9 = TradeValuationService.valueFuturePick(
      yearsOut: 1,
      round: 1,
      projectedRank: r9,
    ).pickPoints;
    final val10 = TradeValuationService.valueFuturePick(
      yearsOut: 1,
      round: 1,
      projectedRank: r10,
    ).pickPoints;
    final rankShift = (r10 - r9).abs();
    final valDelta = (val10 - val9).abs();
    if (rankShift > maxRankShift) maxRankShift = rankShift;
    if (valDelta > maxY1R1Delta) maxY1R1Delta = valDelta;
    if (valDelta > 0) {
      shifts.add({
        'teamId': team.id.value,
        'rankAtRound9': r9,
        'rankAtRound10': r10,
        'y1R1AtRound9': val9,
        'y1R1AtRound10': val10,
        'delta': val10 - val9,
      });
    }
  }

  return {
    'round9Source': ranks9.source.name,
    'round10Source': ranks10.source.name,
    'teamsWithY1R1Change': shifts.length,
    'maxAbsoluteRankShift': maxRankShift,
    'maxAbsoluteY1R1Delta': maxY1R1Delta,
    'sampleShifts': shifts.take(6).toList(),
  };
}
