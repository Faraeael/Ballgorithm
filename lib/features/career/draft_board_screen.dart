import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_trade_screen.dart';
import 'draft_clock_controller.dart';
import 'rookie_signing_screen.dart';
import 'widgets/hardwood_artwork.dart';
import 'widgets/hardwood_components.dart';
import 'widgets/hardwood_editorial_components.dart';

/// Reusable attribute list supporting nullable values for future progressive
/// scouting (T03). Null values render as `?` with an empty rating bar.
class DraftProspectAttributesList extends StatelessWidget {
  const DraftProspectAttributesList({super.key, required this.attributes});

  final List<(String label, int? value)> attributes;

  static List<(String, int?)> fromPublicView(
    PublicProspectScoutingView prospect,
  ) {
    final a = prospect.attributes;
    return [
      ('Inside Scoring', a.insideScoring),
      ('Mid-Range', a.midrange),
      ('Three-Point', a.threePoint),
      ('Free Throw', a.freeThrow),
      ('Ball Handling', a.ballHandling),
      ('Passing', a.passing),
      ('Perimeter Defense', a.perimeterDefense),
      ('Interior Defense', a.interiorDefense),
      ('Rebounding', a.rebounding),
      ('Athleticism', a.athleticism),
      ('Stamina', a.stamina),
      ('Basketball IQ', a.basketballIQ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Column(
      children: [
        for (final (label, val) in attributes)
          Padding(
            padding: EdgeInsets.symmetric(vertical: t.space100),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: type.bodyText.copyWith(color: t.textPrimary),
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: LinearProgressIndicator(
                    value: val == null ? 0.0 : val / 100.0,
                    minHeight: 6,
                    backgroundColor: t.bgElevated,
                    color: val == null
                        ? Colors.transparent
                        : val >= 75
                        ? t.accentPrimary
                        : t.accentSecondary,
                  ),
                ),
                SizedBox(width: t.space200),
                SizedBox(
                  width: 32,
                  child: Text(
                    val == null ? '?' : '$val',
                    textAlign: TextAlign.right,
                    style: type.tableData.copyWith(
                      color: val == null ? t.textMuted : t.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Simplified two-screen Draft Night main board (UX-06B).
class GmDraftBoardScreen extends StatefulWidget {
  const GmDraftBoardScreen({
    super.key,
    required this.controller,
    this.clockController,
  });

  final GmCareerController controller;
  final DraftClockController? clockController;

  @override
  State<GmDraftBoardScreen> createState() => _GmDraftBoardScreenState();
}

class _GmDraftBoardScreenState extends State<GmDraftBoardScreen>
    with WidgetsBindingObserver {
  late DraftClockController _clock;
  late bool _ownsClock;
  final ScrollController _scrollController = ScrollController();
  bool _busy = false;
  bool _tradeRouteActive = false;
  int? _lastAutoScrolledPick;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsClock = widget.clockController == null;
    _clock = widget.clockController ?? DraftClockController();
    widget.controller.addListener(_onCareerChanged);
    _syncClock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onCareerChanged);
    _scrollController.dispose();
    if (_ownsClock) {
      _clock.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _clock.pauseForInterruption('Paused while app was in background');
    }
  }

  void _onCareerChanged() {
    if (!mounted) return;
    _syncClock();
    _maybeAutoScrollToActivePick();
  }

  @override
  void didUpdateWidget(covariant GmDraftBoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = !identical(
      oldWidget.controller,
      widget.controller,
    );
    if (controllerChanged) {
      oldWidget.controller.removeListener(_onCareerChanged);
      widget.controller.addListener(_onCareerChanged);
      _lastAutoScrolledPick = null;
    }

    if (!identical(oldWidget.clockController, widget.clockController)) {
      if (_ownsClock) _clock.dispose();
      _ownsClock = widget.clockController == null;
      _clock = widget.clockController ?? DraftClockController();
    }

    _syncClock();
    if (controllerChanged) _maybeAutoScrollToActivePick();
  }

  void _syncClock() {
    final career = widget.controller.career;
    if (career == null) return;
    final draft = career.draftExecutionState;
    final currentPick = draft.isInProgress
        ? draft.currentPick(career.draftOrder)
        : null;
    _clock.syncActivePick(
      careerId: career.id,
      draftYear: career.currentYear,
      overallPick: currentPick?.overallPick,
      round: currentPick?.round,
      ownerTeamId: currentPick?.currentOwnerTeamId.value,
      draftCompleted: draft.isCompleted || draft.isNotStarted,
    );
    if (_tradeRouteActive) {
      _clock.pauseForInterruption('Paused during draft-day trade negotiation');
    }
  }

  void _maybeAutoScrollToActivePick() {
    final career = widget.controller.career;
    if (career == null || !career.draftExecutionState.isInProgress) return;
    final currentPick = career.draftExecutionState.currentPick(
      career.draftOrder,
    );
    if (currentPick == null) return;
    if (_lastAutoScrolledPick == currentPick.overallPick) return;
    _lastAutoScrolledPick = currentPick.overallPick;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final index = career.draftOrder.picks.indexWhere(
        (p) => p.overallPick == currentPick.overallPick,
      );
      if (index < 0) return;
      // Approximate row offset (58px/row + round headers); clamp to valid range.
      final target = ((index - 2).clamp(0, 60) * 58.0).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = '$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openSelectPlayer(GmCareer career) async {
    _clock.pauseForInterruption('Paused while browsing prospects');
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DraftSelectPlayerScreen(controller: widget.controller),
      ),
    );
    if (mounted) {
      _syncClock();
    }
  }

  Future<void> _openDraftTrade(
    GmCareer career, {
    required TeamId assetOwner,
    required String assetKey,
    required String assetLabel,
  }) async {
    final partners = career.league.teams
        .where((team) => team.id != career.userFranchiseId)
        .toList();
    final partner = assetOwner == career.userFranchiseId
        ? (partners.isEmpty ? null : partners.first)
        : career.league.teams
              .where((team) => team.id == assetOwner)
              .firstOrNull;
    if (partner == null || _tradeRouteActive) return;
    final tradeAsset = assetOwner == career.userFranchiseId
        ? 'Trade this $assetLabel'
        : 'Trade for $assetLabel';
    final selected = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.all(sheetContext.tokens.space300),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Draft trade • ${partner.name}',
                style: sheetContext.typeScale.bodyText.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: sheetContext.tokens.space200),
              const Text(
                'Choose a starting point. Adjust partner and package next.',
              ),
              SizedBox(height: sheetContext.tokens.space200),
              HardwoodSecondaryButton(
                key: const ValueKey('draft-trade-entry-asset'),
                label: tradeAsset,
                icon: Icons.swap_horiz,
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
              SizedBox(height: sheetContext.tokens.space100),
              HardwoodSecondaryButton(
                key: const ValueKey('draft-trade-entry-negotiate'),
                label: 'Negotiate Other Franchise Assets',
                icon: Icons.handshake_outlined,
                onPressed: () => Navigator.pop(sheetContext, false),
              ),
              SizedBox(height: sheetContext.tokens.space100),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    _tradeRouteActive = true;
    _clock.pauseForInterruption('Paused during draft-day trade negotiation');
    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => CareerTradeScreen(
            controller: widget.controller,
            initialCounterpartyId: partner.id,
            initialAssetKey: selected ? assetKey : null,
            allowDraftDayTrades: true,
            returnToDraftOnSuccess: true,
          ),
        ),
      );
    } finally {
      _tradeRouteActive = false;
      if (mounted) {
        _syncClock();
        setState(() {});
      }
    }
  }

  Future<void> _openRookieSignings() async {
    _clock.pauseForInterruption('Paused while viewing rookie signings');
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GmRookieSigningScreen(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;

    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, _clock]),
      builder: (context, _) {
        final career = widget.controller.career;
        if (career == null) {
          return Scaffold(
            backgroundColor: t.bgCanvas,
            appBar: AppBar(title: const Text('Draft Night')),
            body: const Center(child: Text('No active career loaded.')),
          );
        }

        final draft = career.draftExecutionState;
        final order = career.draftOrder;
        final currentPick = draft.isInProgress
            ? draft.currentPick(order)
            : null;
        final isHumanTurn =
            currentPick != null &&
            currentPick.currentOwnerTeamId == career.userFranchiseId;
        final hasFutureHumanPick =
            currentPick != null &&
            order.picks.any(
              (p) =>
                  p.overallPick > currentPick.overallPick &&
                  p.currentOwnerTeamId == career.userFranchiseId,
            );
        final teamsById = {for (final tm in career.league.teams) tm.id: tm};
        final selectionsByPick = {
          for (final sel in draft.selections) sel.overallPick: sel,
        };
        final controlsBlocked =
            _busy ||
            widget.controller.isLoading ||
            widget.controller.draftRecoveryRequired;

        final activeTeam = currentPick == null
            ? null
            : teamsById[currentPick.currentOwnerTeamId];
        final activeIdentity = activeTeam == null
            ? null
            : HardwoodFranchiseCatalog.forTeamId(
                activeTeam.id.value,
                fallbackName: activeTeam.name,
                fallbackAbbreviation: activeTeam.abbreviation,
              );

        Widget headerSection() => Container(
          key: const ValueKey('draft-night-header'),
          padding: EdgeInsets.all(t.space300),
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: Border(
              bottom: BorderSide(
                color: isHumanTurn ? t.borderActive : t.borderSubtle,
                width: isHumanTurn ? 2 : 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      draft.isCompleted
                          ? 'DRAFT NIGHT • COMPLETE (${draft.selections.length}/${order.picks.length})'
                          : currentPick == null
                          ? 'DRAFT NIGHT • READY TO BEGIN'
                          : 'DRAFT NIGHT • ROUND ${currentPick.round} • PICK #${currentPick.overallPick}',
                      maxLines: 2,
                      softWrap: true,
                      style: type.secondaryLabel.copyWith(
                        color: draft.isCompleted
                            ? t.statusSuccessFg
                            : isHumanTurn
                            ? t.accentPrimary
                            : t.accentSecondary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (draft.isInProgress) ...[
                    SizedBox(width: t.space200),
                    AppPressable(
                      key: const ValueKey('draft-clock-enable-toggle'),
                      onPressed: () => _clock.setEnabled(!_clock.enabled),
                      semanticLabel: _clock.enabled
                          ? 'Disable draft clock'
                          : 'Enable draft clock',
                      minWidth: 48,
                      minHeight: 36,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _clock.isExpired
                              ? t.statusDangerBg
                              : _clock.isRunning
                              ? t.accentPrimaryTint
                              : t.bgElevated,
                          borderRadius: BorderRadius.circular(t.radiusSm),
                          border: Border.all(
                            color: _clock.isExpired
                                ? t.statusDanger
                                : _clock.isRunning
                                ? t.borderActive
                                : t.borderSubtle,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              !_clock.enabled
                                  ? Icons.timer_off_outlined
                                  : _clock.isExpired
                                  ? Icons.warning_amber_rounded
                                  : _clock.isPaused
                                  ? Icons.pause
                                  : Icons.timer_outlined,
                              size: 14,
                              color: _clock.isExpired
                                  ? t.statusDangerFg
                                  : _clock.isRunning
                                  ? t.accentPrimary
                                  : t.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              !_clock.enabled
                                  ? 'Clock Off'
                                  : _clock.isExpired
                                  ? '00:00'
                                  : _clock.formattedRemaining,
                              key: const ValueKey('draft-clock-readout'),
                              style: type.tableData.copyWith(
                                color: _clock.isExpired
                                    ? t.statusDangerFg
                                    : _clock.isRunning
                                    ? t.accentPrimary
                                    : t.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (activeTeam != null && activeIdentity != null) ...[
                SizedBox(height: t.space200),
                Row(
                  children: [
                    HardwoodFranchiseLogo(identity: activeIdentity, size: 34),
                    SizedBox(width: t.space200),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeTeam.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyText.copyWith(
                              color: t.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            isHumanTurn
                                ? 'Your franchise is on the clock'
                                : 'On the clock',
                            style: type.secondaryLabel.copyWith(
                              color: isHumanTurn
                                  ? t.accentPrimary
                                  : t.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              if (_clock.isExpired && draft.isInProgress) ...[
                SizedBox(height: t.space200),
                Container(
                  key: const ValueKey('draft-clock-expired-banner'),
                  padding: EdgeInsets.all(t.space200),
                  decoration: BoxDecoration(
                    color: t.statusDangerBg,
                    borderRadius: BorderRadius.circular(t.radiusSm),
                    border: Border.all(color: t.statusDanger),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Draft clock expired — paused without auto-drafting.',
                        style: type.secondaryLabel.copyWith(
                          color: t.statusDangerFg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: t.space100),
                      Wrap(
                        spacing: t.space200,
                        runSpacing: t.space100,
                        children: [
                          OutlinedButton(
                            key: const ValueKey('draft-clock-replenish-btn'),
                            onPressed: _clock.replenishAndResume,
                            child: Text(
                              'Reset ${DraftClockController.durationForRound(currentPick?.round ?? 1)}s & Resume',
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('draft-clock-continue-off-btn'),
                            onPressed: _clock.continueWithoutClock,
                            child: const Text('Continue Untimed'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ] else if (_clock.isPaused &&
                  _clock.pauseReason != null &&
                  draft.isInProgress) ...[
                SizedBox(height: t.space100),
                Text(
                  _clock.pauseReason!,
                  key: const ValueKey('draft-clock-pause-reason'),
                  style: type.secondaryLabel.copyWith(color: t.textMuted),
                ),
              ],
              if (_actionError != null) ...[
                SizedBox(height: t.space200),
                Text(
                  _actionError!,
                  style: type.secondaryLabel.copyWith(color: t.statusDangerFg),
                ),
              ],
              if (widget.controller.draftRecoveryRequired) ...[
                SizedBox(height: t.space200),
                OutlinedButton(
                  key: const ValueKey('draft-reload-recovery-btn'),
                  onPressed: () =>
                      _runAction(() => widget.controller.loadCareer()),
                  child: const Text('Reload Saved Draft State'),
                ),
              ],
            ],
          ),
        );

        Widget roundSeparator(int round) => Container(
          key: ValueKey('draft-round-separator-$round'),
          padding: EdgeInsets.symmetric(
            horizontal: t.space300,
            vertical: t.space100,
          ),
          color: t.bgElevated,
          child: Text(
            round == 1 ? 'ROUND 1 • PICKS 1–30' : 'ROUND 2 • PICKS 31–60',
            style: type.secondaryLabel.copyWith(
              color: t.textSecondary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        );

        Widget pickRow(DraftPick pick) {
          final sel = selectionsByPick[pick.overallPick];
          final owner = teamsById[pick.currentOwnerTeamId];
          final ownerIdentity = owner == null
              ? null
              : HardwoodFranchiseCatalog.forTeamId(
                  owner.id.value,
                  fallbackName: owner.name,
                  fallbackAbbreviation: owner.abbreviation,
                );
          final isActive = currentPick?.overallPick == pick.overallPick;
          final isCompleted = sel != null;
          final isHumanOwned =
              pick.currentOwnerTeamId == career.userFranchiseId;
          final selectedProspect = isCompleted
              ? career.draftClass.byId(sel.prospectId)
              : null;
          final tradeWindowOpen =
              widget.controller
                  .tradeWindowStatusFor(allowDraftDay: true)
                  ?.isOpen ==
              true;
          final rights = isCompleted
              ? career.draftExecutionState.draftRights[sel.prospectId.value]
              : null;
          final canTradePick =
              !isCompleted && draft.isInProgress && tradeWindowOpen;
          final canTradeRights =
              isCompleted &&
              !draft.isNotStarted &&
              rights != null &&
              !career.rookieSigningLedger.isSigned(rights.prospectId) &&
              tradeWindowOpen;

          return Container(
            key: ValueKey('draft-pick-row-${pick.overallPick}'),
            constraints: const BoxConstraints(minHeight: 56),
            padding: EdgeInsets.symmetric(
              horizontal: t.space300,
              vertical: t.space200,
            ),
            decoration: BoxDecoration(
              color: isActive ? t.accentPrimaryTint : t.bgCanvas,
              border: Border(
                left: BorderSide(
                  color: isActive ? t.accentPrimary : Colors.transparent,
                  width: 3,
                ),
                bottom: BorderSide(
                  color: isActive ? t.borderActive : t.hairlineDivider,
                  width: t.borderHairline,
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: Text(
                    '#${pick.overallPick}',
                    style: type.tableData.copyWith(
                      color: isActive
                          ? t.accentPrimary
                          : isCompleted
                          ? t.textSecondary
                          : t.textMuted,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (ownerIdentity != null)
                  HardwoodFranchiseLogo(identity: ownerIdentity, size: 28),
                SizedBox(width: t.space200),
                if (isCompleted && selectedProspect != null) ...[
                  HardwoodPlayerHeadshot(identity: ownerIdentity, size: 32),
                  SizedBox(width: t.space200),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          selectedProspect.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodyText.copyWith(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${owner?.name ?? ""} • ${selectedProspect.position.shortName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.secondaryLabel.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          owner?.name ?? pick.currentOwnerTeamId.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodyText.copyWith(
                            color: t.textPrimary,
                            fontWeight: isActive
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        if (isActive)
                          Text(
                            isHumanOwned
                                ? 'Your pick • On the clock'
                                : 'On the clock',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.secondaryLabel.copyWith(
                              color: t.accentPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (canTradePick || canTradeRights) ...[
                  SizedBox(width: t.space100),
                  TextButton(
                    key: ValueKey('draft-trade-${pick.overallPick}'),
                    onPressed: _busy || widget.controller.draftRecoveryRequired
                        ? null
                        : () => _openDraftTrade(
                            career,
                            assetOwner: canTradeRights
                                ? rights.owningTeamId
                                : pick.currentOwnerTeamId,
                            assetKey: canTradeRights
                                ? 'rights:${rights.seasonYear}:${rights.prospectId.value}'
                                : 'pick:${career.currentYear}:${pick.overallPick}',
                            assetLabel: canTradeRights
                                ? 'Player Rights'
                                : 'Pick #${pick.overallPick}',
                          ),
                    child: const Text('Trade'),
                  ),
                ],
              ],
            ),
          );
        }

        // Flatten picks with Round 1 and Round 2 headers
        final listItems = <Object>[];
        int? lastRound;
        for (final pick in order.picks) {
          if (pick.round != lastRound) {
            listItems.add(pick.round);
            lastRound = pick.round;
          }
          listItems.add(pick);
        }

        Widget controlsSection() => Container(
          padding: EdgeInsets.all(t.space300),
          decoration: BoxDecoration(
            color: t.bgSurface,
            border: Border(
              top: BorderSide(color: t.borderSubtle, width: t.borderHairline),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (draft.isNotStarted)
                HardwoodPrimaryCta(
                  key: const ValueKey('draft-begin-cta'),
                  label: 'Start Draft Night',
                  isBusy: _busy,
                  onPressed: controlsBlocked
                      ? null
                      : () => _runAction(widget.controller.beginDraftNight),
                )
              else if (draft.isCompleted)
                HardwoodPrimaryCta(
                  key: const ValueKey('draft-continue-rookie-signings-cta'),
                  label: 'Continue to Rookie Signings',
                  onPressed: _openRookieSignings,
                )
              else if (isHumanTurn)
                HardwoodPrimaryCta(
                  key: const ValueKey('draft-select-player-cta'),
                  label: 'Select Player',
                  isBusy: _busy,
                  onPressed: controlsBlocked
                      ? null
                      : () => _openSelectPlayer(career),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: AppPressable(
                        key: const ValueKey('draft-sim-next-btn'),
                        onPressed: controlsBlocked
                            ? null
                            : () => _runAction(
                                widget.controller.simulateNextAiDraftPick,
                              ),
                        enabled: !controlsBlocked,
                        semanticLabel: 'Simulate Next Pick',
                        minHeight: 48,
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: t.bgElevated,
                            borderRadius: BorderRadius.circular(
                              t.radiusControl,
                            ),
                            border: Border.all(color: t.borderSubtle),
                          ),
                          child: Text(
                            'Sim Next Pick',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyText.copyWith(
                              color: controlsBlocked
                                  ? t.textMuted
                                  : t.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: t.space200),
                    Expanded(
                      child: AppPressable(
                        key: const ValueKey('draft-sim-to-my-pick-btn'),
                        onPressed: controlsBlocked
                            ? null
                            : () => _runAction(widget.controller.advanceDraft),
                        enabled: !controlsBlocked,
                        semanticLabel: hasFutureHumanPick
                            ? 'Simulate to My Pick'
                            : 'Simulate Remaining Draft',
                        minHeight: 48,
                        borderRadius: BorderRadius.circular(t.radiusControl),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: controlsBlocked
                                ? t.bgElevated
                                : t.accentPrimary,
                            borderRadius: BorderRadius.circular(
                              t.radiusControl,
                            ),
                          ),
                          child: Text(
                            hasFutureHumanPick
                                ? 'Sim to My Pick'
                                : 'Sim Remaining Draft',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyText.copyWith(
                              color: controlsBlocked ? t.textMuted : t.bgCanvas,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              if (draft.isInProgress &&
                  _clock.enabled &&
                  !_clock.isExpired) ...[
                SizedBox(height: t.space200),
                AppPressable(
                  key: const ValueKey('draft-clock-pause-resume-btn'),
                  onPressed: _clock.isRunning
                      ? () => _clock.pause(reason: 'Clock paused by GM')
                      : _clock.resume,
                  semanticLabel: _clock.isRunning
                      ? 'Pause Clock'
                      : 'Resume Clock',
                  minHeight: 40,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  child: Container(
                    width: double.infinity,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: t.bgElevated,
                      borderRadius: BorderRadius.circular(t.radiusControl),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Text(
                      _clock.isRunning ? 'Pause Clock' : 'Resume Clock',
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

        final listView = ListView.builder(
          key: const ValueKey('draft-order-list'),
          controller: _scrollController,
          itemCount: listItems.length,
          itemBuilder: (_, index) {
            final item = listItems[index];
            if (item is int) return roundSeparator(item);
            return pickRow(item as DraftPick);
          },
        );

        return Scaffold(
          backgroundColor: t.bgCanvas,
          appBar: AppBar(title: const Text('Draft Night')),
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 900) {
                  return Row(
                    children: [
                      Expanded(flex: 3, child: listView),
                      Container(width: 1, color: t.borderSubtle),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            headerSection(),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.all(t.space400),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'DRAFT PROGRESS',
                                      style: type.secondaryLabel.copyWith(
                                        color: t.textSecondary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: t.space200),
                                    Text(
                                      '${draft.selections.length} of ${order.picks.length} selections committed.',
                                      style: type.bodyText.copyWith(
                                        color: t.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            controlsSection(),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    headerSection(),
                    Expanded(child: listView),
                    controlsSection(),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

enum _ProspectSort { projectedRank, overall, age, name }

/// Separate Select Player screen opened when the human franchise is on the clock.
class DraftSelectPlayerScreen extends StatefulWidget {
  const DraftSelectPlayerScreen({super.key, required this.controller});

  final GmCareerController controller;

  @override
  State<DraftSelectPlayerScreen> createState() =>
      _DraftSelectPlayerScreenState();
}

class _DraftSelectPlayerScreenState extends State<DraftSelectPlayerScreen> {
  final ScrollController _scrollController = ScrollController();
  Position? _positionFilter;
  _ProspectSort _sort = _ProspectSort.projectedRank;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openProspectProfile(
    GmCareer career,
    PublicProspectScoutingView prospect,
  ) async {
    final drafted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => DraftProspectDetailScreen(
          controller: widget.controller,
          prospect: prospect,
        ),
      ),
    );
    if (drafted == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final career = widget.controller.career;
        if (career == null) {
          return Scaffold(
            backgroundColor: t.bgCanvas,
            appBar: AppBar(title: const Text('Select Player')),
            body: const Center(child: Text('No active career loaded.')),
          );
        }

        final available = career.draftExecutionState
            .availableProspects(career.draftClass)
            .map((p) => p.toPublicView())
            .where(
              (p) => _positionFilter == null || p.position == _positionFilter,
            )
            .toList();

        available.sort(
          (a, b) => switch (_sort) {
            _ProspectSort.projectedRank => a.projectedRank.compareTo(
              b.projectedRank,
            ),
            _ProspectSort.overall => b.overallRating.compareTo(a.overallRating),
            _ProspectSort.age => a.age.compareTo(b.age),
            _ProspectSort.name => a.fullName.compareTo(b.fullName),
          },
        );

        final sortLabel = switch (_sort) {
          _ProspectSort.projectedRank => 'Projected Rank',
          _ProspectSort.overall => 'OVR',
          _ProspectSort.age => 'Age',
          _ProspectSort.name => 'Name',
        };

        return Scaffold(
          backgroundColor: t.bgCanvas,
          appBar: AppBar(title: const Text('Select Player')),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space300,
                    vertical: t.space200,
                  ),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border(bottom: BorderSide(color: t.borderSubtle)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip(
                              context,
                              key: const ValueKey('prospect-filter-ALL'),
                              label: 'ALL',
                              selected: _positionFilter == null,
                              onTap: () =>
                                  setState(() => _positionFilter = null),
                            ),
                            for (final pos in Position.values)
                              _filterChip(
                                context,
                                key: ValueKey(
                                  'prospect-filter-${pos.shortName}',
                                ),
                                label: pos.shortName,
                                selected: _positionFilter == pos,
                                onTap: () =>
                                    setState(() => _positionFilter = pos),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: t.space200),
                      Row(
                        children: [
                          Expanded(
                            child: AppPressable(
                              key: const ValueKey('prospect-sort-cycle-btn'),
                              onPressed: () {
                                setState(() {
                                  final next =
                                      (_sort.index + 1) %
                                      _ProspectSort.values.length;
                                  _sort = _ProspectSort.values[next];
                                });
                              },
                              semanticLabel: 'Change prospect sort',
                              minHeight: 32,
                              borderRadius: BorderRadius.circular(t.radiusSm),
                              child: Text(
                                '${available.length} Available • Sort: $sortLabel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            'OVR   POT',
                            style: type.secondaryLabel.copyWith(
                              color: t.accentPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    key: const ValueKey('select-player-list'),
                    controller: _scrollController,
                    itemCount: available.length,
                    itemBuilder: (_, index) {
                      final p = available[index];
                      return AppPressable(
                        key: ValueKey('select-prospect-row-${p.id.value}'),
                        onPressed: () => _openProspectProfile(career, p),
                        semanticLabel: 'View ${p.fullName} profile',
                        minHeight: 48,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 58),
                          padding: EdgeInsets.symmetric(
                            horizontal: t.space300,
                            vertical: t.space200,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: t.hairlineDivider),
                            ),
                          ),
                          child: Row(
                            children: [
                              const HardwoodPlayerHeadshot(size: 36),
                              SizedBox(width: t.space200),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      p.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.bodyText.copyWith(
                                        color: t.textPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${p.position.shortName} • Age ${p.age} • Proj. #${p.projectedRank}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.secondaryLabel.copyWith(
                                        color: t.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 36,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: HardwoodRatingValue(
                                    value: p.overallRating,
                                    highlight: true,
                                  ),
                                ),
                              ),
                              SizedBox(width: t.space200),
                              SizedBox(
                                width: 32,
                                child: Text(
                                  p.estimatedPotentialGrade,
                                  textAlign: TextAlign.right,
                                  style: type.tableData.copyWith(
                                    color: t.accentSecondary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _filterChip(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final t = context.tokens;
    final type = context.typeScale;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AppPressable(
        key: key,
        onPressed: onTap,
        semanticLabel: 'Filter $label',
        minWidth: 44,
        minHeight: 36,
        borderRadius: BorderRadius.circular(t.radiusControl),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? t.accentPrimaryTint : t.bgElevated,
            borderRadius: BorderRadius.circular(t.radiusControl),
            border: Border.all(
              color: selected ? t.borderActive : t.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: type.secondaryLabel.copyWith(
              color: selected ? t.accentPrimary : t.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Prospect Profile screen opened from Select Player with explicit confirmation.
class DraftProspectDetailScreen extends StatefulWidget {
  const DraftProspectDetailScreen({
    super.key,
    required this.controller,
    required this.prospect,
  });

  final GmCareerController controller;
  final PublicProspectScoutingView prospect;

  @override
  State<DraftProspectDetailScreen> createState() =>
      _DraftProspectDetailScreenState();
}

class _DraftProspectDetailScreenState extends State<DraftProspectDetailScreen> {
  late final GmCareer? _careerAtOpen;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _careerAtOpen = widget.controller.career;
  }

  Future<void> _confirmAndDraft() async {
    final career = widget.controller.career;
    if (career == null || _submitting) return;
    if (!identical(career, _careerAtOpen)) {
      setState(
        () => _error =
            'Draft changed. Close this profile and reopen the current pick.',
      );
      return;
    }
    final currentPick = career.draftExecutionState.currentPick(
      career.draftOrder,
    );
    if (currentPick == null ||
        currentPick.currentOwnerTeamId != career.userFranchiseId) {
      setState(() => _error = 'Your franchise is no longer on the clock.');
      return;
    }
    if (career.draftExecutionState.isProspectSelected(widget.prospect.id)) {
      setState(() => _error = 'This prospect has already been drafted.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Draft Selection'),
        content: Text(
          'Draft ${widget.prospect.fullName} (${widget.prospect.position.shortName}, OVR ${widget.prospect.overallRating}, POT ${widget.prospect.estimatedPotentialGrade}) with Pick #${currentPick.overallPick}?',
        ),
        actions: [
          TextButton(
            key: const ValueKey('draft-confirm-cancel-btn'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('draft-confirm-accept-btn'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm Pick'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!identical(widget.controller.career, _careerAtOpen)) {
      setState(
        () => _error =
            'Draft changed. Close this profile and reopen the current pick.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.selectDraftProspect(
        prospectId: widget.prospect.id,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to save selection: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final p = widget.prospect;

    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(title: const Text('Prospect Profile')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(t.space300),
                children: [
                  Container(
                    padding: EdgeInsets.all(t.space300),
                    decoration: BoxDecoration(
                      color: t.bgSurface,
                      borderRadius: BorderRadius.circular(t.radiusMd),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        const HardwoodPlayerHeadshot(size: 64),
                        SizedBox(width: t.space300),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.fullName,
                                softWrap: true,
                                style: type.bodyText.copyWith(
                                  color: t.textPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${p.position.fullName} • Age ${p.age} • Proj. #${p.projectedRank}',
                                style: type.secondaryLabel.copyWith(
                                  color: t.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: t.space200),
                  Row(
                    children: [
                      Expanded(
                        child: _metricBox(
                          context,
                          label: 'EST. OVR',
                          value: '${p.overallRating}',
                        ),
                      ),
                      SizedBox(width: t.space200),
                      Expanded(
                        child: _metricBox(
                          context,
                          label: 'POT GRADE',
                          value: p.estimatedPotentialGrade,
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    SizedBox(height: t.space200),
                    Text(
                      _error!,
                      key: const ValueKey('draft-prospect-error'),
                      style: type.secondaryLabel.copyWith(
                        color: t.statusDangerFg,
                      ),
                    ),
                  ],
                  SizedBox(height: t.space300),
                  const HardwoodSectionHeading(title: 'Basketball Attributes'),
                  DraftProspectAttributesList(
                    attributes: DraftProspectAttributesList.fromPublicView(p),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(t.space300),
              decoration: BoxDecoration(
                color: t.bgSurface,
                border: Border(top: BorderSide(color: t.borderSubtle)),
              ),
              child: HardwoodPrimaryCta(
                key: const ValueKey('draft-player-cta'),
                label: 'Draft Player',
                isBusy: _submitting,
                onPressed: _submitting ? null : _confirmAndDraft,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricBox(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space300,
        vertical: t.space200,
      ),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: type.secondaryLabel.copyWith(
              color: t.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: type.tableData.copyWith(
              color: t.accentPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
