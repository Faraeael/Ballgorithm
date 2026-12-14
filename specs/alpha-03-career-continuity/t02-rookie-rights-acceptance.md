# ALPHA-03 T02 — Independent AI Rookie Signing & Carried Draft Rights Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-03` (`specs/alpha-03-career-continuity`)  
**Worktree:** `E:\ballgorithm-career-continuity`  
**Branch:** `feat/alpha-03-career-continuity`  
**Base Commit:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (tree `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0`)

---

## 1. T01 Integrity & Backup Review Disposition

- **Career identity generation (`GmCareer.fromSetupResult`):**
  - Uses `DateTime.now().microsecondsSinceEpoch` + process-local `_nextCareerInstanceSeq++` only when `id == null`; explicit `id`s are preserved unchanged and save/reload preserves `career.id`.
  - Verified `RegularSeasonGameAdapter` and `RegularSeasonRoundService` do **not** read `career.id`; deterministic simulation inputs, seeds, and fingerprints are unaffected by wall-clock identity allocation.
  - Archive ownership does not rely on process-local uniqueness alone: `writeArchive` verifies `expectedCareerId == archive.careerId` and SHA-256 digest (`ArchiveVerifyRequest` + `SeasonArchiveCodec.decodeAndVerify`).
- **Backup & recovery review:**
  - Retained replacement backups are isolated per `(slot, careerId)` via `resolveReplacedBackupPath`; backup verification decodes the full `GmCareer` and checks `decoded.id == previousCareer.id`.
  - Uncertain replacement writes recover via `FileGmCareerStorage.read` (`.bak`/`.tmp` fallback), and `GmCareerController.listReplacedCareerIds` / `restoreReplacedCareer` provide the documented recovery path.
  - **Disposition:** No T01 integrity defects found; no T01 changes required.

---

## 2. Independent AI Rookie Signing & Human Deferral

- **`CareerHomeScreen` (`lib/features/career/career_home_screen.dart`):**
  - `_resolvePrimaryAction` checks `RookieAiSigningService().pendingRights(career).isNotEmpty` ahead of human unsigned rights, exposing `Resolve AI Rookie Signing` (`home-primary-cta`) even when human-owned draft rights remain unsigned.
  - Whenever `_userEligibleUnsignedRightsCount(career) > 0`, a secondary `OutlinedButton` (`home-secondary-rookie-signing`, `'Manage Rookie Signing (N)'`) keeps human rookie signing discoverable throughout `openingOffseason` (before draft, during AI signing, free agency, clearance, and tip-off ready).
  - `_buildOffseasonChecklist` sets `rookiesDone = draftDone && RookieAiSigningService().pendingRights(career).isEmpty`, matching `OffseasonReadinessGate`.
- **Human deferral (`GmRookieSigningScreen`):**
  - Added a non-mutating `Keep Rights` action (`ValueKey('rookie-signing-keep-rights')`) in `AppBar.actions` (so it stays visible at all viewport sizes without shifting the `ListView` layout).
  - Deferring creates no contract, reserves no roster slot, consumes no payroll/cap room, and preserves existing eligibility and signing rules.

---

## 3. Unified Unsigned Rights & Authoritative Contract UI

- **`GmRookieSigningScreen` (`lib/features/career/rookie_signing_screen.dart`) & `GmOffseasonOverviewScreen` (`lib/features/career/offseason_overview_screen.dart`):**
  - Surfaces all eligible human-owned rights without duplication across:
    1. Current-year draft selections (`draftExecutionState.selections` + `draftExecutionState.draftRights`)
    2. Carried unsigned rights (`career.careerDraftRights` + `career.carriedUnsignedProspects`)
    3. Trade-acquired rights (labeled `'Acquired via Trade • Year N'` via `tradeHistory` `TradeAssetKind.rights` / `selectingTeamId != userFranchiseId`)
  - Excludes foreign-owned, retired, free-agent, and already-rostered players from actionable signing, and allows pre-draft access whenever carried/acquired rights exist (with `rookie-signing-predraft-note`).
  - Reuses `GmCareerController.signDraftedRookie` -> `RookieSigningService.signDraftedRookie` and `FinancialTransactions.signRookie`.
  - Replaced both misleading financial strings (`'Financial terms are not modeled in this build.'` and `'No salary, cap or negotiation model exists yet...'`) with authoritative `FinancialRules` calculations (`Year 1 Salary`, `Term`, `Cap room after signing` / `exempt from salary cap`, and `Cash payroll after signing`).

---

## 4. Focused Validation Results

All commands executed in `E:\ballgorithm-career-continuity` (with `NO_PROXY=127.0.0.1,localhost` for `flutter test`):

| Command | Result | Scope |
|---|---|---|
| `dart format --set-exit-if-changed ...` & `flutter analyze --no-pub ...` (5 T02 source & test files) | **PASS** (0 issues) | Clean formatting and static analysis. |
| `dart test test/career/rookie_signing_test.dart test/career/offseason_readiness_test.dart` (in `packages/simulation_core`) | **PASS (29/29)** | Authoritative rookie signing & offseason readiness invariants. |
| `flutter test --no-pub -j 1 test/alpha_03_t02_rookie_rights_test.dart test/alpha_03_t00_reproduction_test.dart test/rookie_signing_ui_test.dart test/rookie_signing_controller_test.dart test/ai_rookie_signing_controller_test.dart` | **PASS (33/33)** | T02 Scenarios A & B + mobile/desktop layout (3/3), updated T00 suite (4/4: T01 fixed, T02 #2/#3 fixed, T03 #4 preserved), `rookie_signing_ui_test.dart` (15/15), `rookie_signing_controller_test.dart` (5/5), `ai_rookie_signing_controller_test.dart` (6/6). |

Full `simulation_core` and Flutter regression suites were **NOT RUN** per T02 scope.

---

## 5. Remaining Limitations

- T03 (batch simulation incoming-offer interruption and the remaining two misleading UI strings in `CareerRotationScreen` and `CareerMarketTab`) remains unimplemented and is still reproduced as open defect #4 in `test/alpha_03_t00_reproduction_test.dart`.
