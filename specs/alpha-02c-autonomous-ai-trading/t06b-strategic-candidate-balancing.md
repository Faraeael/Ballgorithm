# ALPHA-02C-T06B: Strategic Candidate Generation and Market Balancing

**Target Production File:** [autonomous_trade_candidate_generator.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/autonomous_trade_candidate_generator.dart)  
**Preserved Constants:** Career schema `v32`, `TradeValuation v2`, balancing revision `2`, `eliteReplacement`, `guaranteeBurden`, `insufficientValue`, Stepien rules, checkpoints `10, 20, 30, 40, 50, 55`, max `3` trades/market, `1` trade/franchise/market, `2` trades/franchise/season, max `29` initiators / `3` partners / `2` variants / `174` attempts / `12` shortlist (`8` needs / `4` opportunity).

---

## 1. Confirmed Candidate-Quality Bottlenecks

1. **Eligibility-Blind Initiator/Partner Discovery:** `AutonomousTradeCandidateGenerator.generate` previously included AI franchises that had already reached `maxTransactionsPerFranchisePerSeason = 2`, allowing ineligible teams to consume initiator, partner, attempt, and shortlist capacity.
2. **Contender Pick+Player & Reverse Pick-for-Player Blindness:**
   - `_packagePlans` only generated `playerAndFuturePickForPlayer` from `outgoingOptions` (`_matchingPlayersFor(partner, initiator)`). When a `rebuilding` or pick-seeking `middle` partner did not have standalone `_playerInterest` in any contender bench/veteran player, `outgoingOptions` was empty and no `player + pick` upgrade package could be constructed.
   - Section 2 (`playerForFutureSecondRoundPick`, `playerForFutureFirstRoundPick`) only generated `initiator sends player -> partner sends pick`, never `contending initiator sends pick -> rebuilding partner sends player` even when the contender had an open standard roster slot (`< 15`) and the rebuilding partner had `> 14` standard players.
3. **Shortlist Selection Ordering & Franchise Concentration:**
   - `_compareCandidates` ranked `initiatingRank` ahead of `bothAccepted` / `bothSafe` / `minMargin`, so unaccepted `needsDriven` proposals with earlier rotating team indices routinely displaced bilaterally feasible proposals from the 12-item shortlist.
   - `_selectShortlist` only enforced unique initiators (`usedInitiators`), allowing the same counterparty (or an initiator acting as another proposal's counterparty) to appear multiple times in the 12-item shortlist (baseline mean `15.67` unique teams out of `24` possible slots).

---

## 2. Retained Production Changes (Candidate 4)

Implemented in [autonomous_trade_candidate_generator.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/autonomous_trade_candidate_generator.dart):
1. **Eligibility-Aware Filtering:** Computes current-season autonomous trade counts from `career.tradeHistory` and excludes AI teams at `>= 2` seasonal autonomous trades (or `< 14` standard players) from `initiatingOrder` and partner discovery.
2. **Contender-Targeted Construction:**
   - When `initiator` is `contending`, `incomingOptions` is non-empty, `partner` wants `R1` or `R2` picks, and `outgoingOptions` is empty, selects up to 2 expendable non-top-2, non-young-core players from `initiator` (`!starter`, lowest OVR, `playerId` tie-break) as `effectiveOutgoingForPick` for `playerAndFuturePickForPlayer` (`ovrUpgrade >= 1` for R2, `>= 3` for R1).
   - Guards `contending` pick-attachment so young core (`age <= 23 && top 3`) is protected unless `ovrUpgrade >= 3`.
   - Adds reverse pick-for-player (`playerForFutureSecondRoundPick` / `playerForFutureFirstRoundPick`) when `initiator` is `contending` with `< 15` standard players and `partner` is `rebuilding` with `> 14` standard players (protecting `partner` young core and top-2 for R2).
3. **Accepted-First & Disjoint-Team Shortlist Selection (`_selectShortlist`):**
   - Preserves `_compareCandidates` rotating tie-break order (so `maxShortlist == 1` tie-breaking invariants remain intact).
   - When `maxShortlist > 1`, `_selectShortlist` runs a 4-pass selection within both `takeNeeds(8)` and `takeOpportunities(4)`: `(bothAccepted, disjointTeams)` -> `(bothAccepted, anyCounterparty)` -> `(any, disjointTeams)` -> `(any, anyCounterparty)`.

**Rejected Experiment (Candidate 1):** Moving `bothAccepted`/`bothSafe` ahead of `byObjective` and `initiatingRank` inside `_compareCandidates` broke two existing unit tests (`objective-free rebuilding franchise can explore future firsts` and `rotating priority breaks equivalent shortlist ties`) when `maxShortlist == 1`. Moving `bothAccepted` and disjoint-team prioritization into `_selectShortlist` (gated by `maxShortlist > 1`) achieved even stronger panel results (`17` vs `12` initial bilateral approvals) while preserving all existing generator tests.

---

## 3. Strictly Paired Controlled Comparison (15 Frozen Markets)

Evaluated on the **exact same 15 frozen `preMarket` states** (`b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c` snapshots across `Career-Contender` `61001`, `Career-Playoff` `61002`, `Career-PlayIn` `61003`, `Career-Tanking` `61004`, S1 & S2, checkpoints R10–R55):

| Metric (15 Frozen Markets) | Baseline (`b1b1d00`) | Candidate 4 | Delta |
| --- | ---: | ---: | ---: |
| Package variants attempted (`<= 174`/mkt) | `2,463` | `2,458` | `-5` (`-0.2%`) |
| Packages generated | `2,434` | `2,430` | `-4` |
| Unique prospective packages | `2,328` | `2,325` | `-3` |
| Shortlisted proposals | `180` | `180` | `0` |
| Structural rejections | `13` | `13` | `0` |
| **Initial bilateral approvals** | **`8`** | **`17`** | **`+9` (`+112.5%`)** |
| **Executed transactions** | **`8`** | **`10`** | **`+2` (`+25.0%`)** |
| Coordinator reevaluations | `0` | `5` | `+5` |
| **Contending approved sides** | **`2`** | **`12`** | **`+10` (`6.0x`)** |
| **Contending executed sides** | **`2`** | **`4`** | **`+2` (`2.0x`)** |
| Avg unique teams in shortlist | `15.67` | **`18.33`** | **`+2.67`** |
| Distinct executed franchises | `15` | **`19`** | **`+4`** |
| `screenPackageSide` calls | `29,404` | `29,336` | `-68` |
| `diagnoseV2` calls | `350` | `354` | `+4` |
| Native Windows AOT mean market time | `4,332.0 ms` | `4,538.0 ms` | `+206.0 ms` (`+4.8%`) |

- **Preserved vs Newly Feasible:** All `8/8` baseline executed markets remained active (`0` lost); `2` previously zero-trade markets became active (`Career-Playoff-S2-R50` and `Career-PlayIn-S2-R30`).
- **Template Mix (Candidate 4):** `playerForPlayer` `2,086` (`85.8%`), `playerAndFuturePickForPlayer` `254` (`10.5%`), `playerForMultipleFuturePicks` `81` (`3.3%`), `playerForFutureSecondRoundPick` `8` (`0.3%`), `playerForFutureFirstRoundPick` `1` (`0.04%`).

### Held-Out Paired Verification (`seed: 62001`, 6 Frozen Markets, S1 R10–R55)

| Metric (6 Held-Out Markets) | Baseline | Candidate 4 | Delta |
| --- | ---: | ---: | ---: |
| Initial bilateral approvals | `2` | **`20`** | **`+18` (`10.0x`)** |
| Executed transactions | `2` | **`6`** | **`+4` (`3.0x`)** |
| Structural rejections | `6` | **`2`** | `-4` |
| Avg unique teams in shortlist | `15.17` | **`18.67`** | `+3.50` |
| `screenPackageSide` calls | `14,208` | `14,208` | `0` |
| Mean market time (AOT) | `5,014.2 ms` | `5,837.5 ms` | `+823.3 ms` |

---

## 4. Separate Case 3 and Case 7 Valuation Diagnostics (No Production Valuation Changes)

Reproduced on `seed: 61002` (`Career-Playoff`) in [trade_valuation.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/trade_valuation.dart):

1. **Case 3 (`team-16` <-> `team-27`, S2 R10 — `control = 0`, `finance = 0`):**
   - `Teodor Eastwick` (`player-16-2`, age 26, OVR 67, `yearsRemaining: 1`, Year 2 salary `3,465 CU`): `_control` iterates `year = currentYear + 1 .. last` (`3 .. 2`, 0 iterations) -> `0`.
   - `Nadir Valdez` (`free-agent-88`, age 22, OVR 67, `yearsRemaining: 2`, salaries `[1630, 1711]`): `_control` uses `salaryLimit = min(4000, 100 * (67 - 50)) = 1,700 CU`. Year 3 salary `1,711 CU > 1,700 CU` by `11 CU` -> `0`.
   - `_finance` computes the 5-year cash payroll difference `|3,465 - (1,630 + 1,711)| = 124 CU`, truncated by `~/ 400` (`FinancialRules.minimumSalary`) -> `124 ~/ 400 = 0`.
   - **Finding:** Intended discrete boundary behavior, not a strategy-weighting or component-reporting defect.
2. **Case 7 (`team-11` contending <-> `team-6` rebuilding, S1 R10):**
   - `team-11` (`capRoom: 160`, `cash: 19,000`) trades `Nikolai Dunmore` (`player-11-2`, age 22, OVR 73, `sals=[4100, 4305]`, 2-yr total `8,405 CU`) + Y2 R2 for `Jalen Eastwick` (`free-agent-18`, age 34, OVR 74, `sals=[3010]`, 1-yr total `3,010 CU`).
   - `team-11` sheds `5,395 CU` of multi-year cash -> `finance = 5395 ~/ 400 = +13`; `control = 0` because `4,305 > salaryLimit (2,300)`. Contending score `(13*2 + 5*0 + 10*13 + 7*(-6)) ~/ 10 = 11 > 8` (`accepted`).
   - `team-6` (`capRoom: 23,340`, `cash: 13,000`) absorbs `+5,395 CU` guaranteed commitment (`finance = -13`). `guaranteeBurden` checks `guaranteeIncrease ~/ 400 = 13` against `nonFinancial = (8*(-4) + 15*0 + 10*0 + 15*6) ~/ 10 = 5 <= 13` regardless of `capRoom` or `cash`.
