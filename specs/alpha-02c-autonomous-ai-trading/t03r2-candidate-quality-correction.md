# ALPHA-02C-T03R2 — AI Rotation Input Integrity and Candidate Quality Correction

## 1. Status

**PASS.** Independent JEV evidence recorded; AI rotation integrity and candidate generation root causes confirmed; minimal corrections implemented within approved search budgets; genuine bilateral acceptance achieved and executed end-to-end with full asset, financial, provenance, persistence, and replay-rejection verification; full `simulation_core` suite (`1,216` tests) and `dart analyze` passed.

---

## 2. Verified Repository Baseline and Integrity Checks

- **Workspace:** `E:\ballgorithm-dev`
- **Branch:** `feat/m009-t05c-a-season-history`
- **Local `HEAD` (`git rev-parse HEAD`):** `7e70a3a7ce9078b6d76e1547b2859f3069d3a2db`
- **Remote `HEAD` (`git ls-remote origin refs/heads/feat/m009-t05c-a-season-history`):** `7e70a3a7ce9078b6d76e1547b2859f3069d3a2db`
- **`git diff --cached --check`:** exit `0`
- **`git diff --check`:** exit `2` (preexisting CRLF/trailing-whitespace diagnostics on two untouched preexisting dirty files: `packages/simulation_core/lib/simulation_core.dart` lines `149, 150, 151, 157, 160–166, 190–192` and `test/t08h_p2_active_human_diagnostics_test.dart` lines `229, 322, 514, 2741, 2815, 3397, 3416`). Zero whitespace diagnostics in any file modified or created by T03R2.
- **Preserved contracts:** Candidate schema v32, TradeValuation v2, balancing revision 2, all acceptance thresholds (`8`/`6`/`5`), all hard safeguards, and automatic market scheduling inactivation preserved.

---

## 3. Recorded Independent JEV Evidence

Recorded in [t03j-independent-results.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/jev/t03j-independent-results.md) (`jev-latest`, blind evaluation against [t03j-engine-comparison.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/jev/t03j-engine-comparison.md)):

- **Case B (`team-21` / `team-27`):** Initiator reject 84% (conf 76%); Counterparty reject 54% (conf 31%); Noul 38%. Engine: Initiator reject (`0/5/-5`), Counterparty accept (`6/5/+1`), Bilateral reject.
- **Case A-R2 (`team-11` / `team-14`):** Initiator reject 81% (conf 72%); Counterparty reject 70% (conf 55%); Noul 29%. Engine: Initiator reject (`-7/8/-15`), Counterparty reject (`-9/5/-14`), Bilateral reject.
- **Case C-R2 (`team-27` / `team-4`):** Initiator reject 72% (conf 58%); Counterparty reject 84% (conf 76%); Noul 27%. Engine: Initiator reject (`0/5/-5`), Counterparty reject (`-8/8/-16`), Bilateral reject.
- **Case C-R1 (`team-27` / `team-4`):** Initiator accept 55% (conf 33%); Counterparty reject 86% (conf 79%); Noul 39%. Engine: Initiator reject (`45/5/+40`, `eliteReplacement`), Counterparty reject (`-29/8/-37`), Bilateral reject.
- **Agreement:** **6 / 8** individual decisions (both disagreements at low JEV confidence: 31% and 33%) and **4 / 4** bilateral rejections. Supports retaining current thresholds and safeguards on the sampled packages; does not prove overall valuation correctness or bilateral feasibility.

---

## 4. Actual AI Rotation Investigation Findings

Reconstructed from the two verified T03J career fixtures (`seed=20261102, playIn, R20` SHA-256 `ae5dc4125506fcd3ac2dc4d0217ec0924cfa4b17e3192fc5118db2a7476b4b58` and `seed=41022, tanking + FA, R10` SHA-256 `02f75b1ad943d5a7ae1b6a9c5c2a36e7b281346e93d3610f00bdfb72126500a3`):

1. **Eligibility & availability:** All inspected players (`Lars Rasmussen`, `Kai Thackeray`, `Rafael Marchetti`, `Felix Kestrel`, `Felix Sinclair`, `Isandro Calloway`) are standard-roster, eligible, active players (`assetScreenEligible = true`).
2. **Root cause in `CareerRotationService.automaticFor` / `CourtLineup.defaultFor`:** In all inspected AI teams, `career.staff.coachingEnabled == false` (even when `employedHeadCoach` is present), so `CareerRotationService.autoDecisionFor` returns `RotationAuthority.automatic` via `CareerRotationService.automaticFor(standardTeam)`. `CourtLineup.defaultFor` selects the **first eligible player per primary position in canonical `team.players` roster order**, and `RotationPlan.expandPreset(RotationPreset.balanced)` assigns bench minutes to the **first 4 non-starters in roster order**.
3. **Appended rookies and free agents:** Drafted rookies (`prospect-y1-*`, indices 12–13) and free-agent signings (`free-agent-*`, indices 13–15) are appended to the end of `team.players` after the original 12 players (`player-*-1..12`). Consequently, `automaticFor` assigns them **0 planned seconds** (`planStarter=false, planSeconds=0`) regardless of OVR.
4. **Lifecycle & fixture interaction:** Roster additions do not reorder `team.players` or override `CourtLineup.defaultFor` when `coachingEnabled == false`. Additionally, `career_season_fixtures.dart` (`_fabricateRegularSeason`) generates box scores from `team.players.take(8)`, so fabricated box scores also record `boxGames=0, boxSeconds=0` for appended players, while `RegularSeasonGameAdapter.createInput` passes `CareerRotationService.decisionFor` (`automaticFor`) into real simulated games as well.
5. **T01/T02 vs T03 mismatch:** `TradeFranchiseAssessmentService` (T01) used `autoDecisionFor`, marking `Lars Rasmussen` (OVR 67) and `Felix Kestrel` (OVR 56) as `starter=false, rotationContributor=false, positionalSurplus=true`. Meanwhile, `TradeValuationService.diagnoseV2` (T03) uses its own deterministic OVR-by-natural-position rotation (`_rotation`), treating them as top-two starters (`eliteReplacement`).
6. **Production AI rotation defect (reported separately per Section 5 boundary):** When `coachingEnabled == false` (or head coach is vacant), `CareerRotationService.automaticFor` / `CourtLineup.defaultFor` selects starters and bench rotation by canonical `team.players` append order rather than OVR/coaching quality, causing newly drafted rookies and free-agent signings to receive zero playing time. Preserved without redesigning the coaching or simulation system in T03R2.

---

## 5. Saved Rotation vs. Actual Playing-Time Evidence

| Career & Team | Player | Pos / Age / OVR | Roster Index | `autoDecisionFor` Starter / Secs | Fabricated Box Games / Secs | T01 Before (`starter / rot / surplus`) | T01 After (`surplus`) |
|---|---|---|---|---:|---:|---|---|
| Career 1 `team-21` | `prospect-y1-11` Lars Rasmussen | SG / 19 / 67 | 12 | `false` / `0` | `0` / `0` | `false / false / true` | `false` |
| Career 1 `team-21` | `player-21-2` Isandro Ortega | SG / 32 / 58 | 1 | `true` / `1879` | `20` / `28800` | `true / true / false` | `false` |
| Career 1 `team-27` | `prospect-y1-2` Kai Thackeray | SF / 19 / 63 | 12 | `false` / `0` | `0` / `0` | `false / false / false` | `false` |
| Career 1 `team-27` | `player-27-4` Alonso Delacroix | SF / 19 / 45 | 3 | `true` / `1878` | `20` / `28800` | `true / true / false` | `false` |
| Career 2 `team-27` | `prospect-y1-17` Rafael Marchetti | PF / 19 / 66 | 12 | `false` / `0` | `0` / `0` | `false / false / false` | `false` |
| Career 2 `team-27` | `player-27-4` Luca Okonkwo | PF / 21 / 47 | 3 | `true` / `1878` | `10` / `14400` | `true / true / false` | `false` |
| Career 2 `team-27` | `prospect-y1-23` Felix Kestrel | SG / 19 / 56 | 13 | `false` / `0` | `0` / `0` | `false / false / true` | `false` |
| Career 2 `team-4` | `free-agent-71` Felix Sinclair | C / 26 / 75 | 15 | `false` / `0` | `0` / `0` | `false / false / false` | `false` |
| Career 2 `team-4` | `player-4-5` Fabricio Delacroix | C / 23 / 63 | 4 | `true` / `1878` | `10` / `14400` | `true / true / false` | `false` |
| Career 2 `team-4` | `free-agent-27` Isandro Calloway | SF / 21 / 72 | 13 | `false` / `0` | `0` / `0` | `false / false / false` | `false` |
| Career 2 `team-4` | `player-4-4` Cassius Whitlock | SF / 35 / 64 | 3 | `true` / `1878` | `10` / `14400` | `true / true / false` | `false` |

---

## 6. Confirmed Root Causes

1. **Stale roster-order automatic rotation & T01 surplus misclassification:** `automaticFor` gave zero minutes to appended rookies/FAs, and `TradeFranchiseAssessment` marked `counts[pos] >= 4 && !starter && seconds == 0` as `positionalSurplus` even for `youngProductive` core players.
2. **Generator offered each initiator's highest-OVR player first:** `AutonomousTradeCandidateGenerator` sorted eligible players by `OVR descending` and picked the first player matching partner interest — routinely offering the initiator's `#1` or `#2` starter (`eliteReplacement`) and yielding `4/57` initiator accepts vs `41/57` counterparty accepts.
3. **Automatic R1 pick attachment:** `_packagePlans` unconditionally attached `_bestWantedPick` (trying Round 1 first) to `playerAndFuturePickForPlayer`, generating 42/60 pick-attached packages including rebuilding teams giving up R1 picks.
4. **No bilateral pre-screening:** Candidate plans and shortlist selection did not screen for `eliteReplacement`, `guaranteeBurden`, `missingNaturalPosition`, or bilateral margin.

---

## 7. Exact Production Corrections

1. [trade_valuation.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/trade_valuation.dart): Added read-only helpers `TradeValuationService.authoritativeRotation(Team)` and `TradeValuationService.screenPackageSide(...)` reusing the authoritative v2 rotation, control, finance, draft, and safeguard rules without cloning `GmCareer` or calling `PlayerTradeService.buildCandidate`.
   - *Cost & budget:* Called only during `AutonomousTradeCandidateGenerator.generate()` on candidate plans per `(initiator, partner)` pair (`<= 174` package attempts, `<= 87` pairs); zero `GmCareer` clones; zero `diagnoseV2` calls.
   - *Limitations:* Estimates `screenPackageSide` on the team's post-trade `List<Player>` and `PlayerTradeProposal`; does not replace `PlayerTradeService.buildCandidate` structural checks (e.g., 125% cap-matching) or `AutonomousTradeService.evaluate`'s authoritative `diagnoseV2`.
2. [trade_franchise_assessment.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/trade_franchise_assessment.dart): Updated `positionalSurplus` to exclude `youngProductive` players (`age < leagueAgeMedian && overall >= averageOverall`), preventing zero-minute young core players from being flagged as surplus while preserving T01 assessment contracts.
3. [autonomous_trade_candidate_generator.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/autonomous_trade_candidate_generator.dart):
   - Attached `TradeValuationService.authoritativeRotation` and `projectTeamRanks` to `_TeamView`.
   - Replaced `_bestPlayerFor` with `_matchingPlayersFor(..., preferExpendable: true/false)` so outgoing selection prefers non-top-two, non-young-core, veteran/lower-OVR expendable players.
   - Updated `_packagePlans` to check `eliteReplacement` compatibility, prevent `rebuilding` teams from attaching outgoing picks, gate `playerAndFuturePickForPlayer` on actual OVR upgrade (`>= 1` for R2, `>= 3` for R1 when partner wants R1), prefer R2 over R1, protect young core (`age <= 23` top-3) in pick-return templates, and screen/rank plans via `screenPackageSide` while preserving rebuilding `playerForMultipleFuturePicks` exploration and all approved search limits (`29` initiators, `3` partners/initiator, `2` variants/partner, `174` max attempts, `12` shortlist).

---

## 8. Before-and-After Candidate Acceptance Matrix

### Original 5 T03D Cohorts (`20261028/R10`, `20261030/R20`, `20261032/R40`, `20261031/R55`, `41022/R10`)

| Metric | Baseline (T03D) | Corrected (T03R2) |
|---|---:|---:|
| Raw generated | 643 | 806 |
| Unique candidates | 603 | 773 |
| Shortlisted | 60 | 60 |
| Structural rejections | 3 | 7 |
| Initiator acceptances | 4 / 57 (7.0%) | 16 / 53 (30.2%) |
| Counterparty acceptances | 41 / 57 (71.9%) | 16 / 53 (30.2%) |
| **Bilateral acceptances** | **0 / 57 (0.0%)** | **1 / 53 (1.9%)** |
| Initiator margin range | -98 .. +31 | -87 .. +63 |
| Counterparty margin range | -62 .. +100 | -53 .. +23 |
| Initiator rejections (`elite / guarantee / insuff`) | 18 / 17 / 18 | 4 / 1 / 32 |
| Counterparty rejections (`elite / guarantee / insuff`) | 5 / 6 / 5 | 16 / 4 / 17 |
| Templates (`P4P / P+P4P / P4MP`) | 17 / 42 / 1 | 33 / 26 / 1 |
| Strategies (`contending / middle / rebuilding`) | — | 29 / 41 / 36 |

### Held-Out 3 Cohorts (`20261102/R20`, `20261028/R30`, `20261031/R20`)

- **Raw / Unique / Shortlisted:** `505` / `485` / `36` (`4` structural rejections)
- **Initiator acceptances:** `12 / 32` (`37.5%`, margin `-87 .. +20`, rejections: `19 insufficientValue`, `1 eliteReplacement`, `0 guaranteeBurden`)
- **Counterparty acceptances:** `6 / 32` (`18.8%`, margin `-58 .. +31`, rejections: `12 eliteReplacement`, `12 insufficientValue`, `2 guaranteeBurden`)
- **Bilateral acceptances:** `0 / 32`
- **Templates:** `playerAndFuturePickForPlayer: 20`, `playerForPlayer: 16`
- **Strategies:** `middle: 22`, `rebuilding: 26`, `contending: 16`

---

## 9. Representative Corrected Package (Genuine Bilateral Acceptance)

- **Cohort:** `R10-20261028` (`seed=20261028`, `FranchiseSituation.tanking`, `completedRounds=10`)
- **Candidate ID:** `39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519` (`playerAndFuturePickForPlayer`)
- **Proposal:** `team-4` (`middle`) sends `player-4-1` Milo Delacroix (PF, OVR 65) + Year-2 R2 pick (`originalOwner: team-4`) <-> `team-12` (`rebuilding`) sends `prospect-y1-16` Hakim Hargrove (PG, OVR 67)
- **Initiator (`team-4`, `middle`):** `10 / 6` (margin `+4`), `B/C/F/D = 22 / 0 / -6 / -6`, `accepted = true`
- **Counterparty (`team-12`, `rebuilding`):** `10 / 5` (margin `+5`), `B/C/F/D = -6 / 0 / 6 / 6`, `accepted = true`
- **Bilateral Decision:** `accepted = true`

---

## 10 & 11. Successful Autonomous Transaction & Authorization / Conservation Evidence

Executed `39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519` through `AutonomousTradeService.executeAccepted`:
- **Input career unchanged:** `true` (SHA-256 identical before and after execution)
- **Autonomous receipt:** `1` new `TradeRecord` with `origin = TradeRecordOrigin.autonomous`, `initiatingTeamId = team-4`, `marketContext = (year 1, round 10)`, `assets = 3`
- **Player & pick ownership:** `player-4-1` moved to `team-12` (roster + contract); `prospect-y1-16` moved to `team-4` (roster + contract); `team-4` Year-2 R2 pick `currentOwnerTeamId = team-12`
- **Financial conservation:** Total league cap payroll conserved (`735890 == 735890`)
- **Save/reload equivalence:** `GmCareerCodec.encode(GmCareerCodec.decode(encodedAfter)) == encodedAfter` (`true`)
- **Replay rejection:** Re-executing `executeAccepted(after, candidate, decision)` throws `PlayerTradeRejected(PlayerTradeRejection.staleProposal)` (`true`)
- **Security matrix:** `commandInProgress = true` -> `closedTradeWindow`; `recoveryRequired = true` -> `closedTradeWindow`; non-shortlisted/human/ineligible/processed-checkpoint rejections covered by `autonomous_trade_service_test.dart`.

---

## 12. Performance Measurements

- **T03D 5-Cohort Run:**
  - Assessment (`assessLeague` x5): `1,187,076 us` (`~0.24s`/career)
  - Candidate generation (`generate` x5, including `screenPackageSide`): `120,684,372 us` (`~24.1s`/career; stages: `assetScreening: 55,897 us`, `partnerDiscovery: 64,304 us`, `packageConstruction: 119,995,325 us`, `canonicalDeduplication: 5,179 us`, `shortlistSelection: 2,365 us`)
  - Structural + bilateral evaluation (`evaluate` x60, `106` `diagnoseV2` calls): `33,092,377 us` (`~0.55s`/candidate)
  - Execution + revalidation (`executeAccepted` x1): `566,193 us` (`0.57s`)
- **Held-Out 3-Cohort Run:**
  - Assessment x3: `690,456 us`
  - Generation x3: `68,333,335 us` (`packageConstruction: 68,008,865 us`)
  - Evaluation x36 (`64` `diagnoseV2` calls): `17,257,421 us`

---

## 13. Exact Validation Counts

- `dart format` (4 modified files): `0` issues (`3` formatted)
- `dart analyze` (`packages/simulation_core`): `No issues found!`
- Focused `autonomous_trade_service_test.dart --name "T03R2"`: `1` passed, `0` failed
- Full `packages/simulation_core` suite (`dart test`): **`1,216` passed, `0` failed** (`25m 34s`)
- Flutter 401-test evidence: Reused (Flutter presentation and persistence schemas unchanged).

---

## 14. Changed-File Inventory

- Modified:
  - [trade_valuation.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/trade_valuation.dart)
  - [trade_franchise_assessment.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/trade_franchise_assessment.dart)
  - [autonomous_trade_candidate_generator.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/autonomous_trade_candidate_generator.dart)
  - [autonomous_trade_service_test.dart](file:///e:/ballgorithm-dev/packages/simulation_core/test/career/autonomous_trade_service_test.dart)
- Created:
  - [t03j-independent-results.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/jev/t03j-independent-results.md)
  - [t03r2-candidate-quality-correction.md](file:///e:/ballgorithm-dev/specs/alpha-02c-autonomous-ai-trading/t03r2-candidate-quality-correction.md)

---

## 15. Final Git Status

- `HEAD`: `7e70a3a7ce9078b6d76e1547b2859f3069d3a2db` (no commit or push performed).
- Preexisting dirty workspace preserved; T03R2 touched only the 4 modified files and 2 new spec files listed above.
- `git diff --cached --check`: exit `0`.
- `git diff --check`: exit `2` (preexisting trailing-whitespace/CRLF diagnostics in `simulation_core.dart` and `t08h_p2_active_human_diagnostics_test.dart` only).

---

## 16. Remaining Blockers

1. **Production AI automatic rotation (`CareerRotationService.automaticFor` / `CourtLineup.defaultFor`):** When `coachingEnabled == false` (or vacant coach), automatic lineups still select by canonical roster append order rather than OVR, leaving appended rookies/FAs with zero simulated minutes. Requires a separate authorized rotation/coaching task.
2. **Generation latency (`~24s`/career):** Calling `screenPackageSide` across `4x4` outgoing/incoming combinations per partner pair increased `packageConstruction` time; can be narrowed if needed in a future performance pass without changing semantics.
3. **Preexisting whitespace diagnostics:** `simulation_core.dart` and `t08h_p2_active_human_diagnostics_test.dart` still fail `git diff --check` from earlier workspace work.

---

## 17. Explicit Recommendation

**GO for T03 closure** (conditional on keeping automatic market scheduling inactive and tracking the separate production AI automatic-rotation fix). **T04 remains unauthorized.**
