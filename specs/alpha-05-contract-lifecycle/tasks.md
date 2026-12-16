# ALPHA-05 Tasks — Contract Extensions and Player Releases

- [x] **T00 — Contract Lifecycle Architecture Audit & Specification**
  - Narrow ALPHA-04 post-publication integrity review (and UI-only `My Unsigned Rights` fix published at `5a215b5`).
  - Branch `feat/alpha-05-contract-lifecycle` created from verified ALPHA-04 baseline.
  - Contract, financial, liability, and roster audit + `spec.md`, `architecture.md`, `tasks.md`, `t00-contract-lifecycle-audit.md`.

- [x] **T01 — Contract Lifecycle Domain Rules, Schema v35 & Extension Transactions**
  - Introduce schema `v35` (`GuaranteedLiability.origin`, `extensionOfferLedger`, lossless `v34 -> v35` migration).
  - Implement `ContractExtensionService` (sequential `ContractSource.extension`, deterministic willingness, bounded attempts) and trade/rollover/retirement support for sequential extensions.
  - Focused unit & rollover tests.

- [x] **T02 — Player Releases, Retained Liabilities & Financial Integrity**
  - Implement `PlayerReleaseService` (immediate release to `freeAgentPool`, `RosterRules` minimum/positional guards, `GuaranteedLiability` dead-salary preservation, `userRotation` cleanup).
  - Reconcile `capPayrollFor` and `cashPayrollFor` across release + re-signing + retirement.
  - Focused unit & persistence recovery tests.

- [x] **T03 — AI Contract Management & Annual Lifecycle Integration**
  - Implement `AiContractManagementService` at deterministic offseason and regular-season checkpoints using identical legality/financial rules.
  - Multi-year rollover & AI parity tests.

- [x] **T04 — Player-Facing Contract Management UI**
  - Wire `Extend Contract` and `Release Player` workflows into `CareerPlayerProfileScreen._ContractTab` and `CareerTeamTab` status badges, backed by `GmCareerController` atomic persistence.
  - Responsive widget + E2E persistence tests.

- [x] **T05 — Integrated Career Acceptance & Verified Publication**
  - Candidate commit (`fe98344` -> `ad915d7` -> `903bf3b`), full validation (`simulation_core` 1,291 passed + 78 Flutter test files passed across 4 serial batches + `dart format` + `dart analyze` + `flutter analyze --no-pub` clean), acceptance report (`t05-final-acceptance-report.md`), and verified publication on `origin/feat/alpha-05-contract-lifecycle`.
