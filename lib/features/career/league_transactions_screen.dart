import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import '../../theme/hardwood_command_theme.dart';
import 'career_controller.dart';
import 'career_ui_labels.dart';
import 'league_transaction_model.dart';
import 'widgets/hardwood_components.dart';

/// Read-only league-wide transaction history screen with season, franchise, and
/// origin filters. Never mutates career state or runs valuation.
class LeagueTransactionsScreen extends StatefulWidget {
  const LeagueTransactionsScreen({super.key, required this.controller});

  final GmCareerController controller;

  @override
  State<LeagueTransactionsScreen> createState() =>
      _LeagueTransactionsScreenState();
}

class _LeagueTransactionsScreenState extends State<LeagueTransactionsScreen> {
  LeagueTransactionFilter _filter = const LeagueTransactionFilter();
  GmCareer? _cachedCareer;
  LeagueTransactionHistoryView? _cachedView;

  LeagueTransactionHistoryView _viewFor(GmCareer career) {
    if (!identical(_cachedCareer, career) || _cachedView == null) {
      _cachedCareer = career;
      _cachedView = LeagueTransactionHistoryView.fromCareer(career);
    }
    return _cachedView!;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(
        backgroundColor: t.bgSurface,
        foregroundColor: t.textPrimary,
        title: const Text('League Transactions'),
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final career = widget.controller.career;
          if (career == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final view = _viewFor(career);
          final filtered = view.filter(_filter);
          final window = widget.controller.tradeWindowStatus;
          final marketStatus = widget.controller.marketProcessingStatus;

          return ListView(
            key: const ValueKey('league-transactions-list'),
            padding: EdgeInsets.all(t.space300),
            children: [
              _buildDeadlineBanner(t, career, window, marketStatus),
              SizedBox(height: t.space300),
              _buildFilterCard(t, view),
              SizedBox(height: t.space300),
              if (view.entries.isEmpty)
                _buildEmptyCard(
                  t,
                  key: const ValueKey('league-transactions-empty'),
                  title: 'No completed trades yet.',
                  subtitle:
                      'Completed human and autonomous league trades will appear '
                      'here in reverse chronological order.',
                )
              else if (filtered.isEmpty)
                _buildEmptyCard(
                  t,
                  key: const ValueKey('league-transactions-filtered-empty'),
                  title: 'No transactions match the selected filters.',
                  subtitle:
                      'Try clearing one or more filters to view other league '
                      'trades.',
                  showClearButton: true,
                )
              else
                for (final entry in filtered) ...[
                  _TransactionRowCard(
                    entry: entry,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => LeagueTransactionDetailScreen(
                          entry: entry,
                          userFranchiseId: career.userFranchiseId,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: t.space200),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildDeadlineBanner(
    HardwoodCommandTokens t,
    GmCareer career,
    TradeWindowStatus? window,
    String? marketStatus,
  ) {
    final isOpen = window?.isOpen ?? false;
    final rounds = career.regularSeasonState?.completedRounds;
    final deadlineCopy = career.phase == CareerPhase.regularSeason
        ? 'Regular-season trade deadline closes after Round 55 '
              '(Completed: ${rounds ?? 0}/82).'
        : 'Phase: ${CareerUiLabels.phaseName(career.phase)} • Season ${career.currentYear}';

    return Container(
      key: const ValueKey('transactions-deadline-banner'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: isOpen ? t.accentPrimaryTint : t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(
          color: isOpen
              ? t.accentPrimary.withValues(alpha: 0.45)
              : t.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isOpen ? 'TRADING OPEN' : 'TRADING CLOSED',
                  style: TextStyle(
                    color: isOpen ? t.accentPrimary : t.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Text(
                'Season ${career.currentYear}',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          SizedBox(height: t.space100),
          Text(
            deadlineCopy,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (marketStatus != null) ...[
            SizedBox(height: t.space100),
            Text(
              marketStatus,
              key: const ValueKey('transactions-market-status'),
              style: TextStyle(
                color: t.accentPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterCard(
    HardwoodCommandTokens t,
    LeagueTransactionHistoryView view,
  ) {
    return Container(
      key: const ValueKey('transactions-filter-card'),
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FILTERS',
            style: TextStyle(
              color: t.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          SizedBox(height: t.space200),
          Wrap(
            spacing: t.space200,
            runSpacing: t.space200,
            children: [
              DropdownButton<int?>(
                key: const ValueKey('transactions-season-filter'),
                value: _filter.seasonYear,
                dropdownColor: t.bgSurface,
                hint: const Text('All Seasons'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('All Seasons'),
                  ),
                  for (final year in view.availableSeasons)
                    DropdownMenuItem<int?>(
                      value: year,
                      child: Text('Season $year'),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _filter = _filter.copyWith(seasonYear: () => value);
                }),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: DropdownButton<TeamId?>(
                  key: const ValueKey('transactions-franchise-filter'),
                  isExpanded: true,
                  value: _filter.teamId,
                  dropdownColor: t.bgSurface,
                  hint: const Text(
                    'All Franchises',
                    overflow: TextOverflow.ellipsis,
                  ),
                  items: [
                    const DropdownMenuItem<TeamId?>(
                      value: null,
                      child: Text(
                        'All Franchises',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem<TeamId?>(
                      value: view.userFranchiseId,
                      child: const Text(
                        'My Franchise',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final team in view.teams)
                      if (team.id != view.userFranchiseId)
                        DropdownMenuItem<TeamId?>(
                          value: team.id,
                          child: Text(
                            team.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: (value) => setState(() {
                    _filter = _filter.copyWith(teamId: () => value);
                  }),
                ),
              ),
            ],
          ),
          SizedBox(height: t.space200),
          Wrap(
            spacing: t.space100,
            runSpacing: t.space100,
            children: [
              for (final origin in LeagueTransactionOriginFilter.values)
                ChoiceChip(
                  key: ValueKey('transactions-origin-${origin.name}'),
                  label: Text(origin.label),
                  selected: _filter.origin == origin,
                  onSelected: (_) => setState(() {
                    _filter = _filter.copyWith(origin: origin);
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard(
    HardwoodCommandTokens t, {
    required Key key,
    required String title,
    required String subtitle,
    bool showClearButton = false,
  }) {
    return Container(
      key: key,
      padding: EdgeInsets.all(t.space400),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: t.space100),
          Text(
            subtitle,
            style: TextStyle(color: t.textSecondary, fontSize: 13.5),
          ),
          if (showClearButton) ...[
            SizedBox(height: t.space300),
            HardwoodSecondaryButton(
              key: const ValueKey('transactions-clear-filters'),
              label: 'Clear Filters',
              onPressed: () => setState(() {
                _filter = const LeagueTransactionFilter();
              }),
            ),
          ],
        ],
      ),
    );
  }
}

class _TransactionRowCard extends StatelessWidget {
  const _TransactionRowCard({required this.entry, required this.onTap});

  final LeagueTransactionEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      key: ValueKey('transaction-row-${entry.id}'),
      borderRadius: BorderRadius.circular(t.radiusMd),
      onTap: onTap,
      child: Container(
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
                FranchiseCrestBadge(
                  abbreviation: entry.firstTeamAbbr,
                  size: 28,
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: t.space100),
                  child: Icon(
                    Icons.swap_horiz,
                    color: t.accentPrimary,
                    size: 18,
                  ),
                ),
                FranchiseCrestBadge(
                  abbreviation: entry.secondTeamAbbr,
                  size: 28,
                ),
                SizedBox(width: t.space200),
                Expanded(
                  child: Text(
                    '${entry.firstTeamName} ↔ ${entry.secondTeamName}',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: t.textSecondary),
              ],
            ),
            SizedBox(height: t.space100),
            Wrap(
              spacing: t.space100,
              runSpacing: t.space100,
              children: [
                Text(
                  entry.timingLabel,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space100,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: t.accentPrimaryTint,
                    borderRadius: BorderRadius.circular(t.radiusSm),
                  ),
                  child: Text(
                    entry.originLabel,
                    style: TextStyle(
                      color: t.accentPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: t.space100),
            Text(
              'To ${entry.firstTeamAbbr}: ${entry.incomingToFirst.map((a) => a.title).join(', ')}',
              style: TextStyle(color: t.textPrimary, fontSize: 13),
            ),
            SizedBox(height: 2),
            Text(
              'To ${entry.secondTeamAbbr}: ${entry.incomingToSecond.map((a) => a.title).join(', ')}',
              style: TextStyle(color: t.textPrimary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-sided historical detail view for a single [LeagueTransactionEntry].
class LeagueTransactionDetailScreen extends StatelessWidget {
  const LeagueTransactionDetailScreen({
    super.key,
    required this.entry,
    required this.userFranchiseId,
  });

  final LeagueTransactionEntry entry;
  final TeamId userFranchiseId;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bgCanvas,
      appBar: AppBar(
        backgroundColor: t.bgSurface,
        foregroundColor: t.textPrimary,
        title: Text('${entry.firstTeamAbbr} ↔ ${entry.secondTeamAbbr} Trade'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 720;
          final firstPanel = _SideAssetsPanel(
            key: const ValueKey('trade-detail-first-incoming'),
            receivingTeamName: entry.firstTeamName,
            sendingTeamName: entry.secondTeamName,
            assets: entry.incomingToFirst,
          );
          final secondPanel = _SideAssetsPanel(
            key: const ValueKey('trade-detail-second-incoming'),
            receivingTeamName: entry.secondTeamName,
            sendingTeamName: entry.firstTeamName,
            assets: entry.incomingToSecond,
          );

          return ListView(
            key: const ValueKey('trade-detail-view'),
            padding: EdgeInsets.all(t.space300),
            children: [
              Container(
                padding: EdgeInsets.all(t.space300),
                decoration: BoxDecoration(
                  color: t.bgSurface,
                  borderRadius: BorderRadius.circular(t.radiusMd),
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TRANSACTION DETAILS',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    SizedBox(height: t.space100),
                    Text(
                      entry.timingLabel,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: t.space100),
                    Text(
                      'Origin: ${entry.originLabel} • '
                      'Initiator: ${entry.initiatingTeamName ?? 'Unavailable'}',
                      style: TextStyle(color: t.textSecondary, fontSize: 13.5),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Receipt ID: ${entry.id}',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              SizedBox(height: t.space300),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: firstPanel),
                    SizedBox(width: t.space200),
                    Expanded(child: secondPanel),
                  ],
                )
              else ...[
                firstPanel,
                SizedBox(height: t.space200),
                secondPanel,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SideAssetsPanel extends StatelessWidget {
  const _SideAssetsPanel({
    super.key,
    required this.receivingTeamName,
    required this.sendingTeamName,
    required this.assets,
  });

  final String receivingTeamName;
  final String sendingTeamName;
  final List<LeagueTransactionAssetView> assets;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: EdgeInsets.all(t.space300),
      decoration: BoxDecoration(
        color: t.bgSurface,
        borderRadius: BorderRadius.circular(t.radiusMd),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$receivingTeamName Receives',
            style: TextStyle(
              color: t.accentPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Sent by $sendingTeamName',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
          SizedBox(height: t.space200),
          for (final asset in assets) ...[
            Text(
              asset.title,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              asset.subtitle,
              style: TextStyle(color: t.textSecondary, fontSize: 13),
            ),
            if (asset.historicalDetail != null)
              Text(
                asset.historicalDetail!,
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
            SizedBox(height: t.space100),
          ],
        ],
      ),
    );
  }
}
