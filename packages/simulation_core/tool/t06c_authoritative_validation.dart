import 't06a_economic_baseline.dart' as baseline;

/// Reuses the accepted deterministic career runner with held-out seed options.
void main(List<String> args) {
  baseline.main(['--heldout', ...args]);
}
