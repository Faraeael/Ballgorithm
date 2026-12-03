# ALPHA-02B-T04B-03B — Consolidated TradeValuation v2 Balancing Report

**Status:** Consolidated v2 Balancing Complete — Ready for **ALPHA-02B-T04C** (`GO`)  
**Published Git Baseline:** `7c694a3638f741dbf80c23da39d4184f88a2e756` (`feat/m009-t05c-a-season-history`)  
**Production Future-Pick Gate:** Active (`TradeValuationService.evaluate` and `TradeOfferService.evaluate` continue throwing `UnsupportedError` on future picks; v1 valuation untouched).  
**Balancing Revision:** `TradeValuationService.candidateV2BalancingRevision == 2`  
**Supporting Data Artifacts:**
- `specs/alpha-02b-future-draft-assets/t04b-independent-evaluation-results.json`
- `specs/alpha-02b-future-draft-assets/t04b-balancing-comparison.json`
- Immutable Pre-Balancing Reference Artifacts (preserved verbatim):
  - `specs/alpha-02b-future-draft-assets/valuation-benchmark-blind.json`
  - `specs/alpha-02b-future-draft-assets/valuation-benchmark-engine-results.json`
  - `specs/alpha-02b-future-draft-assets/t04b-quantitative-diagnostics.json`
  - `specs/alpha-02b-future-draft-assets/jev-playground/jev-targeted-*.json`

---

## 1. Authorized Balancing Changes Summary

Three bounded deterministic v2 adjustments were implemented in `packages/simulation_core/lib/src/career/trade_valuation.dart`:

1. **Smooth Future R1 Rank Curve (`_baseR1(rank)` — 3-Segment Piecewise Integer Linear):**
   - `1 <= r <= 16`: `36 + ((r - 1) * 12) ~/ 15` (`36..48`)
   - `16 < r <= 25`: `48 + ((r - 16) * 22) ~/ 9` (`50..70`)
   - `25 < r <= 30`: `70 + ((r - 25) * 18) ~/ 5` (`73..88`)
   - Eliminates the `#16 -> #17` (+16 `y+1` points) and `#25 -> #26` (+18 `y+1` points) step cliffs while keeping `[24, 68]` bounds, R2 `[6, 14]`, `[4, 11]` bounds, `[100, 75, 55, 40, 30]` strength weights, and `[100, 88, 76, 65, 55]` time discounts unchanged.
   - Alternative single linear curve `36 + (52 * (r - 1) + 14) ~/ 29` was rejected because it pushed bubble rank `#16` to `51` (`> 48` median) and pushed three contender picks to `96` (`== #1` overall).

2. **Continuous Empirical Bayes Standings Blending (`projectTeamRanks`):**
   - Replaces the abrupt Round 10 switch with continuous `K = 24` shrinkage on a synthetic win-percentage scale `[250..750]` for prior ranks (`priorWinPct = 750 - ((priorRk - 1) * 500) ~/ 29`, `blended = priorWinPct * 24 + liveWinPct * completedRounds`).
   - Live weight progresses smoothly: `4.0%` at R1, `27.3%` at R9, `29.4%` at R10, `31.4%` at R11, `45.5%` at R20, `62.5%` at R40, `77.4%` at R82.
   - Active whenever `regularSeasonState != null && completedRounds > 0` across `regularSeason`, `playIn`, and `playoffs`, eliminating the pre-balancing postseason reset back to `preSeasonStarterStrength` / prior standings.

3. **Adaptive v2 Franchise Trade Strategy (`strategyV2ForTeam`):**
   - Driven by blended rank (`<= 8 contending`, `9..20 middle`, `>= 21 rebuilding`) with a `< 20` rounds extreme-reversal damper (`contending <-> rebuilding` clamped to `middle` until Round 20).
   - Preserves static v1 `strategyForTeam` identically (`slumpR40Team1V1 == contending`, `surgeR40Team26V1 == rebuilding`), while under v2 a sustained slump on contender `team-1` stays `contending` at `0-5` (R5), shifts conservatively to `middle` at `1-9` (R10) and `3-17` (R20), and adapts to `rebuilding` at `6-34` (R40).

---

## 2. Integer Pick Value Comparison (Selected Ranks)

| Rank `r` | Pre `base` | Post `base` | Pre `Y+1..Y+4` | Post `Y+1..Y+4` | Adjacent `Y+1` Jump |
|---:|---:|---:|---|---|---|
| `1` | `36` | `36` | `[34, 31, 27, 24]` | `[34, 31, 27, 24]` | Pre `0` / Post `0` |
| `8` | `36` | `41` | `[34, 31, 27, 24]` | `[36, 33, 29, 24]` | Pre `0` / Post `0` |
| `9` | `36` | `42` | `[34, 31, 27, 24]` | `[37, 33, 29, 25]` | Pre `0` / Post `1` |
| `16` | `36` | `48` | `[34, 31, 27, 24]` | `[42, 36, 31, 26]` | Pre `0` / Post `1` |
| `17` | `60` | `50` | `[50, 41, 33, 28]` | `[43, 37, 31, 26]` | Pre **`16`** / Post **`1`** |
| `20` | `60` | `57` | `[50, 41, 33, 28]` | `[47, 39, 33, 27]` | Pre `0` / Post `1` |
| `25` | `60` | `70` | `[50, 41, 33, 28]` | `[56, 45, 36, 29]` | Pre `0` / Post `2` |
| `26` | `88` | `73` | `[68, 53, 41, 33]` | `[58, 46, 37, 30]` | Pre **`18`** / Post **`2`** |
| `30` | `88` | `88` | `[68, 53, 41, 33]` | `[68, 53, 41, 33]` | Pre `0` / Post `3` |

- `maxAdjY1Diff`: **`18 -> 3`**
- `y1PlateauStepsOutOf29`: **`27 -> 7`**
- `monotonicityViolations`: **`0`** across all `yearsOut in 1..4`, ranks `1..30`
- `[24, 68]` clamp triggers across all 120 `(r, y)` cells: **`0`** (`0` silent clamps)

---

## 3. Standings Transition Volatility (Baseline 5 Seeds vs Fresh 4 Holdout Seeds)

### Baseline 5 Seeds (`20261028, 20261119, 777001, 909090, 271828182`, 150 teams, 145 legal trades)

| Metric | Pre-Balancing (`R9 -> R10`) | Post-Balancing (`R9 -> R10`) | Post-Balancing (`R10 -> R11`) |
|---|---:|---:|---:|
| Max Rank Shift | `27` | **`3`** | **`3`** |
| Median Rank Shift | — | `1` | `1` |
| Max `Y+1` R1 Point Delta | `34` | **`8`** | **`6`** |
| Median `Y+1` R1 Point Delta | — | `1` | `1` |
| Projection-Only Decision Flips | `17 / 145` | **`0 / 145`** | **`0 / 145`** |
| End-to-End Decision Flips | `25 / 145` | **`0 / 145`** | **`0 / 145`** |

### Fresh Unseen 4 Holdout Seeds (`618033, 135791, 246802, 888777`, 120 teams, 116 legal trades)

| Metric | Post-Balancing (`R9 -> R10`) | Post-Balancing (`R10 -> R11`) |
|---|---:|---:|
| Teams with Changed `Y+1` R1 Value | `70 / 120` | `66 / 120` |
| Max Rank Shift | **`3`** | **`3`** |
| Median Rank Shift | `1` | `1` |
| Max `Y+1` R1 Point Delta | **`8`** | **`7`** |
| Median `Y+1` R1 Point Delta | `1` | `1` |
| Projection-Only Decision Flips | **`3 / 116`** (`2.6%`) | **`3 / 116`** (`2.6%`) |
| End-to-End Decision Flips | **`4 / 116`** (`3.4%`) | **`4 / 116`** (`3.4%`) |

*(All 4 holdout seeds `618033, 135791, 246802, 888777` were verified on pre-balancing T04A/T04B files as never used in prior calibration or diagnostics. Across the 4-situation x 4-seed package cohort (`16` trade evaluations), rebuilding/tanking (`8/8` accepted), playoff (`3/4` accepted, `1` blocked by `eliteReplacement`), and contender (`0/4` accepted) separated behavior cleanly without regressions.)*

---

## 4. Independent JEV Playground Observations & Reconciliation

Manual TypeSafe AI Playground screenshot observations for the 8 selected legally-valid scenarios (`A1, A3, B3, C2, D3, E1, E4, F4`) are archived verbatim in `t04b-independent-evaluation-results.json` (`averageReportedConfidenceAll24Pct: 46.58%`; `7-new-cases avg confidence: 45.14%`; `F1` deterministic Stepien case excluded from subjective calibration).

- **Bilateral acceptance reconciliation:** **`12 / 16` (`75.0%`)** pre-balancing AND **`12 / 16` (`75.0%`)** post-balancing (no target regression; minor non-targeted score tightening on `C2` (`0 -> 2` / `0 -> -3`) and one non-targeted boundary flip in `D2` (`team-2` marginal score `+12 -> 0` rejecting cleanly on `insufficientValue` due to smooth `#10` rank value).
- **Remaining intentional tensions (engine safeguards / unmodeled nuances):**
  1. **`B3` first team (`team-1`):** JEV `ACCEPT` (`60%`, conf `47%`) vs Engine `REJECT` (`guaranteeBurden`, `-18`) — multi-year cap flexibility safeguard intentionally retained.
  2. **`D3` second team (`team-17`):** JEV `REJECT` (`69%`, conf `59%`) vs Engine `ACCEPT` (`+72`, `accepted`) — Year-2 `t04b` fixture where `D3` sends a `32yo` declining bench asset with `Y+2..Y+4` draft compensation and engine finds positive net surplus; subjective fairness disagreement preserved honestly without forcing artificial rejection.
  3. **`E1` first team (`team-1`):** JEV `ACCEPT` (`59%`, conf `45%`) vs Engine `REJECT` (`+2 <= threshold 8`) — reflects intentional multi-R1 outgoing surcharge / near-threshold discipline.
  4. **`E4` second team (`team-30`):** JEV second-team `ACCEPT` (`49%`, conf `32%`, despite JEV's own overall fairness verdict calling it `LOPSIDED_FIRST_TEAM_WIN` at `40%`, conf `28%`) vs Engine `REJECT` (`-6`, `insufficientValue`) — proves the balanced engine protects bottom-seed rebuilders from giving up high lottery expectation without adequate star return.

---

## 5. Exploit vs Intentional Strategy Audit & Safeguard Verification

- **Genuine Exploits — Blocked:**
  - `B1` (`4 x R2` for starter): firstTeam `-42` (`rejected`), secondTeam `+93` (`accepted` by AI seller of junk, rejected by buyer).
  - `B2` (`5 x R2` spam for elite): firstTeam `-46` (`rejected` by incoming R2 diminishing returns `100/60/30/0%`), `eliteReplacement` protects stars from R2 bundles.
  - `E2` (`3 x contender R1` for top star): secondTeam score `+76` rejected by `eliteReplacement` hard gate.
  - `E4` (`3 x late contender R1` for rebuilding star): sum = `92` (below `#1` pick `96`), both sides rejected (`-16 / -6 insufficientValue`).
  - `F4` (guarantee overload): secondTeam rejected (`guaranteeBurden`, `-12`).
- **Near-Miss Boundary Check (`OVR 82` outgoing starter):**
  - `OVR 77` incoming: passes `matchElite` gate cleanly and resolves strictly on net points (`score = -16 < 5`, `insufficientValue`).
  - `OVR 76` incoming: blocked directly by `eliteReplacement` hard gate (`score = -19`).
- **Deferred Vulnerability Recorded (Preserved Out-of-Scope Observation):**
  - `lowOvrDeferralSweep` (`OVR 65/68/70/72` swap against rebuilding `Y+1 R1`): scores `-103, -93, -87, -76` (`insufficientValue`); sub-70 player curve granularity adjustments noted in prior diagnostics remain deferred and unmodified under T04B-03B's bounded scope.
- **Multi-Season Lawful Strategy Sequence (Verified End-to-End):**
  - Year 1 `openingOffseason`: `team-1` legally acquires `team-2`'s `Year-3 R1` (counterparty accepted, `score = 25`).
  - Advance through regular season, playoffs, and `SeasonRolloverService` into Year 2 (preserving `originalOwner = team-2`, `currentOwner = team-1`).
  - Year 2: `team-1` legally retrades that exact `Year-3 R1` to `team-17` (counterparty accepted, `score = 86`; `originalOwner = team-2`, `currentOwner = team-17`).

---

## 6. Readiness Handoff for ALPHA-02B-T04C

- **Verdict:** **GO for `ALPHA-02B-T04C`** (production quote activation, execution integration, and final validation).
- **Important T04C Implementation Reminder:** Because v2 rank projections and `strategyV2ForTeam` continuously blend across completed rounds (and persist across `playIn` / `playoffs`), `ALPHA-02B-T04C` must ensure `TradeOfferQuote` staleness checks / fingerprints detect any completed round or standings change between quote generation and `executeAccepted`.
