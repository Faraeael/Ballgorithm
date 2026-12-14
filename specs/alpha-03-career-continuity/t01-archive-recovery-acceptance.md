# ALPHA-03 T01 — Safe Career Replacement, Archive Isolation & Recovery Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-03` (`specs/alpha-03-career-continuity`)  
**Worktree:** `E:\ballgorithm-career-continuity`  
**Branch:** `feat/alpha-03-career-continuity`  
**Base Commit:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (tree `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0`)

---

## 1. Archive Namespace Implementation

- **Identity tuple:** `(slot, careerId, seasonYear)`.
- **Filesystem-safe key encoding:** `FileGmCareerStorage.encodeCareerKey(careerId)` validates `careerId.trim().isNotEmpty` and computes `'cid_${SeasonArchiveCodec.digestOf(careerId).substring(0, 32)}'` (36-character lowercase hex-prefixed identifier), preventing path traversal (`..`, `/`, `\`), Windows reserved-name issues, and case-insensitive collisions on Windows.
- **Paths (`FileGmCareerStorage.resolveArchivePath`):**
  - Career-scoped (`careerId != null`):
    - `slot == 'default'`: `ballgorithm_gm_career_archive_${careerKey}_y$seasonYear.json`
    - `slot != 'default'`: `ballgorithm_gm_career_${slot}_archive_${careerKey}_y$seasonYear.json`
  - Legacy (`careerId == null`):
    - `slot == 'default'`: `ballgorithm_gm_career_archive_y$seasonYear.json`
    - `slot != 'default'`: `ballgorithm_gm_career_${slot}_archive_y$seasonYear.json`
- **In-memory storage (`InMemoryGmCareerStorage`):** Keys `_archives` by `(slot, careerId ?? '', seasonYear)` with identical isolation, idempotency, conflict rejection, and legacy compatibility.

---

## 2. Career Identity Guarantees

- `GmCareer.fromSetupResult` (`packages/simulation_core/lib/src/career/gm_career.dart`) now uses `DateTime.now().microsecondsSinceEpoch` plus a monotonic process-local sequence counter (`_nextCareerInstanceSeq++`) when `id` is omitted, guaranteeing distinct career IDs even for independent careers created within the same millisecond using identical setup parameters.
- No save schema change was introduced (remains schema v33).

---

## 3. Legacy Archive Compatibility & Promotion

- **Read/Check (`readArchive`, `hasArchive`):**
  - When `careerId` is supplied (or resolved from the active career in `slot` when `careerId == null`), storage checks the career-scoped path first.
  - If absent, it inspects the legacy slot/year archive using `SeasonArchiveCodec.decodeAndVerify` (offloaded via `classifyExistingArchiveWorker` on file storage):
    - Matching `careerId`: returns the legacy archive without deleting it.
    - Foreign `careerId`: returns `null` / `false` (never leaks another career's archive).
    - Corrupt legacy archive: throws `GmCareerStorageException` (never treated as missing).
- **Write (`writeArchive`):**
  - Validates incoming `archiveJson` against `expectedDigest`, `expectedSeasonYear`, and `expectedCareerId` (`ArchiveVerifyRequest`).
  - If a matching legacy archive exists and the career-scoped destination does not:
    - Matching digest: performs verified non-destructive copy (`.tmp` stage, flush, SHA-256 verification, atomic promote) into the career-scoped path while leaving the legacy file intact.
    - Conflicting digest for the same `careerId`: throws `GmCareerStorageException`.
    - Foreign or corrupt legacy archive: left untouched on disk while the new career writes to its own career-scoped path.

---

## 4. Active-Career Replacement & Verified Recovery

- **Backup path (`FileGmCareerStorage.resolveReplacedBackupPath`):**
  - `slot == 'default'`: `ballgorithm_gm_career_replaced_${careerKey}.json`
  - `slot != 'default'`: `ballgorithm_gm_career_${slot}_replaced_${careerKey}.json`
- **Replacement sequence (`replaceActiveCareer`):**
  1. Validates `newCareerJson` before touching disk.
  2. If an active save exists in `slot`, reads and validates it (`GmCareerCodec.decode`); unreadable active saves abort replacement.
  3. Writes the previous career JSON to `.tmp`, flushes, promotes to the career-scoped backup file, and reads back + decodes to verify `id == previousCareer.id`. Any backup failure aborts replacement without modifying the active save.
  4. Commits `newCareerJson` atomically via `write(...)`.
- **Supported recovery procedure:**
  - `GmCareerController.listReplacedCareerIds({slot})` enumerates verified retained career backups for `slot`.
  - `GmCareerController.restoreReplacedCareer({careerId, slot})` (backed by `FileGmCareerStorage.restoreReplacedCareer` / `InMemoryGmCareerStorage.restoreReplacedCareer`) verifies the retained backup, preserves the current active career via `replaceActiveCareer` if different, promotes the restored career into `slot`, and reloads `_career`, immediately restoring access to `loadSeasonArchive(...)` and `exportCareerBundle(...)` for that career's preserved historical archives.
- **Confirmation UI (`CareerLeaguePreviewScreen._handleStartCareer`):**
  - Updated dialog copy communicates that replacing the active save retains a recoverable backup of the previous career and its historical archives, and routes replacement through `careerController.startCareer` / `replaceActiveCareer`.

---

## 5. Rollover, History & Bundle Integration

- `GmCareerController._persistPreparedTransition` passes `careerId: current.id` to `archiveStorage.writeArchive(...)`, preserving archive-before-rollover ordering, SHA-256 digests, and `_draftRecoveryRequired` semantics.
- `GmCareerController.loadSeasonArchive` (used by `CareerSeasonDetailScreen` and `ArchivedSeasonGameResultsScreen`), `exportCareerBundle`, and `importCareerBundle` all pass `careerId` explicitly so history inspection and bundle transfer are strictly career-isolated.

---

## 6. Focused Validation Results

All commands executed in `E:\ballgorithm-career-continuity` (with `NO_PROXY=127.0.0.1,localhost` for `flutter test`):

| Command | Result | Scope / Notes |
|---|---|---|
| `dart format --set-exit-if-changed lib/src/career/gm_career.dart` & `dart analyze lib/src/career/gm_career.dart` (in `packages/simulation_core`) | **PASS** (0 issues) | Clean formatting and static analysis. |
| `dart format --set-exit-if-changed ...` & `flutter analyze --no-pub ...` (8 modified/added Flutter source & test files) | **PASS** (0 issues) | Clean formatting and static analysis. |
| `flutter test --no-pub -j 1 test/alpha_03_t01_archive_recovery_test.dart test/alpha_03_t00_reproduction_test.dart` | **PASS (11/11)** | 7/7 T01 tests + 4/4 T00 tests (Test 1 converted to corrected-behavior regression; Tests 2–4 preserved as T02/T03 defect evidence). |
| `flutter test --no-pub -j 1 test/t05c_b_archive_persistence_test.dart` | **PASS (10/10)** | Updated lines 571 and 747 for career-scoped archive path/check. |
| `flutter test --no-pub test/career_storage_test.dart test/t05c_b_archive_persistence_test.dart test/t05c_d1_real_rollover_persistence_test.dart` (prior sequential run `task-385`) | **PASS** on `career_storage_test.dart` (5/5) & `t05c_d1_real_rollover_persistence_test.dart` (7/7) | `t05c_d1` Test 13 updated for same-career conflict semantics. |

Full `simulation_core` and Flutter regression suites were **NOT RUN** per T01 scope.

---

## 7. Remaining Limitations

- A dedicated multi-slot UI picker or UI button for browsing/restoring replaced career backups is intentionally out of scope for T01 (recovery is exposed via `GmCareerController.listReplacedCareerIds` and `GmCareerController.restoreReplacedCareer`).
- T02 (independent AI rookie signing & carried/acquired draft-right UI) and T03 (batch simulation incoming-offer interruption & UI guidance updates) remain unimplemented and are still reproduced as open defects in `test/alpha_03_t00_reproduction_test.dart` #2–#4.
