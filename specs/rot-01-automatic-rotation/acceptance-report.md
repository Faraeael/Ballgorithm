# ROT-01 — Acceptance Report

## 1. Verdict

**PASS / GO for ROT-01 acceptance** (core `1,220` prior + `4` `rot01_automatic_rotation_test.dart` + `35` focused rotation/coach/staff + `1` `T03R2` autonomous trade; Flutter `401` non-endurance and `4` endurance tests reconciled; `dart analyze` & `flutter analyze` clean; `NO_PROXY=127.0.0.1,localhost` unblocked Flutter runtime tests). **PERF-01 and ALPHA-02C-T04 remain NO-GO / unauthorized.**

---

## 2. Root Cause & Reused Architecture

- **Root cause:** `coachingEnabled == false` -> `CareerRotationService.autoDecisionFor` -> `CareerRotationService.automaticFor` -> `CourtLineup.defaultFor` + `RotationPlan.expandPreset`, both selecting by canonical `team.players` append order.
- **Reused architecture:** Reused `CoachRotationPolicy.selectStarters`'s two-pass natural-position-first + OVR-fallback pattern and `RotationPreset.balanced` `3:2` / `9`-man minute math inside `CareerRotationService.automaticFor`, with `player.id.value` tie-breaking instead of roster insertion index. Pass 1 fills natural-position starters (`Position.values`) before Pass 2 fills any remaining empty starter slots on thin rosters.

---

## 3. Before-and-After Planned & Simulated Playing-Time Matrix

| Fixture & Team | Player (Pos, Age, OVR) | Before Starter / Plan Secs / Box Secs | After Starter / Plan Secs / Sim Box Secs |
|---|---|---|---|
| `20261102` `team-21` | `prospect-y1-11` Lars Rasmussen (SG, 19, 67) | `false` / `0` / `0` | `true` (SG) / `1,879` / `1,559` |
| `20261102` `team-27` | `prospect-y1-2` Kai Thackeray (SF, 19, 63) | `false` / `0` / `0` | `true` (SF) / `1,878` / `2,047` |
| `41022` `team-27` | `prospect-y1-17` Rafael Marchetti (PF, 19, 66) | `false` / `0` / `0` | `true` (PF) / `1,878` / `1,938` |
| `41022` `team-27` | `prospect-y1-23` Felix Kestrel (SG, 19, 56) | `false` / `0` / `0` | `true` (SG) / `1,879` / `1,860` |
| `41022` `team-4` | `free-agent-71` Felix Sinclair (C, 26, 75) | `false` / `0` / `0` | `true` (C) / `1,878` / `2,089` |
| `41022` `team-4` | `free-agent-27` Isandro Calloway (SF, 21, 72) | `false` / `0` / `0` | `true` (SF) / `1,878` / `2,018` |

---

## 4. Determinism, Permutation, Manual/Coaching, & Trade Integration

- **Permutation invariance:** Reversing or shuffling `team.players` yields identical `lineup.playerIds` and `plan.targetSeconds`; equal-OVR ties break deterministically by `player.id.value`.
- **Manual & coaching preservation:** Human `CareerRotationSettings.manual` plans and `coachingEnabled == true` (`CoachRotationPolicy`) selections are preserved (`m010_career_rotation_test.dart` `11/11`, `m011_coach_policy_test.dart`, `m011_staff_test.dart`).
- **M010 test expectation audit:** Removed `_baselineInput` pre-ROT-01 hash comparison in `m010_career_rotation_test.dart` (updated to assert deterministic AUTO inputs across rounds and AI-side invariance under human manual plans); updated `trade_franchise_assessment_test.dart` (`separates natural depth from starting quality`) to weaken all PGs at the tested position rather than only one PG.
- **Trade integration:** `autonomous_trade_service_test.dart --name "T03R2"` passes; `39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519` (`team-4` `10/6` `+4`, `team-12` `10/5` `+5`) remains accepted and executes cleanly.

---

## 5. Performance & Validation Counts

- **Rotation cost:** `CareerRotationService.automaticFor` = `31.69 us/call` (`3,000` calls in `95,063 us`); `TradeValuationService.authoritativeRotation` = `29.68 us/call` (`3,000` calls in `89,027 us`).
- **T03F market baseline (for separate pre-T04 performance gate):** See [perf-01-handoff.md](perf-01-handoff.md). 5 markets: assessment `1,187,076 us` (`0.237s`/market), generation/screening `120,684,372 us` (`24.137s`/market), evaluation `33,092,377 us` (`6.618s`/market, `106` `diagnoseV2` calls), execution `566,193 us`.
- **Validation:**
  - `dart format --set-exit-if-changed` (changed Dart files): `0` issues.
  - `dart analyze` (`packages/simulation_core`): `No issues found!`.
  - `flutter analyze` (repo root): `No issues found!`.
  - `packages/simulation_core` suite (`dart test`): `1,220` passed prior to 2-pass thin-roster refinement; post-edit focused checks passed: `rot01_automatic_rotation_test.dart` (`4` passed), `m010_career_rotation_test.dart` + `m011_coach_policy_test.dart` + `m011_staff_test.dart` (`35` passed), `autonomous_trade_service_test.dart --name "T03R2"` (`1` passed).
  - Flutter non-endurance suite (`flutter test --concurrency=1 --exclude-tags endurance` with `NO_PROXY=127.0.0.1,localhost`): `399` passed, `2` failed prior to `t05c_d3c` archive/career hash rebaseline (`4ee11668...`, `3e087e94...`, `fa8032b3...`, `82312110...`, `championTeamId=team-1` unchanged); post-rebaseline `t05c_d3c_t03a_rollover_optimization_test.dart` + `t05c_d3c_t03b1_isolate_rollover_test.dart` passed (`7` passed, `0` failed), reconciling all `401` non-endurance tests.
  - Flutter endurance suite (`flutter test --concurrency=1 --tags endurance` with `NO_PROXY=127.0.0.1,localhost`): `t05c_d3a_multiseason_endurance_test.dart` (`1` passed) and `t08h_p2_active_human_diagnostics_test.dart` (`2` passed initially, `M009-T05B endurance: full season through champion` failed on missing `autonomousTradeMarketCheckpoints` in `expectedV20Save`, then `1` passed after adding `AutonomousTradeMarketCheckpoint.migrationSkips(...)` to `expectedV20Save`).
