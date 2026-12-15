# ALPHA-04 T03 — Long-Term Player Development Calibration & Population Balance Report

**Date:** 2026-12-15  
**Milestone:** `ALPHA-04` (`specs/alpha-04-player-development`)  
**Branch:** `feat/alpha-04-player-development`  
**Base Commit:** `4461575ab708586385c35c24a4849841b626832e` (tree `bbb30f78d45c8d42f8feaa63c6c86af17d6331e9`)  
**Policy Version:** `1` (Calibrated Candidate 3)

---

## 1. Frozen Provisional Baseline & Seeds

- **Frozen T01 Engine SHA-256:** `7EB456A5626E5D351530779F8C14D6BD0D687418F20ACE09AB8E4EA17CEBC15A` (`player_development_service.dart`, policy version `1`).
- **Calibration Seed Set:** `[20261028, 20261030, 987654321]`.
- **Held-Out Seed Set (frozen separately, not used for tuning):** `[135792468, 246813579, 314159265]`.

---

## 2. Baseline Findings & Candidate Comparison (Calibration Seeds)

### Baseline Imbalances Identified
1. **Early-Bloomer Inversion:** `earlyBloomer` grew *less* from age `20->23` (`+7.5`) than `steady` (`+8.9`) and `lateBloomer` (`+8.8`) because shifting `effectiveAge = age + 2` moved them past the `<= 22` peak growth tier.
2. **10-Year Replenished Inflation:** Under simplified diagnostic top-360 selection with 60 annual draft additions, `rosteredMean` rose from `60.92` (`Y0`) to `69.25` (`Y10`) with `>=75` jumping from `7.1%` to `17.5%` (vs Age-Only Control `63.22`, `>=75 = 4.9%`).
3. **High-Potential Suppression:** `(19, 60, pot=90)` averaged `peakOVR = 78.2` (`0.0%` reaching `88+`).

### Candidate Progression
- **Candidate 1:** Added `_trajectoryGrowthMultiplier(age, trajectory)` (`earlyBloomer` `1.30` at `<=22`, `0.85` at `23..25`; `lateBloomer` `0.70` at `<=22`, `1.25` at `23..28`) and `(headroom / 14.0).clamp(0.20, 1.45)`. Fixed trajectory ordering (`earlyBloomer` `20->23 = 9.6`, `lateBloomer` `23->26 = 7.9`), but `Y10 >=75` reached `18.5%`.
- **Candidate 2:** Lowered base curves (`1.9..2.1` young, steeper `29+` decline) and `(headroom / 22.0).clamp(0.10, 1.75)`. Stabilized `Y10` (`66.46`, `>=75 = 8.6%`), but over-suppressed `(19, 60, pot=90)` to `peakOVR = 73.8`.
- **Candidate 3 (Selected):** Kept Candidate 2's balanced age/decline curves + `_trajectoryGrowthMultiplier`, and set `headroomFactor = (headroom / 15.0).clamp(0.10, 1.80)` (capped `<= 0.4` for `age >= 29`).

---

## 3. Selected Model (Candidate 3) Results: Calibration vs Held-Out

| Metric | Calibration (`[20261028, 20261030, 987654321]`) | Held-Out (`[135792468, 246813579, 314159265]`) |
|---|---|---|
| Controlled `(19, 50, pot=65)` peakOVR / fulfill | `59.3` (`62.2%`, `nearPot=3.8%`) | `59.3` (`62.2%`, `nearPot=3.1%`) |
| Controlled `(19, 55, pot=80)` peakOVR / fulfill | `70.0` (`59.8%`) | `69.7` (`59.0%`) |
| Controlled `(19, 60, pot=90)` peakOVR / fulfill | `77.8` (`59.5%`) | `77.8` (`59.2%`) |
| Trajectory `earlyBloomer` (`20->23` / `23->26` / peakAge) | `8.9 / 1.1 / 25.0` | `8.5 / 1.8 / 25.4` |
| Trajectory `steady` (`20->23` / `23->26` / peakAge) | `8.7 / 3.6 / 27.0` | `8.9 / 3.4 / 27.1` |
| Trajectory `lateBloomer` (`20->23` / `23->26` / peakAge) | `6.1 / 7.0 / 28.8` | `6.3 / 7.2 / 28.8` |
| Trajectory `volatile` (`20->23` / `23->26` / brk) | `8.8 / 3.4 / 21` | `8.8 / 3.1 / 28` |
| Veteran age-28 cumulative (`OVR / ATH / IQ`) | `-15.9 / -26.1 / -3.4` | `-15.3 / -24.9 / -3.6` |
| Draft 10y Peak (`mean / p90 / max / >=80 / >=90`) | `62.1 / 74 / 87 / 7 / 0` | `62.4 / 74 / 86 / 11 / 0` |
| Replenished Y0 -> Y5 -> Y10 `rosteredMean` (`>=75%`) | `60.92 (7.1%) -> 65.16 (9.2%) -> 68.60 (15.9%)` | `60.89 (7.5%) -> 64.88 (7.0%) -> 68.50 (13.8%)` |
| Age-Only Control Y0 -> Y10 `rosteredMean` (`>=75%`) | `60.92 (7.1%) -> 63.22 (4.9%)` | `60.89 (7.5%) -> 63.05 (4.7%)` |

---

## 4. Free-Agent Discrepancy Observation

Initial generation produces a `+14.13` OVR gap between `FreeAgentGenerator` (`68.80`) and initial rostered players (`54.67`), which persists in `Age-Only CONTROL` (`Y0: 60.92`, `Y10: 63.22` when sorted into top-360). This is a generation-pool characteristic outside T03 tuning scope.

---

## 5. Level 2 Authoritative Rollover & Persistence Measurements

Verified in `packages/simulation_core/test/career/alpha_04_t03_calibration_test.dart` (3 consecutive rollovers `Y1 -> Y4`, `seed = 20261028`):
- `Year 1`: `rolloverMs=4329`, `encodeMs=65`, `decodeMs=129`, `careerBytes=889,977`, `devHistBytes=342,770`, `entries=506`.
- `Year 2`: `rolloverMs=4214`, `encodeMs=45`, `decodeMs=122`, `careerBytes=1,373,254`, `devHistBytes=726,377`, `entries=566`.
- `Year 3`: `rolloverMs=4663`, `encodeMs=106`, `decodeMs=153`, `careerBytes=2,239,570`, `devHistBytes=1,141,175`, `entries=612`.
- `SeasonArchive` contains zero `developmentHistory` duplication. *(Windows desktop timings; not Android device benchmarks.)*
