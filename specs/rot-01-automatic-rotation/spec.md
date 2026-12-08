# ROT-01 — Deterministic Automatic Rotation and Lineup Integrity

## 1. Problem Statement

When `staff.coachingEnabled == false` (the default career configuration) or a franchise has no employed head coach, `CareerRotationService.autoDecisionFor` fell back to `CareerRotationService.automaticFor`, which called `CourtLineup.defaultFor` and `RotationPlan.expandPreset(RotationPreset.balanced, ...)`. Both helpers selected starters and reserves strictly by canonical `team.players` roster insertion order. Because drafted rookies (`prospect-y1-*`) and free-agent acquisitions (`free-agent-*`) are appended to the end of `team.players`, stronger eligible players routinely received `0` planned and simulated minutes.

---

## 2. Scope and Design Boundaries

- **Corrected boundary:** `CareerRotationService.automaticFor(Team standardTeam, {GameRules? rules})` (`packages/simulation_core/lib/src/career/career_rotation_service.dart`).
- **Preserved helpers:** `CourtLineup.defaultFor` and `RotationPlan.expandPreset` remain unchanged so M005/M006 simulation tests and golden ledgers are preserved.
- **Preserved modes:**
  - **Coaching enabled (`coachingEnabled == true` with employed head coach):** Uses `CoachRotationPolicy.planFor` unchanged.
  - **Human manual rotation (`userRotation.isManual == true`):** Valid human-authored lineups and minute targets are never overwritten; existing manual repair behavior remains intact.
  - **Coaching disabled / vacant fallback:** Uses the corrected `CareerRotationService.automaticFor`.

---

## 3. Corrected Automatic Selection Policy

1. **Eligibility:** Filters to `standardTeam.roster.standardPlayers` (excluding two-way and training-camp players; requires `>= 5` eligible standard players).
2. **Deterministic ranking:** Sorts eligible players by `overallRating` descending, with `player.id.value` ascending as the final tie-breaker — completely independent of roster insertion order.
3. **Starting lineup (`5` slots):** For each `slot` in `Position.values` (`PG, SG, SF, PF, C`), selects the highest-ranked unchosen eligible player whose natural `position == slot`; if none is available (positionally thin roster), falls back to the highest-ranked unchosen eligible player. Constructs `CourtLineup.create(team: standardTeam, slotOrderedPlayers: chosen)`.
4. **Bench & minute allocation:**
   - For `5`-player rosters: each starter receives `regulationCap` (`2,880`s).
   - For `6+`-player rosters: selects `min(eligible.length, 9) - 5` (up to `4`) reserves from the remaining ranked non-starters (`overallRating` desc, `player.id.value` asc). Allocates `14,400`s using `3:2` starter-to-reserve weights, distributing integer division remainders to starters in canonical court-slot order first and then selected reserves in deterministic selection order.
   - Constructs `TeamRotationPlan.create(team: standardTeam, preset: RotationPreset.custom, targets: ...)`, satisfying all `GameInput` rotation invariants (`14,400`s total, `0..2880`s cap, no duplicates, no two-way/unavailable players).

---

## 4. Lifecycle Reassessment

`CareerRotationService.autoDecisionFor` and `CareerRotationService.automaticFor` are derived on demand from authoritative current roster state (no persistent cache or schema v33 needed). Initial generation, rookie signings, free-agent acquisitions, trades, removals, offseason clearance, season rollover, and save/reload immediately reflect the updated roster.
