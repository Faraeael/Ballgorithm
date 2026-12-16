# ALPHA-05-T01 — Contract Extension Engine, Financial Commitments and Schema v35

**Status:** ACCEPTED (T01 scope complete; T02–T04 remain unimplemented)  
**Branch:** `feat/alpha-05-contract-lifecycle` (base `5a215b5f250ed765ca4901080b113254c9bf1028`, tree `09f82af1e928e5b3124145ae6b2238210e172ee3`)  
**Workspace:** `E:\ballgorithm-career-continuity`  
**Schema:** Career schema `v35` (lossless migration from `v34`)

---

## 1. Delivered Scope

1. **Sequential Contract Extension Engine (`ContractExtensionService`)**
   - `packages/simulation_core/lib/src/career/contract_extension_service.dart`
   - `prepareOffer(...)`: pure non-mutating eligibility, term, multi-year financial legality, and deterministic willingness preview (`ExtensionOfferPreview`).
   - `submitOffer(...)`: atomic transaction (`ExtensionSubmissionResult`) enforcing `expectedActiveContractId` stale-state check, `submissionId` idempotency, attempt consumption on valid-but-rejected offers, and sequential `PlayerContract` creation (`ContractSource.extension`, `startYear = activeContract.startYear + activeContract.durationYears`).
   - Eligibility enforced: `openingOffseason` and `regularSeason` (including post-Round-55) permitted; `playIn` and `playoffs` excluded; `CareerTradeWindowPolicy` not applied; active contract must be in its final year; no existing future extension; hardship and emergency acquisitions excluded; `standard` (1–4 additional years) and `twoWay` (1–2 additional years, fixed 250 CU salary) categories preserved.
   - Multi-year financial validation: checks `capPayrollFor(teamId, year) <= FinancialRules.salaryCap` (41,000 CU) and projected cash affordability across every extension year, without counting future extension salaries in active-year payroll before `extensionStartYear`.
   - Deterministic willingness: reuses `FreeAgentMarketValueService.estimate(PublicFreeAgentView)` with zero RNG, zero morale/personality invention, and bounded duration/salary thresholds.

2. **Extension Offer Ledger (`ExtensionOfferLedger`)**
   - `packages/simulation_core/lib/src/models/extension_offer_ledger.dart`
   - Enforces `maxAttemptsPerPlayerPerSeason = 3` per `(PlayerId, seasonYear)` across trades (`playerId`-keyed).
   - Tracks `submissionId` to reject duplicate submissions without consuming an extra attempt.

3. **Guaranteed Liability Origin Metadata (`GuaranteedLiability`)**
   - `packages/simulation_core/lib/src/models/guaranteed_liability.dart`
   - Added `LiabilityOrigin` (`retirement`, `release`) and `originYear` getter (`retirementYear` alias).
   - Legacy `v34` payloads without `origin` default deterministically to `LiabilityOrigin.retirement`.

4. **Schema v35 & Lossless Migration (`GmCareer` & `GmCareerCodec`)**
   - `packages/simulation_core/lib/src/career/gm_career.dart`, `gm_career_codec.dart`, `season_rollover_service.dart`
   - Bumped `currentSchemaVersion` to `35`.
   - Persists `extensionOfferLedger`; `< 35` payloads migrate losslessly with `ExtensionOfferLedger.empty()` and reject premature `extensionOfferLedger` keys.

5. **Downstream Compatibility (`CareerFinances`, `PlayerTradeService`, `SeasonRolloverPlanner`)**
   - `CareerFinances`: `_buildContractsByPlayerId()` prefers the earliest `startYear` (active contract); `contractsForPlayer` and `futureExtensionForPlayer` added; `validate()` verifies non-overlapping contracts and requires future `ContractSource.extension` contracts (`startYear > currentYear`) to immediately follow an active contract in `currentYear`.
   - `PlayerTradeService.buildCandidate`: transfers both active and sequential `ContractSource.extension` contracts (and schedules) when a player is traded.
   - `SeasonRolloverPlanner`: preserves future extension contracts on continuing players, activates sequential extensions upon prior-contract expiration without sending the player to `freeAgentPool`, and emits `PendingGuaranteedLiability` for both active and future extension contracts on retirement.

---

## 2. Documented Design Notes & Deferred T02 Boundary

- **`ContractFinancials` Two-Way Guarantee Invariant:** `ContractFinancials.validationIssues()` requires `guaranteedYears` in `1..annualSalaries.length` for all contracts, and `FinancialTransactions.addContract` sets `guaranteedYears = contract.durationYears`. Meanwhile, `CareerFinances` excludes `twoWay` contracts and `twoWay` `GuaranteedLiability` entries from `capPayrollFor`. This existing invariant is preserved in T01; non-guaranteed `twoWay` release handling will be implemented in `PlayerReleaseService` during T02 without weakening `ContractFinancials` validation.
- **Deferred Scope:** Player release execution (`PlayerReleaseService`, T02), AI contract management (`AiContractManagementService`, T03), and Flutter contract UI/controller integration (T04) remain unimplemented.

---

## 3. Focused Verification

- `dart analyze` (`packages/simulation_core`): **0 issues**.
- `dart format --set-exit-if-changed` on `lib` and touched `test/career/*` files: **clean**.
- Targeted test suites (`packages/simulation_core`):
  - `test/career/alpha_05_t01_contract_extension_test.dart`: **4 passed**
  - `test/career/financial_foundation_test.dart`: **passed**
  - `test/career/free_agent_offer_test.dart`: **passed**
  - `test/career/m012_player_trade_test.dart`: **passed** (re-run after v35 migration expectation update)
  - `test/career/t05c_c2_a_rollover_planner_test.dart`: **passed**
  - `test/career/t05c_c2_b_financial_rollover_test.dart`: **passed**
  - `test/career/t05c_c2_c2c_season_rollover_service_test.dart`: **passed**
  - `test/career/alpha_04_t02_development_rollover_test.dart`: **passed**
