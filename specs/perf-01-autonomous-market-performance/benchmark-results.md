# PERF-01 — Before-and-After Benchmark & Parity Results

## 1. Per-Cohort Before-and-After Comparison (Warm Median, Microseconds)

| Cohort | Baseline | Optimized | Saved | Reduction | Speedup | Parity |
|---|---:|---:|---:|---:|---:|---|
| `T03D-1` (`20261028/tanking/R10`) | `28,311,013` | `1,667,603` | `26,643,410` | `94.11%` | `16.98x` | `3433318b79f0` MATCH |
| `T03D-2` (`20261030/playIn/R20`) | `24,463,082` | `2,856,238` | `21,606,844` | `88.32%` | `8.56x` | `69e852524fea` MATCH |
| `T03D-3` (`20261032/playoff/R40`) | `36,539,834` | `5,412,818` | `31,127,016` | `85.19%` | `6.75x` | `f602972102bc` MATCH |
| `T03D-4` (`20261031/contender/R55`) | `38,330,311` | `7,333,842` | `30,996,469` | `80.87%` | `5.23x` | `d249ea78d895` MATCH |
| `T03D-5` (`41022/surplus/R10`) | `32,011,403` | `1,737,437` | `30,273,966` | `94.57%` | `18.42x` | `d594657a481f` MATCH |
| `T03R2-H1` (`20261102/playIn/R20`) | `30,465,434` | `2,823,477` | `27,641,957` | `90.73%` | `10.79x` | `c9435a3d21a2` MATCH |
| `T03R2-H2` (`20261028/playoff/R30`) | `27,328,217` | `4,112,663` | `23,215,554` | `84.95%` | `6.65x` | `14ff35dceb86` MATCH |
| `T03R2-H3` (`20261031/contender/R20`) | `29,905,485` | `2,924,812` | `26,980,673` | `90.22%` | `10.22x` | `693556da9b10` MATCH |
| **Aggregate (8 markets)** | **`247,354,779`** | **`28,868,890`** | **`218,485,889`** | **`88.33%`** | **`8.57x`** | **8/8 EXACT MATCH** |

### Stage-Level Aggregate Breakdown

| Stage | Baseline Total | Optimized Total | Per-Market Opt Avg | Speedup |
|---|---:|---:|---:|---:|
| `assess` (+ context build) | `1,779,246 us` | `1,423,166 us` | `0.178 s` | `1.25x` |
| `generate` (all 5 stages) | `186,661,254 us` | `331,571 us` | `0.041 s` | **`562.96x`** |
| `packageConstruction` | `185,605,747 us` | `294,946 us` | `0.037 s` | **`629.29x`** |
| `evaluate` (shortlist) | `57,088,063 us` | `27,108,665 us` | `3.389 s` | `2.11x` |
| `executeAccepted` (`T03D-1`) | `525,390 us` | `328,510 us` | `0.329 s` | `1.60x` |
| **Worst single market** | **`45,032,177 us`** | **`7,381,934 us`** | — | **`6.10x`** |

- **Memory:** Baseline `RSS=275.8 MB, MaxRSS=370.4 MB` -> Optimized `RSS=305.2 MB, MaxRSS=370.4 MB` (identical peak `MaxRSS`).

---

## 2. Post-Optimization Invocation Counts (`--telemetry-only`)

| Cohort | `_rotation` Before -> After | `_teamsRankedByStarterOverall` Before -> After | `contractForPlayer` Before -> After (`O(N)` -> `O(1)`) |
|---|---:|---:|---:|
| `T03D-1` | `1,086,902 -> 2,313` (`470x`) | `2,187 -> 75` (`29x`) | `54,597 -> 5,801` |
| `T03D-2` | `778,423 -> 1,892` (`411x`) | `1,579 -> 61` (`26x`) | `40,150 -> 5,396` |
| `T03D-3` | `1,185,240 -> 1,897` (`625x`) | `2,199 -> 61` (`36x`) | `54,653 -> 5,563` |
| `T03D-4` | `1,028,735 -> 1,888` (`545x`) | `2,271 -> 61` (`37x`) | `56,222 -> 5,412` |
| `T03D-5` | `1,159,696 -> 1,881` (`617x`) | `2,209 -> 61` (`36x`) | `54,685 -> 4,922` |
| `T03R2-H1` | `1,059,520 -> 1,887` (`561x`) | `2,381 -> 61` (`39x`) | `58,812 -> 5,012` |
| `T03R2-H2` | `844,879 -> 1,892` (`447x`) | `1,817 -> 61` (`30x`) | `45,533 -> 5,361` |
| `T03R2-H3` | `991,595 -> 1,896` (`523x`) | `2,189 -> 61` (`36x`) | `54,456 -> 5,576` |

---

## 3. Remaining Overhead & T04 Implications

- `generate()` (`0.041 s/market`) beats the `< 1 s` target by `24x`.
- Remaining market time (`1.67–7.33 s/market`, avg `3.609 s/market`) is **93.9% inside `AutonomousTradeService.evaluate`**, specifically `PlayerTradeService._buildCandidate` constructing and validating full `GmCareer` + `CareerFinances` objects (`12` times per shortlist, scaling with `regularSeasonState.gameResults` length from `1.55 s` at R10 to `6.93 s` at R55).
- **6-checkpoint season estimate (initial shortlist only):** `6 * 3.609 s ≈ 21.7 s` across a full 82-round season (down from `~185.5 s`), plus unmeasured T04 costs: multiple accepted transactions per market, current-state revalidation (`executeAccepted`), context rebuilding after each accepted trade, persistence/archive writes, recovery checkpoints, and UI progress feedback.
- **Recommended T04 reevaluation budget (not implemented):** At most `1` context rebuild per accepted trade and `<= 3` accepted trades per market checkpoint, bounded to the existing `12`-candidate shortlist without expanding search budgets.
