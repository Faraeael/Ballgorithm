# ALPHA-04 T00 — Player Model & Population Audit

**Date:** 2026-12-14  
**Baseline Commit:** `4461575ab708586385c35c24a4849841b626832e` (tree `bbb30f78d45c8d42f8feaa63c6c86af17d6331e9`)

---

## 1. Authoritative Player Model Inventory

- **`Player` (`packages/simulation_core/lib/src/models/player.dart`):** Immutable `id`, `firstName`, `lastName`, `position`, `attributes`.
- **`PlayerAttributes` (`packages/simulation_core/lib/src/models/player_attributes.dart`):** 12 `int` attributes in `0..100`: `insideScoring`, `midrange`, `threePoint`, `freeThrow`, `passing`, `ballHandling`, `perimeterDefense`, `interiorDefense`, `rebounding`, `athleticism`, `stamina`, `basketballIQ`. `overallRating` is **derived** (`(sum / 12).round()`), not stored or position-weighted.
- **`PlayerCareerProfile` (`packages/simulation_core/lib/src/models/player_career_profile.dart`):** `age` (`19..38`), `potential` (`overallRating..100`), `trajectory` (`DevelopmentTrajectory`: `earlyBloomer`, `steady`, `lateBloomer`, `volatile`). `validate(Player)` enforces `potential >= overallRating`.
- **`RookieProspect` & `PublicProspectScoutingView` (`rookie_prospect.dart`, `public_prospect_scouting_view.dart`):** Draft prospects (`age` `19..22`, `projectedRank` `1..90`) store true `potential` and `trajectory` internally while exposing only `estimatedPotentialGrade` and `estimatedPotentialRange` publicly.
- **`positionAttributeOffsets` (`packages/simulation_core/lib/src/generation/position_attribute_offsets.dart`):** Shared positional offsets for `LeagueGenerator` and `FreeAgentGenerator`.

---

## 2. Empirical Generated Population Diagnostics

Run via `dart run` on `CareerSetupService` + `GmCareer.fromSetupResult` across 3 deterministic seeds (`[20261028, 20261030, 987654321]`): `1,080` rostered players, `270` free agents, `270` draft prospects. *(Note: internal generation distributions only, not real-world realism claims.)*

### Rostered Players (`n = 1,080`)
- **OVR:** `min=34, p10=43, p25=48, med=54, mean=54.67, p75=61, p90=67, max=81`
- **Age:** `min=19, p10=21, p25=23, med=27, mean=26.84, p75=30, p90=34, max=38`
- **Potential:** `min=37, p10=49, p25=54, med=61, mean=61.44, p75=68, p90=74, max=95`
- **Potential - OVR:** `min=0, p10=0, p25=1, med=4, mean=6.77, p75=10, p90=18, max=32`
- **By Age Bucket:**
  - `19..21`: `n=151 (14.0%)`, `meanOVR=48.85`, `meanPOT=68.50`, `meanGap=19.65`
  - `22..24`: `n=213 (19.7%)`, `meanOVR=51.66`, `meanPOT=63.09`, `meanGap=11.44`
  - `25..28`: `n=337 (31.2%)`, `meanOVR=55.97`, `meanPOT=60.60`, `meanGap=4.63`
  - `29..32`: `n=236 (21.9%)`, `meanOVR=56.85`, `meanPOT=57.83`, `meanGap=0.97`
  - `33..38`: `n=143 (13.2%)`, `meanOVR=58.61`, `meanPOT=59.46`, `meanGap=0.85`
- **OVR Tiers:** `>=75`: `19 (1.8%)`; `65..74`: `145 (13.4%)`; `55..64`: `347 (32.1%)`; `45..54`: `428 (39.6%)`; `<45`: `141 (13.1%)`.
- **By FranchiseSituation:** `tanking` (`meanOVR=44.95, meanAge=23.40, meanPOT=57.99`), `playIn` (`51.95, 26.94, 57.85`), `playoff` (`58.98, 27.89, 63.60`), `contender` (`65.39, 29.57, 68.82`).
- **Trajectories:** `earlyBloomer` 26.8%, `steady` 25.5%, `lateBloomer` 23.9%, `volatile` 23.9%.

### Free Agents (`n = 270`) & Draft Prospects (`n = 270`)
- **Free Agents:** `OVR mean=68.80 (52..86)`, `AGE mean=26.05 (20..36)`, `POT mean=76.52 (57..99)`, `POT-OVR mean=7.72`.
- **Draft Prospects:** `OVR mean=53.06 (40..70)`, `AGE mean=20.04 (19..22)`, `POT mean=70.17 (48..99)`, `POT-OVR mean=17.11`.
  - `Rank 1..10`: `meanOVR=61.17, meanPOT=86.07`
  - `Rank 11..30`: `meanOVR=56.32, meanPOT=76.50`
  - `Rank 31..60`: `meanOVR=52.80, meanPOT=69.31`
  - `Rank 61..90`: `meanOVR=48.44, meanPOT=61.50`
