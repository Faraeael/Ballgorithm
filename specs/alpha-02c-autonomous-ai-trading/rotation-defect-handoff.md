# ALPHA-02C — Confirmed AI Automatic Rotation Defect Handoff

> **Status:** Confirmed production defect in the automatic rotation fallback (`CareerRotationService.automaticFor` / `CourtLineup.defaultFor`). **Mandatory prerequisite for ALPHA-02C-T04 autonomous market activation.** Not fixed in T03; T03R2's assessment/screening workaround is isolated to autonomous trade evaluation and is **not** a repair of the production rotation or simulation system.

---

## 1. Root Cause Summary

1. **`coachingEnabled == false` by default:** In `StaffState.empty()` and all standard career setups where coaching is disabled (or when a team's head coach is vacant), `CareerRotationService.autoDecisionFor` (`packages/simulation_core/lib/src/career/career_rotation_service.dart:321-356`) falls back to `CareerRotationService.automaticFor(standardTeam)` (`authority = RotationAuthority.automatic`).
2. **`CourtLineup.defaultFor` uses canonical roster append order:** `CareerRotationService.automaticFor` (`career_rotation_service.dart:139-159`) calls `CourtLineup.defaultFor(standardTeam)` (`packages/simulation_core/lib/src/simulation/court_lineup.dart:98-120`), which selects the **first eligible player per primary position in `team.players` roster order** — ignoring OVR, age, and player quality.
3. **`RotationPlan.expandPreset` uses canonical roster append order:** `RotationPlan.expandPreset(preset: RotationPreset.balanced, ...)` assigns bench minutes to the **first four non-starter players in `team.players` roster order** and assigns `0` seconds to all remaining players.
4. **Rookie and free-agent acquisitions are appended to the end of `team.players`:**
   - Original roster players occupy indices `0..11` (`player-*-1..12`).
   - Drafted rookies (`prospect-y1-*`, indices `12–13`) and free-agent signings (`free-agent-*`, indices `13–15`) are appended after index `11`.
   - Roster additions do not reorder `team.players` or trigger an OVR-ranked automatic rotation recalculation.
   - Consequently, newly drafted rookies and free-agent signings receive **0 planned seconds** (`planStarter = false, planSeconds = 0`) whenever `automaticFor` is active.

---

## 2. Reproducible Career Fixtures & Observed Evidence

### Fixture 1: `seed=20261102`, `FranchiseSituation.playIn`, `completedRounds=20`
- Career JSON SHA-256: `ae5dc4125506fcd3ac2dc4d0217ec0924cfa4b17e3192fc5118db2a7476b4b58`
- **Wildwood Raptors (`team-21`):** `coachingEnabled=false`, `authority=automatic`
  - `prospect-y1-11` Lars Rasmussen (SG, OVR 67, age 19, index 12): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
  - `player-21-2` Isandro Ortega (SG, OVR 58, age 32, index 1): `planStarter=true`, `planSeconds=1879`, `boxGames=20`, `boxSeconds=28800`
- **Ironshore Leviathans (`team-27`):** `coachingEnabled=false`, `authority=automatic`
  - `prospect-y1-2` Kai Thackeray (SF, OVR 63, age 19, index 12): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
  - `player-27-4` Alonso Delacroix (SF, OVR 45, age 19, index 3): `planStarter=true`, `planSeconds=1878`, `boxGames=20`, `boxSeconds=28800`

### Fixture 2: `seed=41022`, `FranchiseSituation.tanking` + `FreeAgentAcquisitionService`, `completedRounds=10`
- Career JSON SHA-256: `02f75b1ad943d5a7ae1b6a9c5c2a36e7b281346e93d3610f00bdfb72126500a3`
- **Ironshore Leviathans (`team-27`):** `coachingEnabled=false`, `authority=automatic`
  - `prospect-y1-17` Rafael Marchetti (PF, OVR 66, age 19, index 12): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
  - `player-27-4` Luca Okonkwo (PF, OVR 47, age 21, index 3): `planStarter=true`, `planSeconds=1878`, `boxGames=10`, `boxSeconds=14400`
  - `prospect-y1-23` Felix Kestrel (SG, OVR 56, age 19, index 13): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
- **Redstone Coyotes (`team-4`):** `coachingEnabled=false`, `authority=automatic`
  - `free-agent-71` Felix Sinclair (C, OVR 75, age 26, index 15): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
  - `player-4-5` Fabricio Delacroix (C, OVR 63, age 23, index 4): `planStarter=true`, `planSeconds=1878`, `boxGames=10`, `boxSeconds=14400`
  - `free-agent-27` Isandro Calloway (SF, OVR 72, age 21, index 13): `planStarter=false`, `planSeconds=0`, `boxGames=0`, `boxSeconds=0`
  - `player-4-4` Cassius Whitlock (SF, OVR 64, age 35, index 3): `planStarter=true`, `planSeconds=1878`, `boxGames=10`, `boxSeconds=14400`

*(Note: In `career_season_fixtures.dart`, `_fabricateRegularSeason` also takes `team.players.take(8)` for fabricated box scores, while `RegularSeasonGameAdapter.createInput` passes `CareerRotationService.decisionFor` -> `automaticFor` into real simulated games.)*

---

## 3. Consequences for Simulation and Autonomous Trading

1. **Live game simulation:** AI teams playing with `coachingEnabled == false` (or vacant head coach) bench their best drafted rookies and free-agent acquisitions in favor of lower-OVR original roster players, distorting win-loss records, player stats, and standings.
2. **Autonomous trading (T01/T02/T03):** T01 `TradeFranchiseAssessment` relies on `autoDecisionFor` for `starter`, `rotationContributor`, and `positionQuality`, creating a divergence from `TradeValuationService.diagnoseV2` (which ranks by OVR within natural position). T03R2's `authoritativeRotation` and `youngProductive` exclusions mitigate this inside autonomous trade screening only; they do **not** fix actual game rotations or coach-disabled careers.

---

## 4. Required Prerequisite Scope (Separate Milestone Before T04)

Before activating `ALPHA-02C-T04` autonomous market scheduling:
- Fix `CareerRotationService.automaticFor` (or `CourtLineup.defaultFor` / `RotationPlan.expandPreset` for AI automatic rotations) so AI teams without an active coach plan rank starters and rotation minutes by player quality/position rather than canonical `team.players` append order, while preserving existing M005/M010/M011 manual and coaching-philosophy rotation contracts.
