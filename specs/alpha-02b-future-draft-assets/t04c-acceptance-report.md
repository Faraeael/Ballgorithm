# ALPHA-02B-T04C — Production TradeValuation v2 Activation, Quote Integrity, and Acceptance Report

**Verdict:** **GO for ALPHA-02B-T04 publication and ALPHA-02B-T05 UI integration**  
**Branch:** `feat/m009-t05c-a-season-history`  
**Published Baseline HEAD:** `7c694a3638f741dbf80c23da39d4184f88a2e756` (`feat(trades): add future pick transactions and Stepien validation`)  
**Workspace:** `E:\ballgorithm-dev`  
**Production Schema:** `v31` preserved (zero schema migrations; no `v32`)  
**Production Valuation Contract:** `TradeValuationService.currentValuationVersion == 2`, `TradeValuationService.currentBalancingRevision == 2` (`candidateV2BalancingRevision == 2`; historical v1 preserved in `TradeValuationService.evaluateLegacyV1`)  
**Paid JEV Usage:** `0` calls during T04C

---

## 1. Authorized Production Changes

1. **Canonical Balanced TradeValuation v2 Activation (`packages/simulation_core/lib/src/career/trade_valuation.dart`):**
   - Switched `TradeValuationService.currentValuationVersion` from `1` to `2` (`candidateV2ValuationVersion`) and introduced `currentBalancingRevision = 2` (`candidateV2BalancingRevision`) alongside `TradeValuation.balancingRevision` (`2` for canonical v2, `0` for legacy v1).
   - Updated `TradeValuationService.evaluate(before, proposal, after)` to delegate uniformly across **all** legal proposals (player-only, materialized pick, future pick, unsigned draft rights, mixed packages) to `diagnoseV2(before, proposal, after, evaluatingTeamId: aiTeamId).valuation`.
   - Retained untouched legacy v1 in `TradeValuationService.evaluateLegacyV1` (`legacyV1ValuationVersion = 1`) with its `UnsupportedError` guard on future-pick proposals.
   - Zero balancing coefficients, piecewise curve bounds (`36..88`, `[24, 68]`, `[4, 11]`), Empirical Bayes `K = 24` weights, or adaptive `strategyV2ForTeam` logic were modified.

2. **Quote Metadata, State Fingerprint, and Fail-Closed Execution (`packages/simulation_core/lib/src/career/trade_api.dart`):**
   - Added `enum TradeQuoteRejectionReason`, `typedef TradeQuoteCareerContext`, `TradeOfferQuote.forTesting`, and optional `TradeQuoteRejected.quoteRejectionReason`.
   - Extended `TradeOfferQuote` with ephemeral metadata (`valuationVersion`, `balancingRevision`, `proposalId`, `initiatingFranchiseId`, `counterpartyFranchiseId`, `careerContext`, `stateFingerprint`, and private `_authenticProductionQuote`).
   - Added `TradeOfferService.counterpartyFor`, `canonicalProposalDigest`, and deterministic SHA-256 `stateFingerprint` covering:
     - Trade window & phase blockers (`TradeWindowService.evaluate`, `currentYear`, `phase`, `completedRounds`, draft completion/active-draft markers, `rookieSigningLedger.contracts`, `pendingRights`, `emergencyOffers`, `AcquisitionOrigin.hardship`).
     - Complete `futureDraftPicks`, current `draftOrder`, and relevant `draftRights`.
     - Transacting teams' rosters, contracts, finances, guaranteed liabilities, and same-season `tradeHistory`.
     - League-wide 30-team competitive ranking & strategy state (`priorStandings`, `liveStandings`, `standardPlayers`/`twoWayPlayers` strengths, `projectTeamRanks`, and `strategyV2ForTeam` across all 30 franchises, including third-party teams).
   - Enforced the 10-step live revalidation pipeline in `TradeOfferService.executeAccepted`:
     1. `valuationVersion` & `balancingRevision` match active production constants.
     2. `_authenticProductionQuote` flag verification (rejects forged external quotes).
     3. Accepted status & non-null accepted valuation matching quote metadata.
     4. `proposalId` & `identical(proposal, quote._proposal)` check.
     5. Initiating & counterparty franchise match (`counterpartyFor`).
     6. `career.id` match.
     7. Authoritative `stateFingerprint` check (evaluated before `!identical(current, quote._career)` so live career progression surfaces `staleStateFingerprint` cleanly).
     8. `careerContext` + `!identical(current, quote._career)` reload protection (`careerMismatch` when identical JSON is reloaded from disk).
     9. Live `evaluate(current, proposal)` re-evaluation confirming acceptance under live v2 rev 2 rules.
     10. Fresh `PlayerTradeService.buildCandidate` construction & atomic execution without mutating prior state on rejection.

3. **Controller Integration (`lib/features/career/career_controller.dart`):**
   - Updated `GmCareerController.executeTrade` to forward `recoveryRequired: _draftRecoveryRequired` into `TradeOfferService.executeAccepted` and attach `quoteRejectionReason: TradeQuoteRejectionReason.liveValidationRejected` on closed-window rejections.

---

## 2. Policy Coherence & Intentional v1-vs-v2 Differences

- **Non-user counterparty policy preserved:** `TradeOfferService.counterpartyFor` continues requiring exactly one human-controlled franchise and one AI counterparty. AI-to-AI proposals throw `ArgumentError` in both `TradeOfferService.evaluate` and `TradeOfferService.executeAccepted`.
- **No asset-class v1/v2 branching:** All legal trade packages (players, materialized picks, future picks, draft rights, mixed) evaluate through canonical v2 rev 2.
- **Documented v1-vs-v2 policy differences:**
  1. Incoming R2 picks apply sorted `[100, 60, 30, 0]%` diminishing returns instead of flat `100%`.
  2. Outgoing multi-R1 packages apply `+ceil(15% * (k - 1))` outgoing surcharge for `k >= 2` R1 picks.
  3. Standings ranking uses continuous `K = 24` Empirical Bayes blending across `regularSeason`, `playIn`, and `playoffs` when `completedRounds > 0`, paired with adaptive `strategyV2ForTeam` (`< 20` rounds extreme-reversal clamping) instead of static v1 `strategyForTeam`.
  4. Rebuilding `eliteReplacement` accepts incoming R1 totals `>= 90` (`draft >= 80 && capRelief >= 800`) alongside materialized top-5 picks.
  5. Every active quote carries `valuationVersion == 2`, `balancingRevision == 2`, and `stateFingerprint`.

---

## 3. Updated Gated Tests & New T04C Coverage

### Previously Gated Tests Updated to Active Production v2 Rev 2
Only assertions specifically verifying the historical `UnsupportedError` / `valuationVersion == 1` future-pick production gate were updated (with zero weakening of legality, Stepien, conservation, recovery, or negative assertions; legacy v1 gate behavior remains asserted via `evaluateLegacyV1`):

- `packages/simulation_core/test/career/alpha_02b_t03_future_pick_trade_test.dart`
- `packages/simulation_core/test/career/alpha_02b_t04a_valuation_v2_test.dart`
- `packages/simulation_core/test/career/alpha_02b_t04b_balancing_validation_test.dart`
- `test/alpha_02b_t03_persistence_recovery_test.dart`

### New T04C Verification Suites
- `packages/simulation_core/test/career/alpha_02b_t04c_production_activation_test.dart` (`5` tests):
  - Uniform v2 rev 2 activation across all asset classes & v1-vs-v2 behavioral audit.
  - Non-user counterparty enforcement & AI-to-AI rejection.
  - Full stale/forged quote invalidation matrix (R9->R10, R10->R11, ordinary rounds, live standings, slump strategy shift, third-party pre-season roster & mid-season standings changes, future/materialized/player ownership changes, guaranteed liabilities `Year 2`, contract salary edit, draft completion/replenishment, identical disk reload `careerMismatch`, career ID swap, R55->R56 deadline close, Y2 rollover, tampered version/revision/proposal/franchise/forged quote, `draftStarted`, `commandInProgress`).
  - All 6 production package classes (`pick-only future`, `player + future`, `materialized + future`, `multi-year Stepien replacement`, `R2 diminishing-returns`, `contender multi-R1 surcharge`) + canonical conservation/reconciliation.
  - Benchmark exploit & buyer-safeguard protection (`A1, C4, E2, E4, F1, F4`, `B2` seller vs buyer).
- `test/alpha_02b_t04c_controller_e2e_test.dart` (`2` tests):
  - `FileGmCareerStorage` fault-injected failed save on mixed future-pick trade -> recovery lock -> reload -> stale quote rejection -> fresh quote execution -> cold restart -> replay block.
  - End-to-end 3-season controller lifecycle (`Y1` future pick acquisition via `evaluateTrade`/`executeTrade` -> save/reload -> Y1 archive & rollover -> `Y2` controller retransfer & anti-retrade block -> Y2 archive & rollover -> `Y3` controller materialized R2 trade -> Y3 draft completion verifying final owner `DraftSelection`/`DraftRights` & Y1/Y2 archive digest parity).

---

## 4. T04B Reporting Reconciliations

1. **Standings Transition Cohort Reconciliation (`t04b-quantitative-diagnostics.json` vs `t04b-balancing-report.md` §3):**
   - Authoritative pre-balancing data in `specs/alpha-02b-future-draft-assets/t04b-quantitative-diagnostics.json` records `aggregate_R9_to_R10` (`maxRankShift: 27`, `medianRankShift: 10`, `maxY1R1Delta: 34`, `medianY1R1Delta: 16`, `legalTradeDecisionFlips: 17` out of `145`) and `aggregate_R10_to_R11` (`maxRankShift: 14`, `medianRankShift: 13`, `maxY1R1Delta: 34`, `medianY1R1Delta: 16`, `legalTradeDecisionFlips: 25` out of `145`, both under static strategy).
   - Post-balancing `specs/alpha-02b-future-draft-assets/t04b-balancing-comparison.json` records `0 / 145` for both `projectionOnlyFlips` and `endToEndFlips` across `R9 -> R10` and `R10 -> R11` on the 5 baseline seeds, and `3 / 116` (`projectionOnlyFlips`) / `4 / 116` (`endToEndFlips`) on both `R9 -> R10` and `R10 -> R11` across the 4 fresh holdout seeds (`618033, 135791, 246802, 888777`). `t04b-balancing-report.md` §3's compact summary column merged `17 / 145` and `25 / 145` into the `R9 -> R10` column; `t04b-quantitative-diagnostics.json` remains authoritative and unmodified.
2. **Piecewise Future R1 Curve Notation (`trade_valuation.dart` vs `t04b-balancing-comparison.json`):**
   - `t04b-balancing-comparison.json` summary prose describes breakpoints `1..16`, `16..25`, `25..30`. Authoritative Dart implementation in `packages/simulation_core/lib/src/career/trade_valuation.dart` evaluates `projectedRank <= 16 ? 36 + ((projectedRank - 1) * 12) ~/ 15 : projectedRank <= 25 ? 48 + ((projectedRank - 16) * 22) ~/ 9 : 70 + ((projectedRank - 25) * 18) ~/ 5`, which is strictly unambiguous and continuous at knots `16 -> 48` and `25 -> 70`.
3. **Benchmark Case Label Correction (`t04b-balancing-report.md` §5 vs `valuation_benchmark_suite.dart`):**
   - In `packages/simulation_core/test/support/valuation_benchmark_suite.dart`:
     - `B1` is `'Contender asked to pay 3 future R1s for +3 starter upgrade'`.
     - `B2` is `'Contender pays 2 spaced R1s + veteran starter for 26yo OVR-89 star'`.
     - `C4` is `'Four second-round picks offered for one y+2 middle-tier R1'` (blocked by `100/60/30/0%` incoming R2 diminishing returns).
   - `t04b-balancing-report.md` §5 misattributed the `4 x R2` / `5 x R2` descriptions to `B1`/`B2`; the actual multi-R2 spam safeguard benchmark case is `C4`. All immutable T04B reference files remain preserved verbatim.

---

## 5. Immutability & Deliverable SHA-256 Digests

| Artifact / Deliverable | Status | SHA-256 |
|---|---|---|
| `packages/simulation_core/lib/src/career/trade_valuation.dart` | Modified (T04C) | `99D88DCFBF775842627E5EC3F162169A43F9AA57187EA0D87F788C46352512D7` |
| `packages/simulation_core/lib/src/career/trade_api.dart` | Modified (T04C) | `B73C63F9C445B4413BA00BF0E86313548FD395AE5A35F7D60128CE04D5D16549` |
| `lib/features/career/career_controller.dart` | Modified (T04C) | `9D6F7D5842B0615CC9C8CAA7FCECC1B696792D20505268360BAA0D565FF10F20` |
| `specs/alpha-02b-future-draft-assets/spec.md` | Modified (§6) | `F97738CAD06C7B2C9A38DC38A4490F4793EC7D4B11D1C057AEDD23B140837616` |
| `specs/alpha-02b-future-draft-assets/valuation-benchmark-blind.json` | Immutable (Preserved) | `E3972BA017CBAC0928292C4F51E1DD63C2404A5F150DA95B54540CACC5762905` |
| `specs/alpha-02b-future-draft-assets/valuation-benchmark-engine-results.json` | Immutable (Preserved) | `AC69ECCA61CF605D62C497992E40DE43E80420B704B7A1A19277376BB440BDFE` |
| `specs/alpha-02b-future-draft-assets/valuation-benchmark-judge-prompt.md` | Immutable (Preserved) | `4C521B15483F7A8D66A7094D39E1A75443A2A407C0DE7A6C21859FAD702DE400` |
| `specs/alpha-02b-future-draft-assets/t04b-independent-evaluation-results.json` | Immutable (Preserved) | `47813D3E3291996F70769AA83166929B8C4CFB7D42B6B0A5538BB76DB99698E7` |
| `specs/alpha-02b-future-draft-assets/t04b-quantitative-diagnostics.json` | Immutable (Preserved) | `99334F3716477F565AA91D2DE7E73BB9CF168E8C6D2D37EDBF7BBA263A148EBB` |
| `specs/alpha-02b-future-draft-assets/t04b-balancing-comparison.json` | Immutable (Preserved) | `F89686A1E861507DE719C2FCBF5F1B1B6DD6F8B2D3BF8A927197BAD17469E563` |

---

## 6. Verification Ledger (Post Final Code & Spec Edit)

| Check / Scope | Environment / Command | Result |
|---|---|---|
| Core T04C unit/integration suite | `packages/simulation_core`: `dart test -r expanded test/career/alpha_02b_t04c_production_activation_test.dart` | **PASS (`5 passed, 0 failed`)** |
| Core T04A valuation v2 suite | `packages/simulation_core`: `dart test test/career/alpha_02b_t04a_valuation_v2_test.dart` | **PASS (`13 passed, 0 failed`)** |
| Core T04B diagnostics & balancing | `packages/simulation_core`: `dart test test/career/alpha_02b_t04b_diagnostics_test.dart test/career/alpha_02b_t04b_balancing_validation_test.dart` | **PASS (`4 passed, 0 failed`)** |
| Core T03 future-pick trade suite | `packages/simulation_core`: `dart test test/career/alpha_02b_t03_future_pick_trade_test.dart` | **PASS (`8 passed, 0 failed`)** |
| Core T01/T02 lifecycle & rollover | `packages/simulation_core`: `dart test` (`t01` + `t02`) | **PASS (`4` + `7` = `11 passed, 0 failed`)** |
| Core M012 trade suites | `packages/simulation_core`: `dart test` (`m012_trade_valuation`, `m012_player_trade`, `m012_draft_trade`) | **PASS (`10` + `13` = `23 passed, 0 failed`)** |
| Core ALPHA-02A deadline & stints | `packages/simulation_core`: `dart test test/career/alpha_02a_regular_season_trade_test.dart` | **PASS (`6 passed, 0 failed`)** |
| **Full `simulation_core` suite** | `packages/simulation_core`: `dart test` | **PASS (`1,182 passed, 0 failed, 0 skipped`)** |
| **Full Flutter non-endurance suite** | Repo root: `flutter test --concurrency=1 --exclude-tags endurance` | **PASS (`391 passed, 0 failed`; 4 endurance tests excluded)** |
| Post-restore targeted Flutter checks | Repo root: `flutter test --concurrency=1` (`playoff_slate_controller_optimization` [10], `alpha_02b_t04c_controller_e2e` [2], `alpha_02b_t03_persistence_recovery` [2], `alpha_02b_t02_persistence_recovery` [2], `m012_trade_controller` [4], `m012_trade_ui` [8], `alpha_02a_trade_deadline_ui` [3], `alpha_02a_player_stints` [1]) | **PASS (`32 passed, 0 failed`)** |
| Core formatting & analysis | `packages/simulation_core`: `dart format --output=none --set-exit-if-changed lib test`; `dart analyze` | **PASS (`275 files, 0 changed`; `No issues found!`)** |
| Flutter analysis & touched formatting | Repo root: `flutter analyze`; `dart format --output=none --set-exit-if-changed lib test/alpha_02b_t02_persistence_recovery_test.dart test/alpha_02b_t03_persistence_recovery_test.dart test/alpha_02b_t04c_controller_e2e_test.dart` | **PASS (`No issues found!`; `60 files, 0 changed`)** |
| Git patch hygiene | `git diff --check` | **PASS (exit 0)** |
| Excluded `endurance` suite | Explicitly excluded per authorization (`1` in `test/t05c_d3a_multiseason_endurance_test.dart`, `3` in `test/t08h_p2_active_human_diagnostics_test.dart`) | **NOT RUN (Authorized Exclusion)** |

---

## 7. Out-of-Scope Deferrals & Next Gate

- **Explicitly deferred (NOT started):** ALPHA-02B-T05 Flutter UI (`Draft Assets` screen / future-pick selection controls in Trade Center), AI-to-AI trading, pick protections/swaps, 3-team trades, career schema `v32`, and paid JEV calls.
- **Worktree hygiene note:** Pre-existing unrelated local untracked items (`.agents/`, `skills-lock.json`, `specs/008-30-team-league/t08g-p1-allocation-current.md`) remain preserved untouched; an incidental auto-format on `test/playoff_slate_controller_optimization_test.dart` was reverted cleanly and re-verified (`10/10` passed).
- **Recommended Next Action:** Owner review & publication authorization for ALPHA-02B-T04, followed by separate authorization for ALPHA-02B-T05 UI integration.
