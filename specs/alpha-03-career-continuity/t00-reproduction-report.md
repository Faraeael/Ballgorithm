# ALPHA-03 T00 — Baseline Establishment, Defect Reproduction & Specification Report

**Date:** 2026-12-14  
**Milestone:** `ALPHA-03` (`specs/alpha-03-career-continuity`)  
**Clean Development Worktree:** `E:\ballgorithm-career-continuity`  
**Local Branch:** `feat/alpha-03-career-continuity`  
**Starting Commit / Tree:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` / `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0` (matches `origin/feat/m009-t05c-a-season-history`)

---

## 1. Baseline & Workspace Verification

- **Original workspace (`E:\ballgorithm-dev`):** Preserved untouched (`08ed8401c16502fe363076dfc5e88089c564874c`, protected modifications and untracked artifacts intact).
- **Repair worktree (`E:\ballalgorithm-pub01-repair`):** Inspected read-only without modification; on `repair/alpha-02d-pub-01` at `b1b599c86cd6c1d326e02daa272b3d611045cb6f` with dirty `MM` and `windows/flutter/generated_*` entries, so it was not reused.
- **New clean worktree (`E:\ballgorithm-career-continuity`):** Created from exact published commit `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (tree `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0`).
- **SDK & dependencies:** Native Dart `3.12.2` (`C:\flutter\bin\cache\dart-sdk\bin\dart.exe`) and Flutter `3.44.2` verified; `dart pub get` (`packages/simulation_core`) and `flutter pub get` succeeded.

---

## 2. Issue Classification & Reproduction Results

| # | Reported Issue | Classification | Exact Failing Operation / Evidence |
|---|---|---|---|
| 1 | Career replacement archive conflict | **Reproduced** | `test/alpha_03_t00_reproduction_test.dart` #1: `FileGmCareerStorage.writeArchive` throws `GmCareerStorageException: Conflicting historical archive already exists for slot "default" year 1 (career "career-a")` when Career B calls `continueToNextSeason(confirmed: true)` after replacing Career A in `slot: 'default'`. |
| 2 | Unsigned rookie progression UI block | **Reproduced** | `test/alpha_03_t00_reproduction_test.dart` #2: With `unsignedUser > 0` and `RookieAiSigningService().pendingRights(career).isNotEmpty`, `RookieAiSigningService` resolves AI rights in domain while leaving human rights deferred, but `CareerHomeScreen` renders `home-primary-cta` as `'Manage Rookie Signing'` and hides `'Resolve AI Rookie Signing'`. |
| 3 | Carried / acquired draft-right accessibility gap | **Reproduced** | `test/alpha_03_t00_reproduction_test.dart` #3: A Year-1 `CarriedUnsignedProspect` + `DraftRights` in Year-2 `careerDraftRights` / `carriedUnsignedProspects` is absent from `GmRookieSigningScreen` (`find.text('Carried Prospect')` finds nothing), while `GmCareerController.signDraftedRookie` -> `RookieSigningService.signDraftedRookie` signs it cleanly with roster & financial updates. |
| 4 | Batch simulation & incoming trade offer expiration | **Reproduced** | `test/alpha_03_t00_reproduction_test.dart` #4: `simulateRegularSeasonBatch(expectedStartRound: 1, roundCount: 15, confirmed: true)` runs all 15 rounds without pausing at Round 10 when 3 real `IncomingTradeOffer`s are generated at Round 10; by Round 15 those offers have already transitioned to `IncomingTradeOfferStatus.expired` (`ageBoundaryReached`). |
| 5 | Misleading UI guidance (3 strings) | **Confirmed through source** | Verified in `rookie_signing_screen.dart:110-111`, `career_rotation_screen.dart:813-822,1607-1609`, and `career_market_tab.dart:54-56` against `RookieSigningService`, `CareerRotationService.automaticFor`, and `CareerTradeWindowPolicy`. |

---

## 3. Root-Cause Findings

1. **Archive Namespace Collision (`career_storage.dart:621-631`, `career_setup_screens.dart:757-758`, `career_controller.dart:226-247`):**
   `FileGmCareerStorage.resolveArchivePath` and `InMemoryGmCareerStorage._archives` key season archives by `(slot, seasonYear)` without `careerId`. Setup/replacement overwrites only the active save file in `slot`, leaving Career A's `ballgorithm_gm_career_archive_y1.json` on disk.
2. **Home UI Gating vs. Domain Readiness (`career_home_screen.dart:485-517,909-939`):**
   `CareerHomeScreen` prioritizes `unsignedUser > 0` ahead of `RookieAiSigningService().pendingRights(career).isNotEmpty` and gates the `Sign Rookies` checklist step on `unsignedUser == 0`, even though `OffseasonReadinessGate` only requires AI rookie decisions to be resolved.
3. **Rookie Signing Screen Scope (`rookie_signing_screen.dart:36-54`):**
   `GmRookieSigningScreen` exits early when `!draft.isCompleted` and only iterates `draftExecutionState.selections`, ignoring `career.careerDraftRights` and `career.carriedUnsignedProspects` that `RookieSigningService.signDraftedRookie` already supports.
4. **Uninterrupted Batch Loop (`career_controller.dart:887-945,1444-1468`):**
   `_saveCareerState` records newly created pending offers in `_newIncomingTradeOfferIds`, but `simulateRegularSeasonBatch` never inspects the per-round delta to pause at the completed-round boundary.
5. **Stale UI Copy:**
   Three strings reflect pre-M010/pre-ALPHA-02A assumptions (`Financial terms are not modeled`, `in roster order`, `Transactions are closed during Regular Season`).

---

## 4. Focused Test & Analysis Results

- `flutter test --no-pub test/alpha_03_t00_reproduction_test.dart`: **PASS (4/4)** — executed in `E:\ballgorithm-career-continuity` with `NO_PROXY=127.0.0.1,localhost`.
- `flutter analyze --no-pub test/alpha_03_t00_reproduction_test.dart`: **PASS** (`No issues found!`).
- Full `simulation_core` and Flutter regression suites were **NOT RUN** per T00 instructions (reusing accepted `b1b599c86cd6c1d326e02daa272b3d611045cb6f` baseline evidence: 1,269 core / 425 Flutter).

---

## 5. Deliverables Created

- `specs/alpha-03-career-continuity/spec.md`
- `specs/alpha-03-career-continuity/architecture.md`
- `specs/alpha-03-career-continuity/tasks.md`
- `specs/alpha-03-career-continuity/t00-reproduction-report.md`
- `test/alpha_03_t00_reproduction_test.dart`
