# ALPHA-02C — Final Autonomous AI Trading Acceptance

**Verdict: ACCEPTED — technical milestone closed.** This record covers the authorized deterministic, transactional, and held-out validation scope. It does not certify basketball realism, overall valuation accuracy, Android performance, or store readiness.

## Final contracts

- Career schema remains **v32**; `TradeValuation` remains **v2**; `balancingRevision` remains **2**.
- Existing acceptance thresholds and hard safeguards remain unchanged, including `eliteReplacement`, `guaranteeBurden`, `insufficientValue`, and `missingNaturalPosition`.
- Existing salary, roster, ownership, draft-pick, Stepien, human-franchise, and autonomous transaction policies remain authoritative.
- No schema, valuation, threshold, or balancing-revision change is part of this acceptance.

## Market architecture and execution

The pure-Dart career domain remains the sole authority. `TradeFranchiseAssessmentService` assesses public roster, contract, financial, standings, pick, and strategy-v2 inputs. It does not use hidden player attributes or a parallel valuation model.

`AutonomousTradeCandidateGenerator` creates bounded prospective packages. The retained T06B changes exclude season-ineligible or undersized franchises from initiator and partner discovery, add constrained contender upgrade templates, and order shortlists by lightweight bilateral screening estimates. Those estimates only rank candidates; they are not authoritative approval.

The production coordinator passes shortlisted candidates through structural transaction validation and `AutonomousTradeService.evaluate`. `PlayerTradeService` remains the shared asset-construction path. Both franchises must pass independent `TradeValuation v2` evaluation and all hard safeguards. Changed career state invalidates prior evaluation context; the coordinator reevaluates against updated state before another execution. No generator-only rule authorizes an asset transfer.

The generator preserves deterministic ordering and the approved budgets: 29 initiators, at most 3 partners per initiator, 2 variants per partner, 174 attempted variants, and a 12-proposal shortlist split between needs and opportunity candidates. Market policy remains at most 3 trades per market, 1 per franchise per checkpoint, 2 per franchise per season, and no forced trades. The human franchise remains excluded.

`RegularSeasonRoundService.simulateNextRound` is the live progression entry point. It finalizes all 15 league games, then calls `AutonomousTradeMarketCoordinator.processEligibleCheckpoint` once at R10, R20, R30, R40, R50, or R55. The coordinator commits transactions and checkpoint disposition through the existing authoritative career path. Zero-candidate and zero-accepted markets complete without a trade. Play-in, playoffs, offseason, archive, and rollover use production services; those phases do not trigger autonomous markets.

## History UI, rotation, and performance

T05 reuses the league transaction-history model and screens. It displays recorded provenance, season/round, participants, and exact transferred assets; it does not infer missing legacy provenance or expose valuation internals.

The automatic rotation defect was resolved separately in ROT-01: automatic starter and reserve selection ranks by overall rating with stable player-ID tie-breaking, independent of roster append order. T06B also uses authoritative rotation inputs when screening trade candidates; that screening does not replace game rotation policy.

Performance work limits expensive validation to the shortlist. T06B's 15-market AOT panel measured `29,404 -> 29,336` screening calls and `4,332 -> 4,538 ms` mean market time (`+4.8%`). Fresh T06C AOT paired evaluation averaged `5,152 -> 5,315 ms` across 12 frozen states (`+3.16%`); timings were concurrent and diagnostic. No controlled Android-device measurement exists.

## Economic evidence and revision qualification

T06A's original economic run completed 9 of 12 planned seasons: 738 rounds, 11,070 games, 54 markets, and 17 trades. The contender recipe's seed-61001 Season 1 grandfathered-payroll hardship deadlock remains preserved; no seed was silently replaced.

T06B0 later completed that recipe under the approved emergency roster-completion correction. The resulting combined 12-season record contains 9 pre-amendment T06A seasons and 3 post-amendment seed-61001 seasons: 984 rounds, 14,760 games, 72 markets, 23 trades, 864 shortlisted proposals, and 47 bilateral approvals. This is **mixed-revision evidence**, not a single uniform production revision or a paired treatment/control rate.

T06B paired evidence consists of a 15-market controlled panel and a six-market held-out panel on seed 62001. T06C adds 12 fresh paired markets on seeds 63001 and 63002. Across these **33 paired markets**, aggregate bilateral approvals were `12 -> 41`, executions were `12 -> 19`, and structural rejections were `22 -> 18`. These are sums of paired diagnostic markets, not independent longitudinal season-level rates.

| Evidence panel | Markets | Bilateral approvals | Executions | Structural rejections |
|---|---:|---:|---:|---:|
| T06B controlled | 15 | 8 -> 17 | 8 -> 10 | 13 -> 13 |
| T06B held-out, seed 62001 | 6 | 2 -> 20 | 2 -> 6 | 6 -> 2 |
| T06C held-out, seeds 63001/63002 | 12 | 2 -> 4 | 2 -> 3 | 3 -> 3 |
| **Combined diagnostic evidence** | **33** | **12 -> 41** | **12 -> 19** | **22 -> 18** |

T06C completed both fresh careers through two seasons each: 328 rounds, 4,920 regular-season games, 24 live markets, 8 autonomous trades, and zero human trades. All 12 paired comparisons used identical serialized pre-market states and fingerprints. The candidate retained both baseline executed receipt sets and added one approved execution; exact receipt sets matched in 11 of 12 markets. No progression, roster, financial, ownership, Stepien, draft-right, receipt, archive, or rollover failure was reported. The six coordinator test groups passed, including replay, idempotency, save/reload, empty markets, transaction limits, and conservation.

## Hardship correction and independent review

The approved `grandfatheredEmergencyCompletion-v1` correction remains in schema v32. It permits only mandatory roster completion for grandfathered teams, using one-year minimum-cost contracts, at most 800 CU per signing and 1,600 CU cumulative overage, with no ordinary-relief stacking. Authorization, acquisitions, actual amount, transaction IDs, payroll baseline, and expiry are validated. Older application builds may reject saves while an active grandfathered emergency authorization remains; the authorization expires through the next season rollover.

T06J preserved seven original minimal-context decisions: 0/14 accepts, 2/14 rejects, and 12/14 insufficient-information responses. Three enriched blind cases produced 3/6 individual engine/JEV agreements and 2/3 bilateral outcome agreements. The cases deliberately probe `eliteReplacement`, `guaranteeBurden`, and zero-control/zero-finance behavior. They are not overall valuation-accuracy evidence. No paid JEV call was made for final acceptance.

## Historical progression qualification

T06A uses `RegularSeasonRoundService.simulateNextRound` for every live round and therefore uses authoritative production career progression. At checkpoints, it also evaluates a separate diagnostic pre-market copy, compares canonical state, and advances the live career only with the production result. The diagnostic shadow pass is not a substitute for live round or market processing.

## Final qualifications

- Two fresh held-out seeds and four completed seasons provide limited economic calibration confidence. Trade volume is not a success quota or realism measure.
- T06B Case 3's future-control salary eligibility boundary and Case 7's `guaranteeBurden` test without direct cap-room or cash inputs remain deferred valuation-review candidates.
- The market result API does not expose an exact transaction-limit-exclusion counter. No count is inferred.
- Concurrent timing results are diagnostic, not controlled benchmarks. Physical Android performance remains unverified.
- The T06C diagnostic evaluator verifies codec round-trip and market behavior but does not write physical career save files; existing coordinator tests cover persistence behavior.
- No overall valuation-accuracy or basketball-realism claim follows from paired trade counts, the historical cohort, or the selected JEV cases.

## Durable publication inventory

The publication contains only these durable files:

- `packages/simulation_core/lib/src/career/autonomous_trade_candidate_generator.dart`
- `packages/simulation_core/test/career/t06b_strategic_balancing_test.dart`
- `packages/simulation_core/tool/t06a_economic_baseline.dart`
- `packages/simulation_core/tool/t06c_authoritative_validation.dart`
- `packages/simulation_core/tool/t06c_baseline_market_eval.dart`
- `packages/simulation_core/tool/t06c_candidate_market_eval.dart`
- `packages/simulation_core/tool/t06c_merge_telemetry.dart`
- `specs/alpha-02c-autonomous-ai-trading/alpha-02c-final-acceptance.md`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-initial-results.md`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-r1-case-03-state.json`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-r1-case-05-state.json`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-r1-case-07-state.json`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-r1-sealed-engine-diagnostics.md`
- `specs/alpha-02c-autonomous-ai-trading/jev/t06j-r2-independent-results.md`
- `specs/alpha-02c-autonomous-ai-trading/t06b-acceptance-report.md`
- `specs/alpha-02c-autonomous-ai-trading/t06b-paired-comparison.json`
- `specs/alpha-02c-autonomous-ai-trading/t06b-strategic-candidate-balancing.md`
- `specs/alpha-02c-autonomous-ai-trading/t06c-acceptance-report.md`
- `specs/alpha-02c-autonomous-ai-trading/t06c-heldout-telemetry.json`
- `specs/alpha-02c-autonomous-ai-trading/t06c-heldout-validation.md`

T06A and hardship reports/telemetry were already tracked and remain unchanged. The baseline evaluator is run only after copying it into an isolated worktree at the published baseline revision; the evaluator imports that checkout's production generator and coordinator.

## Excluded local artifacts and user paths

Excluded from publication and preserved locally: `packages/simulation_core/t06c_candidate_aot.exe`; eight `t06c-{baseline,candidate}-{63001,63002}[-aot].json` evaluator outputs; both `t06c-capture-63001/` and `t06c-capture-63002/` directories with raw pre-market snapshots; both `t06c-run-63001/` and `t06c-run-63002/` directories; and the pre-existing `packages/simulation_core/t06c-smoke-temp/t06a-telemetry.json`. No broad cleanup was run.

Preserved and excluded unrelated user paths: `.agents/`, `skills-lock.json`, and `specs/008-30-team-league/t08g-p1-allocation-current.md`. The detached baseline worktree remains outside this repository. No credentials, SDK cache, dependency cache, or compiled executable belongs in the publication.
