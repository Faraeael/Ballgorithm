# ALPHA-02C-T06J-R1: Sealed Engine Diagnostics (Cases 3, 5, and 7)

> [!CAUTION]
> **SEALED COMPARISON ARTIFACT — DO NOT INCLUDE IN BLIND JEV SUBMISSIONS.**  
> This document records Ballgorithm's internal `TradeValuation v2` (`balancingRevision = 2`) scores, thresholds, margins, safeguards, and bilateral decisions for comparison against independent JEV evaluations.

**Production Revision of Cases:** `d4474ccde03d91b5f9048d1887f441f1e8d24488` (original T06A baseline; pre-T06B0-R1)  
**Career Recipe:** `Career-Playoff`, `seed: 61002`, `FranchiseSituation.playoff`, human `team-1` (`id: t06a-61002-playoff`)

---

## 1. Summary Table

| Case | Checkpoint | Initiator -> Counterparty | Structural | Initiator (`score` / `thresh` / `margin` / `reason`) | Counterparty (`score` / `thresh` / `margin` / `reason`) | Bilateral |
| --- | --- | --- | --- | --- | --- | --- |
| **T06A-CASE-03** | S2 R10 | `team-16` (`middle`) -> `team-27` (`middle`) | PASS | `8` / `6` / `+2` / `accepted` | `40` / `6` / `+34` / `accepted` | **ACCEPTED** |
| **T06A-CASE-05** | S1 R20 | `team-12` (`contending`) -> `team-30` (`rebuilding`) | PASS | `31` / `8` / `+23` / `accepted` | `27` / `5` / `+22` / **`eliteReplacement`** | **REJECTED** (`bilateralAcceptance`) |
| **T06A-CASE-07** | S1 R10 | `team-11` (`contending`) -> `team-6` (`rebuilding`) | PASS | `11` / `8` / `+3` / `accepted` | `-7` / `5` / `-12` / **`guaranteeBurden`** | **REJECTED** (`bilateralAcceptance`) |

---

## 2. Case-by-Case Engine Breakdown

### T06A-CASE-03 (`team-16` Canyonlands Strikers <-> `team-27` Ironshore Leviathans)
- **Checkpoint:** Season 2, Completed Round 10
- **Pre-Trade Career Fingerprint:** `fb3a8a20a3dee217b20d65244a92ffcd2aaf5f4a313e803883a90c3857bd0fc4` (exact match)
- **Proposal Digest:** `508c453ccb5d0a7850f3d740b3b0066679b1756068ba81db92657aa9246b6bea` (exact match)
- **Assets:** `team-16` sends PF Teodor Eastwick (age 26, OVR 67, 3,465 CU, 1 yr); `team-27` sends SF Nadir Valdez (age 22, OVR 67, 1,630 CU, 2 yrs).
- **Initiator (`team-16`, `middle`):**
  - `score: 8`, `threshold: 6`, `margin: +2`, `accepted: true`, `reason: accepted`
  - Components: `basketball: 8`, `control: 0`, `finance: 0`, `draft: 0`
- **Counterparty (`team-27`, `middle`):**
  - `score: 40`, `threshold: 6`, `margin: +34`, `accepted: true`, `reason: accepted`
  - Components: `basketball: 40`, `control: 0`, `finance: 0`, `draft: 0`
- **Diagnostic Note:** Both teams evaluate a pure `basketball` upgrade/fit (`+8` and `+40`) with `control = 0` and `finance = 0`, passing both thresholds cleanly.

---

### T06A-CASE-05 (`team-12` Timberline Wolves <-> `team-30` Valley Forge Titans)
- **Checkpoint:** Season 1, Completed Round 20
- **Pre-Trade Career Fingerprint:** `5394c585d69a2795fec38ee98f2b8eff9bcd154768eef1d56b79aa62cc977f81` (exact match)
- **Proposal Digest:** `868acb8df98002c362106bbfb0c16b0d3dcdeb6197d6971c6e444d65ab4a15dc` (exact match)
- **Assets:** `team-12` sends C Luca Calloway (age 24, OVR 61, 2,000 CU, 2 yrs) + Year 2 R1 (`team-12`); `team-30` sends C Gideon Castellan (age 27, OVR 76, 3,980 CU, 3 yrs).
- **Initiator (`team-12`, `contending`):**
  - `score: 31`, `threshold: 8`, `margin: +23`, `accepted: true`, `reason: accepted`
  - Components: `basketball: 60`, `control: 0`, `finance: -21`, `draft: -36` (`outgoingR1Total: 36`)
- **Counterparty (`team-30`, `rebuilding`):**
  - `score: 27`, `threshold: 5`, `margin: +22`, `accepted: false`, `reason: eliteReplacement`
  - Components: `basketball: -60`, `control: 0`, `finance: 21`, `draft: 36` (`incomingR1RawSum: 36`, `hasIncomingTopFivePick: false`, `rebuildExceptionApplied: false`)
- **Diagnostic Note:** Even though `team-30`'s weighted score (`27`) exceeds its `rebuilding` threshold (`5`) by `+22`, the `eliteReplacement` hard safeguard blocks the trade because `team-30` trades away a top-2 rotation player (`Gideon Castellan`, OVR 76) without an incoming starter-caliber replacement (`Luca Calloway` is OVR 61) and the incoming `team-12` Year 2 R1 pick (`incomingR1RawSum: 36 < 90`, `hasIncomingTopFivePick: false`) does not qualify for the `rebuildException`.

---

### T06A-CASE-07 (`team-11` Southpeak Apex <-> `team-6` Silverlake Kestrels)
- **Checkpoint:** Season 1, Completed Round 10
- **Pre-Trade Career Fingerprint:** `c3dd7ebea06c5f67909a6f93f24ff487a6e611deb99abb18b48d869199a903cd` (exact match)
- **Proposal Digest:** `bc56723724683b00af7c5dd3f11c48f1ce7ba578ffe1567f2f9a24b06f1e24d1` (exact match)
- **Assets:** `team-11` sends SF Nikolai Dunmore (age 22, OVR 73, 4,100 CU, 2 yrs) + Year 2 R2 (`team-11`); `team-6` sends SF Jalen Eastwick (age 34, OVR 74, 3,010 CU, 1 yr).
- **Initiator (`team-11`, `contending`):**
  - `score: 11`, `threshold: 8`, `margin: +3`, `accepted: true`, `reason: accepted`
  - Components: `basketball: 2`, `control: 0`, `finance: 13`, `draft: -6`
- **Counterparty (`team-6`, `rebuilding`):**
  - `score: -7`, `threshold: 5`, `margin: -12`, `accepted: false`, `reason: guaranteeBurden`
  - Components: `basketball: -4`, `control: 0`, `finance: -13`, `draft: 6`
- **Diagnostic Note:** Notably, in the initial blind JEV evaluation (`t06j-initial-results.md`), `jev-latest` already rejected Case 7 from `team-11`'s perspective (trading a 22yo OVR 73 SF + Y2 R2 for a 34yo OVR 74 SF on a 1-year contract), whereas `TradeValuation v2` had `team-11` accepting (`+3` margin driven by `finance: +13` from shedding Dunmore's 2nd year) and `team-6` rejecting on `guaranteeBurden` (`score: -7`).
