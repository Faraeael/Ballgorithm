# ALPHA-02C-T06B0 & T06B0-R1: Restricted Grandfathered Payroll Emergency Roster Completion

## 1. Original Failure & Root Cause

- **Career:** `seed: 61001`, `FranchiseSituation.contender`, human `team-1`, Season 1 `openingOffseason`.
- **Affected AI Franchise:** Valley Forge Titans (`VFT`, `team-30`).
- **Pre-Hardship State:** `standardCount = 12` (needs `2` to reach `14`), `capPayroll = 41,300` (`capRoom = -300` vs `FinancialRules.salaryCap = 41,000`), `capGrandfathered = true`, `grandfatheredPayroll = 41,300`, `ordinaryRelief = 0`, `cash = 22,400`.
- **Root Cause:** `CareerFinances.validate()`, `GmCareer._validateHardshipSettlement()`, `HardshipSettlementService`, `FreeAgentOfferEvaluator`, and `FreeAgentAcquisitionService` excluded `capGrandfathered` teams from hardship relief while cheapest willing free agents (`free-agent-68` @ `620` CU, `free-agent-73` @ `700` CU; combined `1,320` CU) exceeded `maximumReliefOverage` (`800`) and `maximumCombinedHardshipOverage` (`1,000`).

## 2. Approved Policy Amendment (`T06B0-R1`) & Implementation

Implemented as one authoritative rule across schema v32 (`no schema v33`):

- **`FinancialRules` ([financial_rules.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/finance/financial_rules.dart)):** Added `maximumGrandfatheredEmergencySingleSalary = 800` and `maximumGrandfatheredEmergencyOverage = 1600`.
- **`HardshipAuthorization` ([hardship_settlement.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/models/hardship_settlement.dart)):** Added `grandfatheredEmergencyAuthorizationReason = 'grandfatheredEmergencyCompletion-v1'` (persisted cleanly in schema v32 `reason` field) enforcing `existingOrdinaryRelief == 0`, `additionalAmount <= 1600`, `maximumCombinedOverage == 1600`.
- **`CareerFinances.validate()` ([career_finances.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/finance/career_finances.dart)):** Allows `hardshipRelief` up to `1,600` CU for `capGrandfathered` teams without stacking on `maximumReliefOverage` (`capPayroll <= grandfatheredPayroll + hardshipRelief + emergencyRelief` when `hardshipRelief > 0`).
- **`HardshipSettlementService` ([hardship_settlement_service.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/hardship_settlement_service.dart)):** Evaluates `capGrandfathered` teams below `14` standard players using deterministic 1-year-only minimum-cost settlement (`<= 800` CU/signing, `<= 1,600` CU cumulative overage above `grandfatheredPayroll`, `projectedEndOfSeasonCash >= 0`, complete mandatory completion only — zero partial 1-slot signings).
- **`FreeAgentOfferEvaluator`, `FreeAgentAcquisitionService`, `GmCareer._validateHardshipSettlement`:** Enforce `capGrandfathered`, `durationYears == 1`, `salary <= 800`, `additionalAmount <= 1600`, `transactionIds.length <= 2`, and exact overage accounting against `grandfatheredPayroll`.

## 3. Seed-61001 Resolution & Lifecycle

- `VFT` (`team-30`) signs `free-agent-68` (`620` CU, 1-year) and `free-agent-73` (`700` CU, 1-year) for exact cumulative emergency expenditure **`1,320` CU** (`capPayroll`: `41,300 -> 42,620`; `standardCount`: `12 -> 14`; `grandfatheredPayroll` remains `41,300`; `cashPayroll` increases by `+1,320`; `guaranteedLiability` unchanged at `0` for 1-year deals).
- Confirmed across Season 1 -> Year 2 rollover: both 1-year emergency contracts expire cleanly, `hardshipSettlement` resets to `notStarted`, and `capGrandfathered` recalculates without carrying stale emergency authority.
- All 19 required T06B0-R1 regression cases verified in [t06b0_hardship_deadlock_test.dart](file:///e:/ballgorithm-dev/packages/simulation_core/test/career/t06b0_hardship_deadlock_test.dart) (`3/3` test groups passed).

## 4. Completed `seed=61001` Contender Career & Baseline Compatibility

Saved separately in [t06b0-contender-telemetry.json](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06b0-contender-telemetry.json) (original T06A 9-season dataset preserved unmodified):

- **Completed:** `3` seasons (`S1: 2 trades, champ=team-15`; `S2: 2 trades, champ=team-22`; `S3: 2 trades, champ=team-20`), `246` rounds, `3,690` regular-season games, `18` scheduled markets, `6` autonomous trades (`581,976 ms` AOT, `PeakRSS = 170.1 MB`, mean market time `5,197.0 ms`).
- **Market Funnel (`18` markets):** `2,758` generated, `2,650` unique, `216` shortlisted (`13` structurally rejected, `81` initiator accepted, `38` counterparty accepted, `11` bilateral accepted, `6` executed; safeguards: `insufficientValue = 167`, `eliteReplacement = 87`, `guaranteeBurden = 33`; pairs: `middle <-> rebuilding` `5`, `middle <-> middle` `1`).
- **Hardship Authorizations Recorded:** S1 `VFT` (`team-30`) `grandfatheredEmergencyCompletion-v1` (`1,320` CU, cleared before S1 rollover); S2 none; S3 `team-29` ordinary `mandatoryRosterCompletion-v1` (`44` CU, `1` spot).
- **Combined `12`-Season Mixed-Revision Summary:** `12` completed seasons (`9` pre-amendment T06A seasons + `3` post-amendment `seed=61001` contender seasons), `984` completed rounds, `14,760` regular-season games, `72` markets, `23` autonomous trades (`min=0, max=4, mean=1.917`), `864` shortlisted proposals (`648 + 216`), `47` bilateral approvals (`36 + 11`). Explicitly labeled **mixed-revision evidence** (not claimed as a single uniform production revision), though none of the 9 pre-amendment seasons had a `capGrandfathered` team needing mandatory hardship relief.

## 5. Authorization Integrity, Persistence & Legacy Compatibility Audit

- **Authorization Integrity:** `CareerFinances.validate()` does not independently grant acquisition room or persist `hardshipCapRelief`; `GmCareer.validate()` computes `_hardshipCapReliefByTeam` dynamically from consumed `HardshipAuthorization` records matching `HardshipOffer`, `AcquisitionOrigin.hardship` acquisitions, `transactionIds`, `usedAmount == actualUsed`, `durationYears == 1`, `<= 800` CU/signing, `<= 1,600` CU cumulative overage, and `grandfatheredPayroll` baseline without ordinary-relief stacking. Tampered `usedAmount` or non-hardship (`initialPool`/`clearance`) forgery fails closed.
- **Schema v32 Persistence & Expiration:** `HardshipAuthorization.reason` (`'grandfatheredEmergencyCompletion-v1'`), `additionalAmount`, `usedAmount`, `transactionIds`, and `TeamFinances.grandfatheredPayroll` persist in schema v32 without schema v33; Season 1 -> Year 2 rollover expires the 1-year emergency contracts and resets `hardshipSettlement` to `notStarted`.
- **Legacy Compatibility:** Existing `mandatoryRosterCompletion-v1` (`1,000` CU ceiling) records continue to decode and validate identically. Older pre-T06B0-R1 application revisions will reject an active Season 1 `grandfatheredEmergencyCompletion-v1` record prior to Season 2 rollover.

## 5. Read-Only Analysis of T06A Unexecuted Approvals & Participation

(Preserved from T06B0 read-only audit of [t06a-telemetry.json](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t06a-telemetry.json)):

- **19 Unexecuted Bilateral Approvals (`36` approved -> `17` executed, `reevaluationsPerformed = 0`):** `12` (`Career-PlayIn` S3 `R30: 6`, `R40: 6`, `exec = 0`) were strictly skipped by the `2/franchise/season` limit before reevaluation; `7` (`Career-PlayIn` S3 `R10: 2`, `R20: 2`, `R50: 1`, `R55: 1`; `Career-Playoff` S3 `R20: 1`, `exec = 1`) were skipped before reevaluation by either `1/franchise/market` or `2/franchise/season`.
- **Participation & Templates (`54` T06A markets):** `8,524` generated (`playerForPlayer` `84.3%`, `playerAndFuturePickForPlayer` `13.5%`), `17` executed (`futurePick+player` `11/17` = `64.7%`, `player` `6/17` = `35.3%`); `contending` appeared in only `2/34` executed sides (`5.9%`) vs `432/1,566` (`27.6%`) of team-market observations.

## 6. Final Validation Matrix

- `dart format --output=none --set-exit-if-changed` (9 touched Dart files): **PASS** (`0` changed).
- `dart analyze` (`packages/simulation_core`) & `flutter analyze`: **PASS** (`0` issues).
- `git diff --check` & `git diff --cached --check`: **PASS** (exit `0`).
- Focused hardship regression (`dart test test/career/t06b0_hardship_deadlock_test.dart`): **PASS (4/4)** (post-final test addition).
- Full `packages/simulation_core` suite (`dart test`): **PASS (1,232/1,232)** (reused on identical production semantics).
- Flutter offseason & clearance tests (`test/league_offseason_workflow_test.dart`, `test/offseason_clearance_ui_test.dart`): **PASS (17/17)** (reused on identical production semantics).
