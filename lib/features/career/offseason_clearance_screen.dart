import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';

import 'career_controller.dart';
import 'widgets/hardwood_components.dart';

const _gate = OffseasonReadinessGate();
const _market = FreeAgentMarketValueService();
const _hardship = HardshipSettlementService();

class GmOffseasonClearanceScreen extends StatelessWidget {
  const GmOffseasonClearanceScreen({super.key, required this.controller});

  final GmCareerController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final career = controller.career;
      if (career == null) {
        return const Scaffold(body: Center(child: Text('No active career')));
      }
      final readiness = _gate.evaluate(
        career,
        recoveryRequired: controller.draftRecoveryRequired,
      );
      final clearance = career.offseasonClearance;
      final hardship = career.hardshipSettlement;
      final humanHardship = _hardship.assessTeam(
        career,
        career.userFranchiseId,
      );
      final canStartHardship =
          clearance.status == OffseasonClearanceStatus.complete &&
          hardship.status == HardshipSettlementStatus.notStarted &&
          readiness.belowMinimumCount > 0;
      final theme = Theme.of(context);
      final statusHeadline = switch (readiness.status) {
        OffseasonReadinessStatus.offseasonInProgress =>
          'Offseason Steps Remaining',
        OffseasonReadinessStatus.clearanceRequired =>
          'Roster Completion Needed',
        OffseasonReadinessStatus.financialExceptionRequired =>
          'Financial & Roster Review',
        OffseasonReadinessStatus.readyForConfirmation => 'Ready for Tip-Off',
        OffseasonReadinessStatus.cleared => 'Season Ready',
      };
      return Scaffold(
        key: const ValueKey('offseason-clearance'),
        appBar: AppBar(title: const Text('Team Needs & Season Readiness')),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(statusHeadline, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'League Ready: ${readiness.readyCount}/30'
                      '${readiness.humanShortage > 0 ? ' • Your team needs ${readiness.humanShortage} more player(s)' : ''}',
                    ),
                    for (final reason in readiness.reasons)
                      Text('• $reason', style: theme.textTheme.bodySmall),
                    if (readiness.status ==
                        OffseasonReadinessStatus.offseasonInProgress) ...[
                      const SizedBox(height: 8),
                      FilledButton(
                        key: const ValueKey('clearance-return-home'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Return to Home'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (controller.draftRecoveryRequired) ...[
              const SizedBox(height: 8),
              const Text('Reload saved career before continuing.'),
              FilledButton(
                key: const ValueKey('reload-after-save-failure'),
                onPressed: controller.isLoading
                    ? null
                    : () => _run(context, () => controller.loadCareer()),
                child: const Text('Reload Saved Career'),
              ),
            ],
            const SizedBox(height: 8),
            if ((readiness.status ==
                        OffseasonReadinessStatus.clearanceRequired ||
                    readiness.status ==
                        OffseasonReadinessStatus.financialExceptionRequired) &&
                clearance.status == OffseasonClearanceStatus.notStarted)
              FilledButton(
                key: const ValueKey('start-clearance'),
                onPressed: () =>
                    _run(context, () => controller.startOffseasonClearance()),
                child: const Text('Start Clearance Pass'),
              ),
            if (clearance.isCollecting) ...[
              Text('Human clearance offers', style: theme.textTheme.titleSmall),
              Text(
                'Only standard 1-year minimum offers are offered here. '
                'The human GM must confirm each offer.',
              ),
              for (final offer in clearance.humanOffers)
                ListTile(
                  dense: true,
                  title: _moneyText(context, [
                    '${_playerName(career, offer.playerId)} • ',
                    offer.firstYearSalary,
                  ]),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: const ValueKey('prepare-clearance'),
                onPressed: () =>
                    _run(context, () => controller.prepareOffseasonClearance()),
                child: const Text('Lock Clearance Offers'),
              ),
              const SizedBox(height: 8),
              Text('Available players', style: theme.textTheme.titleSmall),
              for (final entry in career.freeAgentPool.entries.take(20))
                ListTile(
                  dense: true,
                  title: _moneyText(context, [
                    '${entry.player.fullName} • '
                        '${entry.player.position.shortName} • OVR '
                        '${entry.player.attributes.overallRating} • est ',
                    _market
                        .estimate(entry.toPublicView())
                        .estimatedAnnualSalary,
                  ]),
                  trailing: TextButton(
                    key: ValueKey('clearance-offer-${entry.id.value}'),
                    onPressed: () => _confirmOffer(context, career, entry),
                    child: const Text('Offer 400'),
                  ),
                ),
            ],
            if (clearance.isResolvable)
              FilledButton(
                key: const ValueKey('resolve-clearance'),
                onPressed: () =>
                    _run(context, () => controller.resolveOffseasonClearance()),
                child: const Text('Resolve Clearance'),
              ),
            if (clearance.outcomes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Clearance outcomes', style: theme.textTheme.titleSmall),
              for (final outcome in clearance.outcomes)
                Text(
                  '${_playerName(career, outcome.playerId)}: '
                  '${outcome.winningTeamId == null ? 'no signing' : 'signed'}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
            if (hardship.isResolvable)
              FilledButton(
                key: const ValueKey('resolve-hardship'),
                onPressed: () =>
                    _run(context, () => controller.resolveHardshipSettlement()),
                child: const Text('Resolve Hardship Settlement'),
              ),
            if (hardship.status == HardshipSettlementStatus.complete &&
                hardship.offers.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Hardship outcomes', style: theme.textTheme.titleSmall),
              for (final outcome in hardship.outcomes)
                Text(
                  '${_playerName(career, outcome.playerId)}: '
                  '${outcome.winningTeamId == null ? 'no signing' : 'signed'}',
                  style: theme.textTheme.bodySmall,
                ),
            ],
            if (canStartHardship) ...[
              const SizedBox(height: 12),
              Text(
                'One-time roster hardship',
                style: theme.textTheme.titleSmall,
              ),
              Text(
                'Only mandatory vacancies qualify. Existing cap room and '
                'ordinary minimum relief must be insufficient.',
              ),
              if (humanHardship.eligible) ...[
                _moneyText(context, [
                  '${humanHardship.missingPlayers} missing standard player(s) • '
                      'payroll ',
                  humanHardship.currentPayroll,
                  ' • ordinary exception ',
                  humanHardship.ordinaryRelief,
                ]),
                _moneyText(context, [
                  'Additional authority ',
                  humanHardship.additionalAuthority,
                  ' • combined overage ',
                  humanHardship.combinedOverage,
                  ' • cash after offers ',
                  humanHardship.projectedCashAfterOffers,
                ]),
                for (final offer in humanHardship.proposedOffers)
                  _hardshipOfferTile(context, career, offer),
                FilledButton(
                  key: const ValueKey('confirm-human-hardship'),
                  onPressed: controller.isLoading
                      ? null
                      : () => _confirmHardship(context, career, humanHardship),
                  child: const Text('Review and Confirm Human Participation'),
                ),
              ] else ...[
                Text(
                  humanHardship.blockers.isEmpty
                      ? 'Human franchise has no hardship offer.'
                      : humanHardship.blockers.join('; '),
                ),
              ],
              FilledButton(
                key: const ValueKey('prepare-ai-hardship'),
                onPressed: controller.isLoading
                    ? null
                    : () => _run(
                        context,
                        () => controller.prepareHardshipSettlement(
                          humanParticipationConfirmed: false,
                        ),
                      ),
                child: const Text('Prepare AI Hardship Decisions'),
              ),
            ],
            if (hardship.status == HardshipSettlementStatus.complete &&
                readiness.status !=
                    OffseasonReadinessStatus.readyForConfirmation &&
                readiness.status != OffseasonReadinessStatus.cleared) ...[
              const SizedBox(height: 12),
              const Text(
                'Emergency roster completion is limited to mandatory openings. '
                'Each offer is a one-year standard contract with restricted relief.',
              ),
              FilledButton(
                key: const ValueKey('review-emergency-roster'),
                onPressed:
                    controller.isLoading || controller.draftRecoveryRequired
                    ? null
                    : () => _reviewEmergency(context, career),
                child: const Text('Review Emergency Completion'),
              ),
            ],
            if (readiness.status ==
                OffseasonReadinessStatus.readyForConfirmation) ...[
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('mark-cleared'),
                onPressed: () =>
                    _run(context, () => controller.markOffseasonCleared()),
                child: const Text('Confirm Offseason Cleared'),
              ),
            ],
            if (readiness.status ==
                OffseasonReadinessStatus.financialExceptionRequired) ...[
              const SizedBox(height: 8),
              const Text(
                'Some franchises remain blocked by approved cap, cash, '
                'player-acceptance, or roster rules.',
              ),
            ],
          ],
        ),
      );
    },
  );
  Future<void> _confirmHardship(
    BuildContext context,
    GmCareer career,
    HardshipTeamAssessment assessment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm hardship participation'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _moneyText(context, [
                '${assessment.missingPlayers} mandatory roster spot(s). '
                    'Current payroll ',
                assessment.currentPayroll,
                '.',
              ]),
              _moneyText(context, [
                'Existing exception ',
                assessment.ordinaryRelief,
                '; additional authority ',
                assessment.additionalAuthority,
                '; combined overage ',
                assessment.combinedOverage,
                '.',
              ]),
              _moneyText(context, [
                'Projected cash after offers: ',
                assessment.projectedCashAfterOffers,
                '.',
              ]),
              for (final offer in assessment.proposedOffers)
                _hardshipOfferTile(context, career, offer),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Decline'),
          ),
          FilledButton(
            key: const ValueKey('approve-human-hardship'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _run(
      context,
      () => controller.prepareHardshipSettlement(
        humanParticipationConfirmed: true,
      ),
    );
  }

  Future<void> _reviewEmergency(BuildContext context, GmCareer career) async {
    final plan = const EmergencyRosterService().preview(career);
    final feasible =
        plan.status == EmergencyPlanStatus.optimal ||
        plan.status == EmergencyPlanStatus.feasibleNotProvenOptimal;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Emergency roster completion'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Allocation: ${plan.status.name}'),
              for (final blocker in plan.blockers) Text(blocker),
              for (final team in plan.teams) ...[
                _moneyText(context, [
                  '${team.teamId.value}: standard ${team.standardBefore} → '
                      '${team.standardAfter}; payroll ',
                  team.payrollBefore,
                  ' → ',
                  team.payrollAfter,
                  '; cash ',
                  team.cashBefore,
                  ' → ',
                  team.cashAfter,
                  '; restricted relief ',
                  team.relief,
                  '.',
                ]),
                Text(
                  'Missing positions: ${team.missingPositionsBefore.join(', ')}'
                  ' → ${team.missingPositionsAfter.join(', ')}',
                ),
              ],
              for (final offer in plan.offers)
                _moneyText(context, [
                  '${offer.teamId.value}: ${_playerName(career, offer.playerId)} • ',
                  offer.salary,
                  ' for one year • ',
                  offer.relief,
                  ' restricted relief',
                ]),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Decline'),
          ),
          if (feasible)
            FilledButton(
              key: const ValueKey('confirm-emergency-roster'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Confirm'),
            ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _run(
      context,
      () => controller.executeEmergencyRoster(plan, humanApproved: true),
    );
  }

  Widget _hardshipOfferTile(
    BuildContext context,
    GmCareer career,
    HardshipOffer offer,
  ) {
    final entry = career.freeAgentPool.byId(offer.playerId);
    final player = entry?.player;
    final name = player?.fullName ?? offer.playerId.value;
    final publicDetails = entry == null
        ? ''
        : ' • ${player!.position.shortName} • age ${entry.profile.age} • '
              'OVR ${player.attributes.overallRating}';
    final future = offer.salarySchedule.skip(1).fold<int>(0, (a, b) => a + b);
    return ListTile(
      dense: true,
      title: Text('$name$publicDetails'),
      subtitle: _moneyText(context, [
        '${offer.durationYears}-year contract • ',
        for (var i = 0; i < offer.salarySchedule.length; i++) ...[
          if (i > 0) ' / ',
          offer.salarySchedule[i],
        ],
        ' per year • ',
        future,
        ' future commitment',
      ]),
    );
  }

  Future<void> _confirmOffer(
    BuildContext context,
    GmCareer career,
    FreeAgentEntry entry,
  ) async {
    final salaryController = TextEditingController(text: '400');
    final salary = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clearance Offer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${entry.player.fullName}\nStandard • 1 year'),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('clearance-salary'),
              controller: salaryController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'First-year salary (400–8000)',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This is a bounded compliance offer, not a third market round. '
              'AI clubs may compete for the same player.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-clearance-offer'),
            onPressed: () {
              final offered = int.tryParse(salaryController.text.trim());
              if (offered == null) return;
              Navigator.of(context).pop(offered);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    salaryController.dispose();
    if (salary == null || !context.mounted) return;
    await _run(
      context,
      () => controller.stageClearanceOffer(
        freeAgentId: entry.id,
        durationYears: 1,
        firstYearSalary: salary,
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  static String _playerName(GmCareer career, PlayerId id) {
    final entry = career.freeAgentPool.byId(id);
    if (entry != null) return entry.player.fullName;
    for (final team in career.league.teams) {
      for (final player in team.players) {
        if (player.id == id) return player.fullName;
      }
    }
    return id.value;
  }
}

/// Sentence of `String` text and `int` money parts (shown via [moneySpan]).
Text _moneyText(BuildContext context, List<Object> parts) => Text.rich(
  TextSpan(
    children: [
      for (final part in parts)
        part is int ? moneySpan(context, part) : TextSpan(text: part as String),
    ],
  ),
);
