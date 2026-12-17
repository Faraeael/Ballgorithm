import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';

import 'career_controller.dart';
import 'career_trade_screen.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';

/// Lists and resolves persisted incoming franchise trade offers.
class TradeInboxScreen extends StatefulWidget {
  const TradeInboxScreen({
    super.key,
    required this.controller,
    this.initialOfferId,
  });

  final GmCareerController controller;
  final String? initialOfferId;

  @override
  State<TradeInboxScreen> createState() => _TradeInboxScreenState();
}

enum _OfferFilter { pending, resolved }

final class _IncomingPayrollProjection {
  const _IncomingPayrollProjection({
    required this.capPayrollAfter,
    required this.twoWayPayrollAfter,
    required this.cashPayrollAfter,
    required this.standardPlayersAfter,
    required this.twoWayPlayersAfter,
  });

  final int capPayrollAfter;
  final int twoWayPayrollAfter;
  final int cashPayrollAfter;
  final int standardPlayersAfter;
  final int twoWayPlayersAfter;
}

class _TradeInboxScreenState extends State<TradeInboxScreen> {
  _OfferFilter _filter = _OfferFilter.pending;
  String? _selectedId;
  String? _actionError;
  String? _actionSuccess;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    final initialCareer = widget.controller.career;
    final initialOffer = initialCareer?.incomingTradeOffers
        .where((offer) => offer.id == widget.initialOfferId)
        .firstOrNull;
    _selectedId = widget.initialOfferId;
    if (initialOffer != null && !initialOffer.isPending) {
      _filter = _OfferFilter.resolved;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final career = widget.controller.career;
      final t = context.tokens;
      if (career == null) {
        return const Center(child: Text('No career is loaded.'));
      }
      final offers = [...career.incomingTradeOffers]
        ..sort((a, b) {
          final pending = (b.isPending ? 1 : 0).compareTo(a.isPending ? 1 : 0);
          if (pending != 0) return pending;
          final year = b.seasonYear.compareTo(a.seasonYear);
          if (year != 0) return year;
          final round = b.createdCompletedRound.compareTo(
            a.createdCompletedRound,
          );
          return round != 0 ? round : a.id.compareTo(b.id);
        });
      final filtered = offers
          .where(
            (offer) => _filter == _OfferFilter.pending
                ? offer.isPending
                : !offer.isPending,
          )
          .toList();
      final selected =
          filtered.where((offer) => offer.id == _selectedId).firstOrNull ??
          (filtered.isEmpty ? null : filtered.first);
      final busy = _resolving || widget.controller.isTradeCommandInProgress;
      return Scaffold(
        backgroundColor: t.bgCanvas,
        appBar: AppBar(title: const Text('Trade Inbox')),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final list = _offerList(
                context,
                t,
                career,
                offers,
                offers.length,
              );
              final detail = selected == null
                  ? _emptySelection(context, t)
                  : _offerDetail(context, t, career, selected, busy);
              return Padding(
                padding: EdgeInsets.all(t.space300),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 360, child: list),
                          SizedBox(width: t.space300),
                          Expanded(child: detail),
                        ],
                      )
                    : Column(
                        children: [
                          SizedBox(height: 310, child: list),
                          SizedBox(height: t.space300),
                          Expanded(child: detail),
                        ],
                      ),
              );
            },
          ),
        ),
      );
    },
  );

  Widget _offerList(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    List<IncomingTradeOffer> offers,
    int totalCount,
  ) {
    final visible = offers
        .where(
          (offer) => _filter == _OfferFilter.pending
              ? offer.isPending
              : !offer.isPending,
        )
        .toList();
    return Container(
      decoration: _panel(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(t.space300),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TRADE INBOX', style: _eyebrow(t)),
                SizedBox(height: t.space100),
                Text(
                  '${career.incomingTradeOffers.where((offer) => offer.isPending).length} pending · $totalCount total',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: t.space200),
                Row(
                  children: [
                    Expanded(
                      child: _filterButton(context, t, _OfferFilter.pending),
                    ),
                    SizedBox(width: t.space200),
                    Expanded(
                      child: _filterButton(context, t, _OfferFilter.resolved),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.borderSubtle),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(t.space400),
                      child: Text(
                        _filter == _OfferFilter.pending
                            ? 'No pending trade offers.'
                            : 'No resolved trade offers.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.textSecondary),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(t.space200),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final offer = visible[index];
                      return Padding(
                        padding: EdgeInsets.only(bottom: t.space200),
                        child: _offerCard(context, t, career, offer),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterButton(
    BuildContext context,
    HardwoodCommandTokens t,
    _OfferFilter filter,
  ) {
    final selected = filter == _filter;
    final label = filter == _OfferFilter.pending ? 'Pending' : 'Resolved';
    return AppPressable(
      key: ValueKey(
        filter == _OfferFilter.pending
            ? 'offer-filter-pending'
            : 'offer-filter-resolved',
      ),
      onPressed: () => setState(() {
        _filter = filter;
        _actionError = null;
        _actionSuccess = null;
      }),
      minHeight: 48,
      child: Container(
        alignment: Alignment.center,
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          color: selected ? t.accentPrimaryTint : t.bgElevated,
          borderRadius: BorderRadius.circular(t.radiusMd),
          border: Border.all(
            color: selected ? t.accentPrimary : t.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _offerCard(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    IncomingTradeOffer offer,
  ) {
    final proposing = _teamName(career, offer.proposingTeamId);
    final selected = offer.id == _selectedId;
    return AppPressable(
      key: ValueKey('offer-card-${offer.id}'),
      onPressed: () => setState(() {
        _selectedId = offer.id;
        _actionError = null;
        _actionSuccess = null;
      }),
      minHeight: 48,
      child: Container(
        padding: EdgeInsets.all(t.space300),
        decoration: BoxDecoration(
          color: selected ? t.accentPrimaryTint : t.bgElevated,
          borderRadius: BorderRadius.circular(t.radiusMd),
          border: Border.all(
            color: selected ? t.accentPrimary : t.borderSubtle,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HardwoodFranchiseLogo(
                  identity: HardwoodFranchiseCatalog.forTeamId(
                    offer.proposingTeamId.value,
                    fallbackName: proposing,
                  ),
                  size: 28,
                ),
                SizedBox(width: t.space200),
                Expanded(
                  child: Text(
                    proposing,
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _statusChip(t, offer.status),
              ],
            ),
            SizedBox(height: t.space100),
            Text(
              'Season ${offer.seasonYear} · Created after Round ${offer.createdCompletedRound}',
              style: TextStyle(color: t.textSecondary, fontSize: 12.5),
            ),
            Text(
              'Expires after completed Round ${offer.expiresAfterCompletedRound}',
              style: TextStyle(color: t.textSecondary, fontSize: 12.5),
            ),
            SizedBox(height: t.space200),
            Text(
              'YOU RECEIVE  ${_assetSummary(offer, career.userFranchiseId, incoming: true)}',
              style: TextStyle(color: t.textPrimary, fontSize: 12.5),
            ),
            SizedBox(height: t.space100),
            Text(
              'YOU SEND  ${_assetSummary(offer, career.userFranchiseId, incoming: false)}',
              style: TextStyle(color: t.textPrimary, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _offerDetail(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    IncomingTradeOffer offer,
    bool busy,
  ) {
    final team = career.userTeam;
    final projection = _incomingPayrollProjection(career, offer, team);
    final canResolve =
        offer.isPending && !busy && !widget.controller.draftRecoveryRequired;
    return Container(
      key: ValueKey('offer-detail-${offer.id}'),
      decoration: _panel(t),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(t.space400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('OFFER DETAILS', style: _eyebrow(t)),
              SizedBox(height: t.space100),
              Text(
                _teamName(career, offer.proposingTeamId),
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: t.space100),
              Text(
                'Season ${offer.seasonYear} · Created after completed Round ${offer.createdCompletedRound} · Expires after completed Round ${offer.expiresAfterCompletedRound}',
                style: TextStyle(color: t.textSecondary),
              ),
              SizedBox(height: t.space300),
              LayoutBuilder(
                builder: (context, constraints) {
                  final incoming = _assetSection(
                    context,
                    t,
                    career,
                    offer,
                    incoming: true,
                  );
                  final outgoing = _assetSection(
                    context,
                    t,
                    career,
                    offer,
                    incoming: false,
                  );
                  return constraints.maxWidth >= 560
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: incoming),
                            SizedBox(width: t.space200),
                            Expanded(child: outgoing),
                          ],
                        )
                      : Column(
                          children: [
                            incoming,
                            SizedBox(height: t.space300),
                            outgoing,
                          ],
                        );
                },
              ),
              SizedBox(height: t.space300),
              _financialSummary(context, t, team, career, projection),
              SizedBox(height: t.space300),
              _resolutionNote(t, offer),
              if (widget.controller.draftRecoveryRequired) ...[
                SizedBox(height: t.space300),
                _notice(
                  t,
                  'Reload the saved career before resolving offers after a failed save.',
                  t.statusDangerBg,
                  t.statusDangerFg,
                ),
              ],
              if (widget.controller.errorMessage case final String error
                  when error.isNotEmpty) ...[
                SizedBox(height: t.space300),
                _notice(t, error, t.statusDangerBg, t.statusDangerFg),
              ],
              if (_actionError != null) ...[
                SizedBox(height: t.space300),
                _notice(t, _actionError!, t.statusDangerBg, t.statusDangerFg),
              ],
              if (_actionSuccess != null) ...[
                SizedBox(height: t.space300),
                _notice(
                  t,
                  _actionSuccess!,
                  t.statusSuccessBg,
                  t.statusSuccessFg,
                ),
              ],
              if (offer.isPending) ...[
                SizedBox(height: t.space300),
                Row(
                  children: [
                    Expanded(
                      child: HardwoodSecondaryButton(
                        key: ValueKey('offer-decline-${offer.id}'),
                        label: 'Decline',
                        icon: Icons.close,
                        onPressed: canResolve
                            ? () => _resolve(offer, accept: false)
                            : null,
                      ),
                    ),
                    SizedBox(width: t.space200),
                    Expanded(
                      child: HardwoodPrimaryCta(
                        key: ValueKey('offer-accept-${offer.id}'),
                        label: busy ? 'Resolving' : 'Accept',
                        icon: Icons.check,
                        isBusy: busy,
                        onPressed: canResolve
                            ? () => _resolve(offer, accept: true)
                            : null,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: t.space200),
                HardwoodSecondaryButton(
                  key: ValueKey('offer-counteroffer-${offer.id}'),
                  label: 'Counteroffer',
                  icon: Icons.reply,
                  onPressed: canResolve
                      ? () => _startCounteroffer(offer)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _assetSection(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    IncomingTradeOffer offer, {
    required bool incoming,
  }) {
    final assets = offer.assets
        .where(
          (asset) => incoming
              ? asset.to == career.userFranchiseId
              : asset.from == career.userFranchiseId,
        )
        .toList();
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(incoming ? 'YOU RECEIVE' : 'YOU SEND', style: _eyebrow(t)),
          SizedBox(height: t.space200),
          if (assets.isEmpty)
            Text('No assets', style: TextStyle(color: t.textSecondary))
          else
            for (final asset in assets) ...[
              if (asset != assets.first)
                Divider(height: t.space300, color: t.borderSubtle),
              _assetDetail(context, t, career, offer, asset),
            ],
        ],
      ),
    );
  }

  Widget _assetDetail(
    BuildContext context,
    HardwoodCommandTokens t,
    GmCareer career,
    IncomingTradeOffer offer,
    TradeAssetTransfer asset,
  ) {
    final snapshot = offer.historicalAssets
        .where((item) => item.assetKey == asset.canonicalKey)
        .firstOrNull;
    final from = _teamName(career, asset.from);
    final to = _teamName(career, asset.to);
    if (asset.kind == TradeAssetKind.player && asset.playerId != null) {
      final player = career.league.teams
          .expand((team) => team.players)
          .where((player) => player.id == asset.playerId)
          .firstOrNull;
      final owner = career.league.teams
          .where(
            (team) => team.players.any((player) => player.id == asset.playerId),
          )
          .firstOrNull;
      final contract = player == null
          ? null
          : career.finances.contractForPlayer(player.id);
      final schedule = contract == null
          ? null
          : career.finances.scheduleFor(contract.id);
      final historical = _snapshotFields(snapshot?.details);
      final liveAvailable =
          player != null && contract != null && schedule != null;
      final liveSalary = liveAvailable
          ? schedule.salaryForYear(career.currentYear)
          : null;
      final liveInfo = liveAvailable
          ? '${player.position.shortName} · '
                '${career.careerProfiles.forPlayer(player.id)?.age == null ? 'Age unknown' : 'Age ${career.careerProfiles.forPlayer(player.id)!.age}'} · '
                'OVR ${player.attributes.overallRating}\n'
                '${liveSalary == null ? 'Current salary unavailable' : 'Current salary ${_money(liveSalary)}'} · '
                'Contract ${contract.startYear}–${contract.startYear + contract.durationYears - 1}'
          : 'Current player or contract unavailable';
      final title = snapshot?.displayName ?? player?.fullName ?? 'Player asset';
      final rosterCategory = liveAvailable
          ? owner?.roster.categoryOf(player.id).jsonValue ?? 'unknown'
          : 'unavailable';
      return _assetCard(
        t,
        title,
        'Offer snapshot: ${_snapshotPlayerInfo(historical)}\n'
        'Current: $liveInfo · Roster: $rosterCategory · Owner: ${owner?.name ?? 'unavailable'}\n'
        'Offer direction: $from -> $to${liveAvailable ? '' : ' · historical-only details'}',
      );
    }
    if (asset.kind == TradeAssetKind.futurePick) {
      final pick = career.futureDraftPicks.pickFor(
        draftYear: asset.draftYear!,
        round: asset.round!,
        originalOwnerTeamId: asset.originalOwner!,
      );
      final original = _teamName(career, asset.originalOwner!);
      return _assetCard(
        t,
        snapshot?.displayName ?? '${asset.draftYear} Round ${asset.round} pick',
        'Year ${asset.draftYear} · Round ${asset.round} · Original franchise: $original\nCurrent owner: ${pick == null ? from : _teamName(career, pick.currentOwnerTeamId)} · Offer moves $from -> $to${pick == null ? ' · Historical snapshot' : ' · Live state'}',
      );
    }
    final details = _snapshotFields(snapshot?.details);
    final isMaterializedPick = asset.kind == TradeAssetKind.pick;
    final livePick = isMaterializedPick && asset.draftYear == career.currentYear
        ? career.draftOrder.picks
              .where((pick) => pick.overallPick == asset.overallPick)
              .firstOrNull
        : null;
    final originalOwner =
        asset.originalOwner ??
        (details['originalFranchiseId'] is String
            ? TeamId(details['originalFranchiseId'] as String)
            : null);
    final currentOwner = livePick?.currentOwnerTeamId ?? asset.from;
    return _assetCard(
      t,
      snapshot?.displayName ??
          switch (asset.kind) {
            TradeAssetKind.pick =>
              '${asset.draftYear} Round ${asset.overallPick! <= 30 ? 1 : 2} pick',
            TradeAssetKind.rights =>
              'Draft rights ${asset.playerId?.value ?? ''}',
            TradeAssetKind.player => 'Player asset',
            TradeAssetKind.futurePick => 'Future pick',
          },
      'Year ${asset.draftYear ?? details['draftYear'] ?? '—'} · Round ${asset.round ?? details['round'] ?? (asset.overallPick == null
              ? '—'
              : asset.overallPick! <= 30
              ? 1
              : 2)}\n'
      'Original franchise: ${originalOwner == null ? 'Unavailable' : _teamName(career, originalOwner)}\n'
      'Current owner: ${_teamName(career, currentOwner)} · Offer moves $from -> $to · ${livePick == null ? 'Historical snapshot' : 'Live state'}',
    );
  }

  Widget _financialSummary(
    BuildContext context,
    HardwoodCommandTokens t,
    Team team,
    GmCareer career,
    _IncomingPayrollProjection? projection,
  ) {
    final year = career.currentYear;
    final finances = career.finances;
    final capBefore = finances.capPayrollFor(team.id, year);
    final twoWayBefore = finances.twoWayPayrollFor(team.id, year);
    final cashBefore = finances.cashPayrollFor(team.id, year);
    final capAfter = projection?.capPayrollAfter;
    final twoWayAfter = projection?.twoWayPayrollAfter;
    final cashAfter = projection?.cashPayrollAfter;
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ROSTER & PAYROLL · ${team.name}', style: _eyebrow(t)),
          SizedBox(height: t.space200),
          Text(
            projection == null
                ? 'Standard ${team.roster.standardCount} · Two-way ${team.roster.twoWayCount} · After-trade roster unavailable'
                : 'Standard ${team.roster.standardCount} -> ${projection.standardPlayersAfter} · Two-way ${team.roster.twoWayCount} -> ${projection.twoWayPlayersAfter}',
            style: TextStyle(color: t.textPrimary),
          ),
          SizedBox(height: t.space100),
          _moneyLine(context, 'Cap payroll', capBefore, capAfter),
          _moneyLine(
            context,
            'Cap room',
            FinancialRules.salaryCap - capBefore,
            capAfter == null ? null : FinancialRules.salaryCap - capAfter,
          ),
          _moneyLine(context, 'Two-way payroll', twoWayBefore, twoWayAfter),
          _moneyLine(context, 'Cash payroll', cashBefore, cashAfter),
          Text(
            projection == null
                ? 'After-trade projection unavailable because live contract state changed.'
                : 'Current-year estimate from live contracts. Acceptance still runs authoritative validation.',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _moneyLine(
    BuildContext context,
    String label,
    int before,
    int? after,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text.rich(
      TextSpan(
        style: TextStyle(color: context.tokens.textSecondary),
        children: [
          TextSpan(text: '$label: '),
          TextSpan(text: _money(before)),
          TextSpan(
            text: after == null ? ' -> unavailable' : ' -> ${_money(after)}',
          ),
        ],
      ),
    ),
  );

  _IncomingPayrollProjection? _incomingPayrollProjection(
    GmCareer career,
    IncomingTradeOffer offer,
    Team userTeam,
  ) {
    var standardPayrollDelta = 0;
    var twoWayPayrollDelta = 0;
    var cashPayrollDelta = 0;
    var standardCountDelta = 0;
    var twoWayCountDelta = 0;
    for (final asset in offer.assets) {
      if (asset.kind != TradeAssetKind.player) continue;
      final contract = career.finances.contracts[asset.contractId];
      final schedule = career.finances.scheduleFor(asset.contractId!);
      if (contract == null ||
          schedule == null ||
          contract.playerId != asset.playerId ||
          contract.teamId != asset.from ||
          schedule.teamId != asset.from ||
          asset.startYear != contract.startYear ||
          asset.endYear != contract.startYear + contract.durationYears - 1 ||
          asset.termsDigest != TradeRecord.termsDigest(contract, schedule)) {
        return null;
      }
      final salary = schedule.salaryForYear(career.currentYear);
      if (salary == null) return null;
      final sign = asset.to == userTeam.id
          ? 1
          : asset.from == userTeam.id
          ? -1
          : 0;
      if (sign == 0) continue;
      cashPayrollDelta += salary * sign;
      switch (contract.category) {
        case RosterCategory.standard:
          standardPayrollDelta += salary * sign;
          standardCountDelta += sign;
        case RosterCategory.twoWay:
          twoWayPayrollDelta += salary * sign;
          twoWayCountDelta += sign;
        case RosterCategory.trainingCamp:
          return null;
      }
    }
    final finances = career.finances;
    return _IncomingPayrollProjection(
      capPayrollAfter:
          finances.capPayrollFor(userTeam.id, career.currentYear) +
          standardPayrollDelta,
      twoWayPayrollAfter:
          finances.twoWayPayrollFor(userTeam.id, career.currentYear) +
          twoWayPayrollDelta,
      cashPayrollAfter:
          finances.cashPayrollFor(userTeam.id, career.currentYear) +
          cashPayrollDelta,
      standardPlayersAfter: userTeam.roster.standardCount + standardCountDelta,
      twoWayPlayersAfter: userTeam.roster.twoWayCount + twoWayCountDelta,
    );
  }

  Widget _assetCard(HardwoodCommandTokens t, String title, String details) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: t.space100),
          Text(details, style: TextStyle(color: t.textSecondary, height: 1.4)),
        ],
      );

  Widget _statusChip(HardwoodCommandTokens t, IncomingTradeOfferStatus status) {
    final label = switch (status) {
      IncomingTradeOfferStatus.pending => 'Pending',
      IncomingTradeOfferStatus.accepted => 'Accepted',
      IncomingTradeOfferStatus.declined => 'Declined',
      IncomingTradeOfferStatus.expired => 'Expired',
      IncomingTradeOfferStatus.invalidated => 'Invalidated',
      IncomingTradeOfferStatus.superseded => 'Superseded',
    };
    final background = switch (status) {
      IncomingTradeOfferStatus.pending => t.statusWarningBg,
      IncomingTradeOfferStatus.accepted => t.statusSuccessBg,
      IncomingTradeOfferStatus.declined ||
      IncomingTradeOfferStatus.invalidated => t.statusDangerBg,
      _ => t.bgSurface,
    };
    final foreground = switch (status) {
      IncomingTradeOfferStatus.pending => t.statusWarningFg,
      IncomingTradeOfferStatus.accepted => t.statusSuccessFg,
      IncomingTradeOfferStatus.declined ||
      IncomingTradeOfferStatus.invalidated => t.statusDangerFg,
      _ => t.textSecondary,
    };
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space200,
        vertical: t.space100,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(t.radiusPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _resolutionNote(HardwoodCommandTokens t, IncomingTradeOffer offer) {
    if (offer.isPending) return const SizedBox.shrink();
    if (offer.status == IncomingTradeOfferStatus.accepted) {
      return _notice(
        t,
        'Accepted. Transaction ${offer.transactionReceiptId ?? 'receipt unavailable'} appears in League Transactions.',
        t.bgElevated,
        t.textSecondary,
      );
    }
    final reason = switch (offer.resolutionReason) {
      null => 'This offer is read-only.',
      IncomingTradeOfferResolutionReason.humanDeclined =>
        'You declined this offer.',
      IncomingTradeOfferResolutionReason.ageBoundaryReached =>
        'Offer expired after its five-round action window.',
      IncomingTradeOfferResolutionReason.tradeWindowClosed =>
        'Offer expired when the trade window closed.',
      IncomingTradeOfferResolutionReason.assetUnavailable =>
        'Offer became invalid because an asset was unavailable.',
      IncomingTradeOfferResolutionReason.structurallyInvalid =>
        'Offer became invalid during live validation.',
      IncomingTradeOfferResolutionReason.proposerNoLongerAccepts =>
        'The proposing franchise no longer accepts this package.',
      IncomingTradeOfferResolutionReason.transactionLimitReached =>
        'Offer could not be resolved after reaching the transaction limit.',
      IncomingTradeOfferResolutionReason.counterofferExecuted =>
        'Offer was superseded by a completed trade.',
    };
    return _notice(t, reason, t.bgElevated, t.textSecondary);
  }

  Widget _notice(
    HardwoodCommandTokens t,
    String text,
    Color background,
    Color foreground,
  ) => Container(
    padding: EdgeInsets.all(t.space300),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(t.radiusMd),
    ),
    child: Text(text, style: TextStyle(color: foreground)),
  );

  Widget _emptySelection(BuildContext context, HardwoodCommandTokens t) =>
      Container(
        decoration: _panel(t),
        child: Center(
          child: Text(
            'Select an offer to view its package.',
            style: TextStyle(color: t.textSecondary),
          ),
        ),
      );

  Future<void> _startCounteroffer(IncomingTradeOffer offer) async {
    final career = widget.controller.career;
    if (career == null || !offer.isPending) return;
    setState(() {
      _actionError = null;
      _actionSuccess = null;
    });
    try {
      IncomingTradeOfferService.validateForCounteroffer(career, offer.id);
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => CareerTradeScreen(
            controller: widget.controller,
            initialIncomingOfferId: offer.id,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _actionError = 'Cannot counteroffer: $error');
      }
    }
  }

  Future<void> _resolve(
    IncomingTradeOffer offer, {
    required bool accept,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accept ? 'Accept Trade Offer?' : 'Decline Trade Offer?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Proposing franchise: ${_teamName(widget.controller.career!, offer.proposingTeamId)}',
              ),
              const SizedBox(height: 12),
              Text(
                'YOU RECEIVE\n${_assetSummary(offer, widget.controller.career!.userFranchiseId, incoming: true)}',
              ),
              const SizedBox(height: 8),
              Text(
                'YOU SEND\n${_assetSummary(offer, widget.controller.career!.userFranchiseId, incoming: false)}',
              ),
              if (accept) ...[
                const SizedBox(height: 12),
                const Text(
                  'The package will be validated against the live career before it is saved.',
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: ValueKey(
              accept ? 'offer-confirm-accept' : 'offer-confirm-decline',
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(accept ? 'Accept Offer' : 'Decline Offer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _resolving = true;
      _actionError = null;
      _actionSuccess = null;
    });
    try {
      if (accept) {
        await widget.controller.acceptIncomingTradeOffer(offer.id);
      } else {
        await widget.controller.declineIncomingTradeOffer(offer.id);
      }
      final resolvedOffer = widget.controller.career?.incomingTradeOffers
          .where((candidate) => candidate.id == offer.id)
          .firstOrNull;
      final expectedStatus = accept
          ? IncomingTradeOfferStatus.accepted
          : IncomingTradeOfferStatus.declined;
      if (resolvedOffer?.status != expectedStatus) {
        throw StateError(
          resolvedOffer?.resolutionReason?.name ??
              widget.controller.errorMessage ??
              'The offer remains unresolved.',
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept ? 'Trade offer accepted.' : 'Trade offer declined.',
          ),
        ),
      );
      setState(() {
        _filter = _OfferFilter.resolved;
        _selectedId = offer.id;
        _actionSuccess = accept
            ? 'Trade offer accepted.'
            : 'Trade offer declined.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionError = 'Offer was not resolved: $error');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  String _assetSummary(
    IncomingTradeOffer offer,
    TeamId userTeam, {
    required bool incoming,
  }) {
    final assets = offer.assets.where(
      (asset) => incoming ? asset.to == userTeam : asset.from == userTeam,
    );
    if (assets.isEmpty) return 'No assets';
    return assets
        .map((asset) {
          final snapshot = offer.historicalAssets
              .where((item) => item.assetKey == asset.canonicalKey)
              .firstOrNull;
          if (snapshot != null) return snapshot.displayName;
          return switch (asset.kind) {
            TradeAssetKind.player => 'Player ${asset.playerId?.value ?? ''}',
            TradeAssetKind.pick =>
              '${asset.draftYear} Round ${asset.overallPick! <= 30 ? 1 : 2} pick',
            TradeAssetKind.futurePick =>
              '${asset.draftYear} Round ${asset.round} pick',
            TradeAssetKind.rights =>
              'Draft rights ${asset.playerId?.value ?? ''}',
          };
        })
        .join(', ');
  }

  String _teamName(GmCareer career, TeamId id) =>
      career.league.teams.where((team) => team.id == id).firstOrNull?.name ??
      id.value;

  String _money(int amount) => formatMoneyAmount(amount);

  Map<String, dynamic> _snapshotFields(String? details) {
    if (details == null) return const {};
    try {
      final decoded = jsonDecode(details);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }

  String _snapshotPlayerInfo(Map<String, dynamic> details) {
    if (details.isEmpty) return 'Historical player details unavailable';
    final age = details['age'] ?? 'unknown';
    final position = details['position'] ?? 'unknown';
    final overall = details['overall'] ?? 'unknown';
    final salary = details['currentSalary'];
    final contract = salary is int
        ? 'Current salary ${_money(salary)}'
        : 'Salary unavailable';
    final start = details['startYear'];
    final end = details['endYear'];
    final duration = start is int && end is int ? ' · $start–$end' : '';
    return '$position · Age $age · OVR $overall\n$contract$duration';
  }

  BoxDecoration _panel(HardwoodCommandTokens t) => BoxDecoration(
    color: t.bgSurface,
    borderRadius: BorderRadius.circular(t.radiusLg),
    border: Border.all(color: t.borderSubtle),
  );

  TextStyle _eyebrow(HardwoodCommandTokens t) => TextStyle(
    color: t.textMuted,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.8,
  );
}
