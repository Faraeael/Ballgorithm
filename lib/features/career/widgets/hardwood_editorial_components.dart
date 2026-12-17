import 'package:flutter/material.dart';

import '../../../theme/hardwood_command_theme.dart';
import 'hardwood_artwork.dart';
import 'hardwood_components.dart';

/// 1. Franchise header: logo, franchise name, season/record/rank, and menu CTA.
class HardwoodFranchiseHeader extends StatelessWidget {
  const HardwoodFranchiseHeader({
    super.key,
    required this.identity,
    required this.subtitle,
    this.onMenuPressed,
    this.menuButtonKey,
  });

  final HardwoodFranchiseIdentity identity;
  final String subtitle;
  final VoidCallback? onMenuPressed;
  final Key? menuButtonKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space400,
        vertical: t.space300,
      ),
      decoration: BoxDecoration(
        color: t.bgCanvas,
        border: Border(
          bottom: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      child: Row(
        children: [
          HardwoodFranchiseLogo(identity: identity, size: 34),
          SizedBox(width: t.space300),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  identity.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.screenTitle.copyWith(color: t.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type.secondaryLabel.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
          if (onMenuPressed != null) ...[
            SizedBox(width: t.space200),
            AppPressable(
              key: menuButtonKey ?? const ValueKey('hardwood-header-menu'),
              onPressed: onMenuPressed,
              semanticLabel: 'Open career menu',
              minWidth: t.touchMin,
              minHeight: t.touchMin,
              borderRadius: BorderRadius.circular(t.radiusSharp),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space300,
                  vertical: t.space200,
                ),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: t.borderSubtle,
                    width: t.borderHairline,
                  ),
                  borderRadius: BorderRadius.circular(t.radiusSharp),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Menu',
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
  }
}

/// 2. Broadcast matchup hero with angled franchise split and 2px gold accent bar.
class HardwoodMatchupHero extends StatelessWidget {
  const HardwoodMatchupHero({
    super.key,
    required this.awayTeam,
    required this.homeTeam,
    required this.awayRecord,
    required this.homeRecord,
    required this.roundLabel,
    required this.matchupTag,
  });

  final HardwoodFranchiseIdentity awayTeam;
  final HardwoodFranchiseIdentity homeTeam;
  final String awayRecord;
  final String homeRecord;
  final String roundLabel;
  final String matchupTag;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: t.accentPrimary, width: c.matchupAccentBar),
        ),
      ),
      child: CustomPaint(
        painter: _MatchupSplitPainter(
          leftColor: awayTeam.matchupSurface,
          rightColor: homeTeam.matchupSurface,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: c.matchupHeroHorizontalPadding,
            vertical: c.matchupHeroVerticalPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      roundLabel,
                      overflow: TextOverflow.ellipsis,
                      style: type.secondaryLabel.copyWith(
                        color: t.accentPrimary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  SizedBox(width: t.space200),
                  Flexible(
                    child: Text(
                      matchupTag,
                      overflow: TextOverflow.ellipsis,
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: t.space300),
              Row(
                children: [
                  Expanded(
                    child: _MatchupSide(
                      identity: awayTeam,
                      record: awayRecord,
                      recordColor: t.accentPrimary,
                      alignRight: false,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: t.space200),
                    child: Text(
                      '@',
                      style: type.screenTitle.copyWith(color: t.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: _MatchupSide(
                      identity: homeTeam,
                      record: homeRecord,
                      recordColor: homeTeam.secondaryColor,
                      alignRight: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchupSide extends StatelessWidget {
  const _MatchupSide({
    required this.identity,
    required this.record,
    required this.recordColor,
    required this.alignRight,
  });

  final HardwoodFranchiseIdentity identity;
  final String record;
  final Color recordColor;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final logo = HardwoodFranchiseLogo(identity: identity, size: 40);
    final info = Expanded(
      child: Column(
        crossAxisAlignment: alignRight
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            identity.shortName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.screenTitle.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            record,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.secondaryLabel.copyWith(
              color: recordColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return Row(
      children: alignRight
          ? [info, SizedBox(width: t.space200), logo]
          : [logo, SizedBox(width: t.space200), info],
    );
  }
}

class _MatchupSplitPainter extends CustomPainter {
  const _MatchupSplitPainter({
    required this.leftColor,
    required this.rightColor,
  });

  final Color leftColor;
  final Color rightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final leftPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.54, 0)
      ..lineTo(w * 0.46, h)
      ..lineTo(0, h)
      ..close();
    final rightPath = Path()
      ..moveTo(w * 0.54, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(w * 0.46, h)
      ..close();

    canvas.drawPath(leftPath, Paint()..color = leftColor);
    canvas.drawPath(rightPath, Paint()..color = rightColor);
  }

  @override
  bool shouldRepaint(covariant _MatchupSplitPainter oldDelegate) =>
      oldDelegate.leftColor != leftColor ||
      oldDelegate.rightColor != rightColor;
}

/// 5. Four-destination Hardwood bottom navigation bar (`Home`, `My Team`, `Market`, `League`).
class HardwoodBottomNavBar extends StatelessWidget {
  const HardwoodBottomNavBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.disabledDestinations = const <HardwoodNavDestination>{},
    this.itemKeys,
  });

  final HardwoodNavDestination selected;
  final ValueChanged<HardwoodNavDestination> onSelected;
  final Set<HardwoodNavDestination> disabledDestinations;
  final List<String>? itemKeys;

  static const List<(HardwoodNavDestination, String, String)> _items =
      <(HardwoodNavDestination, String, String)>[
        (HardwoodNavDestination.home, 'Home', 'hardwood-nav-home'),
        (HardwoodNavDestination.myTeam, 'My Team', 'hardwood-nav-team'),
        (HardwoodNavDestination.market, 'Market', 'hardwood-nav-market'),
        (HardwoodNavDestination.league, 'League', 'hardwood-nav-league'),
      ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return Container(
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.navHeight),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                () {
                  final item = _items[i];
                  final dest = item.$1;
                  final label = item.$2;
                  final keyName = itemKeys != null && i < itemKeys!.length
                      ? itemKeys![i]
                      : item.$3;
                  final isSelected = selected == dest;
                  final isDisabled = disabledDestinations.contains(dest);
                  final fgColor = isDisabled
                      ? t.textDisabled
                      : (isSelected ? t.accentPrimary : t.textSecondary);

                  return Expanded(
                    child: Semantics(
                      selected: isSelected,
                      button: true,
                      enabled: !isDisabled,
                      label: '$label tab',
                      child: AppPressable(
                        key: ValueKey<String>(keyName),
                        enabled: !isDisabled,
                        onPressed: isDisabled ? null : () => onSelected(dest),
                        minHeight: c.navHeight,
                        borderRadius: BorderRadius.circular(t.radiusSharp),
                        child: Container(
                          constraints: BoxConstraints(minHeight: c.navHeight),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: isSelected
                                    ? t.accentPrimary
                                    : Colors.transparent,
                                width: c.navIndicatorThickness,
                              ),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: t.space100,
                            vertical: t.space200,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              HardwoodNavIcon(
                                destination: dest,
                                color: fgColor,
                                size: c.navIconSize,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.secondaryLabel.copyWith(
                                  color: fgColor,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
      ),
    );
  }
}

/// 6. Section heading with optional inline action link.
class HardwoodSectionHeading extends StatelessWidget {
  const HardwoodSectionHeading({
    super.key,
    required this.title,
    this.trailingLabel,
    this.actionLabel,
    this.onActionPressed,
  });

  final String title;
  final String? trailingLabel;
  final String? actionLabel;
  final VoidCallback? onActionPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Padding(
      padding: EdgeInsets.only(top: t.space300, bottom: t.space200),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.sectionHeading.copyWith(color: t.textPrimary),
                  ),
                ),
                if (trailingLabel != null) ...[
                  SizedBox(width: t.space200),
                  Text(
                    trailingLabel!,
                    style: type.secondaryLabel.copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onActionPressed != null)
            AppPressable(
              onPressed: onActionPressed,
              semanticLabel: actionLabel,
              minHeight: 36,
              borderRadius: BorderRadius.circular(t.radiusSharp),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space200,
                  vertical: t.space100,
                ),
                child: Text(
                  actionLabel!,
                  style: type.secondaryLabel.copyWith(
                    color: t.accentSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 7. Hairline-separated information row (no SaaS card box).
class HardwoodInfoRow extends StatelessWidget {
  const HardwoodInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.valueColor,
    this.actionLabel,
    this.onActionPressed,
  });

  final String label;
  final String value;
  final String? subtitle;
  final Color? valueColor;
  final String? actionLabel;
  final VoidCallback? onActionPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.symmetric(vertical: t.space300),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: type.bodyText.copyWith(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: type.secondaryLabel.copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: t.space300),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: type.tableData.copyWith(
                color: valueColor ?? t.textPrimary,
              ),
            ),
          ),
          if (actionLabel != null && onActionPressed != null) ...[
            SizedBox(width: t.space200),
            AppPressable(
              onPressed: onActionPressed,
              semanticLabel: actionLabel,
              minHeight: 36,
              borderRadius: BorderRadius.circular(t.radiusSharp),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.space200,
                  vertical: t.space100,
                ),
                child: Text(
                  actionLabel!,
                  style: type.secondaryLabel.copyWith(
                    color: t.accentPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 8. Statistical number group with tabular numerals and responsive wrapping.
class HardwoodStatItem {
  const HardwoodStatItem({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;
}

class HardwoodStatGroup extends StatelessWidget {
  const HardwoodStatGroup({super.key, required this.items});

  final List<HardwoodStatItem> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.symmetric(vertical: t.space300),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
          bottom: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 340;
          if (isNarrow && items.length > 3) {
            return Wrap(
              spacing: t.space400,
              runSpacing: t.space300,
              children: items
                  .map(
                    (item) => SizedBox(
                      width: (constraints.maxWidth - t.space400) / 2,
                      child: _StatCell(item: item, type: type, tokens: t),
                    ),
                  )
                  .toList(),
            );
          }
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Container(width: 1, height: 30, color: t.hairlineDivider),
                Expanded(
                  child: _StatCell(item: items[i], type: type, tokens: t),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.item,
    required this.type,
    required this.tokens,
  });

  final HardwoodStatItem item;
  final HardwoodTypography type;
  final HardwoodCommandTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type.largeStatistic.copyWith(
            color: item.valueColor ?? tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type.secondaryLabel.copyWith(color: tokens.textSecondary),
        ),
      ],
    );
  }
}

/// 10. Sortable roster table header.
enum HardwoodRosterSortColumn { position, name, salary, overall }

class HardwoodRosterTableHeader extends StatelessWidget {
  const HardwoodRosterTableHeader({
    super.key,
    required this.activeColumn,
    required this.ascending,
    required this.onSort,
  });

  final HardwoodRosterSortColumn activeColumn;
  final bool ascending;
  final ValueChanged<HardwoodRosterSortColumn> onSort;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = context.componentTokens;
    return Container(
      constraints: BoxConstraints(minHeight: c.rosterHeaderHeight),
      decoration: BoxDecoration(
        color: t.bgSurface,
        border: Border(
          top: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
          bottom: BorderSide(color: t.borderSubtle, width: t.borderHairline),
        ),
      ),
      padding: EdgeInsets.symmetric(horizontal: t.space300),
      child: Row(
        children: [
          _HeaderCell(
            label: 'POS',
            width: 40,
            column: HardwoodRosterSortColumn.position,
            active: activeColumn == HardwoodRosterSortColumn.position,
            ascending: ascending,
            onTap: () => onSort(HardwoodRosterSortColumn.position),
          ),
          Expanded(
            flex: 3,
            child: _HeaderCell(
              label: 'PLAYER',
              column: HardwoodRosterSortColumn.name,
              active: activeColumn == HardwoodRosterSortColumn.name,
              ascending: ascending,
              onTap: () => onSort(HardwoodRosterSortColumn.name),
            ),
          ),
          Expanded(
            flex: 2,
            child: _HeaderCell(
              label: 'CONTRACT',
              alignRight: true,
              column: HardwoodRosterSortColumn.salary,
              active: activeColumn == HardwoodRosterSortColumn.salary,
              ascending: ascending,
              onTap: () => onSort(HardwoodRosterSortColumn.salary),
            ),
          ),
          SizedBox(
            width: 52,
            child: _HeaderCell(
              label: 'OVR',
              alignRight: true,
              column: HardwoodRosterSortColumn.overall,
              active: activeColumn == HardwoodRosterSortColumn.overall,
              ascending: ascending,
              onTap: () => onSort(HardwoodRosterSortColumn.overall),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.column,
    required this.active,
    required this.ascending,
    required this.onTap,
    this.width,
    this.alignRight = false,
  });

  final String label;
  final HardwoodRosterSortColumn column;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;
  final double? width;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final child = AppPressable(
      key: ValueKey<String>('roster-sort-${column.name}'),
      onPressed: onTap,
      semanticLabel: 'Sort by $label',
      minWidth: 32,
      minHeight: 36,
      borderRadius: BorderRadius.circular(t.radiusSharp),
      child: Align(
        alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.secondaryLabel.copyWith(
                  color: active ? t.accentPrimary : t.textMuted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            if (active)
              Icon(
                ascending ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 16,
                color: t.accentPrimary,
              ),
          ],
        ),
      ),
    );
    return width != null ? SizedBox(width: width, child: child) : child;
  }
}

/// 9. Compact roster row with position, optional headshot, name, contract duration, OVR, and delta.
class HardwoodRosterRow extends StatelessWidget {
  const HardwoodRosterRow({
    super.key,
    required this.position,
    required this.playerName,
    required this.contractSummary,
    required this.overall,
    this.delta,
    this.identity,
    this.showHeadshot = false,
    this.onTap,
  });

  final String position;
  final String playerName;
  final String contractSummary;
  final int overall;
  final int? delta;
  final HardwoodFranchiseIdentity? identity;
  final bool showHeadshot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return AppPressable(
      onPressed: onTap,
      enabled: onTap != null,
      semanticLabel: '$playerName, $position, overall $overall',
      minHeight: c.rosterRowMinHeight,
      borderRadius: BorderRadius.circular(t.radiusSharp),
      child: Container(
        constraints: BoxConstraints(minHeight: c.rosterRowMinHeight),
        padding: EdgeInsets.symmetric(
          horizontal: t.space300,
          vertical: t.space200,
        ),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: t.hairlineDivider,
              width: t.borderHairline,
            ),
          ),
        ),
        child: Row(
          children: [
            if (showHeadshot) ...[
              HardwoodPlayerHeadshot(identity: identity, size: 32),
              SizedBox(width: t.space200),
            ],
            SizedBox(
              width: 36,
              child: Text(
                position,
                style: type.tableData.copyWith(
                  color: t.accentSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    playerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyText.copyWith(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (delta != null) ...[
                    const SizedBox(height: 2),
                    HardwoodDevDeltaIndicator(delta: delta!),
                  ],
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                contractSummary,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: type.secondaryLabel.copyWith(color: t.textSecondary),
              ),
            ),
            SizedBox(
              width: 52,
              child: Align(
                alignment: Alignment.centerRight,
                child: HardwoodRatingValue(value: overall, highlight: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 11. Overall rating display using supported typography and tier color.
class HardwoodRatingValue extends StatelessWidget {
  const HardwoodRatingValue({
    super.key,
    required this.value,
    this.highlight = true,
  });

  final int value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final Color color = !highlight
        ? t.accentSecondary
        : value >= 75
        ? t.accentPrimary
        : value >= 65
        ? t.accentSecondaryFg
        : t.textPrimary;

    return Text(
      '$value',
      style: type.tableData.copyWith(color: color, fontWeight: FontWeight.w800),
    );
  }
}

/// 12. Development delta indicator using bundled Material icons + tabular sign.
class HardwoodDevDeltaIndicator extends StatelessWidget {
  const HardwoodDevDeltaIndicator({super.key, required this.delta});

  final int delta;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final (
      Color color,
      IconData? icon,
      String text,
      String semantics,
    ) = delta > 0
        ? (
            t.statusSuccessFg,
            Icons.arrow_drop_up,
            '+$delta',
            'Up $delta overall',
          )
        : delta < 0
        ? (
            t.statusDangerFg,
            Icons.arrow_drop_down,
            '$delta',
            'Down ${delta.abs()} overall',
          )
        : (t.textMuted, null, '- 0', 'No change');

    return Semantics(
      label: semantics,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 16, color: color),
          Text(
            text,
            style: type.secondaryLabel.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// 13. Trading-card-inspired player profile header with ghosted jersey watermark.
class HardwoodPlayerHeader extends StatelessWidget {
  const HardwoodPlayerHeader({
    super.key,
    required this.identity,
    required this.playerName,
    required this.positionAndAge,
    required this.contractLine,
    required this.overall,
    required this.jerseyNumber,
    required this.portraitStyle,
  });

  final HardwoodFranchiseIdentity identity;
  final String playerName;
  final String positionAndAge;
  final String contractLine;
  final int overall;
  final int jerseyNumber;
  final HardwoodPortraitStyle portraitStyle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return Container(
      padding: EdgeInsets.all(t.space400),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [identity.matchupSurface, t.bgCanvas],
        ),
        border: Border(
          bottom: BorderSide(color: t.accentPrimary, width: t.borderAccent),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: 4,
            top: -8,
            child: ExcludeSemantics(
              child: Text(
                '$jerseyNumber',
                style: type.gameWordmark.copyWith(
                  fontSize: 74,
                  color: t.textPrimary.withValues(
                    alpha: c.playerWatermarkOpacity,
                  ),
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              HardwoodPlayerPortrait(
                identity: identity,
                jerseyNumber: jerseyNumber,
                style: portraitStyle,
                size: c.playerHeaderAvatarSize,
              ),
              SizedBox(width: t.space300),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      playerName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.playerName.copyWith(color: t.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      positionAndAge,
                      style: type.secondaryLabel.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contractLine,
                      style: type.secondaryLabel.copyWith(
                        color: t.accentPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space200),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$overall',
                    style: type.overallRating.copyWith(color: t.accentPrimary),
                  ),
                  Text(
                    'OVR',
                    style: type.secondaryLabel.copyWith(
                      color: t.textSecondary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 14. Basketball court player marker for starting five / tactical court diagrams.
class HardwoodCourtPlayerMarker extends StatelessWidget {
  const HardwoodCourtPlayerMarker({
    super.key,
    required this.slotLabel,
    required this.surname,
    required this.overall,
    this.onTap,
  });

  final String slotLabel;
  final String surname;
  final int overall;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return AppPressable(
      onPressed: onTap,
      enabled: onTap != null,
      semanticLabel: '$slotLabel starter $surname, overall $overall',
      minWidth: 56,
      minHeight: 54,
      borderRadius: BorderRadius.circular(t.radiusControl),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: t.space200,
          vertical: t.space100,
        ),
        decoration: BoxDecoration(
          color: t.bgSurface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(t.radiusControl),
          border: Border.all(color: t.borderSubtle, width: t.borderHairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              slotLabel,
              style: type.secondaryLabel.copyWith(
                color: t.accentSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              surname,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.secondaryLabel.copyWith(
                color: t.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$overall',
              style: type.largeStatistic.copyWith(
                fontSize: 17,
                color: t.accentPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 15. Financial summary block displaying cap, payroll, and dead salary.
class HardwoodFinancialSummary extends StatelessWidget {
  const HardwoodFinancialSummary({
    super.key,
    required this.salaryCap,
    required this.committedPayroll,
    required this.deadSalary,
    required this.capSpace,
  });

  final int salaryCap;
  final int committedPayroll;
  final int deadSalary;
  final int capSpace;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return Container(
      padding: EdgeInsets.symmetric(vertical: t.space200),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
          bottom: BorderSide(color: t.hairlineDivider, width: t.borderHairline),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FinRow(
            label: 'Committed Payroll',
            amount: committedPayroll,
            suffix: ' / ${formatMoneyAmount(salaryCap)} CU',
            type: type,
            tokens: t,
          ),
          SizedBox(height: c.financialValueGap),
          _FinRow(
            label: 'Dead Salary (Released)',
            amount: deadSalary,
            valueColor: deadSalary > 0 ? t.statusWarningFg : t.textSecondary,
            type: type,
            tokens: t,
          ),
          SizedBox(height: c.financialValueGap),
          _FinRow(
            label: 'Available Cap Space',
            amount: capSpace,
            signed: true,
            valueColor: capSpace >= 0 ? t.statusSuccessFg : t.statusDangerFg,
            type: type,
            tokens: t,
          ),
        ],
      ),
    );
  }
}

class _FinRow extends StatelessWidget {
  const _FinRow({
    required this.label,
    required this.amount,
    required this.type,
    required this.tokens,
    this.suffix = ' CU',
    this.signed = false,
    this.valueColor,
  });

  final String label;
  final int amount;
  final HardwoodTypography type;
  final HardwoodCommandTokens tokens;
  final String suffix;
  final bool signed;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: type.bodyText.copyWith(color: tokens.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${formatMoneyAmount(amount, signed: signed)}$suffix',
          style: type.tableData.copyWith(
            color: valueColor ?? tokens.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// 16. Sharp-edged Hardwood confirmation dialog.
class HardwoodConfirmationDialog extends StatelessWidget {
  const HardwoodConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel = 'Cancel',
    this.onCancel,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final String cancelLabel;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    final c = context.componentTokens;

    return Dialog(
      backgroundColor: t.bgElevated,
      insetPadding: EdgeInsets.all(t.space400),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radiusControl),
        side: BorderSide(color: t.borderSubtle, width: t.borderHairline),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: c.dialogMaxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: c.dialogAccentBorder, color: t.accentPrimary),
            Padding(
              padding: EdgeInsets.all(t.space400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: type.screenTitle.copyWith(color: t.textPrimary),
                  ),
                  SizedBox(height: t.space200),
                  Text(
                    message,
                    style: type.bodyText.copyWith(color: t.textSecondary),
                  ),
                  SizedBox(height: t.space400),
                  Row(
                    children: [
                      Expanded(
                        child: HardwoodSecondaryButton(
                          key: const ValueKey('hardwood-dialog-cancel'),
                          label: cancelLabel,
                          onPressed:
                              onCancel ??
                              () => Navigator.of(context).pop(false),
                        ),
                      ),
                      SizedBox(width: t.space200),
                      Expanded(
                        child: HardwoodPrimaryCta(
                          key: const ValueKey('hardwood-dialog-confirm'),
                          label: confirmLabel,
                          onPressed: onConfirm,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 17. Actionable roster warning banner with crisp hairline framing and direct CTA.
class HardwoodActionableWarning extends StatelessWidget {
  const HardwoodActionableWarning({
    super.key,
    required this.title,
    required this.detail,
    required this.actionLabel,
    required this.onActionPressed,
  });

  final String title;
  final String detail;
  final String actionLabel;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final type = context.typeScale;
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.statusWarningBg,
        borderRadius: BorderRadius.circular(t.radiusControl),
        border: Border.all(color: t.statusWarning, width: t.borderHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: t.statusWarningFg,
              ),
              SizedBox(width: t.space200),
              Expanded(
                child: Text(
                  title,
                  style: type.sectionHeading.copyWith(color: t.statusWarningFg),
                ),
              ),
            ],
          ),
          SizedBox(height: t.space100),
          Text(
            detail,
            style: type.bodyText.copyWith(color: t.textPrimary, fontSize: 13),
          ),
          SizedBox(height: t.space300),
          HardwoodSecondaryButton(
            key: const ValueKey('hardwood-warning-action'),
            label: actionLabel,
            onPressed: onActionPressed,
          ),
        ],
      ),
    );
  }
}
