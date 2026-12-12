import 'package:flutter/foundation.dart';
import 'package:simulation_core/simulation_core.dart';

/// Origin filter options for [LeagueTransactionFilter].
enum LeagueTransactionOriginFilter {
  all('All Trades'),
  human('Human'),
  autonomous('Autonomous'),
  legacyUnknown('Legacy Unknown'),
  aiOfferedHumanAccepted('AI Offer Accepted');

  const LeagueTransactionOriginFilter(this.label);
  final String label;
}

/// Immutable, read-only filter criteria for [LeagueTransactionHistoryView].
@immutable
final class LeagueTransactionFilter {
  const LeagueTransactionFilter({
    this.seasonYear,
    this.teamId,
    this.origin = LeagueTransactionOriginFilter.all,
  });

  final int? seasonYear;
  final TeamId? teamId;
  final LeagueTransactionOriginFilter origin;

  LeagueTransactionFilter copyWith({
    int? Function()? seasonYear,
    TeamId? Function()? teamId,
    LeagueTransactionOriginFilter? origin,
  }) => LeagueTransactionFilter(
    seasonYear: seasonYear != null ? seasonYear() : this.seasonYear,
    teamId: teamId != null ? teamId() : this.teamId,
    origin: origin ?? this.origin,
  );
}

/// Read-only presentation model for one transferred trade asset.
@immutable
final class LeagueTransactionAssetView {
  const LeagueTransactionAssetView({
    required this.kind,
    required this.fromTeamId,
    required this.toTeamId,
    required this.title,
    required this.subtitle,
    this.historicalDetail,
  });

  final TradeAssetKind kind;
  final TeamId fromTeamId;
  final TeamId toTeamId;
  final String title;
  final String subtitle;
  final String? historicalDetail;
}

/// Read-only presentation model for one completed [TradeRecord].
@immutable
final class LeagueTransactionEntry {
  const LeagueTransactionEntry({
    required this.id,
    required this.seasonYear,
    required this.sequence,
    required this.phase,
    required this.completedRounds,
    required this.timingLabel,
    required this.origin,
    required this.originLabel,
    required this.firstTeamId,
    required this.secondTeamId,
    required this.firstTeamName,
    required this.firstTeamAbbr,
    required this.secondTeamName,
    required this.secondTeamAbbr,
    required this.initiatingTeamId,
    required this.initiatingTeamName,
    required this.incomingToFirst,
    required this.incomingToSecond,
    required this.compactSummary,
  });

  final String id;
  final int seasonYear;
  final int sequence;
  final CareerPhase phase;
  final int? completedRounds;
  final String timingLabel;
  final TradeRecordOrigin origin;
  final String originLabel;
  final TeamId firstTeamId;
  final TeamId secondTeamId;
  final String firstTeamName;
  final String firstTeamAbbr;
  final String secondTeamName;
  final String secondTeamAbbr;
  final TeamId? initiatingTeamId;
  final String? initiatingTeamName;
  final List<LeagueTransactionAssetView> incomingToFirst;
  final List<LeagueTransactionAssetView> incomingToSecond;
  final String compactSummary;

  bool involvesTeam(TeamId teamId) =>
      firstTeamId == teamId || secondTeamId == teamId;
}

/// Deterministic, read-only projection of [GmCareer.tradeHistory].
@immutable
final class LeagueTransactionHistoryView {
  const LeagueTransactionHistoryView._({
    required this.entries,
    required this.availableSeasons,
    required this.teams,
    required this.userFranchiseId,
  });

  factory LeagueTransactionHistoryView.fromCareer(GmCareer career) {
    final teamById = <TeamId, Team>{
      for (final team in career.league.teams) team.id: team,
    };
    final playerIndex = <String, ({String name, String? position})>{};
    for (final team in career.league.teams) {
      for (final p in team.players) {
        playerIndex[p.id.value] = (
          name: p.fullName,
          position: p.position.shortName,
        );
      }
    }
    for (final fa in career.freeAgentPool.entries) {
      playerIndex.putIfAbsent(
        fa.player.id.value,
        () =>
            (name: fa.player.fullName, position: fa.player.position.shortName),
      );
    }
    for (final retired in career.retiredPlayers) {
      playerIndex.putIfAbsent(
        retired.playerId.value,
        () => (name: retired.fullName, position: retired.position.shortName),
      );
    }
    for (final prospect in career.draftClass.prospects) {
      playerIndex.putIfAbsent(
        prospect.id.value,
        () => (name: prospect.fullName, position: prospect.position.shortName),
      );
    }
    for (final entry in career.carriedUnsignedProspects.entries) {
      final carried = entry.value;
      playerIndex.putIfAbsent(
        entry.key,
        () => (name: carried.fullName, position: carried.position.shortName),
      );
    }

    String teamName(TeamId id) => teamById[id]?.name ?? id.value;
    String teamAbbr(TeamId id) => teamById[id]?.abbreviation ?? id.value;

    LeagueTransactionAssetView buildAsset(TradeAssetTransfer asset) {
      switch (asset.kind) {
        case TradeAssetKind.player:
          final info = playerIndex[asset.playerId!.value];
          final name = info?.name ?? 'Player (${asset.playerId!.value})';
          final pos = info?.position;
          final contractWindow =
              (asset.startYear != null && asset.endYear != null)
              ? 'Contract Y${asset.startYear}–Y${asset.endYear}'
              : 'Historical contract details unavailable';
          return LeagueTransactionAssetView(
            kind: asset.kind,
            fromTeamId: asset.from,
            toTeamId: asset.to,
            title: name,
            subtitle: pos != null ? '$pos • $contractWindow' : contractWindow,
            historicalDetail: info == null
                ? 'Player no longer on active league roster • '
                      'Contract ID ${asset.contractId ?? 'unavailable'}'
                : 'Contract ID ${asset.contractId ?? 'unavailable'}',
          );
        case TradeAssetKind.pick:
          final orig = asset.originalOwner!;
          return LeagueTransactionAssetView(
            kind: asset.kind,
            fromTeamId: asset.from,
            toTeamId: asset.to,
            title: 'Year ${asset.draftYear} Pick #${asset.overallPick}',
            subtitle: 'Original Owner: ${teamName(orig)}',
            historicalDetail:
                'Materialized draft slot #${asset.overallPick} '
                '(${teamAbbr(asset.from)} → ${teamAbbr(asset.to)})',
          );
        case TradeAssetKind.rights:
          final info = playerIndex[asset.playerId!.value];
          final name = info?.name ?? 'Prospect (${asset.playerId!.value})';
          final orig = asset.originalOwner!;
          return LeagueTransactionAssetView(
            kind: asset.kind,
            fromTeamId: asset.from,
            toTeamId: asset.to,
            title: '$name Rights',
            subtitle:
                'Year ${asset.draftYear} Pick #${asset.overallPick} • '
                'Original: ${teamAbbr(orig)}',
            historicalDetail:
                'Draft rights (${teamAbbr(asset.from)} → ${teamAbbr(asset.to)})',
          );
        case TradeAssetKind.futurePick:
          final orig = asset.originalOwner!;
          return LeagueTransactionAssetView(
            kind: asset.kind,
            fromTeamId: asset.from,
            toTeamId: asset.to,
            title: 'Year ${asset.draftYear} Round ${asset.round} Pick',
            subtitle: 'Original Owner: ${teamName(orig)}',
            historicalDetail:
                'Future pick transfer (${teamAbbr(asset.from)} → ${teamAbbr(asset.to)})',
          );
      }
    }

    String originLabel(TradeRecordOrigin origin) => switch (origin) {
      TradeRecordOrigin.human => 'Human',
      TradeRecordOrigin.autonomous => 'Autonomous',
      TradeRecordOrigin.legacyUnknown => 'Legacy Unknown',
      TradeRecordOrigin.aiOfferedHumanAccepted => 'AI Offer Accepted',
    };

    String timingLabel(TradeRecord record) {
      final phaseText = switch (record.phase) {
        CareerPhase.openingOffseason => 'Offseason',
        CareerPhase.regularSeason =>
          record.completedRounds == null || record.completedRounds == 0
              ? 'Before Round 1'
              : 'After Round ${record.completedRounds}',
        CareerPhase.playIn => 'Play-In',
        CareerPhase.playoffs => 'Playoffs',
      };
      return 'Season ${record.seasonYear} • $phaseText';
    }

    final sortedRecords = career.tradeHistory.toList()
      ..sort((a, b) {
        final byYear = b.seasonYear.compareTo(a.seasonYear);
        if (byYear != 0) return byYear;
        final bySeq = b.sequence.compareTo(a.sequence);
        if (bySeq != 0) return bySeq;
        return b.id.compareTo(a.id);
      });

    final entries = <LeagueTransactionEntry>[];
    final seasons = <int>{career.currentYear};
    for (final h in career.seasonHistory) {
      seasons.add(h.seasonYear);
    }
    for (final record in sortedRecords) {
      seasons.add(record.seasonYear);
      final toFirst = <LeagueTransactionAssetView>[];
      final toSecond = <LeagueTransactionAssetView>[];
      for (final asset in record.assets) {
        final view = buildAsset(asset);
        if (asset.to == record.firstTeam) {
          toFirst.add(view);
        } else {
          toSecond.add(view);
        }
      }
      final fromFirstSummary = toSecond.map((a) => a.title).join(', ');
      final fromSecondSummary = toFirst.map((a) => a.title).join(', ');
      final firstAbbr = teamAbbr(record.firstTeam);
      final secondAbbr = teamAbbr(record.secondTeam);
      entries.add(
        LeagueTransactionEntry(
          id: record.id,
          seasonYear: record.seasonYear,
          sequence: record.sequence,
          phase: record.phase,
          completedRounds: record.completedRounds,
          timingLabel: timingLabel(record),
          origin: record.origin,
          originLabel: originLabel(record.origin),
          firstTeamId: record.firstTeam,
          secondTeamId: record.secondTeam,
          firstTeamName: teamName(record.firstTeam),
          firstTeamAbbr: firstAbbr,
          secondTeamName: teamName(record.secondTeam),
          secondTeamAbbr: secondAbbr,
          initiatingTeamId: record.initiatingTeamId,
          initiatingTeamName: record.initiatingTeamId == null
              ? null
              : teamName(record.initiatingTeamId!),
          incomingToFirst: List.unmodifiable(toFirst),
          incomingToSecond: List.unmodifiable(toSecond),
          compactSummary:
              '$firstAbbr sends $fromFirstSummary ↔ $secondAbbr sends $fromSecondSummary',
        ),
      );
    }

    final sortedSeasons = seasons.toList()..sort((a, b) => b.compareTo(a));
    final sortedTeams = career.league.teams.toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return LeagueTransactionHistoryView._(
      entries: List.unmodifiable(entries),
      availableSeasons: List.unmodifiable(sortedSeasons),
      teams: List.unmodifiable(sortedTeams),
      userFranchiseId: career.userFranchiseId,
    );
  }

  final List<LeagueTransactionEntry> entries;
  final List<int> availableSeasons;
  final List<Team> teams;
  final TeamId userFranchiseId;

  List<LeagueTransactionEntry> recent({int limit = 3}) =>
      entries.take(limit).toList(growable: false);

  List<LeagueTransactionEntry> filter(LeagueTransactionFilter filter) => entries
      .where((entry) {
        if (filter.seasonYear != null &&
            entry.seasonYear != filter.seasonYear) {
          return false;
        }
        if (filter.teamId != null && !entry.involvesTeam(filter.teamId!)) {
          return false;
        }
        return switch (filter.origin) {
          LeagueTransactionOriginFilter.all => true,
          LeagueTransactionOriginFilter.human =>
            entry.origin == TradeRecordOrigin.human,
          LeagueTransactionOriginFilter.autonomous =>
            entry.origin == TradeRecordOrigin.autonomous,
          LeagueTransactionOriginFilter.legacyUnknown =>
            entry.origin == TradeRecordOrigin.legacyUnknown,
          LeagueTransactionOriginFilter.aiOfferedHumanAccepted =>
            entry.origin == TradeRecordOrigin.aiOfferedHumanAccepted,
        };
      })
      .toList(growable: false);
}
