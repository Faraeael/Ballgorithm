# ALPHA-04 — Calibration Plan

**Milestone:** `ALPHA-04` (Player Development and Regression)

---

## 1. Two-Level Calibration Strategy

1. **Level 1 — Isolated Development Diagnostics (Fast, No Game Simulation):**
   - Synthetic boundary archetypes (age 19–37 across all 4 trajectories and potential gaps `0..30`).
   - Real generated populations (5+ held-out seeds, 10 consecutive annual development steps without game simulation).
   - Verifies deterministic replay, iteration-order invariance, `0..100` attribute bounds, `potential >= overallRating`, age-curve slopes, family differentiation (physical declining before IQ), and breakout/bust tail frequencies.
2. **Level 2 — Limited Integrated Career Validation:**
   - 2–3 bounded multi-season production rollovers (3–5 seasons) verifying interaction with `FreeAgentGenerator` replenishment, `DraftGenerator` replenishment, retirement at age 38, trade/contract evaluation, and save/reload recovery.

---

## 2. Proposed Acceptance Metrics & Provisional Target Bands

*(Pre-registered provisional targets for T03 tuning; not yet owner-approved realism claims.)*

- **Annual OVR Delta by Age Group:**
  - Age `19..21`: mean `+2.0` to `+4.5` (positive skew, breakout tail `>= +6`)
  - Age `22..24`: mean `+1.0` to `+3.0`
  - Age `25..28`: mean `-0.3` to `+0.8` (plateau)
  - Age `29..32`: mean `-1.2` to `-0.2`
  - Age `33..37`: mean `-2.5` to `-0.8`
- **Attribute-Family Differentiation:** Physical (`athleticism`, `stamina`) mean decline onset 2–4 years earlier than Skill (`threePoint`, `passing`) and 4–6 years earlier than `basketballIQ`.
- **Long-Term Population Stability (10-Year Isolated Horizon):**
  - League mean OVR drift within `+/- 2.0` points of baseline (`~54.7`–`56.5`).
  - Elite (`>= 75` OVR) share remains bounded (`1.5%`–`6.0%`, preventing 90+ inflation).
  - Low-rated (`< 45` OVR) share does not collapse or explode (`<= 20%`).
- **Draft-Class Replenishment:** Top-10 rookies (`meanOVR ~61`, `meanPOT ~86`) overtake aging veterans within 2–4 seasons.
