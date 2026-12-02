# ALPHA-02B-T02 Acceptance Report — Draft Asset Lifecycle, Rollover Materialization, and Schema v31

**Milestone / Task:** ALPHA-02B-T02 / ALPHA-02B-T02-F
**Published Baseline Before T02:** `3a6079fa6f8d602c0fe7f344cbc30b502ffb1248` (`feat/m009-t05c-a-season-history`)
**Specification Reference:** [spec.md](spec.md)
**Verdict:** **ACCEPTED AND APPROVED FOR PUBLICATION**

---

## 1. Change Inventory Reconciliation

The conditional T02 candidate reviewed under ALPHA-02B-T02-F contains **50 code/test changes** plus this acceptance report (**51 paths total**):

- **Modified production files (8):**
  - `packages/simulation_core/lib/src/models/future_draft_pick_inventory.dart` — adds `replenishDraftYear` (`Y + 4` post-draft canonical 60-pick append) and `materializeYear` (maps `currentOwnerTeamId` onto reverse-standings `slotTemplateOrder`, prunes materialized `targetYear`).
  - `packages/simulation_core/lib/src/draft/draft_execution_service.dart` — triggers `replenishDraftYear` atomically inside `_commitSelection` when `state.isCompleted` (60th selection); selections `1..59` leave `futureDraftPicks` untouched.
  - `packages/simulation_core/lib/src/career/gm_career.dart` — activates `currentSchemaVersion = 31`, makes `futureDraftPicks` non-nullable, passes `result.futureDraftPicks` from `CareerSetupResult`, validates canonical horizon ordering unconditionally in `validate()`, and rejects `TradeAssetKind.futurePick` receipts in `_validateTradeHistory()` until T03.
  - `packages/simulation_core/lib/src/career/gm_career_codec.dart` — activates `currentSchemaVersion = 31`, always emits `futureDraftPicks`, deterministically migrates `v1..v30` via `FutureDraftPickInventory.initialFor`, rejects pre-v31 payloads containing `futureDraftPicks`, and fails closed on missing, null, or malformed `futureDraftPicks` in v31+.
  - `packages/simulation_core/lib/src/career/future_draft_pick_migration.dart` — sets `stagedSchemaVersion = GmCareerCodec.currentSchemaVersion` (`31`) and delegates deprecated `encodeAsSchemaV31` / `decodeV31OrMigrate` directly to `GmCareerCodec.encode` / `GmCareerCodec.decode`.
  - `packages/simulation_core/lib/src/career/next_season_population_plan.dart` — adds validated non-nullable `nextFutureDraftPicks` (`targetYear`, `isDraftCompleted: false`).
  - `packages/simulation_core/lib/src/career/next_season_population_service.dart` — computes reverse-standings `slotTemplateOrder` and materializes `nextDraftOrder` + `nextFutureDraftPicks` via `career.futureDraftPicks.materializeYear`.
  - `packages/simulation_core/lib/src/career/season_rollover_service.dart` — propagates `populationPlan.nextFutureDraftPicks` into the next-year `GmCareer`.
- **Modified existing test files (40 total — 33 core, 7 Flutter; reconciled from preliminary count of 39):**
  1. *Synthetic legacy JSON fixture updates (`..remove('futureDraftPicks')` on `v1..v30` downgraded payloads so strict pre-v31 codec rules remain preserved):* 27 files (`22` core, `5` Flutter).
  2. *Synthetic `GmCareer(...)` test helpers advancing `currentYear` directly without `copyWith` (passing explicit matching `FutureDraftPickInventory.initialFor(...)` for the synthetic test year):* 11 files (`10` core, `1` Flutter).
  3. *Production schema version expectations updated from `30` to `31` (plus `32` in the unsupported future-version guard test):* 6 files (`5` core, `1` Flutter; several overlap categories 1 and 2).
  4. *T01 staged-v31 fixture test updated to active production v31 codec calls:* 1 file (`packages/simulation_core/test/career/alpha_02b_t01_future_pick_foundation_test.dart`).
  - Audit confirmed **zero weakened assertions**, **zero skipped tests**, and **zero bypassed production validation**. During T02-F audit, `test/alpha_02b_t02_persistence_recovery_test.dart` was strengthened with explicit assertions on `seasonHistory.length == 1`, `seasonHistory.single.seasonYear == 1`, and disk `SeasonArchiveCodec.digestOf` parity against uninterrupted rollover.
- **New T02 test files (2):**
  - `packages/simulation_core/test/career/alpha_02b_t02_lifecycle_rollover_test.dart`
  - `test/alpha_02b_t02_persistence_recovery_test.dart`
- **Publication report (1):**
  - `specs/alpha-02b-future-draft-assets/t02-acceptance-report.md`

Untracked non-T02 files preserved untouched: `.agents/`, `skills-lock.json`, and `specs/008-30-team-league/t08g-p1-allocation-current.md`.

---

## 2. Schema v31 Single-Path & Fail-Closed Summary

- `GmCareer.currentSchemaVersion == 31` and `GmCareerCodec.currentSchemaVersion == 31`.
- `GmCareer.futureDraftPicks` is non-nullable and unconditionally validated on construction and decode (`draftYears == [currentYear+1..currentYear+3]` before/during draft; `[currentYear+1..currentYear+4]` once `draftExecutionState.isCompleted == true`; 60 canonical picks per year).
- `FutureDraftPickMigration` is deprecated and routes exclusively through `GmCareerCodec` (no split production serializer or v30 fallback writer remains).
- Pre-v31 payloads containing `futureDraftPicks` throw `FormatException`; v31+ payloads missing `futureDraftPicks`, containing `null`, non-list values, duplicates, non-canonical ordering, wrong horizon years, or unknown team IDs fail closed without silent regeneration.

---

## 3. Draft Replenishment & Rollover Lifecycle Summary

- `DraftExecutionService._commitSelection` appends `currentYear + 4` once when `state.isCompleted` becomes `true` (human 60th pick, AI 60th pick, or autodraft completion). Picks `1..59` preserve the 3-year (`180`-pick) pre-completion horizon. Repeated `replenishDraftYear` throws `StateError`.
- `NextSeasonPopulationService._planValidated` builds reverse-standings slots (`slotTemplateOrder`), preserves each asset's `currentOwnerTeamId` while anchoring draft slot strictly to `originalOwnerTeamId` standings, and prunes the materialized year so post-rollover inventory holds `[targetYear+1..targetYear+3]` (`180` picks).
- 3 consecutive draft cycles verified with controlled R1/R2/3-pick/0-pick/multi-hop transfers (`team-5` 0-82 -> #1/#31 picks credited to owning `team-1`; `team-1` 82-0 -> #60 pick credited to owning `team-5`) through draft execution, rookie signing, offseason clearance, and Year 2–4 entry.

---

## 4. Rollover & Draft Persistence Recovery Evidence

Verified in `test/alpha_02b_t02_persistence_recovery_test.dart`:

- **Draft #59 -> #60 failure/recovery:** Failing active save on pick #60 sets `draftRecoveryRequired = true`, leaves disk save at pick #59 with `180` picks and intact ownership transfers; reloading clears recovery and retries #60 once (`240` picks `[2, 3, 4, 5]`); subsequent reloads and `advanceDraft` do not double-replenish.
- **Rollover archive-write and post-archive active-save failures:**
  - Archive write failure preserves Year 1 active save (`draftRecoveryRequired = true`), writes no archive file, and recovers cleanly on reload.
  - Post-archive active write failure keeps Year 1 active save intact on disk, leaves `draftRecoveryRequired = true` blocking immediate retry (`StateError`) until reload, and preserves the valid Year 1 archive on disk.
  - Reloading restores exact Year 1 state with intact `240`-pick inventory and transferred ownership; retry overwrites idempotently without duplicate archive records, producing **byte-identical** Year 2 state relative to uninterrupted rollover, **one logical `SeasonHistoryRecord` (`seasonYear == 1`)**, and exact SHA-256 `SeasonArchiveCodec.digestOf` match on disk.

---

## 5. Ownership Provenance & Deferred T03 Scope

- `FutureDraftPickInventory.transferPick` / `transferBatch` remain pure, immutable, non-RNG inventory transforms validated before T03 trade exposure.
- `TradeAssetKind.futurePick` remains rejected by `GmCareer._validateTradeHistory()` and unexposed in `TradeService` and Flutter trade UI until `ALPHA-02B-T03`.
- Cross-season `futurePick -> pick` receipt lineage validation (`GmCareer.validate`), Stepien Rule enforcement (`PlayerTradeRejection.stepienRule`), `TradeValuation v2`, AI pick-trade logic, and Hardwood Command `Draft Assets` / Trade Center UI remain explicitly deferred to `ALPHA-02B-T03`–`T05`.

---

## 6. Verification & Determinism Parity

### Exact-Candidate Full Suites (prior to T02-F audit-only 3-assertion addition in `test/alpha_02b_t02_persistence_recovery_test.dart`; zero production files modified afterwards)

- `packages/simulation_core`: `dart test` -> **1,152 passed, 0 failed**.
- Root Flutter: `flutter test --exclude-tags endurance` -> **387 passed, 0 failed** (`4` endurance tests excluded by policy).
- Determinism & baseline RNG/gameplay parity vs `3a6079fa6f8d602c0fe7f344cbc30b502ffb1248`: **`PARITY_MATCH: True`** across all four `FranchiseSituation` profiles (`tanking`, `playIn`, `playoff`, `contender`) and Year 1->2 rollover (`archiveDigest`, `y2DraftOrder`, and projected v30 equivalent hashes identical).

### Final Post-Audit Targeted Verification

- `packages/simulation_core`:
  - `dart analyze` -> **No issues found**
  - `dart format --output=none --set-exit-if-changed lib test` -> **Formatted 267 files (0 changed)**
  - `dart test test/models/future_draft_pick_test.dart test/career/alpha_02b_t01_future_pick_foundation_test.dart test/career/alpha_02b_t02_lifecycle_rollover_test.dart --reporter expanded` -> **17 passed, 0 failed**
- Root Flutter:
  - `flutter analyze` -> **No issues found**
  - `dart format --output=none --set-exit-if-changed lib test/alpha_02b_t02_persistence_recovery_test.dart test/t05c_b_archive_persistence_test.dart test/t05c_d1_real_rollover_persistence_test.dart test/t05c_d3b_active_durability_test.dart test/t05c_d3c_t03a_rollover_optimization_test.dart test/t05c_d3c_t03b1_isolate_rollover_test.dart test/rookie_draft_flow_test.dart test/t08h_p2_active_human_diagnostics_test.dart` -> **Formatted 65 files (0 changed)**
  - `flutter test test/alpha_02b_t02_persistence_recovery_test.dart --reporter expanded` -> **2 passed, 0 failed**
- `git diff --check` -> exit code **0**

---

## 7. Next Gated Action

- Proceed only upon explicit owner authorization for **`ALPHA-02B-T03`** (Stepien validation, atomic future-pick trading in `PlayerTradeService`, and cross-season `futurePick -> pick` receipt lineage bridge in `GmCareer.validate`).
