# ALPHA-04 — Player Development and Regression Specification

**Milestone ID:** `ALPHA-04` (extends deferred `C3` rollover policy from `specs/009-regular-season/t05c-c-rollover-contract.md`)  
**Specification Directory:** `specs/alpha-04-player-development`  
**Branch:** `feat/alpha-04-player-development`  
**Base Commit:** `4461575ab708586385c35c24a4849841b626832e` (tree `bbb30f78d45c8d42f8feaa63c6c86af17d6331e9`)  
**Status:** T00 ARCHITECTURE & SPECIFICATION FOR OWNER REVIEW

---

## 1. Problem Statement & Scope

`ALPHA-03` closed multi-season career-loop continuity, archive isolation, rookie-signing progression, and batch trade-offer interruption, while `C2` rollover (`SeasonRolloverPlanner`) currently ages surviving players by `+1` year without changing any attributes, `potential`, or `trajectory`. `ALPHA-04` introduces deterministic annual attribute-level player development and age-related regression during season rollover.

### In Scope
- Deterministic attribute-level annual progression and regression across all 12 `PlayerAttributes`.
- Soft-constraint potential policy (`Option C`) preserving `PlayerCareerProfile.validate` (`potential >= overallRating`).
- Four attribute aging families (`Physical & Motor`, `Perimeter & Ball Skills`, `Interior & Two-Way`, `Mental & IQ`) modulated by `DevelopmentTrajectory`.
- Order-independent per-player deterministic RNG derived from `(generationSeed, seasonYear, playerId, policyVersion)`.
- Exact-once rollover integration in `SeasonRolloverPlanner` / `SeasonRolloverService` (after Year N archive & retirement, before `age + 1` increment).
- Proposed Schema v34 migration (from v33 without retroactive development) and neutral `DevelopmentModifierContext` boundary for future coaching/facilities.
- Minimum player-facing Offseason Development Report, roster `+/-` OVR indicator, and player profile history.

### Out of Scope
- Playing-time / minutes-played development modifiers (deferred to post-ALPHA-04).
- Coaching, assistant/dev staff, medical/training facility, morale, or injury gameplay modifiers (neutral boundary only).
- Changes to game simulation engine, PRNG streams, trade valuation, or financial rules.

---

## 2. Functional Requirements

- **FR-01 (Attribute-Level Growth & Decline):** Annual development MUST update individual integer attributes in `PlayerAttributes` (`0..100`) and never mutate `overallRating` independently of the 12 attributes.
- **FR-02 (Age, Potential & Trajectory):** Young players (`19..24`) generally gain attributes toward `potential`; prime players (`25..29`) plateau or modestly refine skills; veterans (`30..38`) experience family-differentiated decline. `DevelopmentTrajectory` (`earlyBloomer`, `steady`, `lateBloomer`, `volatile`) shifts peak timing and variance.
- **FR-03 (Soft Potential Constraint — Option C):** `potential` acts as a soft ceiling that slows growth as `potential - overallRating` narrows, while allowing rare breakout seasons to push `overallRating` above initial `potential` (updating `potential = max(potential, nextOverall)` to preserve `PlayerCareerProfile.validate`).
- **FR-04 (Order-Independent Determinism):** Re-running rollover, changing team/player iteration order, or creating a new `GmCareer.id` MUST NOT alter any player's development outcome for the same `(generationSeed, seasonYear, playerId, policyVersion)` and pre-rollover state.
- **FR-05 (Exact-Once Eligibility):** Human/AI rostered players (standard & two-way), surviving `freeAgentPool` entries, and carried unsigned draft prospects (`careerDraftRights` / `carriedUnsignedProspects`) develop exactly once per completed season. Retiring players (`age >= 38`) and newly generated Year N+1 `draftClass` prospects do NOT develop.
- **FR-06 (Visibility & UI):** `PublicProspectScoutingView` continues to hide true `potential` and `trajectory`. The UI surfaces previous/current OVR, net OVR change, key attribute deltas, and development stage without exposing hidden random rolls.
