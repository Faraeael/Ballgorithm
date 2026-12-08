# PERF-01 — Deterministic Autonomous Trade Market Performance Optimization

## 1. Objective & Scope

Eliminate redundant, non-cached recomputation in autonomous trade market processing (`assessLeague`, `AutonomousTradeCandidateGenerator.generate`, `TradeValuationService.screenPackageSide`, `TradeValuationService.diagnoseV2`, and `AutonomousTradeService.evaluate`) without changing any gameplay decision, valuation score, threshold, safeguard, candidate ordering, shortlist, canonical digest, or schema version.

**Preserved Contracts:**
- Career schema `v32`, `TradeValuation` `v2`, balancing revision `2`.
- Automatic market scheduling remains **inactive** (`ALPHA-02C-T04` remains unauthorized).
- Approved search budgets: `29` initiators, `<= 3` partners/initiator, `<= 2` variants/partner, `<= 174` package attempts, `<= 12` shortlist (`8` needs, `4` opportunity), `<= 2` assets/franchise, `<= 4` total assets, `5` templates.

---

## 2. Confirmed Performance Root Causes

1. **`_teamsRankedByStarterOverall` comparator sorting (`trade_valuation.dart`):**
   - Called `_rotation(a)` and `_rotation(b)` inside the 30-team `List.sort` comparator (`~240` `_rotation` calls per call), triggered on every Year-1 `screenPackageSide` and `diagnoseV2` call via `_v2Strategy` -> `_priorTeamRanks`.
   - Produced `778,423` to `1,185,240` `_rotation` calls per market (`1,579` to `2,381` `_teamsRankedByStarterOverall` calls).
2. **`CareerFinances.contractForPlayer` linear scan (`career_finances.dart`):**
   - Scanned all `contracts.values` (`~450+` entries) linearly on every lookup (`40,150` to `58,812` lookups per market inside `screenPackageSide`, `_control`, and `_buildTeamView`).
3. **Per-plan `screenPackageSide` recomputation (`trade_valuation.dart` & `autonomous_trade_candidate_generator.dart`):**
   - Recomputed `strategy`, `beforeRot`, `beforePos`, `controlFor(beforeRot)`, player finance/control attributes, `order` map, and 7 list sorts per candidate side across `1,472` to `2,282` calls per market.

---

## 3. Exact Optimization Architecture & Context Lifecycle

1. **`CareerFinances._contractsByPlayerId` (`career_finances.dart`):**
   - Lazy `late final` unmodifiable map built once per immutable `CareerFinances` instance using `putIfAbsent` (preserving exact first-match semantics) for `O(1)` `contractForPlayer` lookups.
2. **`_teamsRankedByStarterOverall` precomputation (`trade_valuation.dart`):**
   - Computes each team's `_rotation(team)` starter OVR sum once before `.sort(...)` (`30` calls instead of `~240` even without a context).
3. **`TradeEvaluationContext` (`trade_valuation.dart`, exported via `simulation_core.dart`):**
   - **Binding:** Strictly bound to exact `GmCareer` object identity (`identical(this.career, candidateCareer)`), `valuationVersion == 2`, and `balancingRevision == 2`.
   - **Invalidation:** Any career mutation, `AutonomousTradeService.executeAccepted`, season progression, roster/contract change, or save/reload (`GmCareerCodec.decode`) creates a new `GmCareer` instance; `assertValidFor(career)` throws `StateError` on mismatch.
   - **Precomputed read-only state:** `priorRanks`, `rankSnapshot`, `strategiesByTeam`, `_rotationsByTeam`, `positionCountsByTeam`, `playerOrderByTeam`, `beforeControlByTeam`, `beforeScreenControlByTeam`, and `_playerFinanceById` (bounded to `career`'s rostered players).
   - **Deterministic, zero RNG, zero wall-clock dependency, no persistence, no cross-career leakage.**
4. **Single-sort `afterRot` in `screenPackageSide` (`trade_valuation.dart`):**
   - Sorts `afterStandard` once by `comparePlayers` and selects starters/reserves in a single pass instead of 5 filtered copies + 7 sorts.
