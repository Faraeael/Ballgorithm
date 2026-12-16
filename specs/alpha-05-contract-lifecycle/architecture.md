# ALPHA-05 Architecture — Contract Lifecycle, Persistence and UI

## 1. Domain Services (`packages/simulation_core`)

1. **`ContractExtensionService`**
   - `evaluateOffer({career, teamId, playerId, additionalYears, firstYearSalary})`: pure, read-only evaluation returning `ExtensionOfferDecision` (`acceptable`, `invalidTerms`, `financiallyIllegal`, `salaryTooLow`, `unfavorableDuration`, `attemptsExhausted`, `notEligible`).
   - `applyExtension({career, teamId, playerId, additionalYears, firstYearSalary})`: validates eligibility, records attempt in `extensionOfferLedger`, appends sequential `PlayerContract` (`source: ContractSource.extension`, `startYear: currentEndYearExclusive`) and `ContractFinancials` via `FinancialTransactions.addContract`, and returns updated `GmCareer`.
2. **`PlayerReleaseService`**
   - `previewRelease({career, teamId, playerId})`: pure preview returning remaining guaranteed obligations by year, resulting `capPayrollFor`, `cashPayrollFor`, `standardCount`, `twoWayCount`, and legality blockers.
   - `releasePlayer({career, teamId, playerId})`: validates phase and `RosterRules` minimums/positional coverage, removes player from `Team.roster`, removes active `PlayerContract` (and any unstarted sequential extension) from `CareerFinances.contracts`/`schedules`, records `GuaranteedLiability` (`origin: LiabilityOrigin.release`) if guaranteed salary remains, repairs `userRotation` if `teamId == userFranchiseId`, and inserts `FreeAgentEntry` into `freeAgentPool`.
3. **`AiContractManagementService`**
   - Runs at deterministic checkpoints (Opening Offseason pre-clearance; Regular Season Round 30 and Round 50) in canonical `teamId` order, using `FreeAgentMarketValueService` and `TeamFinances` headroom.

## 2. Persistence & Atomic Controller Integration

- **`GmCareerController` (`lib/features/career/career_controller.dart`):**
  - `submitContractExtension(...)` and `releaseRosteredPlayer(...)` execute inside `_runCareerCommand`, validate live state, and durably persist via `_saveCareerState` before publishing `_career` to listeners.
  - Failed or uncertain writes never leave partial roster/contract mutations in `_career`.
- **Rollover Integration (`SeasonRolloverPlanner` / `FinancialRolloverService`):**
  - Sequential `ContractSource.extension` contracts already in `CareerFinances.contracts` naturally transition from future (`startYear == targetYear`) to active at rollover without duplicating contracts or salaries.
  - `GuaranteedLiability` with `origin == release` carries across rollovers identically to retirement liabilities and expires cleanly once all `salariesByYear` years are `< targetYear`.

## 3. Player-Facing UI Integration (`lib/features/career/`)

- **Player Profile (`career_player_profile_screen.dart`):**
  - `_ContractTab`: add `Extend Contract` action (when eligible in final year) and `Release Player` action (when eligible under phase and `RosterRules`), opening focused modal/sheet workflows.
  - **Extension Sheet:** shows current contract, proposed additional years (`1..4` / `1..2`), proposed salary, 5% annual schedule, effective season (`Year N+1`), projected `capPayrollFor`/`cashPayrollFor`, deterministic response, and explicit confirmation.
  - **Release Sheet:** shows remaining guaranteed dead-cap/cash by year, roster count & positional coverage check, rotation impact, and explicit confirmation.
- **Roster Tab (`career_team_tab.dart`):**
  - Surface `Expiring` / `Ext. Signed` status chips alongside existing contract year badges without increasing mobile row density.
