# ALPHA-04 T01 — Deterministic Attribute-Level Development Engine Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-04` (`specs/alpha-04-player-development`)  
**Branch:** `feat/alpha-04-player-development`  
**Base Commit:** `4461575ab708586385c35c24a4849841b626832e` (tree `bbb30f78d45c8d42f8feaa63c6c86af17d6331e9`)  
**Career Schema:** v33 (unchanged; no rollover integration in T01)

---

## 1. Engine Architecture & Policy Version

- **Production File:** `packages/simulation_core/lib/src/career/player_development_service.dart` (exported via `packages/simulation_core/lib/simulation_core.dart`).
- **Policy Version:** `PlayerDevelopmentService.currentPolicyVersion = 1` (unsupported versions throw `UnsupportedError`).
- **Neutral Modifier Boundary:** `DevelopmentModifierContext` is a zero-field `const` value object with no active coaching/facility/playing-time bonuses.
- **No Rollover / Schema Changes:** `SeasonRolloverPlanner`, `SeasonRolloverService`, `GmCareer.currentSchemaVersion` (v33), and game-simulation PRNG streams are untouched.

---

## 2. Formulas, Curves, Trajectories & Potential Policy

- **Seed Derivation:** `derivePlayerSeed` computes 32-bit FNV-1a over UTF-8 `'alpha04-dev|v$policyVersion|s$generationSeed|y$completedSeasonYear|p${playerId.value}'`, masked `& 0x7FFFFFFF` and passed to `DeterministicRandom` (which normalizes `0` to `0x9E3779B9`). Independent of iteration order, `GmCareer.id`, and wall-clock time.
- **Attribute Aging Families (`familyForAttribute`):**
  - `physicalMotor`: `athleticism`, `stamina`
  - `perimeterBallSkills`: `threePoint`, `midrange`, `freeThrow`, `ballHandling`, `passing`
  - `interiorTwoWay`: `insideScoring`, `perimeterDefense`, `interiorDefense`, `rebounding`
  - `mentalIQ`: `basketballIQ`
- **Trajectory Effects:** `earlyBloomer` (`age + 2`, variance `1.0`), `steady` (`age`, `0.8`), `lateBloomer` (`age - 2`, `1.0`), `volatile` (`age`, `1.5` + higher breakout/slump probabilities).
- **Option C Soft Potential Constraint:**
  - When `base > 0`: `headroom == 0 && !isBreakout` yields `0.0` scaled base; `headroom > 0` scales by `(headroom / 18.0).clamp(0.15, 1.35)` (capped at `<= 0.5` for `age >= 29`).
  - Ordinary (`!isBreakout`) outcomes are capped at `overallRating <= previousPotential` (`_capOrdinaryOverallAtPotential`).
  - Bounded breakouts (~3% age `<=24`, ~2% `25..26`, ~0.8% `27..29`, +1% for `volatile`) can exceed `previousPotential`, updating `updatedPotential = max(previousPotential, updatedOverallRating)`.
  - Potential is never reduced on veteran decline.
- **Bounds:** Per-attribute step clamped to `[-7, +8]`, final attribute clamped to `0..100`, and `attributeDeltas` computed from actual post-clamp differences.

---

## 3. Preliminary 3-Seed Population Diagnostics (`[20261028, 20261030, 987654321]`)

- `replayDiffs = 0`, `invalidProfiles = 0`, `clampEvents = 5`.
- **Rostered (`age <= 37`, `n = 1,073`):** `mean = +0.24`, `med = 0`, `min = -4`, `max = +6`, `pos = 40.1%`, `zero = 26.4%`, `neg = 33.6%`, `potInc = 2 (0.2%)`.
  - Age `19..21`: `+2.46`; `22..24`: `+1.22`; `25..28`: `+0.07`; `29..32`: `-0.60`; `33..37`: `-1.91`.
  - Families (`young <= 24` / `vet >= 31`): `physicalMotor` `+1.50 / -2.59`, `interiorTwoWay` `+1.71 / -1.70`, `perimeterBallSkills` `+1.81 / -1.24`, `mentalIQ` `+1.64 / -0.52`.
- **Free Agents (`age <= 37`, `n = 270`):** `mean = +0.47` (from `68.80` baseline OVR vs rostered `54.67` — `14.13` OVR gap preserved for T03 calibration).
- **Draft Prospects (`age 19..22`, `n = 270`):** `mean = +2.11`.

---

## 4. Focused Validation Results

Executed in `E:\ballgorithm-career-continuity\packages\simulation_core`:
- `dart format --set-exit-if-changed` & `dart analyze` (`lib/simulation_core.dart`, `lib/src/career/player_development_service.dart`, `test/career/player_development_service_test.dart`): **PASS** (0 changed, 0 issues).
- `dart test test/career/player_development_service_test.dart test/deterministic_random_test.dart test/generation/player_career_profile_test.dart test/career/t05c_c2_a_rollover_planner_test.dart test/career/t05c_c2_c2c_season_rollover_service_test.dart`: **PASS (35/35)**, exit code 0.
- Full `simulation_core` and Flutter suites: **NOT RUN** per T01 scope.
