# ALPHA-02C T02 — Candidate Distribution Evidence

## Workload

- Seeds attempted: 13; eight existing T01 seeds (41021–41028) and five fresh seeds (20261028–20261032).
- Valid synthetic regular-season checkpoint cohorts: 30; all use completed Round 10. These are generated career fixtures, not full-season simulations.
- Successful seed/situation combinations: 8 seeds; tanking 7, play-in 8, playoff 8, contender 7.
- Assessments: 870 non-user franchises, 29 per cohort.
- Setup failures: 22 of 52 attempts: 14 schedule-generation failures, 3 contender `capBreach`, 5 `financialTeamInvalid`. Failed fixtures were excluded, not repaired or counted.

## Assessment distribution

| Adaptive strategy | Assessed | Zero objectives | One objective | Multiple objectives |
|---|---:|---:|---:|---:|
| Middle | 352 | 311 | 41 | 0 |
| Rebuilding | 285 | 285 | 0 | 0 |
| Contending | 233 | 95 | 105 | 33 |
| **Total** | **870** | **691** | **146** | **33** |

Objective categories: contending teams produced 59 `improveRotation` and 112 `improveContractEfficiency`; middle teams produced 29 `improveStartingLineup` and 12 `acquireYoungProduction`; rebuilding teams produced none. These remain T01 assessment findings, not trade-quality evidence.

## Candidate generation

| Measure | Observed |
|---|---:|
| Unique prospective packages | 3,693 |
| Needs-driven / opportunity-driven packages | 695 / 2,998 |
| Initiator strategy: contending / middle / rebuilding | 969 / 2,030 / 694 |
| Unique candidate counterparty pairs by strategy | Contending→rebuilding 576; contending→middle 222; contending→contending 171; middle→contending 28; middle→rebuilding 1,994; rebuilding→middle 348; rebuilding→rebuilding 346; middle→middle 8 |
| Partner comparisons | 24,360 total; 812 per market mean and maximum |
| Selected initiator/partner pairs | 2,610 total; 87 per market mean and maximum |
| Package attempts / raw packages generated | 4,773 attempts / 3,918 generated before deduplication |
| Duplicates removed | 225 |
| Raw package template counts | Player-for-player 2,610; player+future-pick-for-player 1,308 |
| Empty eligible markets | 0 of 30 |
| Shortlist saturation | 30 of 30; 360 total shortlisted packages |
| Rebuilding-originated shortlist packages after fairness correction | 30 of 360, one per cohort |
| Shortlist by initiating strategy after correction | Contending 192; middle 138; rebuilding 30 |
| Maximum unique packages in one market | 132 |
| Maximum package attempts in one market | 167 of 174 |
| Budget exhaustion | 0 of 30 markets |

Screening rejections: 855 packages below minimum roster depth, 35 ineligible-player attempts, and 691 deferred draft-right attempts. Counts are rejection events, not necessarily unique assets. No candidate passed authoritative structural validation or bilateral valuation.

The initial shortlist selected no rebuilding team in 30 identical Round-10 market contexts, despite 694 rebuilding-originated candidates. The bounded correction cycles opportunity shortlist positions through available adaptive strategy categories using season/checkpoint rotation. After correction, each cohort shortlisted one rebuilding-originated candidate without reserving a slot when none exists. This is a screening-diversity control, not an acceptance or trade-frequency guarantee.

Across these Round-10 cohorts, teams 11 and 12 each initiated 26 shortlisted candidates; maximum is one per initiating team per market. This concentration reflects repeated candidate screening fit across varied seeds/situations. The sample does not prove long-run transaction concentration; T04 must enforce transaction caps using persisted history.

## Representative generated packages

- **Contending, needs-driven:** Keystone Monarchs (`team-19`) offers Rafael Quintero (`player-19-1`, age 22, SG, OVR 76, current salary 5,000, two years) plus year-2 R1 (original/current owner `team-19`) for Cascade Blizzard (`team-24`) prospect Oren Dunmore (`prospect-y1-2`, age 19, PG, OVR 69, salary 1,800, four years). Objective: `improveRotation`; screening includes rotation-quality, young-player, and counterparty-fit signals. Shortlisted; legality and acceptance unverified.
- **Middle, needs-driven:** Wildwood Raptors (`team-21`) offers Oren Calloway (`free-agent-76`, age 27, PF, OVR 76, salary 3,980, three years) for Highpoint Archers (`team-15`) center Yusuf Ibarra (`player-15-3`, age 23, OVR 74, salary 5,000, two years). Objective: `acquireYoungProduction`; screening includes young-production and counterparty-need signals. Shortlisted; legality and acceptance unverified.
- **Rebuilding, opportunity-driven:** Timberline Wolves (`team-12`) offers Leandro Castellan (`player-12-1`, age 20, SF, OVR 61, salary 2,000, two years) for Bayside Corsairs (`team-13`) Teodor Thackeray (`free-agent-74`, age 25, C, OVR 67, salary 1,900, three years). No T01 objective; source is opportunity-driven. Shortlisted; no claim of fairness, legality, or acceptance.
- **Objective-free rebuilding first-round exploration:** Seed-41022 tanking fixture added a real minimum-salary free agent through `FreeAgentAcquisitionService` to the weakest rebuilding roster, producing a 15-player roster before Round 10. The generator then produced and shortlisted a player-for-future-R1 package. This controlled setup does not prove acceptance.
- No suitable legal opportunity was not observed in the 30 eligible Round-10 cohorts. Closed-window and unsupported-checkpoint fixtures returned zero candidates before scanning. Natural eligible empty-market behavior remains unproven.

## Performance and computation

Windows desktop test-process observations only; not profile-mode or Android guarantees. Times are milliseconds.

| Work | Isolated first / repeated | Isolated cohort mean / max | Full-suite first / repeated | Full-suite cohort mean / max |
|---|---:|---:|---:|---:|
| Single franchise assessment | 106.567 / 55.980 | Not sampled | 188.145 / 96.701 | Not sampled |
| Full 29-franchise assessment | 117.332 / 104.101 | 98.914 / 178.929 | 173.146 / 131.379 | 198.841 / 373.851 |
| Candidate generation | 57.244 / 20.944 | 14.203 / 57.244 | 116.562 / 30.787 | 29.015 / 116.562 |

The latest isolated cohort ran as a dedicated distribution test; the comparison cohort ran inside the full core suite. Host and test-process variance was not isolated. These are diagnostic observations, not comparable performance gates.

| Latest isolated candidate-generation phase | Mean |
|---|---:|
| Asset screening | 3.350ms |
| Partner discovery | 1.515ms |
| Package construction | 8.680ms |
| Canonical deduplication | 0.206ms |
| Shortlist selection | 0.124ms |

One `projectTeamRanks` league projection and one `strategyV2ForTeams` pass prepare full-league assessments; candidate generation invokes neither projection nor valuation. Serialized assessment, all-candidate, and shortlist outputs measured 274,707, 105,146, and 11,979 bytes. Candidate generation's latest isolated repeated 20.944ms was below the prior 68ms Windows valuation observation, but the full-suite repeated sample was 30.787ms and first samples reached 116.562ms. No universal cost or Android guarantee follows.

## Coverage limits

The 30 baseline cohorts generated only player-for-player and player+future-pick-for-player packages. The dedicated rebuilding fixture proves incoming future R1 discovery, but no cohort demonstrated player-for-R2, player-for-multiple-picks, future-pick-for-future-pick, or an incoming-R1 replacement resolving an outgoing-R1 Stepien concern. T02R adds exact reverse-direction deduplication evidence; acquired-pick generation and an eligible zero-candidate market remain unproven. These gaps block T03 readiness.

## Requested fixture matrix

| Case | Evidence | Result |
|---|---|---|
| A. Contender player upgrade | Contending rotation objective produced a player package; shortlist awaits T03 evaluation. | Candidate observed; quality/acceptance unvalidated. |
| B. Objective-free rebuilding future R1 | Seed-41022 authoritative roster-surplus fixture. | Incoming future R1 package generated and shortlisted. |
| C. Middle young-player exploration | `team-21` offered `free-agent-76` for `team-15`'s `player-15-3`; source `needsDriven`, objective `acquireYoungProduction`, evidence includes `youngProductivePlayer`. | Candidate observed; legality/acceptance unvalidated. |
| D. Complementary positional player exchange | Player-for-player cohort packages include objective and rotation-quality evidence. | Generated; legality/acceptance unvalidated. |
| E. Player plus future-pick compensation | `team-19` / `team-24` representative. | Generated and shortlisted; R1 requires Stepien validation. |
| F. Future-pick exchange | No cohort or focused fixture produced this template. | Missing. |
| G. Eligible market with no suitable package | No empty eligible market among 30; closed-window fixture is not equivalent. | Missing. |
| H. Human franchise exclusion | Candidate test checks both parties and each asset owner against non-user IDs. | Covered. |
| I. Same-season transferred asset | Recorded acquired R1 remains attributable and is rejected from proposals. | Covered for pick; not for generated prior-season acquired pick. |
| J. Acquired pick original-owner identity | Assessment fixture checks logical identity and original/current owner. | Assessment covered; generated acquired-pick identity missing. |
| K. Reversed-direction economic deduplication | Exact canonical IDs match; one package survives and retained provenance is deterministic. | Covered by focused test. |
| L. Shortlist budget saturation | 30 of 30 cohorts reached the 12-package global limit. | Covered. |
| M. Rotating initiator fairness | Test repeats all six checkpoint identities and verifies rotation within one season. | Covered for deterministic rotation; equal-opportunity and cross-season fairness remain unproven. |
| N. Closed trade window | Round-56 fixture returns no candidates before partner scanning. | Covered. |
| O. Incoming R1 replacement for outgoing R1 | No candidate package or validator result exercises replacement. | Missing; only package-level validation marker exists. |

Candidate template source code contains all six declared templates. Positive behavior evidence currently covers player-for-player, player-plus-future-pick-for-player, and a player package containing an incoming future R1. Source presence is not substitute for the missing fixture results above.

## T02R closure audit

The 13-seed × four-situation diagnostic was rerun with fixture-stage instrumentation. All 52 attempts are accounted for: 30 reached candidate generation and 22 failed earlier. Exact failures:

| Seed | Situation | Stage | Failure |
|---|---|---|---|
| 41021 | Tanking, Play-In, Playoff | `scheduledSeason` | Schedule generation failed |
| 41021, 41022, 41024 | Contender | `preFreeAgencyOffseason` | `capBreach` |
| 41023 | All four situations | `scheduledSeason` | Schedule generation failed |
| 41024 | Tanking, Play-In, Playoff | `scheduledSeason` | Schedule generation failed |
| 41025 | Tanking, Play-In, Playoff, Contender | `scheduledSeason` | Schedule generation failed |
| 20261029 | All four situations | `clearOffseason` | `financialTeamInvalid` |
| 20261031 | Tanking | `clearOffseason` | `financialTeamInvalid` |

Counts: 14 schedule failures, three cap failures, five financial-clearance failures. Candidate generation was not reached in any failed setup. The schedule failures match `RegularSeasonScheduleGenerator`'s greedy ordering failure: no remaining pairing-round avoids a consecutive rematch. The other failures are isolated to fixture setup stages; this diagnostic captured validation codes, not full issue messages, so their lower-level causes remain unresolved. No production invariants were weakened. All 22 remain excluded; no sample repair was made.

The acquired-pick generation fixture attempted an actual year-one human trade, full-season completion, archive/rollover, year-two draft and rookie signing. Year-two `clearOffseason` then failed `financialTeamInvalid` at `OffseasonClearanceService.markCleared`; candidate generation was never reached. The incomplete fixture was removed rather than retained as a false positive. Prior-season acquired-pick generation remains unproven; existing same-season acquired-pick rejection and T01 assessment provenance remain separate evidence.

The exact reverse-direction test compares the existing canonical proposal digest after direction normalization, observes one surviving package, and asserts stable retained discovery provenance. The six-checkpoint test covers R10/R20/R30/R40/R50/R55 and deterministic rotation in one season. It does not establish cross-season or equal-opportunity shortlist fairness.

The generator rejection audit found `draftRightsDeferred` is counted from `assessment.draftRights`, not player-ID prefixes. A `prospect-*` contracted roster player remains in `assessment.players`; unsigned rights are separate. Rejection counts are event counts, so repeated partner screens can revisit the same assets. Minimum-roster rejections happen after candidate assembly, not through full legality validation.

| Required T02R evidence | Status |
|---|---|
| Player-for-player; player plus future pick for player | Existing generated cohort examples |
| Player for future R2; player for multiple future picks; future-pick exchange | No dedicated positive generator fixtures |
| Incoming R1 replacement package | Not demonstrated; Stepien remains T03 validation |
| Previously acquired pick generated after prior-season transfer | Fixture blocked at year-two clearance |
| Eligible regular-season market with zero candidates | Not demonstrated |
| Exact reversed-direction duplicate | Covered by focused deterministic assertion |
| All six checkpoint identities | Covered within one season; cross-season fairness untested |
| Budget ceiling | 29 initiators, 3 selected partners, 2 attempted variants, 174 attempts, 12 shortlist; observed max 167 attempts |

Template reachability review: `wantsSecondRound` is true for rebuilding teams or teams with `considerVeteranDeparture`; T01R's corrected 928-assessment cohort recorded no veteran-departure objective. Rebuilding teams also want first-round capital, and package plans place first-round/player templates before the R2 plan. This explains why current cohorts did not reach R2 generation, but does not prove the branch unreachable for every valid assessment. Multi-pick generation similarly requires an initiator player wanted by a partner, no earlier reciprocal player/pick template consuming the two-variant budget, and two eligible partner picks. These are candidate-search constraints, not legality findings.

The successful cohort result is unchanged: 30/52 setups, 870 assessed AI franchises, 3,693 unique candidates and 360 shortlist entries. The failed 22 are not treated as zero-candidate markets. Updated measurements after recording representative player details: candidate generation averaged 14.455 ms across cohorts (63.684 ms first and maximum; 22.769 ms repeated). Full 29-team assessment averaged 96.104 ms. Output sizes remained 274,707 assessment bytes, 105,146 candidate bytes and 11,979 shortlist bytes. Windows test-process observations only.

T02R is **PARTIAL**. Required positive fixtures for three package templates, reciprocal R1 replacement, acquired-pick generation and eligible zero-candidate output remain open. Candidate-generation behavior did not change; duplicate-discovery provenance diagnostics are additive. T03 remains **NO-GO**.

## T02-F post-scope verification

The final simulation_core run repeated the same 13-seed × four-situation diagnostic after disabling autonomous pick-for-pick generation. All 52 attempts remain accounted for: 30 reached candidate generation and 22 failed during setup before generation (14 schedule, 3 `capBreach`, 5 `financialTeamInvalid`). No failure was treated as a passed cohort.

The 30 successful cohorts produced unchanged results: 870 AI assessments; 3,693 unique packages; 695 needs-driven and 2,998 opportunity-driven candidates; 225 duplicates removed; 360 shortlist entries; 0 empty markets; 0 budget exhaustion. Rebuilding-originated shortlists remained 30. Shortlist strategy counts remained contending 192, middle 138, rebuilding 30. Candidate initiators remained contending 969, middle 2,030, rebuilding 694. Package counts remained player-for-player 2,610 and player-plus-future-pick-for-player 1,308. No cohort generated pick-for-pick packages before or after scope reduction.

Maximum observed work remained 167 package attempts of 174, 812 partner comparisons, and 132 unique candidates. Rejection events remained 855 below-minimum-roster, 35 ineligible-player, and 691 deferred-right attempts. Team-11 and team-12 each initiated 26 shortlisted candidates; this remains descriptive concentration, not an equal-opportunity fairness proof. T06 owns that analysis.

Windows desktop test-process measurements from this run: single-team assessment 151.850 ms first / 98.926 ms repeated; 29-team assessment 131.547 / 155.603 ms, with 173.881 ms mean and 333.240 ms maximum across 30 cohorts. Candidate generation took 65.658 / 28.523 ms, with 27.028 ms mean and 65.658 ms maximum across 30 cohorts. Phase means: screening 5.969 ms; partner discovery 3.548 ms; package construction 16.272 ms; deduplication 0.414 ms; shortlist 0.270 ms. Output sizes stayed 274,707 assessment bytes, 105,146 candidate bytes, and 11,979 shortlist bytes. Test-process observations are not Android or profile-mode guarantees.

The full `dart test --reporter expanded` run passed 1,210 tests. Its embedded distribution diagnostic is this post-scope evidence; do not add its one test to the suite total.
