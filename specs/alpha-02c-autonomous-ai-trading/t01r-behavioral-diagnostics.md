# ALPHA-02C T01R — Behavioral Diagnostics

## Baseline scope

Before any production assessment change, ran eight fixed seeds (`41021`–`41028`) across all four `FranchiseSituation` inputs. Each of 32 cohorts assessed all 29 non-user franchises: 928 assessments. Baseline came from `TradeFranchiseAssessmentService` unchanged; only the diagnostic test was added.

## Exact baseline predicates

Let `weakPositions = positions where standard-player count <= 1`; `youngProductive` means age below the franchise median and current OVR at least the franchise average. `significantCommitment` means salary at least the third-highest current roster salary, including ties. `veteran` means age above the franchise median.

- Contending: `improveStartingLineup` if starter-average OVR < roster-average OVR; `improvePositionalCoverage` if any weak position; `improveRotation` if rotation-average OVR < roster-average OVR; `improveContractEfficiency` only if projected end cash < 0.
- Middle: same weak-position test; starter-average < roster-average; `acquireYoungProduction` only when no youngProductive player exists; `improveContractEfficiency` only when projected end cash < 0.
- Rebuilding: same weak-position test; no youngProductive player; no first-round pick satisfying `round == 1 && currentOwner == originalOwner`; negative projected end cash; any nonstarter that is both veteran and significantCommitment; or standard roster size <= 8.

## Aggregate baseline

| Strategy | Assessed | Zero objectives | One objective | Multiple | Objective frequency |
|---|---:|---:|---:|---:|---|
| Contending | 244 | 244 | 0 | 0 | None |
| Middle | 376 | 363 | 13 | 0 | `acquireYoungProduction`: 13 |
| Rebuilding | 308 | 256 | 52 | 0 | `acquireYoungProduction`: 4; `considerVeteranDeparture`: 48 |
| **Total** | **928** | **863** | **65** | **0** | `acquireYoungProduction`: 17; `considerVeteranDeparture`: 48 |

Every other objective category occurred zero times: starting-lineup quality, positional coverage, rotation quality, contract efficiency, first-round capital, future flexibility, playable depth.

## Cohort results

Every row represents one seed × starting situation and 29 assessed AI teams. `C/M/R` = adaptive contending/middle/rebuilding team counts. `0/1/>1` = objective-count distribution. `Young/Vet` = occurrences of `acquireYoungProduction` / `considerVeteranDeparture`.

| Seed | Starting situation | C/M/R | 0/1/>1 | Young/Vet |
|---:|---|---:|---:|---:|
| 41021 | Tanking | 8/12/9 | 26/3/0 | 2/1 |
| 41021 | Play-In | 8/11/10 | 26/3/0 | 2/1 |
| 41021 | Playoff | 7/12/10 | 24/5/0 | 3/2 |
| 41021 | Contender | 7/12/10 | 26/3/0 | 2/1 |
| 41022 | Tanking | 8/12/9 | 27/2/0 | 0/2 |
| 41022 | Play-In | 8/11/10 | 27/2/0 | 0/2 |
| 41022 | Playoff | 8/11/10 | 27/2/0 | 0/2 |
| 41022 | Contender | 7/12/10 | 27/2/0 | 0/2 |
| 41023 | Tanking | 8/12/9 | 26/3/0 | 0/3 |
| 41023 | Play-In | 8/12/9 | 26/3/0 | 0/3 |
| 41023 | Playoff | 8/11/10 | 26/3/0 | 0/3 |
| 41023 | Contender | 7/12/10 | 26/3/0 | 0/3 |
| 41024 | Tanking | 8/12/9 | 26/3/0 | 0/3 |
| 41024 | Play-In | 8/11/10 | 26/3/0 | 0/3 |
| 41024 | Playoff | 7/12/10 | 26/3/0 | 0/3 |
| 41024 | Contender | 7/12/10 | 26/3/0 | 0/3 |
| 41025 | Tanking | 8/12/9 | 27/2/0 | 1/1 |
| 41025 | Play-In | 8/12/9 | 28/1/0 | 1/0 |
| 41025 | Playoff | 8/11/10 | 27/2/0 | 1/1 |
| 41025 | Contender | 7/12/10 | 27/2/0 | 1/1 |
| 41026 | Tanking | 8/12/9 | 29/0/0 | 0/0 |
| 41026 | Play-In | 8/11/10 | 29/0/0 | 0/0 |
| 41026 | Playoff | 7/12/10 | 29/0/0 | 0/0 |
| 41026 | Contender | 7/12/10 | 29/0/0 | 0/0 |
| 41027 | Tanking | 8/12/9 | 28/1/0 | 1/0 |
| 41027 | Play-In | 8/12/9 | 28/1/0 | 1/0 |
| 41027 | Playoff | 7/12/10 | 28/1/0 | 1/0 |
| 41027 | Contender | 7/12/10 | 28/1/0 | 1/0 |
| 41028 | Tanking | 8/12/9 | 27/2/0 | 0/2 |
| 41028 | Play-In | 8/12/9 | 27/2/0 | 0/2 |
| 41028 | Playoff | 8/11/10 | 27/2/0 | 0/2 |
| 41028 | Contender | 7/12/10 | 27/2/0 | 0/2 |

## Representative baseline cases

- **Empty rebuilding franchise:** seed 41021, tanking input, `team-10`, adaptive rebuilding rank 27; roster/starter/rotation OVR 44/48/46; depth PG/SG/SF/PF/C = 3/3/2/2/2; two young productive players; four first-round assets currently owned; projected cash 31,550; guarantees 0. Every current rebuilding predicate is false: no weak position, young production exists, first-round capital exists, cash is positive, no expensive veteran nonstarter, roster exceeds eight.
- **Nonempty rebuilding franchise:** same cohort, `team-24`, rank 23; OVR 52/55/53; same depth; three young productive players; four owned firsts; cash 32,700; guarantees 0; one veteran nonstarter meets the top-three-salary flag. Its sole objective is `considerVeteranDeparture` despite positive cash and no demonstrated financial constraint.
- **Seed 41027 report contender:** `team-13`, rank 4; OVR 64/71/67; depth 3/3/2/2/2; eight assessed assets. All four contender predicates are false because lineup and rotation averages exceed roster average, every position has at least two players, and projected cash is nonnegative.

## Evidence-based finding

The 93.0% empty rate is not one defect alone. Most seeded teams satisfy internally relative, broad predicates: two players per position; starter and rotation averages above roster average; at least one young productive player; at least one original first; positive projected cash; roster above eight. The screen has no starter/rotation quality floor or league comparison. Financial distress requires negative projected cash, while a large salary alone can trigger veteran departure without a demonstrated financial burden. Thus balanced situations legitimately produce empty results, but the predicates miss quality-based upgrade opportunities and can emit a financially unsupported veteran-departure objective. The baseline does not justify a target activity rate.

## After-correction cohort

Repeated identical workload after the bounded assessment corrections: eight seeds (`41021`–`41028`) × four `FranchiseSituation` inputs × 29 AI franchises = 928 assessments. Strategy counts remained unchanged.

| Strategy | Assessed | Baseline 0 / 1 / >1 | After 0 / 1 / >1 | After objective frequency |
|---|---:|---:|---:|---|
| Contending | 244 | 244 / 0 / 0 | 168 / 76 / 0 | `improveRotation`: 76 |
| Middle | 376 | 363 / 13 / 0 | 360 / 16 / 0 | `improveStartingLineup`: 2; `acquireYoungProduction`: 14 |
| Rebuilding | 308 | 256 / 52 / 0 | 308 / 0 / 0 | None in these cohorts |
| **Total** | **928** | **863 / 65 / 0** | **836 / 92 / 0** | `improveRotation`: 76; `improveStartingLineup`: 2; `acquireYoungProduction`: 14 |

The empty rate changed from 92.99% to 90.09%; this is a measured result, not an acceptance target. The 48 baseline `considerVeteranDeparture` occurrences fell to zero because none met the added current financial-constraint predicate. No multiple-objective franchise occurred in either cohort.

All other after-cohort categories occurred zero times: positional coverage, contract efficiency, first-round capital, future flexibility, veteran departure, and playable depth. Dedicated controlled fixtures below exercise quality, financial distress, and missing-position paths that did not occur in generated cohorts.

### After-correction cohort rows

Each row is one seed × setup situation, 29 AI franchises. `0/1/>1` gives objective counts.

| Seed | Situation | Contending / Middle / Rebuilding | 0 / 1 / >1 |
|---:|---|---:|---:|
| 41021 | Tanking | 8/12/9 | 27/2/0 |
| 41021 | Play-In | 8/11/10 | 27/2/0 |
| 41021 | Playoff | 7/12/10 | 26/3/0 |
| 41021 | Contender | 7/12/10 | 28/1/0 |
| 41022 | Tanking | 8/12/9 | 25/4/0 |
| 41022 | Play-In | 8/11/10 | 24/5/0 |
| 41022 | Playoff | 8/11/10 | 25/4/0 |
| 41022 | Contender | 7/12/10 | 26/3/0 |
| 41023 | Tanking | 8/12/9 | 26/3/0 |
| 41023 | Play-In | 8/12/9 | 25/4/0 |
| 41023 | Playoff | 8/11/10 | 25/4/0 |
| 41023 | Contender | 7/12/10 | 26/3/0 |
| 41024 | Tanking | 8/12/9 | 26/3/0 |
| 41024 | Play-In | 8/11/10 | 26/3/0 |
| 41024 | Playoff | 7/12/10 | 26/3/0 |
| 41024 | Contender | 7/12/10 | 27/2/0 |
| 41025 | Tanking | 8/12/9 | 26/3/0 |
| 41025 | Play-In | 8/12/9 | 25/4/0 |
| 41025 | Playoff | 8/11/10 | 26/3/0 |
| 41025 | Contender | 7/12/10 | 26/3/0 |
| 41026 | Tanking | 8/12/9 | 27/2/0 |
| 41026 | Play-In | 8/11/10 | 27/2/0 |
| 41026 | Playoff | 7/12/10 | 27/2/0 |
| 41026 | Contender | 7/12/10 | 27/2/0 |
| 41027 | Tanking | 8/12/9 | 28/1/0 |
| 41027 | Play-In | 8/12/9 | 28/1/0 |
| 41027 | Playoff | 7/12/10 | 28/1/0 |
| 41027 | Contender | 7/12/10 | 28/1/0 |
| 41028 | Tanking | 8/12/9 | 24/5/0 |
| 41028 | Play-In | 8/12/9 | 25/4/0 |
| 41028 | Playoff | 8/11/10 | 24/5/0 |
| 41028 | Contender | 7/12/10 | 25/4/0 |

### Exact behavior changes and comparison

- A controlled PG starter-only quality reduction lowered all that player's attributes by 30 but changed no player positions. Natural PG depth stayed constant; the original starter was above the league positional screen, while the changed starter crossed the provisional five-point gap and added `improveStartingLineup`.
- A valid missing-position rollover roster now reports `rotationAvailable: false`, retains the natural-depth coverage finding, and can emit `improvePositionalCoverage`. The service does not treat zero placeholder lineup/rotation ratings as a quality result.
- `improveRotation` now compares weighted rotation overall with average starter overall using a provisional five-point gap. The aggregate 76 contending occurrences are not evidence of better gameplay or a target trade rate; T02 must validate whether their underlying position/rotation inputs imply useful searches.
- The former rebuilding `team-24` case still has a veteran, nonstarter, top-three-salary commitment, but no debt and positive projected cash. Its departure objective is suppressed. A dedicated test verifies this negative case. Adding debt to a separate valid year-two rebuild produces `improveContractEfficiency` without changing active cap payroll.
- Rebuilding seed `41021`, `team-10`, remains a valid empty result: rank 27, 44/48/46 roster/starter/rotation, depth 3/3/2/2/2, five young-productivity flags, four current-owner first-round assets, 31,550 projected end cash, zero guarantees. Low overall and low rank alone do not create a sell/buy obligation.
- Seed `41021`, tanking input, `team-12` is a positive contender example: rank 1, 65/73/68 roster/starter/rotation, depth 3/3/2/2/2, and `improveRotation` because rotation is five points below starters. The high projected cash and first-round holdings remain visible.
- Seed `41027` representatives remain empty: contender `team-13` rank 4 at 64/71/67; middle `team-10` rank 14 at 57/62/59; rebuilding `team-12` rank 26 at 45/48/46. They have depth 3/3/2/2/2, eight assessed picks each, positive projected cash, and no quality/coverage/financial predicate. Empty objectives remain supported across all three strategies.

### Dedicated authoritative fixture matrix

| Fixture | Controlled input | Asserted behavior |
|---|---|---|
| Aging contender | Same competitive team's current roster and contracts; every current profile age set to 36. | Strategy remains contending; players are veteran and contract/salary fields remain present; veteran age alone does not emit departure. |
| Young rebuilding roster | Same rebuilding roster and finances; every current profile age set to 20. | Young-productivity traits use current OVR only; below-team-average players remain in assessment; no `potential` field appears. |
| Financial constraint | Valid year-two rollover career; add 500 authoritative debt for one rebuilding team. | Debt is surfaced and `improveContractEfficiency` appears; cap payroll is unchanged. |
| Guaranteed liabilities | Same rollover career; add eight 8,000 next-year guaranteed liabilities. | 64,000 guarantee total and production cash payroll are reported separately from unchanged active standard payroll. |
| Competitive improvement/decline | Same year-one career, roster, and financial state; controlled valid recorded results produce one AI team 82-0 versus 0-82. | Current record changes; existing adaptive v2 strategy changes contending versus rebuilding. This uses fabricated deterministic game results, not simulated games or endurance. |
| Historical standings | Actual completed season, archive, and `SeasonRolloverService` year-two career. | `previousRecord` equals that franchise's archived regular-season standing. |
| Draft rights | Same year-two rollover career with unsigned rights. | Rights retain actual prospect ID, year, pick, and current owner; no matching player contract or active roster entry; rights stay separate from future/materialized pick records. |
| Acquired pick lineage | Existing valid receipt/ownership fixture transfers an original first to an AI team. | Original/current owners, acquired state, canonical identity, and same-season screen restriction persist. |
| Limited first-round capital | Seed 41021 rebuilding `team-10` begins with three future firsts; a test-only historical human-participant receipt transfers one first and exchanges one second. | The resulting two firsts retain canonical ownership/lineage and pass existing Stepien assessment; T01 creates no proposal or executes no trade. |
| Healthy empty result | Seed 41021 rebuilding `team-10`, with two or more natural players at every position, productive youth, owned firsts, no debt, and positive projected cash. | Objective list remains empty. |

The limited-capital fixture uses a human-involved historical receipt because current `GmCareer._validateTradeHistory` rejects AI-to-AI receipts. This fixture tests assessment of a valid constrained inventory, not autonomous execution. AI-to-AI receipt validation and transaction provenance remain required later integration work.

Draft-rights assessment has no separate public eligibility helper in the production validator. T02 may screen rights by current owner, but must use `PlayerTradeService.buildCandidate` for final eligibility; T01 does not duplicate the validator's phase/signing/ownership checks.

### Determinism, performance, and regression scope

Existing tests prove repeated byte-equivalent JSON, stable team/player/pick/position/objective ordering, no serialized career mutation, save/reload equivalence, human franchise exclusion, exact v2 strategy reuse, and no hidden potential/trajectory. Source inspection found no RNG, wall-clock, filesystem, network, or external-AI access in the assessment service; it accepts no RNG or external dependency. League calls compute one shared rank projection and one shared v2 strategy map, then assessments; no runtime projection counter is instrumented.

Windows x64 Dart VM diagnostics, seed `41028`: final full-core run measured first/repeated single assessment 17.397/18.203 ms and 29-team league assessment 32.260/39.312 ms; latest focused run measured 15.396/15.553 ms and 28.988/33.054 ms. Both encoded outputs were 247,922 bytes. These are process/test observations, not cold-start or physical Android guarantees. Repeated league results ranged 29.642–54.860 ms across recent runs; the latest is 12.6% below the earlier 37.803 ms baseline. Timing is noisy; no consistent material regression appears.

**Validation status:** All 17 T01 focused tests passed. Full `dart test` passed 1,198 tests before the final additive test-only fixture; that fixture then passed in the full focused run. No production source changed after the full-core run. `dart analyze` clean; four-file format check passed with zero changes; `git diff --check` and cached diff check clean. No Flutter/Android/endurance, GitHub Actions, paid JEV, commit, or push.

## T01R conclusion

Corrections add current-quality evidence without altering TradeValuation v2 or producing packages. Inputs include league-relative natural-position median, lineup slot, rotation availability/quality, league-relative age traits, current debt and contract commitments, owned future picks, current records, and archive standings. No unearned objective is emitted solely for low OVR, veteran status, or a positive salary flag. The remaining calibration risk is the provisional five-point quality gap and the small number of rebuilt teams that express an objective in the generated cohorts; those require T02 candidate-quality evidence, not a target activity-rate adjustment.

### First-round capital limit

No sampled rebuilding franchise lacked all future first-round assets; `acquireFirstRoundCapital` therefore occurred zero times. Its current predicate means “acquire a first only when none is owned,” not broader accumulation. A state with no future firsts violates the active simplified Stepien horizon unless the package brings a replacement; T01 does not synthesize an illegal transfer. T02 must preserve package-level validation. Broader rebuilding capital targets need owner-approved calibration.
