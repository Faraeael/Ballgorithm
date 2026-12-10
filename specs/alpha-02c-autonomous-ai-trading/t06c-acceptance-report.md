# ALPHA-02C-T06C — Acceptance Report

## Verdict

**PASS — recommend GO for final technical ALPHA-02C publication.** Held-out validation completed without a progression or integrity failure. This does not approve basketball realism, Android performance, or store readiness.

## Baseline and scope

- Branch: `feat/m009-t05c-a-season-history`.
- Published HEAD: `b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c`.
- Candidate generator diff identity: `dd75ee5eef259c1473c5605be79458b1c276ba4a` (unchanged).
- T06B production balancing was not modified. No valuation, schema, version, or dependency changes.
- Seeds `63001` (contender) and `63002` (tanking): no known prior use in searched ALPHA-02C records, telemetry, core tests/tools, or relevant available history.

## Acceptance evidence

| Gate | Result | Evidence |
|---|---|---|
| Authoritative career progression | PASS | Production `RegularSeasonRoundService.simulateNextRound` used each live round; production coordinator invoked once on each live checkpoint. Full playoffs and season-one rollover completed. |
| Four held-out seasons | PASS | 328 rounds, 4,920 regular-season games, 24 live markets; empty failure lists. |
| Twelve paired frozen-state markets | PASS | Six first-season checkpoints per seed; exact canonical career fingerprints and market contexts matched for baseline and candidate evaluators. |
| Actual bilateral decisions | PASS | On identical frozen states, authoritative initial approvals rose `2 -> 4`; executions rose `2 -> 3`; structural rejections remained `3`; execution rejections remained `0`. |
| Transaction identity | PASS | Both baseline executed transactions retained identical canonical proposal digests and receipt assets. Candidate added one separately identified execution at seed `63002`, S1 R30. Exact receipt sets match in `11/12` markets; the sole difference is that additional trade. All executed receipts map to one canonical proposal digest. |
| Human exclusion | PASS | `team-1` had zero initiations, partner selections, shortlist sides, approvals, or autonomous transactions; all four career summaries report zero human trades. |
| Budgets | PASS | No budget exhaustion. Maximum observed attempted variants `170/174`; shortlist maximum `12`; 29 eligible-team opportunities per checkpoint. |
| Roster, finance, ownership and progression | PASS | No career validation, transaction, postseason, offseason, archive, or rollover failure. Domain-level structural and financial checks remained active. No hardship authorization was needed. |
| Market replay and persistence | PASS | Focused coordinator suite passed all 6 groups, including deterministic replay, idempotency, codec save/reload, empty markets, transaction limits, and conservation. Frozen evaluators verified input bytes unchanged. |
| Performance | PASS with limits | Two-year career elapsed times `453.1 s` and `460.8 s`; peak RSS `398.3 MB` and `394.5 MB`. Paired JIT mean `6.975 s` baseline vs `7.096 s` candidate (`+1.7%`, 12 markets, concurrent diagnostic execution). Fresh native AOT paired mean `5.152 s` vs `5.315 s` (`+3.16%`); per-career deltas `-0.75%` and `+7.15%`, measured concurrently on frozen states. T06B accepted AOT panel was `+4.8%`. No unexplained material regression observed. |

## Economic result and limits

Candidate first-season paired evidence preserves both baseline trades and creates one new bilateral-approved, executed market. Longitudinal counts were three trades in the contender career and five in the tanking career. Those eight trades are observations, not targets or quotas. Two seeds provide limited economic calibration confidence; do not interpret volume as realism.

The retained generator uses authoritative seasonal autonomous-trade history and standard-roster eligibility; the human franchise is absent from AI candidates. Lightweight bilateral screening orders the shortlist only. The coordinator then performs structural validation and both authoritative v2 valuations. After each execution, stale evaluation context is invalidated and rebuilt before reevaluation. The contender reverse pick-for-player proposal requires an open contender standard-roster slot and a rebuilding partner above minimum roster size. It protects young core for both pick rounds and protects the partner top-two player for R2; a top-two player can still be proposed for R1, but cannot bypass production structural validation, bilateral valuation, or `eliteReplacement` safeguards. This is generator-only candidate semantics.

The market result API does not expose a separate transaction-limit-exclusion counter; this report does not infer one. Runtime measurements include Dart VM/JIT career and paired runs plus native AOT paired evaluators on Windows 11 Pro x64; timings were concurrent and are diagnostic, not controlled benchmarks. Career runner elapsed time includes the intentional diagnostic shadow round/market pass at checkpoints and is not pure app progression time. Physical Android performance is unmeasured.

## Historical T06A qualification

The earlier BLOCKED/PARTIAL reports conflict on T06A progression. Direct source inspection and the successful run resolve the issue: live progression goes through `RegularSeasonRoundService.simulateNextRound`, which calls `AutonomousTradeMarketCoordinator.processEligibleCheckpoint`. T06A also builds a diagnostic pre-market copy and processes that copy separately, then compares the encoded diagnostic result with the live production result. It does not manually increment rounds or substitute direct game simulation for live career advancement. Historical T06A economics remain valid within the original accepted scope. Its reported 9/12 completed seasons and preserved seed-61001 hardship deadlock are unchanged.

## Verification counts

- Native Dart `3.12.2` probe: PASS.
- `dart pub get --offline`: PASS in candidate and baseline package worktrees.
- Dart analysis: no issues in T06A runner, T06C runner, candidate evaluator, baseline evaluator, and telemetry merger.
- Targeted Dart format check: PASS, zero changes after formatting.
- `test/career/autonomous_trade_market_coordinator_test.dart`: PASS, all 6 groups.
- Reused unchanged T06B results: simulation core `1,235/1,235`; focused Flutter `6/6`; strategic balancing `2/2`; Dart and Flutter analysis zero issues.
- Native AOT and VM/JIT evaluator outputs matched across candidate and baseline decisions, counts, receipt assets, and canonical proposal digests.
- JEV: not invoked, per instruction.

## Deliverables and final gate

- `packages/simulation_core/tool/t06c_authoritative_validation.dart`
- `packages/simulation_core/tool/t06c_candidate_market_eval.dart`
- `packages/simulation_core/tool/t06c_merge_telemetry.dart`
- Baseline-only evaluator: `E:\ballgorithm-t06c-baseline\packages\simulation_core\tool\t06c_baseline_market_eval.dart`, run against detached published HEAD.
- Published reproduction source: `packages/simulation_core/tool/t06c_baseline_market_eval.dart`; copy it into the exact-baseline worktree before running it there.
- Career option/capture support added to `packages/simulation_core/tool/t06a_economic_baseline.dart` without changing default T06A behavior.
- `t06c-heldout-validation.md` and `t06c-heldout-telemetry.json` alongside this report.

No commit or push. Final Git status and the retained user worktree changes are reported in the task completion message. Recommend **GO** to publish this technical validation with the limitations above; retain deferred valuation cases 3 and 7 without changing valuation policy.
