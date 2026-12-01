import 'package:flutter/material.dart';
import 'package:simulation_core/simulation_core.dart';
import 'game_runner.dart';

import 'game_center_adapters.dart';
import 'game_center_view.dart';

/// Read-only presentation for a completed live game.
///
/// Every displayed statistic comes from the validated [GameResult].
class GameResultView extends StatelessWidget {
  const GameResultView({
    super.key,
    required this.request,
    required this.result,
    required this.seedCycleRepeated,
    this.onRematch,
    required this.onReturnToLeague,
    this.returnButtonLabel,
    this.isFinalizing = false,
    this.isFinalized = true,
    this.finalizationError,
    this.onRetryFinalization,
  });

  final GameRequest request;
  final GameResult result;
  final bool seedCycleRepeated;
  final VoidCallback? onRematch;
  final VoidCallback onReturnToLeague;
  final String? returnButtonLabel;
  final bool isFinalizing;
  final bool isFinalized;
  final String? finalizationError;
  final VoidCallback? onRetryFinalization;

  @override
  Widget build(BuildContext context) => GameCenterView(
    data: GameCenterAdapters.live(request: request, result: result),
    footer: _footer(context),
  );

  Widget _footer(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Minutes are derived from recorded game events. Players may be '
          'substituted after disqualification; foul-outs are modelled. If no '
          'eligible bench player remains, a disqualified player may continue. '
          'Technical-foul penalties for that continuation are not modelled, a '
          'deliberate departure from the referenced NBA rule. Targets are '
          'best-effort. Foul-outs, disqualification rules and the limited '
          'dead-ball windows can change minutes. Fatigue is not modelled. '
          'Players who never entered are listed as DNP; the full box model '
          'retains their zero-minute lines. These results are simulated, not '
          'a claim of NBA realism.',
          key: const ValueKey('disclosure-participation'),
          style: muted,
        ),
        const SizedBox(height: 8),
        Text(
          'Rematch seeds repeat after 256 games for the same matchup.',
          key: const ValueKey('disclosure-rematch-cycle'),
          style: muted,
        ),
        if (seedCycleRepeated) ...[
          const SizedBox(height: 8),
          Text(
            'Seed cycle repeated: this game reuses the first seed of the '
            'matchup cycle.',
            key: const ValueKey('disclosure-cycle-repeated'),
            style: muted,
          ),
        ],
        if (request.seed == 0) ...[
          const SizedBox(height: 8),
          Text(
            'Seed 0 is normalised to 0x9E3779B9 by the simulation engine.',
            key: const ValueKey('disclosure-zero-seed'),
            style: muted,
          ),
        ],
        const SizedBox(height: 20),
        if (isFinalizing) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Text(
                  'Recording round results...',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (finalizationError != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Failed to record round: $finalizationError',
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (onRetryFinalization != null) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const ValueKey('retry-finalization-button'),
                    onPressed: onRetryFinalization,
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text('Retry Finalization'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (onRematch != null && !isFinalizing) ...[
          FilledButton(
            key: const ValueKey('rematch-game'),
            onPressed: onRematch,
            child: const Text('Rematch'),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          key: const ValueKey('return-to-league'),
          onPressed: (isFinalized && !isFinalizing && finalizationError == null)
              ? onReturnToLeague
              : null,
          child: Text(returnButtonLabel ?? 'Return to League'),
        ),
      ],
    );
  }
}
