# ALPHA-04 — Implementation & Acceptance Tasks

**Milestone:** `ALPHA-04` (Player Development and Regression)  
**Branch:** `feat/alpha-04-player-development`  
**Base Commit:** `4461575ab708586385c35c24a4849841b626832e`

---

## Task Sequence

- [x] **T00 — Domain Audit, Progression Architecture and Calibration Design**
  - Audited `Player`, `PlayerAttributes`, `PlayerCareerProfile`, `RookieProspect`, `SeasonRolloverPlanner`, and `SeasonRolloverService`.
  - Ran 3-seed player population diagnostics (`20261028`, `20261030`, `987654321`; 1,080 rostered, 270 FA, 270 draft prospects).
  - Delivered `spec.md`, `architecture.md`, `tasks.md`, `t00-player-population-audit.md`, and `calibration-plan.md` for owner review.

- [x] **T01 — Deterministic Attribute-Level Development Engine & Unit Tests**
  - Implemented `PlayerDevelopmentService`, `AttributeAgingFamily`, `DevelopmentModifierContext` (neutral), `PlayerDevelopmentRequest`, and `PlayerDevelopmentResult` in `packages/simulation_core/lib/src/career/player_development_service.dart` (exported via `simulation_core.dart`).
  - Added `packages/simulation_core/test/career/player_development_service_test.dart` (7 tests) and verified 35/35 passing across T01 + related `DeterministicRandom`, `PlayerCareerProfile`, and rollover tests.
  - Acceptance record: `specs/alpha-04-player-development/t01-development-engine-acceptance.md`.

- [x] **T02 — Rollover Integration, Schema v34 Persistence & Lifecycle Coverage**
  - Integrated `PlayerDevelopmentService` into `SeasonRolloverPlanner` / `SeasonRolloverPlan` / `SeasonRolloverService` (post-archive/retirement, pre-`age + 1`) with exact-once `PlayerId` coverage across rostered, free-agent, and carried unsigned prospects.
  - Added `SeasonDevelopmentRecord` / `PlayerDevelopmentEntry`, `CarriedUnsignedProspect.withDevelopment`, and Schema v34 (`developmentPolicyVersion`, `developmentHistory`) with lossless `< v34 -> v34` migration and no retroactive development.
  - Acceptance record: `specs/alpha-04-player-development/t02-rollover-integration-acceptance.md`.

- [x] **T03 — Population Calibration & Balance Verification**
  - Froze T01 provisional baseline (`player_development_service.dart` SHA-256 `7EB456A5626E5D351530779F8C14D6BD0D687418F20ACE09AB8E4EA17CEBC15A`), ran Level 1 calibration diagnostics (`[20261028, 20261030, 987654321]`), evaluated Candidates 1–3, and selected Candidate 3 (`_trajectoryGrowthMultiplier`, `headroom / 15.0` clamped `0.10..1.80`, balanced decline curves).
  - Verified generalization on held-out seeds (`[135792468, 246813579, 314159265]`) and 3-year Level 2 authoritative rollover (`alpha_04_t03_calibration_test.dart`).
  - Acceptance record: `specs/alpha-04-player-development/t03-calibration-report.md`.

- [x] **T04 — Player-Facing Development Report & History UI**
  - Add Offseason Development Report screen/card, roster `+/-` OVR change badges, and player profile recent development history while preserving scouting visibility rules.
  - Responsive mobile/desktop widget tests.

- [x] **T05 — Integrated Career Acceptance & Verified Publication**
  - Candidate commit, isolated committed-source full validation (`simulation_core` + Flutter + analyzers + format), final acceptance report, and verified publication.
