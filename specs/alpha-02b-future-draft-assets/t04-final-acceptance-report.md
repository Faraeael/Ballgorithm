# ALPHA-02B-T04-F — Consolidated TradeValuation v2 Final Acceptance and Publication Report

**Final Audit Verdict:** **PASS — GO for ALPHA-02B-T04 Publication and ALPHA-02B-T05 UI Integration**  
**Branch:** `feat/m009-t05c-a-season-history`  
**Prior Published Baseline:** `7c694a3638f741dbf80c23da39d4184f88a2e756` (`feat(trades): add future pick transactions and Stepien validation`)  
**Workspace:** `E:\ballgorithm-dev`  
**Production Career Schema:** `v31` preserved (`no schema v32`)  
**Production Valuation Policy:** Canonical `valuationVersion = 2`, `balancingRevision = 2` (`TradeValuationService.currentValuationVersion == 2`, `TradeValuationService.currentBalancingRevision == 2`)  
**Legacy Reference Valuation:** `TradeValuationService.evaluateLegacyV1` (`legacyV1ValuationVersion = 1`)  
**Paid JEV Usage:** `0` calls in T04C and T04-F

---

## 1. Consolidated T04A–T04C Deliverables & Integrity Verification

### Production Source Changes (3 files; unmodified since full-suite validation)
- `packages/simulation_core/lib/src/career/trade_valuation.dart` (`SHA-256: 99D88DCFBF775842627E5EC3F162169A43F9AA57187EA0D87F788C46352512D7`)
- `packages/simulation_core/lib/src/career/trade_api.dart` (`SHA-256: B73C63F9C445B4413BA00BF0E86313548FD395AE5A35F7D60128CE04D5D16549`)
- `lib/features/career/career_controller.dart` (`SHA-256: 9D6F7D5842B0615CC9C8CAA7FCECC1B696792D20505268360BAA0D565FF10F20`)

### Governing Specification & Acceptance Records
- `specs/alpha-02b-future-draft-assets/spec.md` §6 updated for canonical active v2 rev 2 and quote/fingerprint revalidation (`SHA-256: F97738CAD06C7B2C9A38DC38A4490F4793EC7D4B11D1C057AEDD23B140837616`)
- `specs/alpha-02b-future-draft-assets/t04b-pilot-review.md`
- `specs/alpha-02b-future-draft-assets/t04b-balancing-report.md` (`SHA-256: DEEDD9CC205C6CE9749E5FD07CD839F496184C66E9A37D0BB43DD9D92908B164`)
- `specs/alpha-02b-future-draft-assets/t04c-acceptance-report.md`
- `specs/alpha-02b-future-draft-assets/t04-final-acceptance-report.md` (this final release document)

### Tests, Support Utilities & Preserved Benchmark / JEV Evidence
- Modified regression tests (2 files):
  - `packages/simulation_core/test/career/alpha_02b_t03_future_pick_trade_test.dart`
  - `test/alpha_02b_t03_persistence_recovery_test.dart`
- New T04A–T04C test suites & deterministic support helpers (7 files):
  - `packages/simulation_core/test/career/alpha_02b_t04a_valuation_v2_test.dart`
  - `packages/simulation_core/test/career/alpha_02b_t04b_diagnostics_test.dart`
  - `packages/simulation_core/test/career/alpha_02b_t04b_balancing_validation_test.dart`
  - `packages/simulation_core/test/career/alpha_02b_t04c_production_activation_test.dart`
  - `packages/simulation_core/test/support/t04b_balancing_helper.dart`
  - `packages/simulation_core/test/support/t04b_diagnostics_helper.dart`
  - `packages/simulation_core/test/support/valuation_benchmark_suite.dart`
  - `test/alpha_02b_t04c_controller_e2e_test.dart`
- Preserved immutable pre-balancing & balancing evidence + JEV Playground inputs (`jev-playground/*`, verified unmodified):
  - `specs/alpha-02b-future-draft-assets/valuation-benchmark-blind.json` (`SHA-256: E3972BA017CBAC0928292C4F51E1DD63C2404A5F150DA95B54540CACC5762905`)
  - `specs/alpha-02b-future-draft-assets/valuation-benchmark-engine-results.json` (`SHA-256: AC69ECCA61CF605D62C497992E40DE43E80420B704B7A1A19277376BB440BDFE`)
  - `specs/alpha-02b-future-draft-assets/valuation-benchmark-judge-prompt.md` (`SHA-256: 4C521B15483F7A8D66A7094D39E1A75443A2A407C0DE7A6C21859FAD702DE400`)
  - `specs/alpha-02b-future-draft-assets/t04b-independent-evaluation-results.json` (`SHA-256: 47813D3E3291996F70769AA83166929B8C4CFB7D42B6B0A5538BB76DB99698E7`)
  - `specs/alpha-02b-future-draft-assets/t04b-quantitative-diagnostics.json` (`SHA-256: 99334F3716477F565AA91D2DE7E73BB9CF168E8C6D2D37EDBF7BBA263A148EBB`)
  - `specs/alpha-02b-future-draft-assets/t04b-balancing-comparison.json` (`SHA-256: F89686A1E861507DE719C2FCBF5F1B1B6DD6F8B2D3BF8A927197BAD17469E563`)
  - `specs/alpha-02b-future-draft-assets/jev-playground/jev-{batch-01..04,calibration-a1,pilot,targeted-{a3,b3,c2,d3,e1,e4,f4}}-{questions,state}.json`
- Unrelated items preserved untouched outside staging/commit: `.agents/`, `skills-lock.json`, `specs/008-30-team-league/t08g-p1-allocation-current.md`. Incidental formatting on `test/playoff_slate_controller_optimization_test.dart` was reverted cleanly and confirmed unchanged.

---

## 2. Independent Evaluation Limitations & Balancing Summary

### Independent JEV Limitations (Preserved Distinction from Engine Output)
- Manual JEV Playground pilot (`jev-pilot`: `A1`, `F1`) averaged `32.5%` confidence and misclassified deterministic Stepien control `F1` (`6%` on `ILLEGAL_STEPIEN` vs `43%` / `43%` split). Deterministic rules (`Stepien`, ownership, cap/cash/roster rules, anti-retrade, window locks) are strictly governed by deterministic code, never LLM probabilities.
- Reduced `A1` calibration averaged `56.67%` reported confidence across matching merit/fairness questions; the 8-case legal targeted suite averaged `46.58%` confidence across all 24 questions (`45.14%` on the 7 new cases).
- JEV judgments are non-authoritative independent priors stored verbatim in `t04b-independent-evaluation-results.json` and `t04b-pilot-review.md`; no probabilities were interpolated and historical reference files were not regenerated after v2 activation.

### Accepted Balancing Revision (`balancingRevision == 2`)
- **Smooth 3-segment piecewise integer `baseR1(r)`:** `<= 16: 36 + ((r - 1) * 12) ~/ 15`, `<= 25: 48 + ((r - 16) * 22) ~/ 9`, `<= 30: 70 + ((r - 25) * 18) ~/ 5` (`[36, 88]`, continuous at knots `16 -> 48` and `25 -> 70`; `0` monotonicity violations; `0` silent `[24, 68]` clamps across all 120 `(r, y)` cells; `maxAdjY1Diff` reduced `18 -> 3`).
- **Continuous Empirical Bayes standings projection (`projectTeamRanks`):** `K = 24` shrinkage over synthetic `[250..750]` prior win scale whenever `regularSeasonState != null && completedRounds > 0` across `regularSeason`, `playIn`, and `playoffs`. Baseline 5-seed `R9->R10` / `R10->R11` flips dropped `17/145` & `25/145` -> `0/145`; fresh unseen 4-seed holdout (`618033, 135791, 246802, 888777`) showed `3/116` projection-only and `4/116` end-to-end flips.
- **Adaptive v2 strategy (`strategyV2ForTeam`):** `<= 8 contending`, `9..20 middle`, `>= 21 rebuilding` with `< 20` rounds extreme-reversal clamping (`contending <-> rebuilding -> middle`), preserving static `strategyForTeam` for `evaluateLegacyV1`.
- **Reconciled T04B documentation facts** (preserved in `t04c-acceptance-report.md` §4): pre-balancing `17/145` is `R9->R10` and `25/145` is `R10->R11` (`t04b-quantitative-diagnostics.json`); `C4` is the `Four second-round picks offered for one y+2 middle-tier R1` multi-R2 safeguard case whereas `B1` (`3 future R1s for +3 wing`) and `B2` (`2 spaced R1s + vet starter for OVR-89 star`) are separate R1 scenarios.

---

## 3. Canonical Production Valuation Policy

- **Uniform v2 rev 2 across all 5 asset classes:** `TradeValuationService.evaluate` and `TradeOfferService.evaluate` route every legal trade package — **player-only**, **materialized-pick**, **future-pick**, **draft-rights**, and **mixed packages** — through `TradeValuationService.diagnoseV2(..., evaluatingTeamId: aiId).valuation` (`valuationVersion == 2`, `balancingRevision == 2`).
- Verified in `alpha_02b_t04c_production_activation_test.dart`: adding or removing a low-value `Y+4 R2` pick leaves `basketball`, `control`, and `finance` components identical and adjusts only `draft` points under the same v2 rev 2 path.
- `TradeValuationService.evaluateLegacyV1` (`valuationVersion == 1`) is retained solely as a diagnostic/regression reference; normal production quotation/execution never routes through `evaluateLegacyV1` or triggers its future-pick `UnsupportedError`.
- Non-user AI counterparty policy remains authoritative (`TradeOfferService.counterpartyFor`): human-controlled franchises retain unilateral initiation/confirmation; AI-to-AI proposals throw `ArgumentError` (via `evaluate` / `PlayerTradeService.buildCandidate` `invalidFranchises`); all safeguards (`missingNaturalPosition`, `eliteReplacement`, `guaranteeBurden`, `stepienRule`, `[100, 60, 30, 0]%` R2 diminishing returns, `+ceil(15%*(k-1))` outgoing multi-R1 surcharge, same-season `alreadyTraded`) remain active.

---

## 4. Quote Authentication, Fingerprint Completeness & Lifecycle Audit

### `TradeOfferQuote` & `TradeOfferService.executeAccepted` Contract
Every `TradeOfferQuote` embeds ephemeral non-serialized metadata:
- Private `_authenticProductionQuote` flag (rejects `forgedOrUnverifiedQuote`).
- `valuationVersion == 2` and `balancingRevision == 2` checks (`unsupportedValuationVersion`, `outdatedBalancingRevision`).
- `proposalId` (`canonicalProposalDigest(proposal)`) AND strict `identical(proposal, quote._proposal)` (`proposalMismatch`).
- `initiatingFranchiseId` and `counterpartyFranchiseId` (`franchiseMismatch`).
- `careerContext` (`careerId`, `seasonYear`, `phase`, `expectedTradeCount`) AND strict `identical(current, quote._career)` (`careerMismatch`).
- Authoritative 64-char SHA-256 `stateFingerprint` checked **before** `!identical(current, quote._career)` so live career state divergence always surfaces `staleStateFingerprint`, while same-JSON disk reload surfaces `careerMismatch`.
- Final live `TradeOfferService.evaluate(current, proposal, ...)` + `PlayerTradeService.buildCandidate` revalidation (`liveValidationRejected`).

### 10-Case Lifecycle Verification Matrix
| # | Scenario | Observed Outcome | Rejection Reason |
|---:|---|---|---|
| 1 | Original accepted quote with unchanged `career` & `proposal` instances | **Executes atomically once** | — |
| 2 | Equivalent `PlayerTradeProposal` reconstructed as a new object (same fields & `proposalId`) | **Rejected** (`TradeQuoteRejected`) | `proposalMismatch` (**T05 integration constraint**) |
| 3 | Identical career state reconstructed via `GmCareerCodec.decode(encode(c))` (disk reload) | **Rejected** (`TradeQuoteRejected`) | `careerMismatch` |
| 4 | Career replaced with another `career.id` | **Rejected** (`TradeQuoteRejected`) | `careerMismatch` |
| 5 | Changed standings / rounds (`R2->R3`, `R9->R10`, `R10->R11`, slump strategy flip) with unchanged assets | **Rejected** (`TradeQuoteRejected`) | `staleStateFingerprint` |
| 6 | Changed third-party franchise roster strength or mid-season standings | **Rejected** (`TradeQuoteRejected`) | `staleStateFingerprint` |
| 7 | Changed `valuationVersion` or `balancingRevision` | **Rejected** (`TradeQuoteRejected`) | `unsupportedValuationVersion` / `outdatedBalancingRevision` |
| 8 | Manually constructed / forged quote (`_authenticProductionQuote == false`) | **Rejected** (`TradeQuoteRejected`) | `forgedOrUnverifiedQuote` |
| 9 | Repeated execution of an already committed quote (both via returned career and via controller) | **Rejected** (`TradeQuoteRejected`) | `staleStateFingerprint` |
| 10 | Quote issued at R55 before R56 deadline closure | **Rejected** (`TradeQuoteRejected`) | `staleStateFingerprint` (`TradeOfferService`) / `liveValidationRejected` (`GmCareerController`) |

*(Strict `identical` checks are already satisfied by `lib/features/career/career_trade_screen.dart` via `_proposal`, `_quote`, and `identical(career, controller.career)`.)*

### Fingerprint Coverage Audit
Deterministic SHA-256 `stateFingerprint` covers all 12 required material dependencies: league-wide 30-team competitive projections (`projectTeamRanks`), prior & live standings, public roster strength across all 30 teams, adaptive `strategyV2ForTeam` inputs, transacting teams' player ownership & contract schedules, financial guarantees & liabilities & 5-year payrolls & debt, full 180/240 `futureDraftPicks` & 60 `draftOrder` picks & relevant `draftRights`, draft execution status/selections/rookie ledger/AI pending rights, same-season `tradeHistory` keys (`logicalPickId` included), `CareerTradeWindowPolicy.evaluate` (`commandInProgress` & `recoveryRequired`), career year/phase/offseason statuses, and active `valuationVersion`/`balancingRevision` + `proposalId`.

---

## 5. Diagnostic Performance Measurements (Desktop Dart VM JIT)

Measured on a freshly generated 30-team career (`seed = 20261028`) using 50 repeated iterations after cold invocation (all 4 proposals verified `TradeOfferStatus.legalAccepted`, `fpLen == 64`):

| Representative Proposal | `evaluate` Cold | `evaluate` Mean (50x) | `stateFingerprint` Cold | `stateFingerprint` Mean (50x) | `executeAccepted` Cold | `executeAccepted` Mean (50x) | Legacy `buildCandidate + V1` Mean (50x) |
|---|---:|---:|---:|---:|---:|---:|---:|
| `player_only` | `176.9 ms` | `103.5 ms` | `63.4 ms` | `52.9 ms` | `164.2 ms` | `146.7 ms` | `12.9 ms` |
| `materialized_pick` | `64.7 ms` | `66.5 ms` | `43.1 ms` | `45.4 ms` | `109.6 ms` | `120.6 ms` | `12.5 ms` |
| `future_pick` | `106.7 ms` | `76.1 ms` | `71.2 ms` | `62.0 ms` | `107.0 ms` | `151.4 ms` | `N/A` (gated in v1) |
| `mixed_multi_asset` | `143.1 ms` | `113.9 ms` | `91.8 ms` | `62.3 ms` | `122.3 ms` | `132.6 ms` | `N/A` (gated in v1) |

- **Explanation:** `stateFingerprint` evaluates `projectTeamRanks` across all 30 franchises, formats league-wide roster/pick JSON payloads, and hashes with SHA-256 (`~45–62 ms` warm); `executeAccepted` runs `stateFingerprint` once direct + once inside live `evaluate` revalidation (`~121–151 ms` warm) vs legacy `buildCandidate + evaluateLegacyV1` (`~13 ms` without fingerprinting or league-wide projections).
- **Assessment:** Triggered solely on explicit interactive UI preview/confirm taps (never inside simulation round loops), imposing ~`0.07–0.15 s` latency on desktop Dart VM JIT. Note these are diagnostic desktop JIT measurements, not mobile AOT/device guarantees; no caching defect or change is indicated.

---

## 6. Production Transaction Coverage Matrix

| # | Package Class | Domain Candidate | `TradeOfferService` | `GmCareerController` | Persistent Storage & Reload |
|---:|---|---|---|---|---|
| 1 | Player for future pick | **PASS** | **PASS** | **PASS** (`pkg_player_future`) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |
| 2 | Future pick for future pick | **PASS** | **PASS** | **PASS** (`pkg_future_for_future`, Y2 `ctrlY2`) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |
| 3 | Future R1 and R2 mixed package | **PASS** | **PASS** | **PASS** (`pkg_future_r1_r2`) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |
| 4 | Multiple future-pick package | **PASS** | **PASS** | **PASS** (`pkg_multi_future`, Y1 `ctrl`) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |
| 5 | Player and materialized-pick package | **PASS** | **PASS** | **PASS** (`pkg_player_mat`) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |
| 6 | Mixed player, materialized-pick, and future-pick package | **PASS** | **PASS** | **PASS** (`pkg_full_mixed`, Y3 `ctrlY3` bridge) | **PASS** (`FileGmCareerStorage` + `loadCareer`) |

Evidence spans `packages/simulation_core/test/career/alpha_02b_t03_future_pick_trade_test.dart`, `packages/simulation_core/test/career/alpha_02b_t04c_production_activation_test.dart`, `test/alpha_02b_t03_persistence_recovery_test.dart`, and `test/alpha_02b_t04c_controller_e2e_test.dart`.

---

## 7. Multi-Season Ownership Lineage Verification (`test/alpha_02b_t04c_controller_e2e_test.dart`)

The 3-season controller + `FileGmCareerStorage` E2E test continuously tracks the **exact same logical asset (`logicalPick:3:r1:team-5`)**:
1. **Year 1 Pre-Draft:** `team-1` acquires `team-5`'s Year-3 R1 via `ctrl.evaluateTrade` (v2 rev 2) and `ctrl.executeTrade`, persisted to disk and verified on cold reload (`ctrlReloadY1`).
2. **Year 1 Rollover -> Year 2:** Year-3 R1 remains owned by `team-1`; `futureDraftPicks.length == 180`; immutable Y1 archive written and digest matched.
3. **Year 2 Retransfer & Anti-Retrade:** `ctrlY2` lawfully transfers that exact `team-5` Year-3 R1 to `team-17`; immediate re-acquisition attempt in Year 2 rejects with `PlayerTradeRejection.alreadyTraded`.
4. **Year 2 Rollover -> Year 3 Materialization:** `logicalPick:3:r1:team-5` materializes in `y3Opening.draftOrder.round1Picks` with `currentOwnerTeamId == team-17`.
5. **Year 3 Materialized Transaction of the Same Asset + Draft Completion:** `ctrlY3` evaluates and executes acquiring **that exact materialized `materializedPick` (`team-5` Year-3 R1)** back to `team-1` (`_user`), persists and verifies ownership via `ctrlY3Reload.loadCareer`, then completes the Year 3 draft and asserts `DraftSelection.selectingTeamId == team-1`, `DraftRights.owningTeamId == team-1`, `futureDraftPicks.length == 240` (`[4, 5, 6, 7]`), `schemaVersion == 31`, and exact Y1/Y2 `SeasonArchiveCodec.digestOf` parity.

---

## 8. Existing Regression Test Integrity Audit

| File | Classification | Summary of Audit |
|---|---|---|
| `packages/simulation_core/test/career/alpha_02b_t03_future_pick_trade_test.dart` | Former gate replacement | Updated only lines 1012–1065 so active `TradeValuationService.evaluate` & `TradeOfferService.evaluate` assert `v2 rev 2` instead of `UnsupportedError`, while retaining `throwsUnsupportedError` assertions on `evaluateLegacyV1`. Zero Stepien/conservation/negative assertions altered. |
| `packages/simulation_core/test/career/alpha_02b_t04a_valuation_v2_test.dart` | Gate replacement + balanced values | Updated T04B-03B piecewise expectations and T04C uniform v2 assertions while preserving `evaluateLegacyV1` gate and reference checks. |
| `packages/simulation_core/test/career/alpha_02b_t04b_balancing_validation_test.dart` | Gate replacement | Verified `B2` / `A1` active quotes return `v2 rev 2` matching `diagnoseV2`. |
| `test/alpha_02b_t03_persistence_recovery_test.dart` | Gate replacement | Updated controller future-pick preview expectation from `UnsupportedError` to active legal v2 rev 2 `TradeOfferQuote`; recovery lock, mixed atomic persistence, and lineage assertions intact. |
| `m012_trade_*` & `alpha_02a_*` core/Flutter suites | Unmodified behavior preserved | All existing M012 (`23` core, `12` Flutter) and ALPHA-02A (`6` core, `4` Flutter) suites passed without any test modification. |
| `alpha_02b_t04c_*` (T04-F audit additions) | Additional integration assertions | Added explicit unsigned draft-rights v2 rev 2 assertion, reconstructed equivalent-proposal (`!identical`) `proposalMismatch` check, same-asset Y3 materialized bridge in `ctrlY3`, and all 6 package classes in `test/alpha_02b_t04c_controller_e2e_test.dart`. |

---

## 9. Exact Validation Ledger

### Production-Baseline Full Suites (Zero production code edited afterwards; attributed to identical SHA-256 production files)
- **Full `packages/simulation_core` (`dart test`):** **PASS (`1,182 passed, 0 failed, 0 skipped`)**
- **Full Flutter non-endurance (`flutter test --concurrency=1 --exclude-tags endurance`):** **PASS (`391 passed, 0 failed`; `4` `endurance` tests intentionally excluded: `1` in `test/t05c_d3a_multiseason_endurance_test.dart`, `3` in `test/t08h_p2_active_human_diagnostics_test.dart`)**

### Fresh Post-Audit Targeted Validation & Hygiene Checks
- `packages/simulation_core`:
  - `dart format --output=none --set-exit-if-changed lib test` -> **PASS (`275 files (0 changed)`)**
  - `dart analyze` -> **PASS (`No issues found!`)**
  - `dart test -r expanded test/career/alpha_02b_t04c_production_activation_test.dart test/career/alpha_02b_t04b_balancing_validation_test.dart` -> **PASS (`7 passed, 0 failed`: `5` T04C + `2` T04B balancing)**
- Repo Root (`E:\ballgorithm-dev`):
  - `dart format --output=none --set-exit-if-changed lib test/alpha_02b_t02_persistence_recovery_test.dart test/alpha_02b_t03_persistence_recovery_test.dart test/alpha_02b_t04c_controller_e2e_test.dart test/m012_trade_controller_test.dart test/m012_trade_ui_test.dart` -> **PASS (`62 files (0 changed)`)**
  - `flutter analyze` -> **PASS (`No issues found!`)**
  - `flutter test --concurrency=1 -r expanded test/alpha_02b_t04c_controller_e2e_test.dart test/m012_trade_controller_test.dart test/m012_trade_ui_test.dart test/alpha_02b_t03_persistence_recovery_test.dart` -> **PASS (`17 passed, 0 failed`: `3` T04C E2E + `4` M012 controller + `8` M012 UI + `2` T03 persistence recovery)**
  - `git diff --check` & `git diff --cached --check` -> **PASS (verified clean at staging gate)**
- **Excluded Suites:** `4` `endurance`-tagged Flutter tests intentionally excluded per authorization (reserved for T06).

---

## 10. ALPHA-02B-T05 UI Integration Handoff

Production interfaces available under `package:simulation_core/simulation_core.dart` and `lib/features/career/career_controller.dart`:

1. **Future Draft Inventory & Ownership:**
   - `career.futureDraftPicks` (`FutureDraftPickInventory`): `.picks`, `.draftYears`, `.pickFor(draftYear:, round:, originalOwnerTeamId:)`, `.forCurrentOwner(teamId)`, `.forOriginalOwner(teamId)`, `.forDraftYear(year)`.
   - Each `FutureDraftPick` exposes `draftYear`, `round` (`1 | 2`), `originalOwnerTeamId`, `currentOwnerTeamId`, and `logicalId`.
   - Materialized current-year picks remain on `career.draftOrder.picks` (pre-draft); unsigned rights remain on `career.unsignedDraftRights`.
2. **Eligible Selection & Same-Season Anti-Retrade Display:**
   - Check `career.tradeHistory` where `record.seasonYear == career.currentYear` for `asset.canonicalKey` / `asset.logicalPickId` (matching `CareerTradeScreen._assets` and `PlayerTradeService` `alreadyTraded` enforcement).
3. **Proposal Construction:**
   - Construct `FutureDraftPickTradeAsset` records: `(draftYear: pick.draftYear, round: pick.round, originalOwner: pick.originalOwnerTeamId, expectedOwner: pick.currentOwnerTeamId)`.
   - Partition into `futurePicksFromFirst` / `futurePicksFromSecond` on `PlayerTradeProposal` alongside `fromFirst`/`fromSecond` (`PlayerTradeAsset`), `picksFromFirst`/`picksFromSecond` (`DraftPickTradeAsset`), and `rightsFromFirst`/`rightsFromSecond` (`DraftRightsTradeAsset`).
4. **Quote Evaluation, AI Feedback & Stepien Errors:**
   - Call `controller.evaluateTrade(proposal)` -> returns read-only `TradeOfferQuote`.
   - `quote.status`: `TradeOfferStatus.illegal` (`quote.legalReason == PlayerTradeRejection.stepienRule` for Stepien violations, `alreadyTraded`, `windowClosed`, etc.), `TradeOfferStatus.legalRejected` (`quote.valuation?.reason` e.g. `eliteReplacement`, `guaranteeBurden`, `insufficientValue`), or `TradeOfferStatus.legalAccepted` (`quote.valuation`, `quote.teamPreviews`).
5. **Trade Window, Stale Quote, Recovery & Object Identity Requirements (Mandatory T05 Rules):**
   - Check `controller.tradeWindowStatus` (`isOpen`, `reason: TradeWindowClosureReason?`, `roundsRemaining`) before allowing submission.
   - **Object identity rule:** UI **MUST retain and pass the exact `PlayerTradeProposal` instance and exact `TradeOfferQuote` instance bound to `identical(career, controller.career)`** into `controller.executeTrade(proposal, quote)` (reconstructing a new equivalent `PlayerTradeProposal` object or executing against a reloaded/mutated career throws `TradeQuoteRejected` with `proposalMismatch`, `careerMismatch`, or `staleStateFingerprint`).
   - Any selection/roster edit in UI must invalidate `_quote` and require fresh `controller.evaluateTrade(proposal)`.
   - **Recovery handling:** If `executeTrade` throws storage failure, `controller.draftRecoveryRequired` becomes `true`; block trade controls until `controller.loadCareer()` succeeds and clear stale quotes. On successful `executeTrade`, `controller.career` updates atomically and listeners refresh inventory/trade history automatically.
6. **UI-Facing Diagnostic / Projected Value Availability Note:**
   - `TradeValuationService.projectTeamRanks(career)`, `TradeValuationService.valueFuturePick(...)`, `TradeValuationService.diagnoseV2(...)`, `TradeValuationService.strategyV2ForTeam(...)`, `TradeProjectionRankSource`, `TradePickValuationBreakdown`, and `TradeValuationV2Breakdown` are implemented in `packages/simulation_core/lib/src/career/trade_valuation.dart`, but **are NOT currently re-exported by `packages/simulation_core/lib/simulation_core.dart`** (only `FranchiseTradeStrategy`, `TradeEvaluationReason`, `TradeValuation` are shown).
   - If T05 Draft Assets UI needs projected pick slots/tiers or estimated pick values outside a `PlayerTradeProposal`, authorize re-exporting those read-only helpers (or adding a read-only projection wrapper) through `packages/simulation_core/lib/simulation_core.dart` in T05.

---

## 11. Explicit Exclusions & Remaining Scope

- **Not implemented (Deferred to T05+):** Draft Assets UI, Trade Center future-pick controls, additional balancing or global player valuation changes, AI-to-AI trading, pick protections/swaps/conditional picks, 3-team trades, schema `v32`, paid JEV calls, release builds, and endurance test execution (T06).
- **Preserved known non-goal observation:** `lowOvrDeferralSweep` (`OVR 65–72` sub-70 granularity observation from T04B) remains intentionally out of scope.
