# ALPHA-04 T02 — Annual Player Development Integration, Lifecycle Coverage & Schema v34 Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-04` (`specs/alpha-04-player-development`)  
**Branch:** `feat/alpha-04-player-development`  
**Base Commit:** `4461575ab708586385c35c24a4849841b626832e` (tree `bbb30f78d45c8d42f8feaa63c6c86af17d6331e9`)  
**Career Schema:** v34 (`GmCareer.currentSchemaVersion = 34`, `GmCareerCodec.currentSchemaVersion = 34`)

---

## 1. Rollover Integration & Execution Order

- **Authoritative Integration Point:** `SeasonRolloverPlanner._planValidated` computes annual development **once per surviving eligible `PlayerId`** via `PlayerDevelopmentService.develop(...)`, stores the resulting `SeasonDevelopmentRecord` on `SeasonRolloverPlan.developmentRecord`, and `SeasonRolloverService._rolloverFromProof` commits it atomically into `GmCareer.developmentHistory` alongside `nextLeague`, `nextProfiles`, and `carriedUnsignedProspects`.
- **Execution Order:**
  1. Preconditions & immutable Year N `SeasonArchive` (`RolloverValidationProof` / `SeasonArchiveCodec`)
  2. Retirement (`age >= 38`) + `RetiredPlayerRecord` + `GuaranteedLiability`
  3. Annual Player Development (`C3`) using pre-aging `age` (`19..37`) and `career.developmentPolicyVersion`
  4. Age increment (`age + 1`)
  5. Contract continuation/expiration, `NextSeasonPopulationService` (FA top-up + Year N+1 `draftClass`), financial settlement
  6. Atomic `GmCareer` assembly & persistence
- **Exact-Once Eligibility:** Covers human & AI rostered players (standard & two-way), surviving `freeAgentPool` entries, and carried/drafted unsigned prospects (`careerDraftRights` / `draftExecutionState.draftRights` -> `CarriedUnsignedProspect.withDevelopment`). Excludes retiring players (`age >= 38`) and newly generated Year N+1 `draftClass` / FA top-up additions. Enforced via `developedPlayerIds.add(playerId.value)` guard.

---

## 2. Schema v34 & Development History Contract

- **New Types (`packages/simulation_core/lib/src/career/season_development_record.dart`):**
  - `DevelopmentPopulation` (`rostered`, `freeAgent`, `unsignedProspect`)
  - `PlayerDevelopmentEntry` (`playerId`, `playerName`, `position`, `population`, `teamId`, `preAgingAge`, `previousAttributes`, `attributeDeltas`, `previousOverall`, `updatedOverall`, `previousPotential`, `updatedPotential`, `isBreakout`)
  - `SeasonDevelopmentRecord` (`seasonYear`, `policyVersion`, canonically sorted unique `entries`)
- **`GmCareer` & `GmCareerCodec` (v34):**
  - Added `developmentPolicyVersion` (validated `== 1`) and `developmentHistory` (validated: no duplicate `seasonYear`, all `seasonYear < currentYear`, consistent attribute/overall reconstruction).
  - `< v34` saves migrate losslessly with `developmentPolicyVersion: 1` and `developmentHistory: const []` (no retroactive development, no synthetic backfill). Rejects `developmentPolicyVersion` / `developmentHistory` inside `< v34` JSON.
- **Storage Growth (Measured + Extrapolated, `seed = 20261028`):**
  - Year 1 `SeasonDevelopmentRecord` (`506` entries: `439` rostered, `41` FA, `26` unsigned prospects): **`342,523` bytes** (`~334.5 KB`).
  - Linear extrapolation (no duplication into `SeasonArchive`): **~3.3 MB** at 10 seasons, **~10.0 MB** at 30 seasons.

---

## 3. Focused Validation Results

- `dart analyze` (`packages/simulation_core`) & `flutter analyze --no-pub` (root): **PASS** (0 issues).
- `dart test test/career/alpha_04_t02_development_rollover_test.dart`: **PASS (2/2)** — `ALPHA04_T02_DIAG totalEntries=506 retired=4 rostered=439(mean=0.50) fa=41(mean=0.68) prospect=26(mean=1.85) devRecordBytes=342523`.
- `dart test test/career/t05c_c2_c1_unsigned_prospect_continuity_test.dart`: **PASS (5/5)**.
- `dart test test/career/alpha_02b_t02_lifecycle_rollover_test.dart`: **PASS (7/7)**.
- `flutter test --no-pub -j 1 test/t05c_d1_real_rollover_persistence_test.dart test/alpha_02b_t02_persistence_recovery_test.dart`: **PASS (9/9)**.
- Full `simulation_core` and Flutter suites: **NOT RUN** per T02 scope.
