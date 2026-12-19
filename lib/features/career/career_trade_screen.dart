import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_player_profile_screen.dart';
import 'career_rotation_screen.dart';
import 'career_ui_labels.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';

enum _TradeAssetCategory {
  all,
  players,
  materializedPicks,
  futurePicks,
  rights,
}

/// Three-step Trade Center: choose a partner, build a package, read the
/// AI response. The trade engine, quotes and save safeguards are preserved.
class CareerTradeScreen extends StatefulWidget {
  const CareerTradeScreen({
    super.key,
    required this.controller,
    this.initialIncomingOfferId,
    this.initialCounterpartyId,
    this.initialAssetKey,
    this.allowDraftDayTrades = false,
    this.returnToDraftOnSuccess = false,
  });

  final GmCareerController controller;
  final String? initialIncomingOfferId;
  final TeamId? initialCounterpartyId;
  final String? initialAssetKey;
  final bool allowDraftDayTrades;
  final bool returnToDraftOnSuccess;

  @override
  State<CareerTradeScreen> createState() => _CareerTradeScreenState();
}

class _CareerTradeScreenState extends State<CareerTradeScreen> {
  TeamId? _partner;
  final Set<String> _selected = {};
  _TradeAssetCategory _assetCategory = _TradeAssetCategory.all;
  TradeOfferQuote? _quote;
  PlayerTradeProposal? _proposal;
  GmCareer? _quotedCareer;
  GmCareer? _projectionCareer;
  TradeDraftCapitalProjection? _cachedProjection;
  bool _isEvaluating = false;
  bool _isExecuting = false;
  String? _message;

  String? _counterofferOfferId;
  String? _counterofferFailure;

  GmCareerController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final offerId = widget.initialIncomingOfferId;
    if (offerId == null) {
      final career = controller.career;
      final partnerId = widget.initialCounterpartyId;
      if (career != null &&
          partnerId != null &&
          partnerId != career.userFranchiseId &&
          career.league.teams.any((team) => team.id == partnerId)) {
        _partner = partnerId;
        final key = widget.initialAssetKey;
        if (key != null &&
            [
              ..._assets(career, career.userTeam),
              ..._assets(career, _team(career, partnerId)!),
            ].any((asset) => asset.key == key && !asset.unavailable)) {
          _selected.add(key);
        }
      }
      return;
    }
    _counterofferOfferId = offerId;
    final career = controller.career;
    if (career == null) {
      _counterofferFailure = 'Load the career before opening a counteroffer.';
      return;
    }
    try {
      _seedCounteroffer(career, offerId);
    } catch (error) {
      _counterofferFailure = error.toString();
    }
  }

  void _seedCounteroffer(GmCareer career, String offerId) {
    IncomingTradeOfferService.validateForCounteroffer(career, offerId);
    final offer = career.incomingTradeOffers.singleWhere(
      (candidate) => candidate.id == offerId,
    );
    final selected = <String>{
      for (final asset in offer.assets)
        switch (asset.kind) {
          TradeAssetKind.player => 'player:${asset.playerId!.value}',
          TradeAssetKind.pick => 'pick:${asset.draftYear}:${asset.overallPick}',
          TradeAssetKind.rights =>
            'rights:${asset.draftYear}:${asset.playerId!.value}',
          TradeAssetKind.futurePick =>
            'futurePick:${asset.draftYear}:r${asset.round}:${asset.originalOwner!.value}',
        },
    };
    final partner = career.league.teams.singleWhere(
      (team) => team.id == offer.proposingTeamId,
    );
    final available = {
      for (final asset in _assets(career, career.userTeam))
        if (!asset.unavailable) asset.key,
      for (final asset in _assets(career, partner))
        if (!asset.unavailable) asset.key,
    };
    if (selected.length != offer.assets.length ||
        !available.containsAll(selected)) {
      throw StateError('The original offer assets are no longer available.');
    }
    _partner = partner.id;
    _selected.addAll(selected);
  }

  String? _counterofferStateMessage(GmCareer career) {
    final offerId = _counterofferOfferId;
    if (offerId == null) return null;
    if (_counterofferFailure case final message?) return message;
    final offer = career.incomingTradeOffers
        .where((candidate) => candidate.id == offerId)
        .firstOrNull;
    if (offer == null || !offer.isPending) {
      return 'Original offer is no longer pending. Return to the Inbox.';
    }
    final round = career.regularSeasonState?.completedRounds;
    if (offer.seasonYear != career.currentYear ||
        round == null ||
        round >= offer.expiresAfterCompletedRound ||
        !CareerTradeWindowPolicy.evaluate(career).isOpen) {
      return 'Original offer expired or trade window closed. Return to the Inbox.';
    }
    return null;
  }

  TradeDraftCapitalProjection _projectionFor(GmCareer career) {
    if (identical(_projectionCareer, career) && _cachedProjection != null) {
      return _cachedProjection!;
    }
    _projectionCareer = career;
    _cachedProjection = TradeOfferService.projectDraftCapital(career);
    return _cachedProjection!;
  }

  void _invalidate() {
    _quote = null;
    _proposal = null;
    _quotedCareer = null;
    _message = null;
  }

  String? _windowReason(TradeWindowStatus status) => switch (status.reason) {
    null => null,
    TradeWindowClosureReason.commandInProgress =>
      'Trades are locked while a simulation, queued command or save is in progress.',
    TradeWindowClosureReason.recoveryRequired =>
      'Reload the saved career before trading after a failed save.',
    TradeWindowClosureReason.draftInProgress =>
      'Trades are locked while the draft is in progress.',
    TradeWindowClosureReason.rookieDecisionsPending =>
      'Trades unlock after AI rookie signing decisions are complete.',
    TradeWindowClosureReason.freeAgencyInProgress =>
      'Trades are locked between free-agency rounds.',
    TradeWindowClosureReason.clearanceStarted =>
      'Trades are closed after clearance begins.',
    TradeWindowClosureReason.hardshipStarted =>
      'Trades are closed after hardship settlement begins.',
    TradeWindowClosureReason.emergencySettlement =>
      'Trades are closed while emergency roster authorization is active.',
    TradeWindowClosureReason.missingRegularSeasonSchedule =>
      'Trades unlock when the regular-season schedule is ready.',
    TradeWindowClosureReason.deadlinePassed =>
      'Trading closed before Round 56 and stays closed through the rest of the season, Play-In and playoffs.',
    TradeWindowClosureReason.outsideEligiblePhase =>
      'Trades are closed outside the eligible offseason and regular-season window.',
  };

  String _windowStatusMessage(TradeWindowStatus status) {
    if (!status.isOpen) return _windowReason(status)!;
    final roundsRemaining = status.roundsRemaining;
    if (roundsRemaining == null) {
      return status.reason == null &&
              widget.allowDraftDayTrades &&
              controller.career?.draftExecutionState.isInProgress == true
          ? 'OPEN • Draft-day trading'
          : 'OPEN • Eligible offseason window';
    }
    if (roundsRemaining == 0) {
      return 'DEADLINE NOW • Trades close before Round 56.';
    }
    return 'OPEN • $roundsRemaining rounds remain before the Round 56 deadline.';
  }

  List<_TradeAsset> _assets(GmCareer career, Team team) {
    final previouslyTraded = CareerUiLabels.currentSeasonTradedAssetKeys(
      career,
    );
    final projection = _projectionFor(career);
    final assets = <_TradeAsset>[];
    for (final player in team.players) {
      final contract = career.finances.contractForPlayer(player.id);
      if (contract == null ||
          contract.teamId != team.id ||
          !contract.isActiveIn(career.currentYear) ||
          contract.category == RosterCategory.trainingCamp ||
          career.finances.scheduleFor(contract.id) == null) {
        continue;
      }
      final schedule = career.finances.scheduleFor(contract.id)!;
      final age = career.careerProfiles.forPlayer(player.id)?.age;
      final key = 'player:${player.id.value}';
      final emergencyRestricted =
          career.emergencySettlement?.offers.any(
            (offer) => offer.playerId == player.id,
          ) ??
          false;
      final hardshipBound =
          career.freeAgentPool.acquisitions.forPlayer(player.id)?.origin ==
          AcquisitionOrigin.hardship;
      final unavailableReason = previouslyTraded.contains(key)
          ? 'Already traded this season'
          : emergencyRestricted
          ? 'Emergency authorization cannot transfer'
          : hardshipBound
          ? 'Hardship authorization stays with its franchise'
          : null;
      assets.add(
        _TradeAsset(
          key: key,
          title: player.fullName,
          summary:
              '${player.position.shortName} • ${age == null ? 'Age unknown' : 'Age $age'} • '
              'OVR ${player.attributes.overallRating} • ${contract.category.jsonValue}',
          salary: schedule.salaryForYear(career.currentYear),
          detail:
              'Expires Year ${contract.startYear + contract.durationYears - 1} • '
              '${schedule.guaranteedYears} guaranteed years',
          schedule: [
            for (var i = 0; i < schedule.annualSalaries.length; i++)
              (
                year: schedule.signedYear + i,
                salary: schedule.annualSalaries[i],
              ),
          ],
          player: player,
          contract: contract,
          unavailable: unavailableReason != null,
          unavailableReason: unavailableReason,
        ),
      );
    }
    final activeDraftPick =
        widget.allowDraftDayTrades && career.draftExecutionState.isInProgress
        ? career.draftExecutionState.currentOverallPick
        : null;
    if (career.draftExecutionState.isNotStarted || activeDraftPick != null) {
      for (final pick in career.draftOrder.picksForTeam(team.id)) {
        if (activeDraftPick != null && pick.overallPick < activeDraftPick) {
          continue;
        }
        final key = 'pick:${career.currentYear}:${pick.overallPick}';
        final logicalKey =
            'logicalPick:${career.currentYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
        final unavailable =
            previouslyTraded.contains(key) ||
            previouslyTraded.contains(logicalKey);
        assets.add(
          _TradeAsset(
            key: key,
            title: 'Year ${career.currentYear} pick #${pick.overallPick}',
            summary:
                'Round ${pick.round} • original owner ${_teamName(career, pick.originalOwnerTeamId)}',
            pick: pick,
            unavailable: unavailable,
            unavailableReason: unavailable
                ? 'Already traded this season'
                : null,
          ),
        );
      }
    }
    for (final pick in career.futureDraftPicks.forCurrentOwner(team.id)) {
      final key =
          'futurePick:${pick.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
      final unavailable =
          previouslyTraded.contains(key) ||
          previouslyTraded.contains(pick.logicalId);
      final origAbbr = CareerUiLabels.teamAbbreviation(
        career,
        pick.originalOwnerTeamId,
      );
      final bandLabel = CareerUiLabels.pickQualityBand(
        projection.qualityBandFor(
          round: pick.round,
          originalOwner: pick.originalOwnerTeamId,
        ),
      );
      assets.add(
        _TradeAsset(
          key: key,
          title: 'Year ${pick.draftYear} Round ${pick.round} pick',
          summary: 'Orig: $origAbbr • Owner: ${team.abbreviation} • $bandLabel',
          futurePick: pick,
          unavailable: unavailable,
          unavailableReason: unavailable ? 'Already traded this season' : null,
        ),
      );
    }
    final rights = <DraftRights>[
      ...career.unsignedDraftRights,
      ...career.careerDraftRights.values.where(
        (r) => !career.rookieSigningLedger.isSigned(r.prospectId),
      ),
    ];
    for (final right in rights.where((r) => r.owningTeamId == team.id)) {
      final key = 'rights:${right.seasonYear}:${right.prospectId.value}';
      final unavailable = previouslyTraded.contains(key);
      final prospect = career.draftClass.prospects
          .where((p) => p.id == right.prospectId)
          .firstOrNull;
      final carried = career.carriedUnsignedProspects[right.prospectId.value];
      final name =
          prospect?.fullName ??
          (carried == null
              ? right.prospectId.value
              : '${carried.firstName} ${carried.lastName}');
      assets.add(
        _TradeAsset(
          key: key,
          title: '$name draft rights',
          summary:
              'Year ${right.seasonYear} • pick #${right.overallPick} • no roster slot'
              '${prospect != null
                  ? ' • ${prospect.position.shortName}, age ${prospect.age}, public grade ${prospect.estimatedPotentialGrade}'
                  : carried != null
                  ? ' • ${carried.position.shortName}, age ${carried.age}, public grade ${carried.estimatedPotentialGrade}'
                  : ''}',
          rights: right,
          unavailable: unavailable,
          unavailableReason: unavailable ? 'Already traded this season' : null,
        ),
      );
    }
    return assets;
  }

  String _teamName(GmCareer career, TeamId id) =>
      career.league.teams.where((t) => t.id == id).firstOrNull?.name ??
      id.value;

  Team? _team(GmCareer career, TeamId? id) =>
      career.league.teams.where((t) => t.id == id).firstOrNull;

  PlayerTradeProposal _makeProposal(GmCareer career, Team other) {
    final first = _assets(
      career,
      career.userTeam,
    ).where((a) => _selected.contains(a.key) && !a.unavailable).toList();
    final second = _assets(
      career,
      other,
    ).where((a) => _selected.contains(a.key) && !a.unavailable).toList();
    List<PlayerTradeAsset> players(List<_TradeAsset> items) => [
      for (final a in items)
        if (a.player != null)
          (playerId: a.player!.id, contractId: a.contract!.id),
    ];
    List<DraftPickTradeAsset> picks(List<_TradeAsset> items, TeamId owner) => [
      for (final a in items)
        if (a.pick != null)
          (
            draftYear: career.currentYear,
            overallPick: a.pick!.overallPick,
            expectedOwner: owner,
          ),
    ];
    List<DraftRightsTradeAsset> rights(List<_TradeAsset> items, TeamId owner) =>
        [
          for (final a in items)
            if (a.rights != null)
              (
                draftYear: a.rights!.seasonYear,
                overallPick: a.rights!.overallPick,
                prospectId: a.rights!.prospectId,
                expectedOwner: owner,
              ),
        ];
    List<FutureDraftPickTradeAsset> futurePicks(
      List<_TradeAsset> items,
      TeamId owner,
    ) => [
      for (final a in items)
        if (a.futurePick != null)
          (
            draftYear: a.futurePick!.draftYear,
            round: a.futurePick!.round,
            originalOwner: a.futurePick!.originalOwnerTeamId,
            expectedOwner: owner,
          ),
    ];
    return PlayerTradeProposal(
      careerId: career.id,
      seasonYear: career.currentYear,
      expectedTradeCount: career.tradeHistory.length,
      firstTeam: career.userFranchiseId,
      secondTeam: other.id,
      fromFirst: players(first),
      fromSecond: players(second),
      picksFromFirst: picks(first, career.userFranchiseId),
      picksFromSecond: picks(second, other.id),
      rightsFromFirst: rights(first, career.userFranchiseId),
      rightsFromSecond: rights(second, other.id),
      futurePicksFromFirst: futurePicks(first, career.userFranchiseId),
      futurePicksFromSecond: futurePicks(second, other.id),
    );
  }

  void _preview(GmCareer career, Team other) {
    if (_isEvaluating || _isExecuting) return;
    setState(() => _isEvaluating = true);
    try {
      final proposal = _makeProposal(career, other);
      final quote = controller.evaluateTrade(
        proposal,
        counterofferOfferId: _counterofferOfferId,
        allowDraftDay:
            widget.allowDraftDayTrades && _counterofferOfferId == null,
      );
      setState(() {
        _proposal = proposal;
        _quote = quote;
        _quotedCareer = career;
        _message = null;
      });
    } catch (error) {
      setState(() {
        _invalidate();
        if (_counterofferOfferId != null) _counterofferFailure = '$error';
        _message = 'Unable to evaluate trade: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _isEvaluating = false);
      }
    }
  }

  Future<void> _confirm(GmCareer career, Team other) async {
    if (_isExecuting || _isEvaluating) return;
    final quote = _quote;
    final proposal = _proposal;
    if (quote == null ||
        proposal == null ||
        !identical(career, controller.career) ||
        !identical(_quotedCareer, career)) {
      setState(() {
        _invalidate();
        _message = 'Trade quote is stale. Evaluate again before confirming.';
      });
      return;
    }
    final first = _assets(
      career,
      career.userTeam,
    ).where((a) => _selected.contains(a.key));
    final second = _assets(
      career,
      other,
    ).where((a) => _selected.contains(a.key));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final t = dialogContext.tokens;
        return AlertDialog(
          backgroundColor: t.bgSurface,
          title: Text(
            _counterofferOfferId == null
                ? 'Confirm trade'
                : 'Confirm counteroffer',
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _sectionLabel('YOU SEND • ${career.userTeam.name}'),
                for (final asset in first) _assetLine(asset),
                SizedBox(height: t.space300),
                _sectionLabel('YOU RECEIVE • ${other.name}'),
                for (final asset in second) _assetLine(asset),
                SizedBox(height: t.space300),
                Text(
                  'Existing contracts, guaranteed salaries, and draft-pick obligations transfer atomically on confirmation.',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
                for (final team in [career.userTeam, other])
                  if (quote.teamPreviews[team.id] case final preview?) ...[
                    SizedBox(height: t.space300),
                    _sectionLabel(team.name),
                    MoneyLine(
                      label: 'Cap payroll:',
                      amount: preview.capPayrollBefore,
                      after: preview.capPayrollAfter,
                    ),
                    MoneyLine(
                      label: 'Projected cash after debt:',
                      amount: preview.projectedCashAfterDebtBefore,
                      after: preview.projectedCashAfterDebtAfter,
                    ),
                  ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('trade-dialog-confirm'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                _counterofferOfferId == null
                    ? 'Confirm trade'
                    : 'Confirm counteroffer',
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final sessionMessage = _counterofferStateMessage(career);
    if (sessionMessage != null) {
      setState(() => _message = sessionMessage);
      return;
    }
    if (!identical(career, controller.career) ||
        !identical(_quotedCareer, controller.career) ||
        controller.isLoading ||
        controller.draftRecoveryRequired) {
      setState(() {
        _invalidate();
        _message = 'Trade quote is stale. Evaluate again before confirming.';
      });
      return;
    }
    setState(() => _isExecuting = true);
    try {
      await controller.executeTrade(
        proposal,
        quote,
        counterofferOfferId: _counterofferOfferId,
        allowDraftDay:
            widget.allowDraftDayTrades && _counterofferOfferId == null,
      );
      final counterofferId = _counterofferOfferId;
      if (counterofferId != null &&
          controller.career?.incomingTradeOffers
                  .where((offer) => offer.id == counterofferId)
                  .firstOrNull
                  ?.status !=
              IncomingTradeOfferStatus.superseded) {
        throw StateError('Counteroffer receipt did not supersede its source.');
      }
      if (!mounted) return;
      if (widget.returnToDraftOnSuccess && !controller.draftRecoveryRequired) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _selected.clear();
        _invalidate();
        _message = controller.draftRecoveryRequired
            ? 'Save failed or its outcome is uncertain. Reload and check trade history before retrying.'
            : _counterofferOfferId == null
            ? 'Trade saved. See trade history below.'
            : 'Counteroffer saved. Original offer is superseded.';
      });
    } on TradeQuoteRejected catch (error) {
      if (!mounted) return;
      setState(() {
        _invalidate();
        _message = _quoteRejectionMessage(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _invalidate();
        _message = controller.draftRecoveryRequired
            ? 'Save failed or its outcome is uncertain. Reload and check trade history before retrying.'
            : 'Trade not completed. The quote may be stale; evaluate again. $error';
      });
    } finally {
      if (mounted) {
        setState(() => _isExecuting = false);
      }
    }
  }

  String _quoteRejectionMessage(
    TradeQuoteRejected error,
  ) => switch (error.quoteRejectionReason) {
    TradeQuoteRejectionReason.proposalMismatch =>
      'Package changed or proposal identity did not match quote. Evaluate again.',
    TradeQuoteRejectionReason.careerMismatch =>
      'Career changed or reloaded since evaluation. Evaluate again.',
    TradeQuoteRejectionReason.staleStateFingerprint =>
      'League or team state changed after preview. Evaluate again.',
    TradeQuoteRejectionReason.liveValidationRejected =>
      'Trade window or live eligibility changed before confirmation. Evaluate again.',
    TradeQuoteRejectionReason.forgedOrUnverifiedQuote ||
    TradeQuoteRejectionReason.unsupportedValuationVersion ||
    TradeQuoteRejectionReason.outdatedBalancingRevision ||
    TradeQuoteRejectionReason.franchiseMismatch ||
    TradeQuoteRejectionReason.quoteNotAccepted ||
    null => 'Trade quote is no longer valid ($error). Evaluate again.',
  };

  Widget _counterofferBanner(
    HardwoodCommandTokens t,
    GmCareer career,
    Team? proposer,
    String? issue,
  ) {
    final offer = career.incomingTradeOffers
        .where((candidate) => candidate.id == _counterofferOfferId)
        .firstOrNull;
    return _Banner(
      kind: issue == null ? _BannerKind.info : _BannerKind.warning,
      icon: Icons.reply,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COUNTEROFFER • ${proposer?.name ?? 'Original offer'}',
            key: const ValueKey('counteroffer-session'),
          ),
          if (offer != null)
            Text(
              'Original offer: Season ${offer.seasonYear}, after Round ${offer.createdCompletedRound}.',
            ),
          Text(
            issue ??
                'Modify the package below. The original offer stays pending until a counteroffer is saved.',
          ),
          SizedBox(height: t.space200),
          HardwoodSecondaryButton(
            key: const ValueKey('counteroffer-return-inbox'),
            label: 'Return to original offer',
            icon: Icons.undo,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _counterofferResponse(HardwoodCommandTokens t, TradeOfferQuote quote) {
    if (quote.legalReason ==
        PlayerTradeRejection.incomingOfferRequiresAcceptance) {
      return _Banner(
        kind: _BannerKind.warning,
        icon: Icons.info_outline,
        child: const Text(
          'Unchanged package. Return to the Inbox to accept or decline the original offer.',
          key: ValueKey('counteroffer-unchanged'),
        ),
      );
    }
    if (quote.status == TradeOfferStatus.legalAccepted) {
      return _Banner(
        kind: _BannerKind.success,
        icon: Icons.handshake,
        child: const Text(
          'Modified package accepted by the AI. Review and confirm to execute.',
          key: ValueKey('counteroffer-accepted'),
        ),
      );
    }
    if (quote.status == TradeOfferStatus.legalRejected) {
      return _Banner(
        kind: _BannerKind.info,
        icon: Icons.thumb_down_alt_outlined,
        child: const Text(
          'AI rejected this modified package. Original offer remains pending.',
          key: ValueKey('counteroffer-rejected'),
        ),
      );
    }
    return _Banner(
      kind: _BannerKind.danger,
      icon: Icons.block,
      child: Text(
        'Counteroffer is structurally invalid: ${quote.legalReason?.name ?? 'unknown reason'}.',
        key: const ValueKey('counteroffer-invalid'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final career = controller.career;
      if (career == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final t = context.tokens;
      final teams = career.league.teams
          .where((team) => team.id != career.userFranchiseId)
          .toList();
      final other = teams.where((team) => team.id == _partner).firstOrNull;
      final window = controller.tradeWindowStatusFor(
        allowDraftDay:
            widget.allowDraftDayTrades && _counterofferOfferId == null,
      )!;
      final reason = _windowReason(window);
      final statusMessage = _windowStatusMessage(window);
      final counterofferMessage = _counterofferStateMessage(career);
      final blocked =
          !window.isOpen ||
          controller.isLoading ||
          controller.draftRecoveryRequired ||
          _isEvaluating ||
          _isExecuting ||
          counterofferMessage != null;
      final stale = _quote != null && !identical(_quotedCareer, career);
      final quote = stale ? null : _quote;
      final step = other == null ? 1 : (quote == null ? 2 : 3);
      final userAssets = other == null
          ? const <_TradeAsset>[]
          : _assets(career, career.userTeam);
      final otherAssets = other == null
          ? const <_TradeAsset>[]
          : _assets(career, other);
      return Scaffold(
        backgroundColor: t.bgCanvas,
        appBar: AppBar(title: const Text('Trade Center')),
        body: SafeArea(
          child: ListView(
            key: const ValueKey('trade-center-scroll'),
            padding: EdgeInsets.all(t.space300),
            children: [
              _StepStrip(current: step),
              SizedBox(height: t.space300),
              _Banner(
                kind: window.isOpen ? _BannerKind.success : _BannerKind.info,
                icon: window.isOpen ? Icons.event_available : Icons.lock_clock,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      window.isOpen
                          ? statusMessage
                          : 'CLOSED • Trading unavailable',
                      key: const ValueKey('trade-window-status'),
                    ),
                    if (reason != null)
                      Text(reason, key: const ValueKey('trade-window-reason')),
                  ],
                ),
              ),
              if (controller.draftRecoveryRequired)
                _Banner(
                  kind: _BannerKind.danger,
                  icon: Icons.sync_problem,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.errorMessage ??
                            'Save failed or its outcome is uncertain. Reload and check trade history before retrying.',
                      ),
                      SizedBox(height: t.space200),
                      HardwoodSecondaryButton(
                        label: 'Reload saved career',
                        onPressed: controller.isLoading
                            ? null
                            : () => controller.loadCareer(),
                      ),
                    ],
                  ),
                ),
              if (controller.isLoading) const LinearProgressIndicator(),
              if (_message != null)
                _Banner(
                  kind: _BannerKind.info,
                  icon: Icons.info_outline,
                  child: Text(_message!, key: const ValueKey('trade-message')),
                ),
              if (stale)
                const _Banner(
                  kind: _BannerKind.warning,
                  icon: Icons.history,
                  child: Text(
                    'Trade quote is stale. Preview again before confirming.',
                    key: ValueKey('trade-stale'),
                  ),
                ),
              if (_counterofferOfferId != null)
                _counterofferBanner(
                  t,
                  career,
                  _team(career, _partner),
                  counterofferMessage,
                ),
              _Section(
                number: 1,
                title: 'TRADE PARTNER',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_counterofferOfferId == null)
                      DropdownButtonFormField<TeamId>(
                        initialValue: other?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Trade partner',
                        ),
                        items: [
                          for (final team in teams)
                            DropdownMenuItem(
                              value: team.id,
                              child: Row(
                                children: [
                                  HardwoodFranchiseLogo(
                                    identity:
                                        HardwoodFranchiseCatalog.forTeamId(
                                          team.id.value,
                                          fallbackName: team.name,
                                        ),
                                    size: 24,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      team.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        onChanged: blocked
                            ? null
                            : (id) => setState(() {
                                _partner = id;
                                _selected.clear();
                                _invalidate();
                              }),
                      )
                    else
                      Text(
                        'Counteroffer to ${other?.name ?? 'the original proposing franchise'}',
                        key: const ValueKey('counteroffer-proposer'),
                        style: TextStyle(color: t.textPrimary),
                      ),
                    if (other != null) ...[
                      SizedBox(height: t.space300),
                      _TeamIdentityRow(career: career, team: other),
                    ],
                  ],
                ),
              ),
              if (other != null) ...[
                _Section(
                  number: 2,
                  title: _counterofferOfferId == null
                      ? 'BUILD THE PACKAGE'
                      : 'COUNTEROFFER PACKAGE',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _categoryFilterBar(t, userAssets, otherAssets),
                      SizedBox(height: t.space200),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final sideBySide = constraints.maxWidth >= 900;
                          final sendSection = _assetSection(
                            career,
                            career.userTeam,
                            userAssets,
                            blocked,
                          );
                          final receiveSection = _assetSection(
                            career,
                            other,
                            otherAssets,
                            blocked,
                          );
                          if (!sideBySide) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [sendSection, receiveSection],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: sendSection),
                              SizedBox(width: t.space300),
                              Expanded(child: receiveSection),
                            ],
                          );
                        },
                      ),
                      _packageTray(career, other, userAssets, otherAssets),
                      SizedBox(height: t.space200),
                      HardwoodSecondaryButton(
                        key: const ValueKey('trade-preview'),
                        label: 'Evaluate trade',
                        icon: Icons.balance,
                        onPressed: blocked
                            ? null
                            : () => _preview(career, other),
                      ),
                    ],
                  ),
                ),
                if (quote != null)
                  _Section(
                    number: 3,
                    title: 'AI RESPONSE',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _quoteView(career, other, quote),
                        if (_counterofferOfferId != null)
                          _counterofferResponse(t, quote),
                        if (quote.status == TradeOfferStatus.legalAccepted)
                          HardwoodPrimaryCta(
                            key: const ValueKey('trade-confirm'),
                            label: 'Review and confirm trade',
                            icon: Icons.handshake,
                            isBusy: _isExecuting,
                            onPressed: blocked
                                ? null
                                : () => _confirm(career, other),
                          ),
                      ],
                    ),
                  ),
              ],
              _Banner(
                kind: _BannerKind.info,
                icon: Icons.groups_2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Players in your active rotation must remain on your roster. Adjust your rotation or switch to automatic lineup management before completing a trade. Your saved manual lineup will be preserved.',
                    ),
                    SizedBox(height: t.space200),
                    HardwoodSecondaryButton(
                      key: const ValueKey('trade-rotation-repair'),
                      label: 'Open Lineup & Rotation',
                      onPressed: controller.isLoading
                          ? null
                          : () => openCareerRotationEditor(context, controller),
                    ),
                  ],
                ),
              ),
              SizedBox(height: t.space400),
              _sectionLabel('TRADE HISTORY'),
              SizedBox(height: t.space200),
              if (career.tradeHistory.isEmpty)
                Text(
                  'No completed trades yet.',
                  style: TextStyle(color: t.textSecondary),
                ),
              for (var i = career.tradeHistory.length - 1; i >= 0; i--)
                _historyCard(career, i),
            ],
          ),
        ),
      );
    },
  );

  Widget _sectionLabel(String text) {
    final t = context.tokens;
    return Text(
      text,
      style: TextStyle(
        color: t.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _assetLine(_TradeAsset asset) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(top: t.space100),
      child: Text.rich(
        TextSpan(
          style: TextStyle(color: t.textPrimary, fontSize: 13),
          children: [
            TextSpan(
              text: '• ${asset.title}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: ' — ${asset.summary}'),
            if (asset.salary case final salary?) ...[
              const TextSpan(text: ' • '),
              moneySpan(
                context,
                salary,
                style: TextStyle(color: t.textPrimary, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _historyCard(GmCareer career, int index) {
    final receipt = career.tradeHistory[index];
    final t = context.tokens;
    final first = _team(career, receipt.firstTeam);
    final second = _team(career, receipt.secondTeam);
    final transactionPhase = receipt.phase == CareerPhase.openingOffseason
        ? 'Offseason'
        : receipt.completedRounds == 0
        ? 'Before Round 1'
        : 'After Round ${receipt.completedRounds}';
    return Container(
      margin: EdgeInsets.only(bottom: t.space200),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (first != null)
                HardwoodFranchiseLogo(
                  identity: HardwoodFranchiseCatalog.forTeamId(
                    first.id.value,
                    fallbackName: first.name,
                  ),
                  size: 30,
                ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.space200),
                child: Icon(Icons.swap_horiz, color: t.accentPrimary, size: 20),
              ),
              if (second != null)
                HardwoodFranchiseLogo(
                  identity: HardwoodFranchiseCatalog.forTeamId(
                    second.id.value,
                    fallbackName: second.name,
                  ),
                  size: 30,
                ),
              SizedBox(width: t.space200),
              Expanded(
                child: Text(
                  'Year ${receipt.seasonYear} • $transactionPhase • ${receipt.id}',
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: t.space200),
          Text(
            '${_teamName(career, receipt.firstTeam)} / ${_teamName(career, receipt.secondTeam)}',
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700),
          ),
          for (final asset in receipt.assets)
            Text(
              '${_receiptAsset(career, kind: asset.kind.name, playerId: asset.playerId, draftYear: asset.draftYear, round: asset.round, originalOwner: asset.originalOwner, overallPick: asset.overallPick, contractId: asset.contractId, startYear: asset.startYear, endYear: asset.endYear)}: ${_teamName(career, asset.from)} to ${_teamName(career, asset.to)}',
              style: TextStyle(color: t.textSecondary, fontSize: 12.5),
            ),
          SizedBox(height: t.space100),
          Text.rich(
            TextSpan(
              style: TextStyle(color: t.textSecondary, fontSize: 12),
              children: [
                TextSpan(
                  text:
                      '${_teamName(career, receipt.firstTeam)} recorded payroll impact: cap ',
                ),
                moneySpan(
                  context,
                  receipt.firstTeamImpact.capPayrollDelta,
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                  signed: true,
                ),
                const TextSpan(text: '; cash '),
                moneySpan(
                  context,
                  receipt.firstTeamImpact.cashPayrollDelta,
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                  signed: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _receiptAsset(
    GmCareer career, {
    required String kind,
    required PlayerId? playerId,
    required int? draftYear,
    required int? round,
    required TeamId? originalOwner,
    required int? overallPick,
    required String? contractId,
    required int? startYear,
    required int? endYear,
  }) {
    if (kind == 'pick') return 'Year $draftYear pick #$overallPick';
    if (kind == 'futurePick') {
      final origAbbr = originalOwner == null
          ? '?'
          : CareerUiLabels.teamAbbreviation(career, originalOwner);
      return 'Year $draftYear Round $round future pick (orig. $origAbbr)';
    }
    final id = playerId!;
    final player = career.league.teams
        .expand((t) => t.players)
        .where((p) => p.id == id)
        .firstOrNull;
    final prospect = career.draftClass.prospects
        .where((p) => p.id == id)
        .firstOrNull;
    final carried = career.carriedUnsignedProspects[id.value];
    final name =
        player?.fullName ??
        prospect?.fullName ??
        (carried == null
            ? id.value
            : '${carried.firstName} ${carried.lastName}');
    return kind == 'rights'
        ? '$name rights (Year $draftYear, #$overallPick)'
        : '$name (contract $contractId, Years $startYear–$endYear)';
  }

  Widget _categoryFilterBar(
    HardwoodCommandTokens t,
    List<_TradeAsset> userAssets,
    List<_TradeAsset> otherAssets,
  ) {
    final all = [...userAssets, ...otherAssets];
    int count(_TradeAssetCategory cat) => switch (cat) {
      _TradeAssetCategory.all => all.length,
      _TradeAssetCategory.players => all.where((a) => a.player != null).length,
      _TradeAssetCategory.materializedPicks =>
        all.where((a) => a.pick != null).length,
      _TradeAssetCategory.futurePicks =>
        all.where((a) => a.futurePick != null).length,
      _TradeAssetCategory.rights => all.where((a) => a.rights != null).length,
    };
    String label(_TradeAssetCategory cat) => switch (cat) {
      _TradeAssetCategory.all => 'ALL (${count(cat)})',
      _TradeAssetCategory.players => 'PLAYERS (${count(cat)})',
      _TradeAssetCategory.materializedPicks => 'THIS YEAR (${count(cat)})',
      _TradeAssetCategory.futurePicks => 'FUTURE PICKS (${count(cat)})',
      _TradeAssetCategory.rights => 'RIGHTS (${count(cat)})',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < _TradeAssetCategory.values.length; i++) ...[
            if (i > 0) SizedBox(width: t.space100),
            Builder(
              builder: (context) {
                final cat = _TradeAssetCategory.values[i];
                final selected = _assetCategory == cat;
                return AppPressable(
                  key: ValueKey('trade-filter-${cat.name}'),
                  minHeight: t.touchMin,
                  semanticLabel: label(cat),
                  onPressed: () => setState(() => _assetCategory = cat),
                  child: Container(
                    constraints: BoxConstraints(minHeight: t.touchMin),
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(horizontal: t.space200),
                    decoration: BoxDecoration(
                      color: selected ? t.accentPrimaryTint : t.bgElevated,
                      borderRadius: BorderRadius.circular(t.radiusMd),
                      border: Border.all(
                        color: selected ? t.borderActive : t.borderSubtle,
                      ),
                    ),
                    child: Text(
                      label(cat),
                      style: TextStyle(
                        color: selected ? t.accentPrimary : t.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _packageTray(
    GmCareer career,
    Team other,
    List<_TradeAsset> userAssets,
    List<_TradeAsset> otherAssets,
  ) {
    final t = context.tokens;
    final outgoing = userAssets
        .where((a) => _selected.contains(a.key))
        .toList();
    final incoming = otherAssets
        .where((a) => _selected.contains(a.key))
        .toList();
    final ready = outgoing.isNotEmpty && incoming.isNotEmpty;
    return Container(
      key: const ValueKey('trade-package-summary'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: ready ? t.borderActive : t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ready ? Icons.inventory_2 : Icons.pending_actions,
                color: ready ? t.accentPrimary : t.textMuted,
                size: 20,
              ),
              SizedBox(width: t.space200),
              Expanded(
                child: Text(
                  ready
                      ? 'You send ${outgoing.length} • You receive ${incoming.length}. Evaluate to ask ${other.name}.'
                      : 'Pick at least one asset on each side to build an offer.',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (outgoing.isNotEmpty || incoming.isNotEmpty) ...[
            SizedBox(height: t.space200),
            if (outgoing.isNotEmpty)
              Text(
                'Sending: ${outgoing.map((a) => a.title).join(', ')}',
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
            if (incoming.isNotEmpty)
              Text(
                'Receiving: ${incoming.map((a) => a.title).join(', ')}',
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
          ],
        ],
      ),
    );
  }

  Widget _assetSection(
    GmCareer career,
    Team team,
    List<_TradeAsset> allAssets,
    bool blocked,
  ) {
    final t = context.tokens;
    final assets = switch (_assetCategory) {
      _TradeAssetCategory.all => allAssets,
      _TradeAssetCategory.players =>
        allAssets.where((a) => a.player != null).toList(),
      _TradeAssetCategory.materializedPicks =>
        allAssets.where((a) => a.pick != null).toList(),
      _TradeAssetCategory.futurePicks =>
        allAssets.where((a) => a.futurePick != null).toList(),
      _TradeAssetCategory.rights =>
        allAssets.where((a) => a.rights != null).toList(),
    };
    final userSide = team.id == career.userFranchiseId;
    final picked = allAssets.where((a) => _selected.contains(a.key)).length;
    return Padding(
      padding: EdgeInsets.only(bottom: t.space300),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                userSide ? Icons.north_east : Icons.south_west,
                size: 16,
                color: userSide ? t.statusWarningFg : t.statusSuccessFg,
              ),
              SizedBox(width: t.space100),
              Expanded(
                child: Text(
                  '${userSide ? 'YOU SEND' : 'YOU RECEIVE'} • ${team.name}',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Text(
                '$picked selected',
                style: TextStyle(color: t.textMuted, fontSize: 11.5),
              ),
            ],
          ),
          SizedBox(height: t.space100),
          if (assets.isEmpty)
            Text(
              'No available trade assets in this category.',
              style: TextStyle(color: t.textSecondary),
            )
          else if (_assetCategory == _TradeAssetCategory.all) ...[
            _groupedTiles(
              t,
              career,
              team,
              'PLAYERS',
              assets.where((a) => a.player != null).toList(),
              blocked,
            ),
            _groupedTiles(
              t,
              career,
              team,
              'THIS YEAR PICKS',
              assets.where((a) => a.pick != null).toList(),
              blocked,
            ),
            _groupedTiles(
              t,
              career,
              team,
              'FUTURE PICKS',
              assets.where((a) => a.futurePick != null).toList(),
              blocked,
            ),
            _groupedTiles(
              t,
              career,
              team,
              'DRAFT RIGHTS',
              assets.where((a) => a.rights != null).toList(),
              blocked,
            ),
          ] else ...[
            for (final asset in assets)
              _assetTile(career, team, asset, blocked),
          ],
        ],
      ),
    );
  }

  Widget _groupedTiles(
    HardwoodCommandTokens t,
    GmCareer career,
    Team team,
    String heading,
    List<_TradeAsset> items,
    bool blocked,
  ) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: t.space200),
          child: Text(
            '$heading (${items.length})',
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ),
        for (final asset in items) _assetTile(career, team, asset, blocked),
      ],
    );
  }

  Widget _assetTile(
    GmCareer career,
    Team team,
    _TradeAsset asset,
    bool blocked,
  ) {
    final t = context.tokens;
    final selected = _selected.contains(asset.key);
    return Padding(
      padding: EdgeInsets.only(top: t.space100),
      // ListTile paints on the nearest Material; give each tile its own.
      child: Material(
        color: selected ? t.accentPrimaryTint : t.bgElevated,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radiusMd),
          side: BorderSide(color: selected ? t.borderActive : t.borderSubtle),
        ),
        child: Row(
          children: [
            Expanded(
              child: CheckboxListTile(
                key: ValueKey('trade-asset-${asset.key}'),
                value: selected,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  asset.title,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text.rich(
                  TextSpan(
                    style: TextStyle(color: t.textSecondary, fontSize: 12),
                    children: [
                      TextSpan(text: asset.summary),
                      if (asset.salary case final salary?) ...[
                        const TextSpan(text: ' • '),
                        moneySpan(
                          context,
                          salary,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (asset.unavailableReason case final reason?)
                        TextSpan(text: ' • $reason'),
                    ],
                  ),
                ),
                onChanged: blocked || asset.unavailable
                    ? null
                    : (value) => setState(() {
                        if (value == true) {
                          _selected.add(asset.key);
                        } else {
                          _selected.remove(asset.key);
                        }
                        _invalidate();
                      }),
              ),
            ),
            if (asset.player != null)
              IconButton(
                key: ValueKey('trade-asset-info-${asset.key}'),
                tooltip: 'Contract and player details',
                icon: Icon(Icons.info_outline, color: t.accentSecondary),
                onPressed: () => _showAssetDetails(career, team, asset),
              ),
          ],
        ),
      ),
    );
  }

  void _showAssetDetails(GmCareer career, Team team, _TradeAsset asset) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.tokens.bgSurface,
      builder: (sheetContext) {
        final t = sheetContext.tokens;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.all(t.space400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.title,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(asset.summary, style: TextStyle(color: t.textSecondary)),
                if (asset.detail != null) ...[
                  SizedBox(height: t.space200),
                  Text(asset.detail!, style: TextStyle(color: t.textSecondary)),
                ],
                SizedBox(height: t.space200),
                _sectionLabel('SALARY SCHEDULE'),
                for (final entry in asset.schedule)
                  MoneyLine(label: 'Year ${entry.year}', amount: entry.salary),
                SizedBox(height: t.space300),
                HardwoodSecondaryButton(
                  label: 'Inspect player and contract',
                  icon: Icons.person_search,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    final stats = computeRegularSeasonPlayerStats(
                      seasonState: career.regularSeasonState,
                      playerId: asset.player!.id.value,
                      currentTeamId: team.id.value,
                      teamNames: {
                        for (final franchise in career.league.teams)
                          franchise.id.value: franchise.abbreviation,
                      },
                    );
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => CareerPlayerProfileScreen(
                          dossier: RosteredPlayerDossier(
                            player: asset.player!,
                            team: team,
                            category: asset.contract!.category,
                            currentYear: career.currentYear,
                            isUserTeam: team.id == career.userFranchiseId,
                            profile: career.careerProfiles.forPlayer(
                              asset.player!.id,
                            ),
                            contract: asset.contract,
                            schedule: career.finances.scheduleFor(
                              asset.contract!.id,
                            ),
                            seasonTotals: stats?.combined,
                            seasonStats: stats,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quoteView(GmCareer career, Team other, TradeOfferQuote quote) {
    final t = context.tokens;
    final (
      _BannerKind kind,
      IconData icon,
      String headline,
      String decision,
      String guidance,
    ) = switch (quote.status) {
      TradeOfferStatus.illegal => (
        _BannerKind.danger,
        Icons.gavel,
        'BREAKS LEAGUE RULES',
        'Illegal trade: ${_legalDetail(career, quote)}',
        'No team can accept this package while it violates league rules. Adjust the selected assets.',
      ),
      TradeOfferStatus.legalRejected => (
        _BannerKind.warning,
        Icons.thumb_down_alt_outlined,
        '${other.name.toUpperCase()} SAYS NO',
        'Legal trade, rejected: ${_valuationReason(quote.valuation!.reason)}',
        'The trade follows league rules. Improve the offer if you want ${other.name} to accept.',
      ),
      TradeOfferStatus.legalAccepted => (
        _BannerKind.success,
        Icons.handshake,
        'DEAL AGREED',
        'Legal trade, accepted by ${other.name}.',
        'Your franchise keeps final say: review the roster, cap, and draft-capital impact before confirming.',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: _Banner(
            kind: kind,
            icon: icon,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  key: const ValueKey('trade-quote-headline'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: t.space100),
                Text(
                  decision,
                  key: const ValueKey('trade-quote-status'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: t.space100),
                Text(guidance, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
        for (final team in [career.userTeam, other])
          if (quote.teamPreviews[team.id] case final preview?)
            _teamPreview(career, team, preview),
        SizedBox(height: t.space300),
      ],
    );
  }

  Widget _teamPreview(GmCareer career, Team team, TradeTeamPreview preview) {
    final t = context.tokens;
    String key(String name) => 'trade-finance-${team.id.value}-$name';
    int missingSlots(int standard) =>
        (FinancialRules.minimumStandardRoster - standard).clamp(
          0,
          FinancialRules.minimumStandardRoster,
        );
    return Container(
      margin: EdgeInsets.only(top: t.space200),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HardwoodFranchiseLogo(
                identity: HardwoodFranchiseCatalog.forTeamId(
                  team.id.value,
                  fallbackName: team.name,
                ),
                size: 28,
              ),
              SizedBox(width: t.space200),
              Expanded(
                child: Text(
                  team.name,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: t.space200),
          MoneyLine(
            key: ValueKey(key('cap-room')),
            label: 'Cap room:',
            amount: FinancialRules.salaryCap - preview.capPayrollBefore,
            after: FinancialRules.salaryCap - preview.capPayrollAfter,
          ),
          MoneyLine(
            key: ValueKey(key('projected-cash')),
            label: 'Projected cash after debt:',
            amount: preview.projectedCashAfterDebtBefore,
            after: preview.projectedCashAfterDebtAfter,
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            // Transparent Material so the tile's ink paints on this card.
            child: Material(
              type: MaterialType.transparency,
              child: ExpansionTile(
                key: ValueKey(key('details')),
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.only(bottom: t.space200),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(
                  'More financial and roster detail',
                  style: TextStyle(color: t.accentSecondary, fontSize: 12.5),
                ),
                children: [
                  MoneyLine(
                    key: ValueKey(key('cap-payroll')),
                    label: 'Cap payroll:',
                    amount: preview.capPayrollBefore,
                    after: preview.capPayrollAfter,
                  ),
                  MoneyLine(
                    key: ValueKey(key('cash-payroll')),
                    label: 'Cash payroll (including guarantees):',
                    amount: preview.cashPayrollBefore,
                    after: preview.cashPayrollAfter,
                  ),
                  MoneyLine(
                    key: ValueKey(key('roster-reserve')),
                    label: 'Minimum roster reserve:',
                    amount: preview.minimumRosterReserveBefore,
                    after: preview.minimumRosterReserveAfter,
                  ),
                  Text(
                    'Standard slots: ${preview.standardPlayersBefore} to ${preview.standardPlayersAfter}; two-way: ${preview.twoWayPlayersBefore} to ${preview.twoWayPlayersAfter}',
                    style: TextStyle(color: t.textSecondary, fontSize: 12.5),
                  ),
                  Text(
                    'Missing standard slots: ${missingSlots(preview.standardPlayersBefore)} to ${missingSlots(preview.standardPlayersAfter)}',
                    style: TextStyle(color: t.textSecondary, fontSize: 12.5),
                  ),
                  for (final year in preview.payrollByYear)
                    if (year.year > career.currentYear) ...[
                      SizedBox(height: t.space200),
                      Text(
                        'Year ${year.year} scheduled payroll',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      MoneyLine(
                        label: 'Cap payroll:',
                        amount: year.capBefore,
                        after: year.capAfter,
                      ),
                      MoneyLine(
                        label: 'Cash payroll:',
                        amount: year.cashBefore,
                        after: year.cashAfter,
                      ),
                    ],
                  _positions(career, team),
                  Text(
                    'Projected cash includes operating commitments; cap payroll does not.',
                    style: TextStyle(color: t.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _positions(GmCareer career, Team team) {
    final t = context.tokens;
    final otherId = team.id == career.userFranchiseId
        ? _partner
        : career.userFranchiseId;
    final other = career.league.teams.firstWhere((t) => t.id == otherId);
    final departing = _assets(
      career,
      team,
    ).where((a) => _selected.contains(a.key) && a.player != null).toList();
    final arriving = _assets(
      career,
      other,
    ).where((a) => _selected.contains(a.key) && a.player != null).toList();
    final before = team.roster.standardPlayers;
    final after = [
      ...before.where((p) => !departing.any((a) => a.player!.id == p.id)),
      for (final a in arriving)
        if (a.contract!.category == RosterCategory.standard) a.player!,
    ];
    String missing(Iterable<Player> players) {
      final absent = Position.values
          .where((p) => !players.any((player) => player.position == p))
          .map((p) => p.shortName)
          .join(', ');
      return absent.isEmpty ? 'none' : absent;
    }

    return Text(
      'Missing positions: ${missing(before)} to ${missing(after)}',
      style: TextStyle(color: t.textSecondary, fontSize: 12.5),
    );
  }

  String _legalDetail(GmCareer career, TradeOfferQuote quote) {
    if (quote.legalReason == PlayerTradeRejection.stepienRule) {
      final teamLabel = quote.legalRejectionTeamId == null
          ? 'Affected franchise'
          : _teamName(career, quote.legalRejectionTeamId!);
      final detail = quote.legalRejectionDetail?.toString();
      if (detail != null && detail.isNotEmpty) {
        return '$teamLabel: $detail (Stepien Rule — acquired 1st-round picks satisfy this rule).';
      }
      return '$teamLabel would hold zero first-round picks in two consecutive upcoming drafts (Stepien Rule).';
    }
    return _legalReason(quote.legalReason);
  }

  String _legalReason(PlayerTradeRejection? reason) => switch (reason) {
    PlayerTradeRejection.windowClosed => 'Trade window is closed.',
    PlayerTradeRejection.invalidFranchises => 'Choose a valid trade partner.',
    PlayerTradeRejection.emptySide => 'Each team must send at least one asset.',
    PlayerTradeRejection.duplicateAsset => 'An asset appears more than once.',
    PlayerTradeRejection.staleProposal =>
      'Career changed; compose and preview again.',
    PlayerTradeRejection.unavailableAsset => 'An asset is unavailable.',
    PlayerTradeRejection.staleOwnership => 'Asset ownership changed.',
    PlayerTradeRejection.staleContract => 'A player contract changed.',
    PlayerTradeRejection.alreadyTraded =>
      'An asset was already traded this season.',
    PlayerTradeRejection.stepienRule =>
      'A franchise must retain at least one first-round pick in consecutive future drafts.',
    PlayerTradeRejection.rosterLimit =>
      'A franchise would fail regular-season roster requirements.',
    PlayerTradeRejection.capPayroll =>
      'Current cap payroll rules would be violated.',
    PlayerTradeRejection.futureCapPayroll =>
      'Future scheduled cap payroll rules would be violated.',
    PlayerTradeRejection.cashReserve =>
      'Projected cash cannot cover the minimum roster reserve.',
    PlayerTradeRejection.emergencyContractRestricted =>
      'Emergency contracts with restricted authorization cannot transfer.',
    PlayerTradeRejection.hardshipAuthorizationBound =>
      'Hardship contracts remain bound to their authorized franchise.',
    PlayerTradeRejection.manualRotationConflict =>
      'Repair the active manual rotation or switch to AUTO, then preview again.',
    PlayerTradeRejection.incomingOfferRequiresAcceptance =>
      'Accept this unchanged package through its incoming offer.',
    PlayerTradeRejection.releasedPlayerRestricted =>
      'Your franchise cannot reacquire a player it released this season.',
    PlayerTradeRejection.invalidCareer =>
      'The resulting career would be invalid.',
    null => 'The trade cannot be evaluated.',
  };

  String _valuationReason(TradeEvaluationReason reason) => switch (reason) {
    TradeEvaluationReason.accepted => 'Accepted.',
    TradeEvaluationReason.missingNaturalPosition =>
      'The team would lose its last natural option at a position.',
    TradeEvaluationReason.eliteReplacement =>
      'The team needs a comparable replacement for a top starter.',
    TradeEvaluationReason.guaranteeBurden =>
      'Additional guarantees lack enough compensation.',
    TradeEvaluationReason.insufficientValue =>
      'The package does not provide enough value.',
  };
}

class _TradeAsset {
  const _TradeAsset({
    required this.key,
    required this.title,
    required this.summary,
    required this.unavailable,
    this.unavailableReason,
    this.salary,
    this.detail,
    this.schedule = const [],
    this.player,
    this.contract,
    this.pick,
    this.futurePick,
    this.rights,
  });
  final String key;
  final String title;

  /// One-line basketball context shown on the tile.
  final String summary;

  /// Current-season salary, shown with the money icon.
  final int? salary;

  /// Contract terms shown only in the details sheet.
  final String? detail;
  final List<({int year, int salary})> schedule;
  final bool unavailable;
  final String? unavailableReason;
  final Player? player;
  final PlayerContract? contract;
  final DraftPick? pick;
  final FutureDraftPick? futurePick;
  final DraftRights? rights;
}

/// Partner identity: crest, name, roster count and cap room.
class _TeamIdentityRow extends StatelessWidget {
  const _TeamIdentityRow({required this.career, required this.team});

  final GmCareer career;
  final Team team;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final capRoom =
        FinancialRules.salaryCap -
        career.finances.capPayrollFor(team.id, career.currentYear);
    return Row(
      key: const ValueKey('trade-partner-identity'),
      children: [
        HardwoodFranchiseLogo(
          identity: HardwoodFranchiseCatalog.forTeamId(
            team.id.value,
            fallbackName: team.name,
          ),
          size: 44,
        ),
        SizedBox(width: t.space300),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                team.name,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text.rich(
                TextSpan(
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                  children: [
                    TextSpan(
                      text:
                          '${team.roster.standardCount} standard players • cap room ',
                    ),
                    moneySpan(
                      context,
                      capRoom,
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Numbered workflow section in Hardwood Command styling.
class _Section extends StatelessWidget {
  const _Section({
    required this.number,
    required this.title,
    required this.child,
  });

  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: EdgeInsets.only(bottom: t.space300),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.accentPrimary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    color: t.accentPrimaryFg,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
              SizedBox(width: t.space200),
              Text(
                title,
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ),
          SizedBox(height: t.space300),
          child,
        ],
      ),
    );
  }
}

/// Partner → Package → Response progress strip.
class _StepStrip extends StatelessWidget {
  const _StepStrip({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const labels = ['Partner', 'Package', 'Response'];
    return Semantics(
      label: 'Trade step $current of 3: ${labels[current - 1]}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 2,
                    color: i < current ? t.accentPrimary : t.borderSubtle,
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    i + 1 < current
                        ? Icons.check_circle
                        : (i + 1 == current
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked),
                    size: 18,
                    color: i < current ? t.accentPrimary : t.textMuted,
                  ),
                  Text(
                    labels[i],
                    style: TextStyle(
                      color: i < current ? t.textPrimary : t.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _BannerKind { info, success, warning, danger }

/// Status message with icon and tinted surface; color is never the only cue.
class _Banner extends StatelessWidget {
  const _Banner({required this.kind, required this.icon, required this.child});

  final _BannerKind kind;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (Color bg, Color fg, Color border) = switch (kind) {
      _BannerKind.info => (
        t.accentSecondaryBg,
        t.accentSecondaryFg,
        t.accentSecondary,
      ),
      _BannerKind.success => (
        t.statusSuccessBg,
        t.statusSuccessFg,
        t.statusSuccess,
      ),
      _BannerKind.warning => (
        t.statusWarningBg,
        t.statusWarningFg,
        t.statusWarning,
      ),
      _BannerKind.danger => (
        t.statusDangerBg,
        t.statusDangerFg,
        t.statusDanger,
      ),
    };
    return Container(
      margin: EdgeInsets.only(bottom: t.space300),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          SizedBox(width: t.space300),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(color: fg, fontSize: 13),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
