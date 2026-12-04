import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_trade_screen.dart';
import 'career_ui_labels.dart';
import 'widgets/hardwood_components.dart';

enum _PickRowStatus { own, acquired, tradedAway, consumed }

class _DraftAssetRowData {
  const _DraftAssetRowData({
    required this.draftYear,
    required this.round,
    required this.originalOwner,
    required this.currentOwner,
    required this.status,
    required this.isMaterialized,
    this.overallPick,
    this.selectingTeam,
    this.qualityBand,
    this.eligibilityText,
    this.eligibilityIcon,
    this.eligibilityTone = _Tone.neutral,
  });

  final int draftYear;
  final int round;
  final TeamId originalOwner;
  final TeamId currentOwner;
  final _PickRowStatus status;
  final bool isMaterialized;
  final int? overallPick;
  final TeamId? selectingTeam;
  final TradePickQualityBand? qualityBand;
  final String? eligibilityText;
  final IconData? eligibilityIcon;
  final _Tone eligibilityTone;

  String get widgetKey =>
      'draft-assets-pick-$draftYear-r$round-${originalOwner.value}';
}

enum _Tone { neutral, accent, success, warning, danger }

/// TEAM > Draft Assets subview presenting the rolling four-draft inventory,
/// original vs current ownership, materialized slots, projected future quality,
/// and authoritative simplified Stepien Rule compliance.
class CareerDraftAssetsView extends StatefulWidget {
  const CareerDraftAssetsView({super.key, required this.controller});

  final GmCareerController controller;

  @override
  State<CareerDraftAssetsView> createState() => _CareerDraftAssetsViewState();
}

class _CareerDraftAssetsViewState extends State<CareerDraftAssetsView> {
  GmCareer? _cachedCareer;
  TradeDraftCapitalProjection? _cachedProjection;
  TradeStepienStatus? _cachedStepien;

  void _ensureDerivedData(GmCareer career) {
    if (identical(_cachedCareer, career) &&
        _cachedProjection != null &&
        _cachedStepien != null) {
      return;
    }
    _cachedCareer = career;
    _cachedProjection = TradeOfferService.projectDraftCapital(career);
    _cachedStepien = TradeOfferService.stepienStatus(
      career,
      career.userFranchiseId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final career = widget.controller.career;
    if (career == null) {
      return const Center(child: CircularProgressIndicator());
    }
    _ensureDerivedData(career);
    final t = context.tokens;
    final team = career.userTeam;
    final projection = _cachedProjection!;
    final stepien = _cachedStepien!;
    final window = widget.controller.tradeWindowStatus!;
    final tradedKeys = CareerUiLabels.currentSeasonTradedAssetKeys(career);
    final horizon = stepien.horizonYears;
    final consumedPicks = <int, TeamId>{
      for (final s in career.draftExecutionState.selections)
        s.overallPick: s.selectingTeamId,
    };

    var availableR1 = 0;
    var availableR2 = 0;
    var tradedAway = 0;

    final rowsByYear =
        <int, ({List<_DraftAssetRowData> r1, List<_DraftAssetRowData> r2})>{};
    for (final year in horizon) {
      final r1Rows = <_DraftAssetRowData>[];
      final r2Rows = <_DraftAssetRowData>[];
      if (!career.draftExecutionState.isCompleted &&
          year == career.currentYear) {
        final relevant = career.draftOrder.picks.where(
          (p) =>
              p.currentOwnerTeamId == team.id ||
              p.originalOwnerTeamId == team.id,
        );
        for (final pick in relevant) {
          final isConsumed = consumedPicks.containsKey(pick.overallPick);
          final isHeld = pick.currentOwnerTeamId == team.id;
          final pickKey = 'pick:${career.currentYear}:${pick.overallPick}';
          final logicalKey =
              'logicalPick:${career.currentYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
          final alreadyTraded =
              tradedKeys.contains(pickKey) || tradedKeys.contains(logicalKey);

          late final _PickRowStatus rowStatus;
          if (isConsumed) {
            rowStatus = _PickRowStatus.consumed;
          } else if (!isHeld) {
            rowStatus = _PickRowStatus.tradedAway;
            tradedAway++;
          } else {
            rowStatus = pick.originalOwnerTeamId == team.id
                ? _PickRowStatus.own
                : _PickRowStatus.acquired;
            if (pick.round == 1) {
              availableR1++;
            } else {
              availableR2++;
            }
          }

          final (
            String eligText,
            IconData eligIcon,
            _Tone eligTone,
          ) = switch (rowStatus) {
            _PickRowStatus.consumed => (
              'Selection completed',
              Icons.check_circle_outline,
              _Tone.neutral,
            ),
            _PickRowStatus.tradedAway => (
              'Not held — owned by ${CareerUiLabels.teamAbbreviation(career, pick.currentOwnerTeamId)}',
              Icons.arrow_outward,
              _Tone.warning,
            ),
            _PickRowStatus.own || _PickRowStatus.acquired =>
              alreadyTraded
                  ? ('Already traded this season', Icons.block, _Tone.warning)
                  : (!window.isOpen || widget.controller.draftRecoveryRequired)
                  ? ('Trade window closed', Icons.lock_clock, _Tone.neutral)
                  : ('Eligible to trade', Icons.swap_horiz, _Tone.success),
          };

          final row = _DraftAssetRowData(
            draftYear: year,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            currentOwner: pick.currentOwnerTeamId,
            status: rowStatus,
            isMaterialized: true,
            overallPick: pick.overallPick,
            selectingTeam: consumedPicks[pick.overallPick],
            eligibilityText: eligText,
            eligibilityIcon: eligIcon,
            eligibilityTone: eligTone,
          );
          if (pick.round == 1) {
            r1Rows.add(row);
          } else {
            r2Rows.add(row);
          }
        }
      } else {
        final relevant = career.futureDraftPicks
            .forDraftYear(year)
            .where(
              (p) =>
                  p.currentOwnerTeamId == team.id ||
                  p.originalOwnerTeamId == team.id,
            );
        for (final pick in relevant) {
          final isHeld = pick.currentOwnerTeamId == team.id;
          final canonicalKey =
              'futurePick:${pick.draftYear}:r${pick.round}:${pick.originalOwnerTeamId.value}';
          final alreadyTraded =
              tradedKeys.contains(canonicalKey) ||
              tradedKeys.contains(pick.logicalId);

          final rowStatus = !isHeld
              ? _PickRowStatus.tradedAway
              : (pick.originalOwnerTeamId == team.id
                    ? _PickRowStatus.own
                    : _PickRowStatus.acquired);
          if (!isHeld) {
            tradedAway++;
          } else if (pick.round == 1) {
            availableR1++;
          } else {
            availableR2++;
          }

          final (String eligText, IconData eligIcon, _Tone eligTone) = !isHeld
              ? (
                  'Not held — owned by ${CareerUiLabels.teamAbbreviation(career, pick.currentOwnerTeamId)}',
                  Icons.arrow_outward,
                  _Tone.warning,
                )
              : alreadyTraded
              ? ('Already traded this season', Icons.block, _Tone.warning)
              : (!window.isOpen || widget.controller.draftRecoveryRequired)
              ? ('Trade window closed', Icons.lock_clock, _Tone.neutral)
              : ('Eligible to trade', Icons.swap_horiz, _Tone.success);

          final row = _DraftAssetRowData(
            draftYear: year,
            round: pick.round,
            originalOwner: pick.originalOwnerTeamId,
            currentOwner: pick.currentOwnerTeamId,
            status: rowStatus,
            isMaterialized: false,
            qualityBand: projection.qualityBandFor(
              round: pick.round,
              originalOwner: pick.originalOwnerTeamId,
            ),
            eligibilityText: eligText,
            eligibilityIcon: eligIcon,
            eligibilityTone: eligTone,
          );
          if (pick.round == 1) {
            r1Rows.add(row);
          } else {
            r2Rows.add(row);
          }
        }
      }
      rowsByYear[year] = (r1: r1Rows, r2: r2Rows);
    }

    return Column(
      key: const ValueKey('career-draft-assets-view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryCard(
          context,
          t,
          career: career,
          window: window,
          availableR1: availableR1,
          availableR2: availableR2,
          tradedAway: tradedAway,
          horizon: horizon,
          rankSource: projection.rankSource,
        ),
        SizedBox(height: t.space300),
        _buildStepienCard(t, stepien, horizon),
        SizedBox(height: t.space300),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 860;
            if (!twoCol) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < horizon.length; i++) ...[
                    if (i > 0) SizedBox(height: t.space300),
                    _buildYearCard(
                      t,
                      career,
                      horizon[i],
                      rowsByYear[horizon[i]]!,
                    ),
                  ],
                ],
              );
            }
            final pairs = <List<int>>[
              for (var i = 0; i < horizon.length; i += 2)
                horizon.sublist(
                  i,
                  (i + 2) > horizon.length ? horizon.length : (i + 2),
                ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var p = 0; p < pairs.length; p++) ...[
                  if (p > 0) SizedBox(height: t.space300),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var j = 0; j < pairs[p].length; j++) ...[
                        if (j > 0) SizedBox(width: t.space300),
                        Expanded(
                          child: _buildYearCard(
                            t,
                            career,
                            pairs[p][j],
                            rowsByYear[pairs[p][j]]!,
                          ),
                        ),
                      ],
                      if (pairs[p].length == 1) const Spacer(),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    HardwoodCommandTokens t, {
    required GmCareer career,
    required TradeWindowStatus window,
    required int availableR1,
    required int availableR2,
    required int tradedAway,
    required List<int> horizon,
    required TradeProjectionRankSource rankSource,
  }) {
    final completed = career.draftExecutionState.isCompleted;
    return Container(
      key: const ValueKey('draft-assets-summary'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: t.space200,
            runSpacing: t.space100,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${career.userTeam.name.toUpperCase()} DRAFT CAPITAL',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              _statusPill(
                t,
                icon: window.isOpen && !widget.controller.draftRecoveryRequired
                    ? Icons.event_available
                    : Icons.lock_clock,
                label: window.isOpen && !widget.controller.draftRecoveryRequired
                    ? 'Trade window open'
                    : 'Trade window closed (read-only)',
                tone: window.isOpen && !widget.controller.draftRecoveryRequired
                    ? _Tone.success
                    : _Tone.neutral,
              ),
            ],
          ),
          SizedBox(height: t.space200),
          Wrap(
            spacing: t.space400,
            runSpacing: t.space200,
            children: [
              _summaryMetric(
                t,
                key: const ValueKey('draft-assets-summary-r1'),
                label: 'Available 1st-Round Picks',
                value: '$availableR1',
                color: t.accentPrimary,
              ),
              _summaryMetric(
                t,
                key: const ValueKey('draft-assets-summary-r2'),
                label: 'Available 2nd-Round Picks',
                value: '$availableR2',
                color: t.textPrimary,
              ),
              _summaryMetric(
                t,
                key: const ValueKey('draft-assets-summary-traded'),
                label: 'Original Picks Traded Away',
                value: '$tradedAway',
                color: tradedAway > 0 ? t.statusWarningFg : t.textSecondary,
              ),
              _summaryMetric(
                t,
                key: const ValueKey('draft-assets-summary-horizon'),
                label: 'Upcoming Horizon',
                value: 'Years ${horizon.first}–${horizon.last}',
                color: t.accentSecondaryFg,
              ),
            ],
          ),
          SizedBox(height: t.space200),
          Text(
            completed
                ? 'Year ${career.currentYear} draft is completed; consumed Year ${career.currentYear} picks and draft rights are excluded from upcoming selections. ${CareerUiLabels.projectionRankSource(rankSource)}.'
                : 'Year ${career.currentYear} displays materialized slots; Years ${horizon[1]}–${horizon.last} show future projections (${CareerUiLabels.projectionRankSource(rankSource).toLowerCase()}).',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
          SizedBox(height: t.space300),
          HardwoodSecondaryButton(
            key: const ValueKey('draft-assets-open-trade-center'),
            label: 'Open Trade Center',
            icon: Icons.swap_horiz,
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) =>
                    CareerTradeScreen(controller: widget.controller),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepienCard(
    HardwoodCommandTokens t,
    TradeStepienStatus stepien,
    List<int> horizon,
  ) {
    final compliant = stepien.isCompliant;
    return Container(
      key: const ValueKey('draft-assets-stepien-card'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: compliant ? t.borderSubtle : t.statusWarning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: t.space200,
            runSpacing: t.space100,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _statusPill(
                t,
                icon: compliant ? Icons.verified_user : Icons.gavel,
                label: compliant
                    ? 'Stepien Rule: Current Inventory Compliant'
                    : 'Stepien Rule: Consecutive 1st-Round Gap',
                tone: compliant ? _Tone.success : _Tone.warning,
              ),
            ],
          ),
          SizedBox(height: t.space200),
          Wrap(
            spacing: t.space200,
            runSpacing: t.space100,
            children: [
              for (final year in horizon)
                _statusPill(
                  t,
                  icon: (stepien.round1CountsByYear[year] ?? 0) > 0
                      ? Icons.looks_one_outlined
                      : Icons.remove_circle_outline,
                  label:
                      'Y$year R1 held: ${stepien.round1CountsByYear[year] ?? 0}',
                  tone: (stepien.round1CountsByYear[year] ?? 0) > 0
                      ? _Tone.accent
                      : _Tone.neutral,
                ),
            ],
          ),
          SizedBox(height: t.space200),
          Text(
            'A franchise cannot complete a trade that leaves it without first-round picks in two consecutive upcoming drafts (Years ${horizon.first}–${horizon.last}). Acquired first-round picks count toward compliance, so bringing in a replacement 1st-round pick in a multi-asset deal can keep an outgoing trade legal.',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildYearCard(
    HardwoodCommandTokens t,
    GmCareer career,
    int year,
    ({List<_DraftAssetRowData> r1, List<_DraftAssetRowData> r2}) rounds,
  ) {
    final isCurrentPreOrInDraft =
        !career.draftExecutionState.isCompleted && year == career.currentYear;
    return Container(
      key: ValueKey('draft-assets-year-$year'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusLg),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: t.space200,
            runSpacing: t.space100,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'DRAFT YEAR $year',
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                ),
              ),
              _statusPill(
                t,
                icon: isCurrentPreOrInDraft
                    ? Icons.format_list_numbered
                    : Icons.schedule,
                label: isCurrentPreOrInDraft
                    ? 'Materialized draft order'
                    : 'Future draft inventory',
                tone: isCurrentPreOrInDraft ? _Tone.accent : _Tone.neutral,
              ),
            ],
          ),
          SizedBox(height: t.space200),
          _buildRoundGroup(t, career, year: year, round: 1, rows: rounds.r1),
          SizedBox(height: t.space200),
          _buildRoundGroup(t, career, year: year, round: 2, rows: rounds.r2),
        ],
      ),
    );
  }

  Widget _buildRoundGroup(
    HardwoodCommandTokens t,
    GmCareer career, {
    required int year,
    required int round,
    required List<_DraftAssetRowData> rows,
  }) {
    final heldCount = rows
        .where(
          (r) =>
              r.status == _PickRowStatus.own ||
              r.status == _PickRowStatus.acquired,
        )
        .length;
    return Column(
      key: ValueKey('draft-assets-y$year-r$round'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${round == 1 ? '1ST ROUND' : '2ND ROUND'} ($heldCount held)',
          style: TextStyle(
            color: t.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: t.space100),
        if (heldCount == 0)
          Container(
            key: ValueKey('draft-assets-y$year-r$round-empty'),
            width: double.infinity,
            margin: EdgeInsets.only(bottom: rows.isEmpty ? 0 : t.space100),
            padding: EdgeInsets.all(t.space200),
            decoration: BoxDecoration(
              color: t.bgElevated,
              borderRadius: BorderRadius.circular(t.radiusMd),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: t.textMuted),
                SizedBox(width: t.space200),
                Expanded(
                  child: Text(
                    'No Round $round picks owned in Year $year.',
                    style: TextStyle(color: t.textSecondary, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0 || heldCount == 0) SizedBox(height: t.space100),
          _buildAssetRow(t, career, rows[i]),
        ],
      ],
    );
  }

  Widget _buildAssetRow(
    HardwoodCommandTokens t,
    GmCareer career,
    _DraftAssetRowData row,
  ) {
    final origAbbr = CareerUiLabels.teamAbbreviation(career, row.originalOwner);
    final origName = CareerUiLabels.teamName(career, row.originalOwner);
    final currAbbr = CareerUiLabels.teamAbbreviation(career, row.currentOwner);
    final currName = CareerUiLabels.teamName(career, row.currentOwner);

    final (
      String statusLabel,
      IconData statusIcon,
      _Tone statusTone,
    ) = switch (row.status) {
      _PickRowStatus.own => ('Own pick', Icons.verified_outlined, _Tone.accent),
      _PickRowStatus.acquired => (
        'Acquired pick (from $origAbbr)',
        Icons.call_received,
        _Tone.success,
      ),
      _PickRowStatus.tradedAway => (
        'Traded away (to $currAbbr)',
        Icons.call_made,
        _Tone.warning,
      ),
      _PickRowStatus.consumed => (
        row.selectingTeam == null
            ? 'Selection completed'
            : 'Selection completed (${CareerUiLabels.teamAbbreviation(career, row.selectingTeam!)})',
        Icons.check_circle_outline,
        _Tone.neutral,
      ),
    };

    final borderColor = switch (row.status) {
      _PickRowStatus.acquired => t.statusSuccess.withValues(alpha: 0.65),
      _PickRowStatus.tradedAway => t.statusWarning.withValues(alpha: 0.55),
      _PickRowStatus.consumed => t.borderSubtle,
      _PickRowStatus.own => t.borderSubtle,
    };

    return Container(
      key: ValueKey(row.widgetKey),
      width: double.infinity,
      padding: EdgeInsets.all(t.space200),
      decoration: BoxDecoration(
        color: t.bgElevated,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: t.space200,
            runSpacing: t.space100,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                row.isMaterialized
                    ? 'Year ${row.draftYear} • Round ${row.round} • Pick #${row.overallPick}'
                    : 'Year ${row.draftYear} • Round ${row.round}',
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              _statusPill(
                t,
                icon: statusIcon,
                label: statusLabel,
                tone: statusTone,
              ),
            ],
          ),
          SizedBox(height: t.space100),
          Text(
            'Original franchise: $origName ($origAbbr) • Current owner: $currName ($currAbbr)',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
          if (row.qualityBand case final band?) ...[
            const SizedBox(height: 3),
            Text(
              '${CareerUiLabels.pickQualityBand(band)} (via $origAbbr)',
              style: TextStyle(
                color: t.accentSecondaryFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (row.eligibilityText != null && row.eligibilityIcon != null) ...[
            SizedBox(height: t.space100),
            _statusPill(
              t,
              icon: row.eligibilityIcon!,
              label: row.eligibilityText!,
              tone: row.eligibilityTone,
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryMetric(
    HardwoodCommandTokens t, {
    required Key key,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: t.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _statusPill(
    HardwoodCommandTokens t, {
    required IconData icon,
    required String label,
    required _Tone tone,
  }) {
    final (Color bg, Color fg, Color border) = switch (tone) {
      _Tone.neutral => (t.bgSurface, t.textSecondary, t.borderSubtle),
      _Tone.accent => (
        t.accentSecondaryBg,
        t.accentSecondaryFg,
        t.accentSecondary,
      ),
      _Tone.success => (t.statusSuccessBg, t.statusSuccessFg, t.statusSuccess),
      _Tone.warning => (t.statusWarningBg, t.statusWarningFg, t.statusWarning),
      _Tone.danger => (t.statusDangerBg, t.statusDangerFg, t.statusDanger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(t.radiusPill),
        border: Border.all(color: border.withValues(alpha: 0.75)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
