# ALPHA-04 — Player Development Architecture & Candidate Formulas

**Milestone:** `ALPHA-04`  
**Current Schema:** v33 (Proposed v34 for T02 implementation)

---

## 1. Attribute Aging Families (12 Authoritative `PlayerAttributes`)

| Family | Attributes | Dev Window | Peak | Plateau | Decline | Notes |
|---|---|---|---|---|---|---|
| **1. Physical & Motor** | `athleticism`, `stamina` | 19–24 | 23–26 | 26–28 | 29+ (steeper 33+) | Earliest decline; drives veteran athletic drop-off. |
| **2. Perimeter & Ball Skills** | `threePoint`, `midrange`, `freeThrow`, `ballHandling`, `passing` | 19–27 | 25–29 | 28–32 | 33+ (gradual) | Shooting & skill hold longer than athleticism. |
| **3. Interior & Two-Way** | `insideScoring`, `perimeterDefense`, `interiorDefense`, `rebounding` | 19–26 | 25–29 | 29–31 | 32+ (moderate) | `perimeterDefense` declines slightly earlier than `rebounding`. |
| **4. Mental & IQ** | `basketballIQ` | 19–30 | 28–33 | 31–35 | 36+ (minimal) | Late-career IQ offsets part of physical decline. |

---

## 2. Candidate Deterministic Formula (Provisional, Pre-Calibration)

For each eligible surviving player at completed `seasonYear` with pre-aging `age` (`19..37`), `overall = attributes.overallRating`, `headroom = (potential - overall).clamp(0, 100)`, and `trajectory`:

1. **Trajectory Age Shift (`ageShift`):**
   - `earlyBloomer`: `effectiveAge = age + 2`
   - `steady`: `effectiveAge = age`
   - `lateBloomer`: `effectiveAge = age - 2`
   - `volatile`: `effectiveAge = age` (with 1.5x variance scale)
2. **Base Growth / Decline Curve (`baseCurve(effectiveAge, family)`):**
   - Growth phase (`effectiveAge <= 24`): positive base scaled by `headroomFactor = (headroom / 18.0).clamp(0.15, 1.35)` (soft ceiling: even `headroom == 0` retains `0.15` for rare breakouts when paired with positive noise).
   - Prime/Plateau (`25..29` skill/two-way, `23..28` physical, `28..35` IQ): near-zero mean (`-0.3` to `+0.8`).
   - Decline phase (`29+` physical, `32+` two-way, `33+` skill, `36+` IQ): negative base accelerating smoothly with age (`-0.8` to `-3.5` per year).
3. **Order-Independent Player PRNG:**
   - Seed = `fnv1a32('$generationSeed|$seasonYear|${player.id.value}|$policyVersion') & 0x7FFFFFFF`.
   - Uses isolated `DeterministicRandom(seed)` — never touches game-simulation or league-generation PRNG streams, and ignores `GmCareer.id` and iteration order.
   - Draws one shared player-season momentum scalar `seasonMomentum` (centered at `0`, wider for `volatile`, creating natural breakout/bust years) plus small per-attribute noise.
4. **Per-Attribute Update & Clamping:**
   - `delta_attr = round(baseCurve + seasonMomentum * familyScale + attrNoise).clamp(-7, 8)`
   - `nextAttr = (oldAttr + delta_attr).clamp(0, 100)`
   - `nextOverall = nextAttributes.overallRating` (unweighted rounded mean of all 12 attributes).
   - `nextPotential = max(profile.potential, nextOverall)` (Option C soft ceiling preserving `potential >= overallRating`).

---

## 3. Rollover Integration Order (`SeasonRolloverPlanner` / `SeasonRolloverService`)

1. **Preconditions & Immutable Year N Archive:** Create and verify `SeasonArchive` for `completedYear` before any Year N+1 player mutation.
2. **Retirement (`age >= 38`):** Emit `RetiredPlayerRecord` with Year N `finalOverall` and transfer remaining contract years to `GuaranteedLiability`.
3. **Annual Player Development (`C3`):** Apply `PlayerDevelopmentService.develop(...)` to all surviving non-retired eligible players using pre-aging `age` (`19..37`), deduplicated by `PlayerId`:
   - Rostered players (`standard` + `twoWay`, human & AI equivalently)
   - Surviving `freeAgentPool` entries
   - Carried unsigned draft prospects (`careerDraftRights` + `carriedUnsignedProspects`, including newly drafted Year N unsigned rights)
4. **Age Increment:** Set `nextProfile.age = profile.age + 1` (`20..38`).
5. **Contract, Free-Agent & Draft Population:** Expire/continue contracts, replenish `FreeAgentPool` if below floor, generate Year N+1 `draftOrder` and `draftClass` (Year N+1 `draftClass` is NOT developed at rollover).
6. **Financial Settlement & `GmCareer` Assembly:** Settle finances, attach `SeasonDevelopmentRecord`, and return `nextCareer`.

---

## 4. Proposed Schema v34 & Neutral Extension Boundary

- **Schema v34 (`GmCareer.currentSchemaVersion = 34`):**
  - `developmentPolicyVersion` (`int`, e.g., `1`)
  - `developmentHistory` (`List<SeasonDevelopmentRecord>` — per-year summary + `PlayerDevelopmentDelta` records, preventing double development on recovery/replay)
  - Lossless `v33 -> v34` migration: `developmentPolicyVersion: 1`, `developmentHistory: const []` (no retroactive development for prior seasons).
- **Future Coaching / Facility Boundary:**
  - `DevelopmentModifierContext` (pure value object, neutral `1.0` multipliers / `0` offsets in ALPHA-04) passed into `PlayerDevelopmentService` so future staff/facility milestones can plug in without altering the core signature.
