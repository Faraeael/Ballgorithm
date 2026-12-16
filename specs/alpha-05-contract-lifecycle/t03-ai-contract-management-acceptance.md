# ALPHA-05-T03 — Autonomous AI Contract Management and Integrated Contract Lifecycle

**Status:** ACCEPTED (T03 scope complete; T04 Flutter UI & human controller commands remain unimplemented)  
**Branch:** `feat/alpha-05-contract-lifecycle` (base `5a215b5f250ed765ca4901080b113254c9bf1028`, tree `09f82af1e928e5b3124145ae6b2238210e172ee3`)  
**Workspace:** `E:\ballgorithm-career-continuity`  
**Schema:** Career schema `v35` (lossless `< 35 -> v35` migration with `aiContractCheckpoints` migration skips)

---

## 1. Mandatory T02 Compatibility Closures

- **Historical Standard Guarantees:** Confirmed `CareerFinances.validate` previously enforced `guaranteedYears == durationYears` (`v1 requires full guarantees`). Category-aware enforcement preserves existing standard guarantees (`guaranteedYears == durationYears`) and existing guaranteed two-way contracts while permitting `guaranteedYears: 0` for `RosterCategory.twoWay` extensions.
- **Indirect Trade Reacquisition Restriction:** Added `PlayerTradeRejection.releasedPlayerRestricted` in `PlayerTradeService.buildCandidate` (`packages/simulation_core/lib/src/career/trade_service.dart`), blocking the releasing franchise from reacquiring a released player via trade during `release.seasonYear` across human trades, autonomous AI trades, incoming offers, and counteroffers, while permitting Team B -> Team C trades and `seasonYear + 1` reacquisition.
- **Lifecycle Validation Compatibility:** Updated `GmCareer` (`_validateFreeAgentPool`, `_validateFreeAgentMarket`, `_validateOffseasonClearance`, `_validateHardshipSettlement`, `_validateFreeAgentOffers`, `_validateRookieSignings`), `CareerFinances.validate`, and `FinancialRolloverService._planValidated` so released drafted rookies, released free-agent acquisitions, and `LiabilityOrigin.release` dead-salary obligations remain valid when a released player signs a new contract elsewhere or enters subsequent rollovers.

---

## 2. Autonomous AI Contract Management (`AiContractManagementService`)

- **Service:** `packages/simulation_core/lib/src/career/ai_contract_management_service.dart`
- **Checkpoints & Integration Ordering:**
  1. **Opening Offseason:** Executed inside `OffseasonClearanceService.start` (post-annual development, post-draft/AI rookie signing, post-competitive free-agent market, pre-clearance/hardship) without blocking human offseason progression.
  2. **Regular Season Rounds 30 & 50:** Executed inside `RegularSeasonRoundService._simulateNextRound` strictly between `AutonomousTradeMarketCoordinator.processEligibleCheckpoint` and `IncomingTradeOfferCoordinator.processCompletedRound`, so incoming human trade offers see the post-checkpoint rosters/contracts and never reference newly released players. Batch simulation interruption remains governed solely by genuinely new persisted incoming human trade offers.
- **Human Exclusion & Canonical Ordering:** Skips `career.userFranchiseId`; processes AI teams sorted by `TeamId.value` sequentially against the latest `GmCareer`.
- **Transaction Budgets (Upper Bounds, Not Targets):**
  - Per checkpoint per AI team: `<= 2` accepted extensions, `<= 1` accepted release.
  - Per season per AI team: `<= 4` accepted extensions, `<= 2` accepted releases.
  - Per player per season: `<= 3` valid submitted extension offers (`ExtensionOfferLedger`).
- **Extension & Release Policies:**
  - **Extensions:** Evaluates final-year players sorted by `(OVR descending, playerId ascending)` with meaningful retention value (`standard`: `OVR >= 64` or `age <= 24 && OVR >= 58`; `twoWay`: `OVR >= 56 && age <= 25`), reusing `FreeAgentMarketValueService` and `ContractExtensionService`, never repeating identical rejected terms.
  - **Releases:** Conservative surplus/savings-only releases requiring concrete benefit (e.g., `standardCount >= 15` with redundant `OVR <= 58` and `positionCount >= 2` in `regularSeason`, or `standardCount > 14` with `OVR <= 56` and `positionCount >= 2` in `openingOffseason`, or unguaranteed `twoWay` `OVR <= 54` in `openingOffseason`), preserving `RosterRules`, positional coverage, and automatic rotation legality.
- **Checkpoint Persistence & Migration:** `AiContractCheckpoint` (`packages/simulation_core/lib/src/models/ai_contract_checkpoint.dart`) persisted on `GmCareer.aiContractCheckpoints` (append-only, schema `v35`). Legacy `< 35` saves emit `skippedByMigration` markers for already-passed checkpoints without fabricating historical AI transactions.

---

## 3. Lightweight 3-Seed Opening-Offseason Diagnostics

| Seed | AI Franchises | Candidates | Submissions | Ext Accepted | Ext Rejected | Releases | Zero-Tx Teams | Duration (ms) | Replay Diffs |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `20261028` | 29 | 18 | 18 | 18 | 0 | 0 | 18 | 114 | 0 |
| `20261030` | 29 | 18 | 18 | 18 | 0 | 0 | 17 | 208 | 0 |
| `987654321` | 29 | 18 | 18 | 18 | 0 | 0 | 17 | 120 | 0 |

---

## 4. Verification

- `alpha_05_t03_ai_contract_management_test.dart`: **3/3 passed** (indirect trade reacquisition restriction, opening-offseason/Round 30/50 deterministic checkpoints & replay, human exclusion, beneficial AI release, `< 35` migration skips, 3-season `Y1 -> Y4` multi-year lifecycle, and 3-seed diagnostics).
- Targeted 9-file regression suite + `dart analyze` + `dart format --set-exit-if-changed`: **passed**.
