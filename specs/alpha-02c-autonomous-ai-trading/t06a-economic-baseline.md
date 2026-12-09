# ALPHA-02C-T06A: Multi-Season Autonomous Trade Market Economic Baseline

## 1. Experiment Setup & Preserved Constants

- **Published Baseline:** `feat/m009-t05c-a-season-history` at `d4474ccde03d91b5f9048d1887f441f1e8d24488`.
- **Preserved Constants:** Career schema `v32`, `TradeValuation` `v2`, balancing revision `2`, checkpoints `10, 20, 30, 40, 50, 55`, max `3` trades/market, `1` trade/franchise/market, `2` trades/franchise/season, human exclusion (`team-1`).
- **Fixed Seeds & Recipes (pre-selected before execution):**
  1. `Career-Contender`: seed `61001`, `FranchiseSituation.contender`, human `team-1`
  2. `Career-Playoff`: seed `61002`, `FranchiseSituation.playoff`, human `team-1`
  3. `Career-PlayIn`: seed `61003`, `FranchiseSituation.playIn`, human `team-1`
  4. `Career-Tanking`: seed `61004`, `FranchiseSituation.tanking`, human `team-1`
- **Deterministic Human Offseason Policy:** Draft first available prospect; sign drafted rookies (standard up to 15, then two-way up to 3); in free agency rounds 1–2, stage 1-year offers at `FreeAgentMarketValueService.estimate` asking salary (within cap room) only when human standard count `< 14` or a position lacks coverage; fill remaining mandatory vacancies (up to 2) in clearance; confirm hardship participation; zero human trades.
- **Harness:** [t06a_economic_baseline.dart](file:///e:/ballgorithm-dev/packages/simulation_core/tool/t06a_economic_baseline.dart), compiled to native Windows AOT executable.

## 2. Completion & Confirmed Offseason Defect

- **Completed Workload:** **9 complete seasons**, **738 regular-season rounds**, **11,070 regular-season games**, **54 scheduled autonomous markets**, **17 autonomous trades** across `Career-Playoff` (3 seasons), `Career-PlayIn` (3 seasons), and `Career-Tanking` (3 seasons).
- **Confirmed Pre-Existing Offseason Defect (`Career-Contender`, `seed=61001`, Season 1):**
  - AI franchise `VFT` (`team-30`) opened Season 1 with `12` standard players (`2` needed), `capRoom = -300`, `ordinaryRelief = 0`, `cash = 22400`, and `capGrandfathered = true`.
  - `HardshipSettlementService` blocked `VFT` with `Grandfathered payroll cannot use hardship authority`, leaving `authorized relief = 0`, and `OffseasonClearanceService.markCleared` threw `DomainValidationException: financialTeamInvalid at offseasonClearance`.
  - Preserved in `t06a-telemetry.json` under `failedCareers`; not silently replaced.

## 3. Per-Season Transaction & Economic Matrix

| Career (Seed) | Season | Trades | Champion | Std Players (Start→End) | Contracts (Start→End) | Over-Cap Teams | Max R1 Picks | Zero-R1 Teams | Reg Season (ms) | Markets (ms) | Post+Roll (ms) |
|---|---|---:|---|---|---|---|---:|---:|---:|---:|---:|
| `Career-Playoff` (`61002`) | S1 | 2 | `team-8` | 420→420 | 448→448 | 1→1 | 4→4 | 0→0 | 150,562 | 22,557 | 11,829 |
| `Career-Playoff` (`61002`) | S2 | 1 | `team-22` | 425→425 | 466→466 | 0→0 | 4→4 | 0→0 | 311,008 | 28,284 | 31,574 |
| `Career-Playoff` (`61002`) | S3 | 4 | `team-29` | 420→420 | 496→496 | 0→0 | 4→4 | 0→0 | 189,064 | 32,092 | 10,856 |
| `Career-PlayIn` (`61003`) | S1 | 2 | `team-29` | 420→420 | 446→446 | 1→1 | 4→4 | 0→0 | 147,900 | 30,274 | 11,627 |
| `Career-PlayIn` (`61003`) | S2 | 0 | `team-29` | 424→424 | 464→464 | 0→0 | 4→4 | 0→0 | 140,635 | 31,329 | 11,275 |
| `Career-PlayIn` (`61003`) | S3 | 4 | `team-28` | 420→420 | 489→489 | 0→0 | 4→5 | 0→0 | 163,599 | 36,938 | 10,576 |
| `Career-Tanking` (`61004`) | S1 | 1 | `team-28` | 420→420 | 449→449 | 1→1 | 4→4 | 0→0 | 146,467 | 31,599 | 10,865 |
| `Career-Tanking` (`61004`) | S2 | 2 | `team-28` | 423→423 | 465→465 | 0→0 | 4→5 | 0→0 | 136,537 | 35,347 | 11,588 |
| `Career-Tanking` (`61004`) | S3 | 1 | `team-29` | 420→420 | 495→495 | 0→0 | 4→4 | 0→0 | 147,925 | 37,525 | 10,056 |

- **Trades per season:** min `0`, max `4`, median `2`, mean `1.889` (`17` total across `9` seasons; `1` zero-trade season).
- **Markets:** `54` processed, `37` zero-transaction markets (`68.5%`), `17` active markets (`31.5%`, `1` trade each).
- **Asset & Financial Integrity:** Zero human trades (`team-1 = 0`), zero lost/duplicated standard players or contracts, zero teams with `0` future first-round picks (100% Stepien compliance), `maxFirstRoundPicksOwned <= 5`, and `0–1` over-cap teams.

## 4. Market Funnel, Acceptance & Rejection Telemetry (54 Markets)

- **Candidate Generation:** `8,524` generated packages (`7,579` opportunity-driven = `88.9%`, `945` needs-driven = `11.1%`), `8,071` unique packages, `648` shortlisted (`12/market`).
- **Template Mix (of `8,524` generated):**
  - `playerForPlayer`: `7,190` (`84.3%`)
  - `playerAndFuturePickForPlayer`: `1,150` (`13.5%`)
  - `playerForMultipleFuturePicks`: `165` (`1.9%`)
  - `playerForFutureSecondRoundPick`: `19` (`0.2%`)
- **Initial Shortlist Evaluations (`648` proposals):**
  - Structurally legal: `624/648` (`96.3%`); structurally rejected: `24/648` (`3.7%`).
  - Initiator accepted: `294/648` (`45.4%`).
  - Counterparty accepted: `151/648` (`23.3%`).
  - Bilateral accepted: `36/648` (`5.6%`).
  - Executed: `17` (`0` execution rejections; `19` skipped by franchise/market limits; `0` reevaluations needed).
- **Side-Level Rejection Reasons (across `648` shortlist evaluations = `1,296` team-side evaluations):**
  - `insufficientValue`: `501`
  - `eliteReplacement`: `209`
  - `guaranteeBurden`: `93`

## 5. Strategy Behavior & Franchise Participation

- **Executed Trade Strategy Pairs (`17` trades):**
  - `middle <-> rebuilding`: `11` (`64.7%`)
  - `middle <-> middle`: `3` (`17.6%`)
  - `contending <-> middle`: `1` (`5.9%`)
  - `contending <-> rebuilding`: `1` (`5.9%`)
  - `rebuilding <-> rebuilding`: `1` (`5.9%`)
- **Franchise Participation (`29` AI franchises across `9` seasons):**
  - Completed trades per AI franchise: min `0`, max `5`, median `1`; `8/29` franchises (`27.6%`) executed `0` trades across all 9 seasons.
  - Contending franchises appeared in only `2/17` (`11.8%`) executed trades despite representing `432/1,566` (`27.6%`) of AI team-market observations.

## 6. Confirmed Baseline Problems & T06B Recommendations

1. **Confirmed Problem 1 — `eliteReplacement` blocks high-margin mutually beneficial trades:** In `t06a-engine-comparison.md` (`T06A-CASE-4`, `T06A-CASE-5`, `T06A-CASE-6`), counterparties scored `+22` to `+34` above threshold while initiators scored `+8` to `+23` above threshold, yet all three were rejected by `eliteReplacement`. Moreover, `209` side-level rejections came from `eliteReplacement` alone.
2. **Confirmed Problem 2 — Contender under-participation (`2/17` trades) and generator template skew:** `84.3%` of generated candidates are `playerForPlayer` (`88.9%` opportunity-driven), while contenders rarely find executable pick-for-player upgrades (`playerAndFuturePickForPlayer` = `13.5%`, `playerForFutureSecondRoundPick` = `0.2%`).
3. **Confirmed Problem 3 — Pre-existing Season 1 `capGrandfathered` hardship deadlock (`seed=61001` `VFT`):** An AI team starting with `12` standard players and `capGrandfathered = true` (`capRoom = -300`) cannot clear offseason because `HardshipSettlementService` blocks grandfathered payrolls from minimum-deal relief. (Separate from T06B trade balancing, should be tracked as an offseason readiness fix.)
4. **Confirmed Problem 4 — Late-season market latency:** Native Windows AOT mean market time rises from `2.58 s` (Rounds `10, 20`) to `7.95 s` (Rounds `50, 55`), averaging `5.30 s` (`median 4.82 s`).

**T06B Recommendations:**
- Review `eliteReplacement` trigger thresholds/exemptions when incoming positional/draft value yields large positive valuation margins.
- Improve contender-targeted candidate generation (`needsDriven` pick+player packages and second-round compensation) rather than lowering overall thresholds globally.
- Track the `seed=61001` `VFT` grandfathered-payroll hardship deadlock separately before expanding multi-season contender cohorts.

## 7. Artifacts Generated

- [t06a_economic_baseline.dart](file:///e:/ballgorithm-dev/packages/simulation_core/tool/t06a_economic_baseline.dart)
- [t06a-telemetry.json](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-telemetry.json)
- [t06a-blind-cases.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-blind-cases.md)
- [t06a-engine-comparison.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-engine-comparison.md)
- [t06a-economic-baseline.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-economic-baseline.md)
- [t06a-acceptance-report.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-acceptance-report.md)
