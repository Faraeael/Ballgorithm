# ALPHA-05-T02 — Player Release Engine, Guaranteed Liabilities and Financial Integrity

**Status:** ACCEPTED (T02 scope complete; T03 AI contract management and T04 Flutter UI remain unimplemented)  
**Branch:** `feat/alpha-05-contract-lifecycle` (base `5a215b5f250ed765ca4901080b113254c9bf1028`, tree `09f82af1e928e5b3124145ae6b2238210e172ee3`)  
**Workspace:** `E:\ballgorithm-career-continuity`  
**Schema:** Career schema `v35` (lossless migration from `v34`, extended with `releaseLedger`)

---

## 1. T01 Guarantee Conflict Resolution

- **`ContractFinancials.validationIssues()`** (`packages/simulation_core/lib/src/models/contract_financials.dart`): relaxed lower bound from `1` to `0` (`0 <= guaranteedYears <= annualSalaries.length`) so the schedule value object can represent non-guaranteed two-way contracts without weakening category enforcement.
- **`CareerFinances.validate()`** (`packages/simulation_core/lib/src/finance/career_finances.dart`) & **`FinancialTransactions.addContract()`** (`packages/simulation_core/lib/src/finance/financial_transactions.dart`): enforce category-aware guarantees:
  - `RosterCategory.standard`: `guaranteedYears == durationYears` (`>= 1`) required; `guaranteedYears == 0` is rejected so zero-guarantee cannot become a standard-contract bypass.
  - `RosterCategory.twoWay`: `0 <= guaranteedYears <= durationYears` permitted; existing guaranteed two-way contracts retain their recorded guarantees.
- **`ContractExtensionService.submitOffer()`**: creates `RosterCategory.twoWay` extensions with `guaranteedYears: 0` and `RosterCategory.standard` extensions with `guaranteedYears: salaries.length`.

---

## 2. Player Release Architecture & Policy

- **`PlayerReleaseService`** (`packages/simulation_core/lib/src/career/player_release_service.dart`):
  - `prepareRelease(...)`: pure non-mutating preview (`PlayerReleasePreview`) validating phase (`openingOffseason`, `regularSeason` including post-Round-55; `playIn`/`playoffs` rejected), ownership, active contract, category (`standard` or `twoWay`), hardship/emergency exclusion, `RosterRules` minimums, regular-season positional coverage, and manual rotation repair detection (`repairsManualRotation`).
  - `submitRelease(...)`: atomic transaction (`PlayerReleaseResult`) validating `submissionId` idempotency and `expectedActiveContractId` / `expectedFutureExtensionContractId` stale-state guards; removes the player from `Team.roster`, terminates active and sequential future extension contracts, records `GuaranteedLiability` (`LiabilityOrigin.release`, `originYear: currentYear`), moves the player + `PlayerCareerProfile` to `FreeAgentPool`, repairs incompatible `userRotation` via `CareerRotationSettings.auto`, and records `ReleaseRecord` in `ReleaseLedger`.
- **Current-Year & Future Salary Treatment:**
  - **Regular season:** retains full current-year salary (`salaries[currentYearIndex]`) for both `standard` (cap + cash) and `twoWay` (cash only, 0 cap) via `LiabilityOrigin.release`.
  - **Opening offseason:** retains `currentYear` only if contractually guaranteed (`currentYearIndex < guaranteedYears`); unguaranteed `currentYear` and future years (`year >= startYear + guaranteedYears`) create zero liability.
  - **Future guarantees:** preserves all remaining guaranteed years across both the active contract and any sequential `ContractSource.extension`.
- **Same-Season Re-Signing Restriction & Signing-Window Gate:**
  - `ReleaseLedger` (`packages/simulation_core/lib/src/models/release_ledger.dart`) records every release (even with 0 liabilities) and blocks the releasing franchise from re-signing that player during `seasonYear` in both `FreeAgentOfferEvaluator` (`releasingTeamRestricted`) and `FreeAgentAcquisitionService.acquire` (`DomainValidationException`). Restriction expires in `seasonYear + 1`.
  - Ordinary (non-released) free agents remain closed in `regularSeason` (`wrongPhase`), while released players (`releaseLedger.hasReleasedPlayerInSeason`) are signable by other franchises during `regularSeason` and `openingOffseason`.
  - **Known Indirect Loophole (Documented for Owner Review):** `TradeService` does not prohibit a releasing team from reacquiring a released player via trade after another team signs them.

---

## 3. Genuine Acceptance Reconciliation Summary

| Scenario | Before Cap / Cash (Y1) | After Cap / Cash (Y1) | Retained Current (Y1) | Retained Future (Y2+) | Roster / Ledger Effect |
|---|---:|---:|---:|---:|---|
| **A — Mid-season standard release** | Equal | Equal (0 Y1 cap savings) | Full `salaries[0]` | Remaining guaranteed years | `standardCount - 1`, `freeAgentPool` +1, `ReleaseRecord` |
| **B — Standard release w/ future extension** | Equal | Equal | Full `salaries[0]` | Active Y2+ + Extension Y2+ | Both contracts terminated; extension never reactivates |
| **C1 — Offseason 0-gar two-way release** | Equal | Equal (`0` cap, `-250` cash) | `0` | `0` | `twoWayCount - 1`, `ReleaseRecord` still restricts re-sign |
| **C2 — Regular-season 0-gar two-way release** | Equal | Equal (`0` cap, `250` cash) | `250` CU (cash) | `0` | `twoWayCount - 1`, `ReleaseRecord` persisted |
| **D — Other-team sign & Y2 rollover** | Team B adds min contract | Team A retains Y1+ liability | Team A keeps `LiabilityOrigin.release` | Team A owes Y2+ | Team A blocked Y1, unblocked Y2 |

---

## 4. Verification

- `dart analyze` (`packages/simulation_core`): **0 issues**.
- `dart test` targeted regression suite (`10` test files including `alpha_05_t02_player_release_test.dart`, `alpha_05_t01_contract_extension_test.dart`, `financial_foundation_test.dart`, `free_agent_pool_test.dart`, `free_agent_offer_test.dart`, `m012_player_trade_test.dart`, `t05c_c2_a_rollover_planner_test.dart`, `t05c_c2_b_financial_rollover_test.dart`, `t05c_c2_c2c_season_rollover_service_test.dart`, `alpha_04_t02_development_rollover_test.dart`): **passed**.
