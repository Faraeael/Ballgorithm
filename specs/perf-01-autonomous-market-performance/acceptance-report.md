# PERF-01 — Acceptance Report

## 1. Verdict

**PASS / GO for PERF-01 publication** (with qualified engineering performance result: `generate()` reduced from `23.333 s/market` to `0.041 s/market` — `562.96x` speedup, beating `< 1 s` target; combined 8-market average reduced from `30.919 s/market` to `3.609 s/market` — `8.57x` speedup, `88.33%` reduction, with `8/8` exact SHA-256 behavioral equivalence and `1,223` full `simulation_core` tests passing). **ALPHA-02C-T04 remains unauthorized / unstarted.**

---

## 2. ROT-01 Regression Qualification Closure

- **`m010_career_rotation_test.dart`:** Removing `_baselineInput` (which used `CourtLineup.defaultFor` + `RotationPlan.expandPreset`) was required because `AUTO` now selects by basketball suitability; `AUTO` determinism across 45 fixtures and `MANUAL` AI-side invariance remain verified alongside `rot01_automatic_rotation_test.dart`.
- **`t05c_d3c` rollover tests:** Both `t05c_d3c_t03a` and `t05c_d3c_t03b1` were rebaselined after the final ROT-01 production refinement (`7` passed, `0` failed) and still enforce byte-identical rollover/isolate/controller parity and archive SHA-256 integrity.
- **`t08h_p2_active_human_diagnostics_test.dart`:** Replaced `AutonomousTradeMarketCheckpoint.migrationSkips(...)` in `expectedV20Save` with an independent literal expectation over rounds `[10, 20, 30, 40, 50, 55]` (`skippedByMigration`), eliminating production helper duplication.
- **Full `simulation_core` validation:** Completed on the final `PERF-01` production candidate (`1,223` passed, `0` failed, up from `1,220` via the `3` new `PERF-01` tests).

---

## 3. Verification Summary

- **Behavioral Equivalence:** `8/8` benchmark cohorts (`5` T03D + `3` held-out T03R2) match pre-optimization `reference-hashes.json` SHA-256 digests identically.
- **Positive-Control Transaction (`R10-20261028`, `39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519`):** `Team-4` `10/6`, `Team-12` `10/5`, input career immutable, `1` autonomous receipt, Year-2 R2 pick transferred to `Team-12`, save/reload parity, replay rejected (`staleProposal`), prior `TradeEvaluationContext` invalidated (`StateError`).
- **Full `packages/simulation_core` suite (`dart test`):** `1,223` passed, `0` failed (`18m 16s`).
- **Focused `PERF-01` test (`perf01_evaluation_context_test.dart`):** `3` passed, `0` failed (`29s`).
- **Focused Flutter persistence/controller (`alpha_02b_t02_persistence_recovery_test.dart`, `alpha_02b_t04c_controller_e2e_test.dart` with `NO_PROXY=127.0.0.1,localhost`):** `5` passed, `0` failed.
- **Analysis & Formatting:** `dart analyze` (`No issues found!`), `flutter analyze` (`No issues found!`), `dart format --set-exit-if-changed` (`0` changed across 9 files), `git diff --check` (exit `0`).
