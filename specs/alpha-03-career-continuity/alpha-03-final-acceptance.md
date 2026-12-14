# ALPHA-03 — Career-Loop Continuity and Recovery Final Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-03` (`specs/alpha-03-career-continuity`)  
**Branch:** `feat/alpha-03-career-continuity`  
**Base Commit:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (tree `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0`)  
**Tested Executable/Test Candidate Commit:** `e9632c0632057c2e00378c25194b915dc77068fd` (tree `787227d2f3b69abf6aff57d5143fa52453db896a`)  
**Career Schema:** v33 (preserved; no migration)

---

## 1. Original Four Reproduced Defects & Corrected-Behavior Regressions

All four defects reproduced in `T00` (`test/alpha_03_t00_reproduction_test.dart`) are fixed and converted to passing corrected-behavior regressions:

1. **Career Replacement Archive Conflict (T01):** Replacing Career A with Career B no longer fails Career B's Season 1 rollover with `Conflicting historical archive already exists`; both careers' Year 1 archives remain distinct, digest-verified, and readable.
2. **Unsigned Rookie Progression UI Block (T02):** `CareerHomeScreen` prioritizes pending AI rookie decisions (`RookieAiSigningService().pendingRights(career).isNotEmpty`) independently of human unsigned rights, and the offseason checklist reflects `OffseasonReadinessGate` without forcing `unsignedUser == 0`.
3. **Carried & Acquired Draft-Right Accessibility Gap (T02):** `GmRookieSigningScreen` exposes eligible current-year, carried, and trade-acquired human-owned draft rights (including pre-draft carried/acquired rights) via `RookieSigningService.signDraftedRookie`, deduplicated and ownership-validated.
4. **Batch Simulation Incoming-Offer Interruption (T03):** `GmCareerController.simulateRegularSeasonBatch` pauses at the committed round boundary when genuinely new pending `IncomingTradeOffer`s are durably persisted, lets the player inspect `TradeInboxScreen`, and explicitly resumes remaining rounds without re-interrupting on previously pending offers.

---

## 2. Architecture, Storage, Gameplay & UI Summary

- **Archive Namespace & Legacy Compatibility:** Archives are keyed by `(slot, careerId, seasonYear)` via `cid_<sha256[0..32]>` (`FileGmCareerStorage.encodeCareerKey`). Legacy slot/year archives are read only when decoded and verified to match the requested `careerId`, promoted non-destructively when matching, rejected on foreign mismatch, and never silently ignored when corrupt.
- **Safe Replacement & Recovery:** `replaceActiveCareer` decodes and validates the previous active career, writes and verifies a career-scoped replacement backup (`resolveReplacedBackupPath`), and atomically commits the new active career. `listReplacedCareerIds` and `restoreReplacedCareer` provide verified recovery. `GmCareer.fromSetupResult` uses wall-clock + monotonic sequence identity without affecting deterministic simulation or fingerprints.
- **Rookie Signing & Deferral:** `Keep Rights` provides non-mutating deferral; carried and trade-acquired rights reuse `RookieSigningService` and `FinancialTransactions.signRookie` with full roster, cap, and duplicate-signing validation.
- **Batch Interruption & Guidance:** `BatchSimulationResult` (`completed`, `pausedForIncomingOffers`, `cancelled`, `phaseBoundaryStopped`, `failed`) tracks completed/remaining rounds, enforces `cancelled > pausedForIncomingOffers > phaseBoundaryStopped > completed`, preserves Round 55 deadline actionability until Round 56 continuation, and invalidates stale continuation on independent progression or career change. Unfinished batch continuation is intentionally in-memory only (persisted offers remain in Trade Inbox across restarts).
- **Corrected Player Guidance:**
  - `GmRookieSigningScreen`: displays authoritative `FinancialRules` contract term, Year 1 salary, cap room, and cash payroll impact.
  - `CareerRotationScreen`: accurately describes `AUTO` selection by overall rating at each position and head-coach philosophy influence.
  - `CareerMarketTab`: driven by `CareerTradeWindowPolicy.evaluate(career)` distinguishing open regular-season trading through Round 55, post-Round-55 deadline closure, and Play-In/Playoff closure.
- **Responsive UI:** Verified across mobile (`360x640`, `393x852`, `320x640`, `390x844` at 1.6x text scale), tablet (`720x900`), and desktop (`1280x800`) widget fixtures.

---

## 3. Committed-Source Validation Results

Executed in isolated clean worktree `E:\ballgorithm-alpha03-verify` (with `NO_PROXY=127.0.0.1,localhost` for `flutter test`):

| Check | Outcome | Details |
|---|---|---|
| `dart analyze` (`packages/simulation_core`) | **PASS** (0 issues) | Clean on committed source. |
| `flutter analyze --no-pub` (root) | **PASS** (0 issues) | Re-verified after final test-fixture update (`e9632c0`). |
| `dart format --set-exit-if-changed` | **PASS** (0 changed) | Verified on all modified/created ALPHA-03 source and test files. |
| Full `simulation_core` (`dart test`) | **PASS (1,269 / 1,269)** | Exit code 0; 0 failed, 0 skipped (`packages/simulation_core` unchanged in `e9632c0`). |
| Full Flutter suite Batch 1 (15 files) | **PASS (48 / 48)** | Initial run 44/46 (`alpha_02c_t04_market_integration_test.dart` updated for T03 pause/resume); re-run 4/4 pass. |
| Full Flutter suite Batch 2 (15 files) | **PASS (76 / 76)** | Exit code 0 (`alpha_03_t00..t03` included). |
| Full Flutter suite Batch 3 (15 files) | **PASS (160 / 160)** | Exit code 0. |
| Full Flutter suite Batch 4 (15 files) | **PASS (88 / 88)** | Initial run 85/86 (`persistent_career_flow_test.dart` Scope 13 updated for valid replacement backup); re-run 3/3 pass. |
| Full Flutter suite Batch 5 (15 files) | **PASS (83 / 83)** | Initial run 74/76 (`t05c_d3b_crash_worker.dart`, `t05c_d3b_windows_fault_test.dart`, `t05c_d3b_archive_durability_test.dart` updated for career-scoped archive paths); re-run 3/3 and 6/6 pass. |
| **Aggregate Flutter Suite (75 / 75 files)** | **PASS (455 / 455)** | **0 failed, 0 skipped.** |

---

## 4. Remaining Limitations

- No dedicated multi-save UI picker for browsing replaced career backups (recovery is exposed via `GmCareerController.listReplacedCareerIds` and `GmCareerController.restoreReplacedCareer`).
- Unfinished batch continuation (`_lastBatchResult`) is in-memory only and does not survive application restart (persisted incoming offers remain discoverable in Trade Inbox).
- Physical Android device performance, memory, and battery remain unmeasured in this desktop/headless verification milestone.
