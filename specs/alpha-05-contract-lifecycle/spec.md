# ALPHA-05 Specification — Contract Extensions and Player Releases

## 1. Scope & Principles

ALPHA-05 completes the minimum multiyear contract lifecycle on top of ALPHA-04 (`schema v34` -> proposed `v35` in T01/T02) without replicating full NBA CBA complexity (no stretch provision, salary set-off, buyout negotiation, Bird rights, cap holds, or waiver claim queues).

- **Existing Rules Preserved:** `FinancialRules` (`salaryCap = 41000`, `minimumSalary = 400`, `maximumSalary = 8000`, `twoWaySalary = 250`, 5% annual raise), `RosterRules` (`14..15` regular-season standard, `<= 3` two-way), `CareerFinances` cap/cash payroll accounting, and `PublicProspectScoutingView` visibility rules.
- **No Hidden Morale/Personality:** Willingness uses deterministic public-only valuation (`OVR`, `age`, `position`, `expectedRole`).
- **Immutability:** Signed active-year salaries and guarantees are never silently erased.

## 2. Recommended Contract Extension Policy

- **Representation (Option A — Sequential Future `PlayerContract`):**
  - An accepted extension creates a new `PlayerContract` with `source: ContractSource.extension`, `startYear: currentContract.startYear + currentContract.durationYears`, `durationYears: 1..maxDuration`, and `category: currentContract.category` (standard or two-way), plus a matching `ContractFinancials` schedule.
  - Because `startYear` equals `currentEndYearExclusive`, it does **not** overlap the active contract, preserving `FinancialTransactions.addContract` non-overlap invariants and keeping existing active-season obligations untouched.
  - Active + pending-extension contracts for one `playerId` are both retained in `CareerFinances.contracts` / `schedules` until the active contract expires at rollover, at which point the sequential extension seamlessly becomes active (`extension.isActiveIn(targetYear)`).
- **Eligibility:**
  - **Contract types:** `standard` and `twoWay` contracts (excluding `trainingCamp` and hardship-relief emergency deals if flagged, or final-year standard/two-way contracts).
  - **Remaining duration:** Eligible only when the player is in the **final year** of their current contract (`currentYear == currentContract.startYear + currentContract.durationYears - 1`) and has **no** already-signed sequential extension.
  - **Phases:** `CareerPhase.openingOffseason` (post-rollover, pre-regular-season) and `CareerPhase.regularSeason` (independent of the Round 55 trade deadline; closed during `playIn` and `playoffs`).
  - **Duration & Salary Bounds:**
    - `standard`: `1..4` additional years; year-1 extension salary in `[400, 8000]` CU with 5% annual raises (`<= 8000` CU each year).
    - `twoWay`: `1..2` additional years at fixed `250` CU/year.
  - **Affordability:** Must satisfy future-year cap/cash projections or current cap/cash rules (exact cap rule for future-year extensions is an Owner Decision in Section 7).
- **Lifecycle Interactions:**
  - **Development:** Because extensions are evaluated on current public `OVR` and `age`, improving young players command higher salaries if extended later, while signed extensions lock in future salaries deterministically.
  - **Trades:** Trading a player with a sequential extension transfers **both** the active `PlayerContract` and the future `ContractSource.extension` `PlayerContract` (and their `ContractFinancials`) to the acquiring team.
  - **Retirement:** If a player with a sequential extension retires at `age >= 38`, both remaining active years and any unstarted guaranteed extension years convert to `GuaranteedLiability`.
  - **Release:** If a player with a sequential extension is released, remaining guaranteed years across both the active contract and the sequential extension convert to `GuaranteedLiability`.

## 3. Recommended Negotiation & Willingness Policy

- Reuse `FreeAgentMarketValueService` + `FreeAgentOfferEvaluator` willingness logic (`acceptableMinimum = 85%` of `estimatedAnnualSalary`, `acceptableMaximum = 115%`, preferred duration by age: `<=23 -> 2y`, `24..28 -> 3y`, `29..31 -> 2y`, `32+ -> 1y`).
- **Bounded Attempts:** Maximum **3 extension offers per player per season** (tracked in `CareerFinances` or an `ExtensionOfferLedger`, mirroring `FreeAgentOfferLedger`), preventing unlimited exploitative retries.
- **No Counteroffers in v1:** Deterministic immediate accept/reject with clear reason codes (`salaryTooLow`, `unfavorableDuration`, `financiallyIllegal`, `attemptsExhausted`, `notInFinalYear`).
- **Stale Offer Safety:** Offers are validated against live `currentYear`, `teamId`, `contractId`, and remaining attempts at submission time.

## 4. Recommended Player Release Policy

- **Immediate Release (Option A):** Releasing a contracted player immediately removes them from `Team.roster`, ends their active `PlayerContract` (and any unstarted sequential extension), preserves remaining guaranteed salary as a `GuaranteedLiability`, and places the player into `freeAgentPool` as a `FreeAgentEntry` (preserving `PlayerId`, `PlayerCareerProfile`, and `PlayerAttributes`).
- **Eligibility & Roster Legality:**
  - Permitted in `CareerPhase.openingOffseason` and `CareerPhase.regularSeason` (closed in `playIn` and `playoffs`).
  - Cannot reduce `standardCount` below `12` in `openingOffseason` or below `14` in `regularSeason`, and cannot eliminate the last natural player at any of the 5 positions in `regularSeason` (mirroring `RosterRules` + trade positional coverage).
  - Automatically repairs `userRotation` (removing the released `PlayerId` from active rotation slots) so rotation state never references an unrostered player.
- **Financial Consequences (Dead Salary):**
  - Remaining guaranteed salary for `year >= currentYear` (minus any current-year salary already paid? — see Owner Decision on current-year cap/cash treatment) is recorded in `GuaranteedLiability` with `origin: LiabilityOrigin.release` (extending `GuaranteedLiability` cleanly).
  - Standard-contract release liabilities continue to count toward `capPayrollFor` and `cashPayrollFor`; two-way release liabilities (if guaranteed) count toward `cashPayrollFor` only (or two-way contracts are non-guaranteed — see Owner Decision).
  - Re-signing or signing by another franchise does **not** cancel or double-charge the releasing team's `GuaranteedLiability`.

## 5. AI Contract Management

- **Checkpoints:** Bounded deterministic AI checkpoints rather than per-game sweeps:
  1. **Opening Offseason (post-draft/pre-clearance):** AI evaluates expiring/final-year core players (`OVR >= starter/rotation` threshold) for extensions within cap/cash headroom, and releases surplus players only if needed to meet `maxOffseasonStandard = 15` / `maxTwoWay = 3`.
  2. **Mid-Season Checkpoint (e.g., Round 30 and Round 50):** AI evaluates up to a bounded number of final-year key players for extensions and releases non-rotation surplus only when roster >= 15 and a superior market/roster action requires a slot.
- All AI actions invoke the exact same authoritative `ContractExtensionService` and `PlayerReleaseService` as human franchises.

## 6. Schema & Persistence Proposal

- **Schema v35 (Proposed for T01/T02):**
  - Extend `GuaranteedLiability` with `origin` (`retirement` | `release`, defaulting to `retirement` for v34 migration) and `originYear` (replacing/aliasing `retirementYear`).
  - Add `extensionOfferLedger` (tracking `teamId + playerId + seasonYear` attempt counts, max 3) and optional `contractTransactionHistory` (or reuse transaction ledger pattern) to `GmCareer`.
  - Lossless `v34 -> v35` migration: existing v34 saves decode with `origin = retirement` on existing liabilities and empty `extensionOfferLedger`.

## 7. Required Owner Decisions Before T01

1. **Extension Cap Check:** Should an extension starting in `Year N+1` be checked against `Year N+1` projected `capPayrollFor` (allowing extensions when next year's cap/cash fits even if `Year N` is at the cap), or must it also fit under `Year N` cap? *(Recommended: check `startYear` = `Year N+1` projected cap and cash affordability.)*
2. **Release Dead-Salary Guarantee Rule:** Are all standard contracts 100% guaranteed upon release (matching `guaranteedYears == durationYears` in `FinancialTransactions.addContract`), and are two-way contracts non-guaranteed upon release (`0` dead salary)? *(Recommended: yes — standard 100% guaranteed, two-way non-guaranteed.)*
3. **Current-Year Cap/Cash on Mid-Season Release:** When a standard player is released during `regularSeason` (Year N), does their full Year N salary remain on Year N `capPayrollFor`/`cashPayrollFor` (preventing mid-season cap evasion), with future years `N+1..end` carried as `GuaranteedLiability`? *(Recommended: yes — full Year N obligation remains on Year N cap/cash.)*
4. **Release-to-Free-Agency Eligibility:** Can a player released during `regularSeason` be signed immediately by another team (or re-signed by the releasing team only next season, or immediately)? *(Recommended: signable by other teams immediately; releasing team cannot re-sign the same player in the same season.)*
5. **Schema v35 Authorization:** Approve `schemaVersion = 35` for T01/T02 with lossless `v34 -> v35` migration.
