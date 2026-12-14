# ALPHA-03 — Implementation & Acceptance Tasks

**Milestone:** `ALPHA-03` (Career-Loop Continuity and Recovery)  
**Baseline:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f`

---

## Task Sequence

- [x] **T00 — Baseline Establishment, Defect Reproduction and Specification** (Current)
  - Clean worktree `E:\ballgorithm-career-continuity` on `feat/alpha-03-career-continuity`.
  - Focused reproduction tests in `test/alpha_03_t00_reproduction_test.dart`.
  - Specification, architecture, tasks, and reproduction report delivered for owner review.

- [x] **T01 — Safe Career Replacement, Career-Scoped Archive Isolation & Recovery**
  - Scope: `packages/simulation_core/lib/src/career/gm_career.dart`, `lib/features/career/career_storage.dart`, `lib/features/career/rollover_isolate_workers.dart`, `lib/features/career/career_setup_screens.dart`, `lib/features/career/career_controller.dart`.
  - Implemented career-scoped archive paths (`(slot, careerId, seasonYear)` via `cid_<sha256[0..32]>`), monotonic career identity generation, non-destructive legacy archive compatibility, verified previous-career replacement backups, and `restoreReplacedCareer` / `listReplacedCareerIds` recovery.
  - Acceptance record: `specs/alpha-03-career-continuity/t01-archive-recovery-acceptance.md`.

- [x] **T02 — Independent AI Rookie Signing, Human Deferral & Carried/Acquired Draft-Right UI**
  - Scope: `lib/features/career/career_home_screen.dart`, `lib/features/career/offseason_overview_screen.dart`, `lib/features/career/rookie_signing_screen.dart`.
  - Decoupled AI rookie signing accessibility and offseason checklist completion from `unsignedUser == 0`; added `Keep Rights` non-mutating deferral and secondary `Manage Rookie Signing` access.
  - Unified `GmRookieSigningScreen` over current-year selections and `careerDraftRights` + `carriedUnsignedProspects` (including pre-draft carried and trade-acquired rights), and replaced misleading financial copy with authoritative `FinancialRules` contract & cap/cash impact.
  - Acceptance record: `specs/alpha-03-career-continuity/t02-rookie-rights-acceptance.md`.

- [x] **T03 — Batch Simulation Incoming-Offer Interruption & Accurate UI Guidance**
  - Scope: `lib/features/career/career_controller.dart`, `lib/features/career/career_home_screen.dart`, `lib/features/career/career_rotation_screen.dart`, `lib/features/career/career_market_tab.dart`, `test/m010_t03_rotation_editor_test.dart`.
  - Pause `simulateRegularSeasonBatch` at the completed-round boundary when a genuinely new pending `IncomingTradeOffer` is durably persisted; allow inspection and explicit resume without re-interrupting on previously pending offers; verify Round 55, cancellation, save failure, and `draftRecoveryRequired` handling.
  - Update the AUTO rotation and Market trade-window guidance strings to match authoritative domain behavior (rookie-signing copy was completed in T02).
  - Acceptance record: `specs/alpha-03-career-continuity/t03-batch-interruption-acceptance.md`.

- [x] **T04 — Focused Career-Loop Continuity Acceptance & Publication Verification**
  - Scope: Full `simulation_core` (1,269/1,269) and full Flutter (455/455 across 75 files in 5 non-overlapping batches) committed-source validation on isolated worktree `E:\ballgorithm-alpha03-verify` at candidate commit `e9632c0632057c2e00378c25194b915dc77068fd` (tree `787227d2f3b69abf6aff57d5143fa52453db896a`), plus Dart/Flutter analysis and targeted formatting.
  - Acceptance record: `specs/alpha-03-career-continuity/alpha-03-final-acceptance.md`.
