import 'draft_order.dart';
import 'draft_pick.dart';
import 'future_draft_pick.dart';
import 'ids.dart';

/// Immutable, canonically ordered collection of unmaterialized future draft picks.
final class FutureDraftPickInventory {
  static const int leagueTeamCount = 30;
  static const int roundsPerDraft = 2;
  static const int picksPerDraftYear = leagueTeamCount * roundsPerDraft;
  static const int preDraftHorizonYears = 3;
  static const int postDraftHorizonYears = 4;

  factory FutureDraftPickInventory({
    required Iterable<FutureDraftPick> picks,
    int? currentYear,
    bool? isDraftCompleted,
    Iterable<TeamId>? validTeamIds,
    bool requireCanonicalOrder = false,
  }) {
    final rawList = picks.toList();
    final sorted = rawList.toList()..sort(FutureDraftPick.compareCanonical);
    if (requireCanonicalOrder) {
      for (var i = 0; i < rawList.length; i++) {
        if (FutureDraftPick.compareCanonical(rawList[i], sorted[i]) != 0) {
          throw const FormatException(
            'FutureDraftPickInventory picks are not in canonical order',
          );
        }
      }
    }
    final validSet = validTeamIds == null
        ? null
        : {for (final id in validTeamIds) id.value};
    if (validSet != null && validSet.length != leagueTeamCount) {
      throw FormatException(
        'Expected $leagueTeamCount unique league teams, found ${validSet.length}',
      );
    }

    final byLogicalId = <String, FutureDraftPick>{};
    final round1OwnersByYear = <int, Set<String>>{};
    final round2OwnersByYear = <int, Set<String>>{};

    for (final pick in sorted) {
      pick.validate(currentYear: currentYear, validTeamIds: validSet);
      if (byLogicalId.containsKey(pick.logicalId)) {
        throw FormatException('Duplicate future draft pick: ${pick.logicalId}');
      }
      byLogicalId[pick.logicalId] = pick;
      final owners = pick.round == 1
          ? round1OwnersByYear.putIfAbsent(pick.draftYear, () => <String>{})
          : round2OwnersByYear.putIfAbsent(pick.draftYear, () => <String>{});
      if (!owners.add(pick.originalOwnerTeamId.value)) {
        throw FormatException(
          'Duplicate original owner ${pick.originalOwnerTeamId.value} '
          'in year ${pick.draftYear} round ${pick.round}',
        );
      }
    }

    final allYears = {
      ...round1OwnersByYear.keys,
      ...round2OwnersByYear.keys,
    }.toList()..sort();
    for (final year in allYears) {
      final r1 = round1OwnersByYear[year]?.length ?? 0;
      final r2 = round2OwnersByYear[year]?.length ?? 0;
      if (r1 != leagueTeamCount || r2 != leagueTeamCount) {
        throw FormatException(
          'Future draft year $year must have $leagueTeamCount R1 and '
          '$leagueTeamCount R2 picks (found R1=$r1, R2=$r2)',
        );
      }
    }

    if (currentYear != null && isDraftCompleted != null) {
      final horizonCount = isDraftCompleted
          ? postDraftHorizonYears
          : preDraftHorizonYears;
      final expectedYears = [
        for (var offset = 1; offset <= horizonCount; offset++)
          currentYear + offset,
      ];
      if (allYears.length != expectedYears.length) {
        throw FormatException(
          'Expected future draft years $expectedYears, got $allYears',
        );
      }
      for (var i = 0; i < expectedYears.length; i++) {
        if (allYears[i] != expectedYears[i]) {
          throw FormatException(
            'Expected future draft years $expectedYears, got $allYears',
          );
        }
      }
    }

    return FutureDraftPickInventory._(
      List.unmodifiable(sorted),
      Map.unmodifiable(byLogicalId),
    );
  }

  const FutureDraftPickInventory._(this.picks, this._byLogicalId);

  /// Deterministically builds an initial inventory where every franchise owns its own picks.
  factory FutureDraftPickInventory.initialFor({
    required int currentYear,
    required bool isDraftCompleted,
    required Iterable<TeamId> teamIds,
  }) {
    if (currentYear < 1) {
      throw FormatException('Invalid currentYear: $currentYear');
    }
    final uniqueTeams = {for (final id in teamIds) id.value: id};
    if (uniqueTeams.length != leagueTeamCount) {
      throw FormatException(
        'Expected $leagueTeamCount unique teams, found ${uniqueTeams.length}',
      );
    }
    final sortedTeamIds = uniqueTeams.values.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final horizonCount = isDraftCompleted
        ? postDraftHorizonYears
        : preDraftHorizonYears;
    final picks = <FutureDraftPick>[
      for (var offset = 1; offset <= horizonCount; offset++)
        for (var round = 1; round <= roundsPerDraft; round++)
          for (final teamId in sortedTeamIds)
            FutureDraftPick(
              draftYear: currentYear + offset,
              round: round,
              originalOwnerTeamId: teamId,
              currentOwnerTeamId: teamId,
            ),
    ];
    return FutureDraftPickInventory(
      picks: picks,
      currentYear: currentYear,
      isDraftCompleted: isDraftCompleted,
      validTeamIds: sortedTeamIds,
      requireCanonicalOrder: true,
    );
  }

  factory FutureDraftPickInventory.fromJsonList(
    List<dynamic> rawPicks, {
    int? currentYear,
    bool? isDraftCompleted,
    Iterable<TeamId>? validTeamIds,
  }) {
    final picks = <FutureDraftPick>[];
    for (final raw in rawPicks) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Malformed FutureDraftPick entry');
      }
      picks.add(FutureDraftPick.fromJson(raw));
    }
    return FutureDraftPickInventory(
      picks: picks,
      currentYear: currentYear,
      isDraftCompleted: isDraftCompleted,
      validTeamIds: validTeamIds,
      requireCanonicalOrder: true,
    );
  }

  final List<FutureDraftPick> picks;
  final Map<String, FutureDraftPick> _byLogicalId;

  int get length => picks.length;
  bool get isEmpty => picks.isEmpty;
  bool get isNotEmpty => picks.isNotEmpty;

  List<int> get draftYears {
    final years = <int>[];
    for (final pick in picks) {
      if (years.isEmpty || years.last != pick.draftYear) {
        years.add(pick.draftYear);
      }
    }
    return List.unmodifiable(years);
  }

  FutureDraftPick? byLogicalId(String logicalId) => _byLogicalId[logicalId];

  FutureDraftPick? pickFor({
    required int draftYear,
    required int round,
    required TeamId originalOwnerTeamId,
  }) =>
      _byLogicalId['logicalPick:$draftYear:r$round:${originalOwnerTeamId.value}'];

  List<FutureDraftPick> forDraftYear(int draftYear) => List.unmodifiable([
    for (final pick in picks)
      if (pick.draftYear == draftYear) pick,
  ]);

  List<FutureDraftPick> forRound(int round) => List.unmodifiable([
    for (final pick in picks)
      if (pick.round == round) pick,
  ]);

  List<FutureDraftPick> forOriginalOwner(TeamId teamId) => List.unmodifiable([
    for (final pick in picks)
      if (pick.originalOwnerTeamId == teamId) pick,
  ]);

  List<FutureDraftPick> forCurrentOwner(TeamId teamId) => List.unmodifiable([
    for (final pick in picks)
      if (pick.currentOwnerTeamId == teamId) pick,
  ]);

  FutureDraftPickInventory transferPick({
    required String logicalId,
    required TeamId fromTeamId,
    required TeamId toTeamId,
  }) => transferBatch([
    (logicalId: logicalId, fromTeamId: fromTeamId, toTeamId: toTeamId),
  ]);

  FutureDraftPickInventory transferBatch(
    Iterable<({String logicalId, TeamId fromTeamId, TeamId toTeamId})>
    transfers,
  ) {
    final updates = <String, TeamId>{};
    for (final t in transfers) {
      final existing = _byLogicalId[t.logicalId];
      if (existing == null) {
        throw StateError('Unknown future draft pick: ${t.logicalId}');
      }
      if (existing.currentOwnerTeamId != t.fromTeamId) {
        throw StateError(
          'Future draft pick ${t.logicalId} is owned by '
          '${existing.currentOwnerTeamId.value}, not ${t.fromTeamId.value}',
        );
      }
      if (t.fromTeamId == t.toTeamId) {
        throw StateError(
          'Future draft pick ${t.logicalId} cannot transfer to same owner',
        );
      }
      if (updates.containsKey(t.logicalId)) {
        throw StateError(
          'Duplicate future draft pick transfer: ${t.logicalId}',
        );
      }
      updates[t.logicalId] = t.toTeamId;
    }
    if (updates.isEmpty) return this;
    return FutureDraftPickInventory(
      picks: [
        for (final pick in picks)
          if (updates[pick.logicalId] case final nextOwner?)
            pick.transferTo(nextOwner)
          else
            pick,
      ],
      requireCanonicalOrder: true,
    );
  }

  /// Appends [draftYear] (`currentYear + 4`) once upon completion of the [currentYear] draft.
  FutureDraftPickInventory replenishDraftYear({
    required int draftYear,
    required int currentYear,
    required Iterable<TeamId> teamIds,
  }) {
    final uniqueTeams = {for (final id in teamIds) id.value: id};
    if (uniqueTeams.length != leagueTeamCount) {
      throw FormatException(
        'Expected $leagueTeamCount unique teams, found ${uniqueTeams.length}',
      );
    }
    final sortedTeamIds = uniqueTeams.values.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    FutureDraftPickInventory(
      picks: picks,
      currentYear: currentYear,
      isDraftCompleted: false,
      validTeamIds: sortedTeamIds,
      requireCanonicalOrder: true,
    );
    final expectedYear = currentYear + postDraftHorizonYears;
    if (draftYear != expectedYear) {
      throw FormatException(
        'Expected replenished draft year $expectedYear, got $draftYear',
      );
    }
    if (draftYears.contains(draftYear)) {
      throw StateError(
        'Future draft year $draftYear has already been replenished',
      );
    }
    final appended = <FutureDraftPick>[
      for (var round = 1; round <= roundsPerDraft; round++)
        for (final teamId in sortedTeamIds)
          FutureDraftPick(
            draftYear: draftYear,
            round: round,
            originalOwnerTeamId: teamId,
            currentOwnerTeamId: teamId,
          ),
    ];
    return FutureDraftPickInventory(
      picks: [...picks, ...appended],
      currentYear: currentYear,
      isDraftCompleted: true,
      validTeamIds: sortedTeamIds,
      requireCanonicalOrder: true,
    );
  }

  /// Materializes [targetYear] onto [slotTemplateOrder] preserving current owners
  /// and removes [targetYear] from the returned post-rollover inventory.
  ({DraftOrder draftOrder, FutureDraftPickInventory remainingInventory})
  materializeYear({
    required int targetYear,
    required DraftOrder slotTemplateOrder,
    required Iterable<TeamId> validTeamIds,
  }) {
    if (targetYear < 2) {
      throw FormatException(
        'Rollover materialization targetYear must be >= 2, got $targetYear',
      );
    }
    final uniqueTeams = {for (final id in validTeamIds) id.value: id};
    if (uniqueTeams.length != leagueTeamCount) {
      throw FormatException(
        'Expected $leagueTeamCount unique teams, found ${uniqueTeams.length}',
      );
    }
    final sortedTeamIds = uniqueTeams.values.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    FutureDraftPickInventory(
      picks: picks,
      currentYear: targetYear - 1,
      isDraftCompleted: true,
      validTeamIds: sortedTeamIds,
      requireCanonicalOrder: true,
    );
    slotTemplateOrder.validate();
    final yearPicks = forDraftYear(targetYear);
    if (yearPicks.length != picksPerDraftYear) {
      throw FormatException(
        'Expected $picksPerDraftYear picks for targetYear $targetYear, '
        'got ${yearPicks.length}',
      );
    }
    final materializedPicks = <DraftPick>[];
    for (final slot in slotTemplateOrder.picks) {
      final asset = pickFor(
        draftYear: targetYear,
        round: slot.round,
        originalOwnerTeamId: slot.originalOwnerTeamId,
      );
      if (asset == null) {
        throw StateError(
          'Missing future draft pick for year $targetYear '
          'round ${slot.round} ${slot.originalOwnerTeamId.value}',
        );
      }
      if (!uniqueTeams.containsKey(asset.currentOwnerTeamId.value)) {
        throw FormatException(
          'Future draft pick ${asset.logicalId} references unknown owner '
          '${asset.currentOwnerTeamId.value}',
        );
      }
      materializedPicks.add(
        DraftPick(
          round: slot.round,
          pickInRound: slot.pickInRound,
          overallPick: slot.overallPick,
          originalOwnerTeamId: asset.originalOwnerTeamId,
          currentOwnerTeamId: asset.currentOwnerTeamId,
        ),
      );
    }
    final remaining = FutureDraftPickInventory(
      picks: [
        for (final pick in picks)
          if (pick.draftYear != targetYear) pick,
      ],
      currentYear: targetYear,
      isDraftCompleted: false,
      validTeamIds: sortedTeamIds,
      requireCanonicalOrder: true,
    );
    return (
      draftOrder: DraftOrder(picks: materializedPicks),
      remainingInventory: remaining,
    );
  }

  List<Map<String, dynamic>> toJsonList() => [
    for (final pick in picks) pick.toJson(),
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! FutureDraftPickInventory ||
        other.picks.length != picks.length) {
      return false;
    }
    for (var i = 0; i < picks.length; i++) {
      if (other.picks[i] != picks[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(picks);
}
