# ALPHA-05-T00 — Contract Lifecycle Architecture Audit

## 1. Purpose

This document records the authoritative production contract, financial, liability, and roster architecture as of published ALPHA-04 (`5a215b5f250ed765ca4901080b113254c9bf1028`, tree `09f82af1e928e5b3124145ae6b2238210e172ee3`, schema `v34`) and identifies the exact lifecycle gaps for **ALPHA-05: Contract Extensions and Player Releases**.

## 2. Existing Production Architecture

| Component | Production File | Current Authoritative Rules |
|---|---|---|
| Contract model | `packages/simulation_core/lib/src/models/player_contract.dart` | Immutable `PlayerContract`: `id` (`contract-<playerId>-<startYear>`), `playerId`, `teamId`, `category` (`standard`, `twoWay`, `trainingCamp`), `startYear`, `durationYears` (`1..4`), `source` (`ContractSource`: `legacy`, `rookie`, `freeAgent`, `extension`, `trade`), `rookieContractId`. `isActiveIn(year)` checks `[startYear, startYear + durationYears)`. |
| Salary schedule | `packages/simulation_core/lib/src/models/contract_financials.dart` | Immutable `ContractFinancials`: `contractId`, `playerId`, `teamId`, `annualSalaries` (`List<int>` in integer Credit Units), `guaranteedYears`, `source`, `signedYear`. `salaryForYear(year)` indexes `year - signedYear`. |
| Financial rules | `packages/simulation_core/lib/src/finance/financial_rules.dart` | `salaryCap = 41000`, `minimumSalary = 400`, `maximumSalary = 8000`, `twoWaySalary = 250`, `annualRaiseBasisPoints = 500` (5% annual raise rounded down), `maxDurationForCategory`: `twoWay -> 2`, `standard -> 4`. Rookie scale by pick (`1800, 1500, 1200, 1000, 700`). |
| Financial ledger & payroll | `packages/simulation_core/lib/src/finance/career_finances.dart` | `activeStandardPayrollFor(teamId, year)` + `guaranteedLiabilityCapFor(teamId, year)` = `capPayrollFor(teamId, year)`. `twoWayPayrollFor` excluded from cap. `cashPayrollFor` = `activeStandard + twoWay + guaranteedLiabilityCashFor`. Validates `contracts`, `schedules`, `guaranteedLiabilities`. |
| Mutation boundary | `packages/simulation_core/lib/src/finance/financial_transactions.dart` | `FinancialTransactions.addContract` enforces `annualSalaries.length == contract.durationYears`, sets `guaranteedYears = contract.durationYears`, and rejects overlapping contracts (`ValidationCode.contractDuplicate`). |
| Liabilities | `packages/simulation_core/lib/src/models/guaranteed_liability.dart` | `GuaranteedLiability` (`id: liability-<originalContractId>`, `originalContractId`, `playerId`, `teamId`, `originalCategory`, `retirementYear`, `salariesByYear`). Currently models retired-player guarantees only. |
| Rollover & expiration | `packages/simulation_core/lib/src/career/season_rollover_planner.dart`, `financial_rollover_service.dart` | Continuing contracts carry forward; contracts with `targetYear >= startYear + durationYears` expire and their players move to `freeAgentPool`; retiring contracted players with `targetYear < endYearExclusive` emit `PendingGuaranteedLiability`. |
| Free-agent valuation & offers | `packages/simulation_core/lib/src/career/free_agent_market_value_service.dart`, `free_agent_offer_evaluator.dart` | Public-only valuation (`OVR`, `age`, `position`): `acceptableMinimum = 85%`, `acceptableMaximum = 115%`, `preferredDuration`: `<=23 -> 2y`, `24..28 -> 3y`, `29..31 -> 2y`, `32+ -> 1y`. Bounded attempts per team/player/season. |
| Roster legality | `packages/simulation_core/lib/src/models/roster_rules.dart` | Offseason: `standard <= 15`, `twoWay <= 3`, `total <= 21`. Regular season/postseason: `standard 14..15`, `twoWay <= 3`, `total <= 18`, `trainingCamp = 0`. |
| Hardship & clearance | `packages/simulation_core/lib/src/career/hardship_settlement_service.dart`, `offseason_clearance_service.dart` | `maximumReliefDeals = 2`, `maximumReliefOverage = 800`, `maximumCombinedHardshipOverage = 1000`. |
| UI screens | `lib/features/career/career_team_tab.dart`, `career_player_profile_screen.dart`, `free_agents_screen.dart`, `free_agent_offer_screen.dart` | Displays active contract, salary schedule, cap summary, and free-agent offers; no extension or release controls exist. |

## 3. Contract Lifecycle Gaps

| Operation | Current Status | Gap / Conflict |
|---|---|---|
| Sign new free agent / drafted rookie | Implemented | Complete (`FreeAgentAcquisitionService`, `RookieSigningService`). |
| Extend existing contract | **Missing** | `ContractSource.extension` exists in enum, but no service, validation, negotiation, or persistence supports extending an active contract. `FinancialTransactions.addContract` forbids overlapping contracts, which is compatible with sequential future-start extensions (`startYear = currentEndYear`). |
| Renegotiate active contract | **Missing / Excluded** | Not supported; rewriting active-year salary would conflict with immutable `ContractFinancials` guarantees. |
| Retain expiring player (in-season/final-year) | **Missing** | Players in their final contract year cannot be extended before hitting `freeAgentPool` at rollover. |
| Allow contract expiration | Implemented | Handled in `SeasonRolloverPlanner` -> `NextSeasonPopulationService`. |
| Release contracted player | **Missing** | No service removes an active player from `Team.roster`, closes their active `PlayerContract`, preserves remaining guaranteed salary, and places them into `freeAgentPool` (or checks roster minimums). |
| Transfer contract via trade | Implemented | `PlayerTradeService` transfers `PlayerContract` and `ContractFinancials` `teamId` atomically. |
| Handle guaranteed salary after release | **Missing** | `GuaranteedLiability` currently requires `retirementYear` and models retirement only; no release-originated dead salary exists. |
| Return released player to free agency | **Missing** | No conversion from released `Player` + `PlayerCareerProfile` back into `FreeAgentEntry` in `freeAgentPool`. |
| Retire contracted player | Implemented | `SeasonRolloverPlanner` emits `PendingGuaranteedLiability` for `age >= 38`. |
