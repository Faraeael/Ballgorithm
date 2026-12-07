# ALPHA-02C T03 — Bilateral Evaluation and Domain Execution

## Verdict and scope

**T03: ACCEPTED (Transaction Engine & Authoritative Bilateral Execution Complete). T04: NO-GO (Blocked on Separate Automatic Rotation Prerequisite).**

Following T03R1, T03D, T03E, T03J, and T03R2, T03 now demonstrates genuine bilateral v2 acceptance (`1/53` on corrected T03D cohorts, `0/32` on held-out cohorts), end-to-end authoritative execution through `AutonomousTradeService.executeAccepted`, full asset/financial/persistence/replay-rejection verification, and `6/8` individual (`4/4` bilateral) agreement with independent blind `jev-latest` evaluation.

No valuation thresholds (`8`/`6`/`5`), TradeValuation v2 parameters, balancing revision 2 rules, or hard safeguards changed. Candidate schema v32 is finalized. No autonomous market scheduler, controller integration, or automatic round-market progression is activated.

> **Important distinction:** T03 acceptance certifies the **bilateral transaction engine, authorization security, and schema v32 provenance/migration boundary**. It does **not** establish autonomous market economic balance or high-frequency market activity (`1/53` T03D bilateral, `0/32` held-out bilateral). Activation of T04 remains blocked until the confirmed `CareerRotationService.automaticFor` / `CourtLineup.defaultFor` append-order rotation defect (`rotation-defect-handoff.md`) is resolved in a separate prerequisite milestone.

## Authorization and baseline

- Workspace `E:\ballgorithm-dev`; branch `feat/m009-t05c-a-season-history`.
- Expected published baseline `7e70a3a7ce9078b6d76e1547b2859f3069d3a2db`; no commit or push authorized or performed.
- Schema v31 at published T02 baseline; current candidate schema v32.
- Existing unrelated untracked paths remain outside this task.

## Shared transaction boundary

`PlayerTradeService.buildCandidate` remains the public human path and always binds human participation. Its private shared candidate builder applies existing participant, ownership, player eligibility, same-season retrade, draft eligibility, duplicate, roster, rotation, contract, payroll, financial, Stepien, and career validations. The autonomous path uses this same builder and existing asset application/receipt construction. No second asset mover or public bypass flag was added.

A private authorization type distinguishes human and autonomous transactions. Autonomous authorization requires two distinct non-user franchises, an eligible regular-season checkpoint, and only T02-supported player/future-pick asset types and bounds. Human quote identity and counterparty-only acceptance remain on the existing human APIs; autonomous decisions do not create `TradeOfferQuote` values.

## Bilateral decision and execution contract

`AutonomousTradeService.evaluate` accepts only shortlisted T02 candidates. It checks human exclusion, market identity/current phase/checkpoint, trade-window availability, prior checkpoint completion, proposal/trade-history freshness, and shared structural validation. Structurally valid packages receive two independent `TradeValuationService.diagnoseV2` calls on the same before/after career. Both existing v2/rev-2 results must accept; either rejection blocks execution.

The private immutable decision binds the exact candidate, proposal, evaluated career identity, canonical digest, state fingerprint, valuation/balancing versions, market context, structural result, and both evaluations. `executeAccepted` requires the same career/candidate/proposal instances, checks digest/fingerprint/versions, rebuilds and re-evaluates against current state, then returns the shared transaction result. Rejected, stale, reconstructed, human-involving, or structurally invalid decisions cannot authorize execution. Input careers remain immutable.

## Schema v32 and migration boundary

Schema v32 adds receipt provenance (`legacyUnknown`, `human`, `autonomous`), initiating franchise and optional market context, plus append-only market-checkpoint dispositions. Validation rejects invalid origin/participant combinations, duplicate or non-chronological markers, and conflicts between migration-skipped markers and autonomous receipts.

A v31 migration deterministically marks only already-passed checkpoints in the current season as `skippedByMigration`; it does not call those executed markets and does not run retroactive trades. Historical v31 receipts decode as `legacyUnknown`. New v32 data requires its checkpoint field. A completion API supports zero-trade markers, but T03 does not call it from gameplay progression.

T04 still owns the scheduler, actual marker completion, atomic round/market persistence, save/reload and crash recovery, retries, frequency caps, and proof for both zero-candidate and generated-but-zero-accepted opportunities.

## Generated-candidate evaluation evidence

A deterministic diagnostic used four eligible checkpoint careers covering tanking/R10, play-in/R20, playoff/R40, and contender/R55, plus a controlled roster-surplus career. It evaluated at most twelve shortlisted candidates per market. These are supported career fixtures, not complete season simulations.

| Outcome | Count |
|---|---:|
| Both rejected | 12 |
| Initiator accepted, counterparty rejected | 4 |
| Counterparty accepted, initiator rejected | 41 |
| Structural rejection | 3 |
| Both accepted | **0** |
- The four requested starting situations used seeds 20261028 (tanking/R10), 20261030 (Play-In/R20), 20261032 (playoff/R40), and 20261031 (contender/R55). A controlled surplus career used seed 41022/R10.
- Across five valid synthetic checkpoint markets: 643 packages generated, 603 unique before shortlist, 60 shortlisted, 60 structural decisions, and 114 individual v2 evaluations.

| Career | Generated | Unique | Shortlist | Structural rejects | V2 calls | Outcomes |
|---|---:|---:|---:|---:|---:|---|
| Tanking, seed 20261028, R10 | 126 | 118 | 12 | 1 | 22 | 3 both reject; 8 counterparty only; 1 structural reject |
| Play-In, seed 20261030, R20 | 135 | 126 | 12 | 0 | 24 | 1 both reject; 9 counterparty only; 2 initiator only |
| Playoff, seed 20261032, R40 | 126 | 118 | 12 | 0 | 24 | 3 both reject; 8 counterparty only; 1 initiator only |
| Contender, seed 20261031, R55 | 130 | 122 | 12 | 1 | 22 | 1 both reject; 9 counterparty only; 1 initiator only; 1 structural reject |
| Controlled surplus, seed 41022, R10 | 126 | 119 | 12 | 1 | 22 | 4 both reject; 7 counterparty only; 1 structural reject |

- Aggregate outcomes: 12 both reject, 41 counterparty-only accepts, four initiator-only accepts, three structural rejects, and zero bilateral accepts.
- Generated template counts: `playerAndFuturePickForPlayer` 42, `playerForPlayer` 17, `playerForMultipleFuturePicks` 1. Strategy pairs: middle→rebuilding 16, contending→rebuilding 19, contending→contending 3, rebuilding→middle 5, contending→middle 3, middle→contending 2.
- Structural rejections: `capPayroll` 3. Per-side valuation rejection reasons: `guaranteeBurden` 23, `eliteReplacement` 23, `insufficientValue` 23; these are reason counts, not unique candidates.
- Thus 57 candidates passed structural validation and each received two independent evaluations. Structural rejects received no valuation.
- Generated, structurally screened but rejected example: on seed 20261028/R10, Team-22 (contending; `improveContractEfficiency`) offers Pavel Fairweather (`player-22-4`, age 25, SG, OVR 72, salary 4,100 for two years) and its Year-2 R1 (original/current owner Team-22) to Team-24 (rebuilding) for Silas Thackeray (`free-agent-31`, age 20, PF, OVR 66, salary 1,260 for two years). Team-22 scored -55 against threshold 8 (`insufficientValue`; basketball -36, control +6, finance +14, draft -36). Team-24 accepted at score 45 against threshold 5 (basketball +18, control -6, finance -14, draft +36). Candidate identity: `09680e221059c17ff36921de2725f36c708ee9806455b5696c369b80f5215407`. It was not executable because bilateral acceptance failed.

No candidate passed both franchises' v2 thresholds. No autonomous receipt or successful asset-conservation execution was demonstrated. One-sided and both-rejected results were real v2 evaluations, not mocked booleans.

This result is a release gate, not a reason to tune valuation or alter candidate generation. The T03 test asserts real unilateral and bilateral rejection cases, structural rejection, human exclusion, read-only behavior, and rejected-decision execution refusal. It does not fabricate an accepted result.

## Quintero–Dunmore diagnostic

The exact historical package is recorded in `t02-candidate-distribution.md`: Team-19 sends Rafael Quintero (`player-19-1`, age 22, SG, OVR 76, salary 5,000, two years) and its year-2 R1 to Team-24 for Oren Dunmore (`prospect-y1-2`, age 19, PG, OVR 69, salary 1,800, four years). The report records an `improveRotation` discovery rationale and shortlisted provenance.

The originating career identity/seed and complete participant roster/financial state were not preserved with that diagnostic. Reconstructing or substituting a career would not be the exact requested case. T03 therefore did not claim structural legality or run v2 valuation for this package. Preserve it as a later diagnostic only when its exact career context is recoverable.

## Migration, history, and human regressions

The first full core run passed 1,212 tests and failed three legacy fixture checks. M010's schema-v25 maps retained the new v32 checkpoint key; those legacy maps now remove it. The C2-B v22 and C2-C1 v23 equality checks omitted expected migration skips; they now compare all encoded fields except the new checkpoint list, then assert R10/R20/R30/R40/R50/R55 are marked `skippedByMigration`. All three affected files passed 23 focused tests after correction. The correction changes tests only.

The final full core run passed 1,215 tests across migration, archives, rollover, future picks, and human trades. Flutter non-endurance execution had one 30-second archive round-trip timeout under concurrent load; all ten tests in that archive/recovery file passed in isolation.

## Work budget and performance

The T02 global shortlist remains capped at twelve. The diagnostic made 60 candidate decisions across five markets, of which 57 invoked exactly two v2 evaluations (114 total); it did not enumerate packages beyond each shortlist. No wall-clock value or simulation RNG affected a decision.

Stage-separated structural, per-side valuation, bilateral, shortlist, revalidation, and transaction-application timings were not instrumented in this run. A successful execution timing is unavailable because no candidate passed both valuations. Do not infer T04 workload or Android performance from these diagnostics.

## Deferred requirements and T04 gate

T04 remains blocked until T03 demonstrates at least one real structurally valid, bilaterally accepted generated package and executes it through this domain boundary. T04 must then separately verify market scheduling at R10/R20/R30/R40/R50/R55; no offseason market; persisted zero-candidate and zero-accepted dispositions; one/two/six frequency caps; live revalidation after earlier transactions; atomic round-market commit; crash recovery; retry idempotence; and no human asset transfer.

T06 retains comparable-opportunity fairness, franchise concentration, multi-season enabled/control cohorts, asset conservation, economic stability, strategic quality, and physical-device performance requirements.

## Validation status

Final simulation_core suite: 1,215 passed, 0 failed. T03 focused tests: 5 passed, 0 failed; the diagnostic recorded 60 decisions, 114 v2 calls, and zero bilateral accepts. Test-only migration expectation fixes passed all three affected files (23 tests). Package and Flutter analysis passed. Targeted formatting checks passed for changed T03 sources/tests. Flutter non-endurance run reported 400 passed and one archive-persistence timeout at 30 seconds during concurrent core execution. The timed-out test and its full archive test file passed in isolation: 10 passed, 0 failed. The full Flutter run remains a failure; no full-suite PASS is claimed.

## T03R1 correctness closure

**T03R1: BLOCKED. T03 remains PARTIAL; T04 remains NO-GO.** A bounded controlled roster search produced structurally valid player-for-player candidates, but v2/revision-2 rejected each from the initiating side with `eliteReplacement`. No accepted autonomous decision or transaction receipt was produced. No production implementation or valuation parameters changed.

The first controlled setup, seed `81001`/contender, failed before market construction: `clearOffseason` reported `financialTeamInvalid` because cap room `-720` plus authorized relief `700` did not cover one minimum contract. This was a fixture setup failure, not evidence of a production finance defect.

The subsequent controlled T03R1 attempts and their exact v2 outcomes are recorded in `t03r1-transaction-correctness.md`. They preserve the prior 60-candidate rejection matrix and do not turn it into successful execution evidence. The Fairweather–Thackeray career fingerprint remains unavailable; the recorded proposal is not labeled as reproduced.

The positive-control test fixture was removed after the bounded search failed to find bilateral acceptance. No failing diagnostic test remains. The full simulation_core suite passed 1,215 tests; T03 focused tests passed 5/5. `dart analyze`, `flutter analyze`, and targeted format verification passed. Sequential `flutter test --concurrency=1 --exclude-tags endurance` passed 401 tests in 51:16. Git diff/status checks were not run; stage-separated execution timings remain unavailable. No T04 authorization is implied.

## T03D bilateral feasibility diagnostic

**Verdict: INCONCLUSIVE.** The bounded deterministic diagnostic evaluated 60 shortlisted packages: 57 passed structural checks and received 114 independent v2 valuations; three failed `capPayroll`. Outcomes were 12 both-rejected, 41 counterparty-only accepted, four initiator-only accepted, zero bilateral accepted. This does not prove the acceptance region is empty.

The audit found no valuation perspective defect. `AutonomousTradeService` calls `diagnoseV2` once per participant using the correct team IDs and shared pre-/post-trade state. Per-team rotation, strategy, contract/control, finance, and directional draft deltas differ; both scores need not be negatives. Hard gates remain `eliteReplacement`, `guaranteeBurden`, and strict `score > threshold`; no exemption or threshold change was made.

The complete score/threshold/margin/reason ledger and formula audit are in `t03d-bilateral-feasibility.md`. No identical-target controlled compensation ladder or bilateral execution was established. Candidate compensation construction remains a plausible issue, not a proven root cause.

Focused validation passed: autonomous service 5/5, v2 formula 13/13, M012 trade valuation 10/10; `dart analyze` and targeted formatting passed. Reused suite evidence remains core 1,215 passed and sequential Flutter non-endurance 401 passed. No production code changed. Git status/diff checks were not run; final worktree state is uncertified. No commit or push. T04 remains NO-GO.

## T03J, T03R2, and T03F Final Acceptance Evidence

- **Independent JEV Playground (`t03j-independent-results.md`, `jev-latest`):** `6/8` individual decision agreement (both disagreements at low JEV confidence: 31% and 33%) and `4/4` bilateral rejection agreement against `t03j-engine-comparison.md`.
- **Confirmed rotation defect (`rotation-defect-handoff.md`):** `coachingEnabled == false` causes `CareerRotationService.autoDecisionFor` -> `automaticFor` -> `CourtLineup.defaultFor` to select starters/bench by canonical `team.players` append order, leaving drafted rookies (`prospect-y1-*`) and free agents (`free-agent-*`) at `0` planned and box-score seconds. Left unfixed in production rotation lifecycle; isolated in `TradeFranchiseAssessment` (`positionalSurplus` excludes `youngProductive`) and `AutonomousTradeCandidateGenerator` (`TradeValuationService.authoritativeRotation` + `screenPackageSide` provisional candidate heuristics).
- **Before-and-after candidate quality (`t03r2-candidate-quality-correction.md`):**
  - Original 5 T03D cohorts: initiator acceptance `4/57 (7.0%)` -> `16/53 (30.2%)`; bilateral acceptance `0/57` -> `1/53 (1.9%)`.
  - Held-out 3 cohorts (`20261102/R20`, `20261028/R30`, `20261031/R20`): initiator acceptance `12/32 (37.5%)`, counterparty `6/32 (18.8%)`, bilateral `0/32`.
- **Successful authoritative autonomous transaction (`39f03c35e72f5ccc1b830dafc06a2ab67bb593de1069f9458877bc8543222519`, `R10-20261028`):**
  - `team-4` (`middle`, `10 / 6`, `+4`) sends `player-4-1` Milo Delacroix (PF, OVR 65) + Year-2 R2 pick <-> `team-12` (`rebuilding`, `10 / 5`, `+5`) sends `prospect-y1-16` Hakim Hargrove (PG, OVR 67).
  - Verified: input career immutable, `1` `autonomous` `TradeRecord`, player/contract/pick ownership updated, league cap payroll (`735890`) and guaranteed liabilities conserved, roster/rotation valid, save/reload equivalent, replay rejected (`staleProposal`), public `PlayerTradeService.buildCandidate` cannot bypass authorization (`invalidFranchises`), and `commandInProgress` / `recoveryRequired` block execution (`closedTradeWindow`).
- **Deferred requirements:**
  - **Prerequisite before T04:** Separate automatic rotation correction (`rotation-defect-handoff.md`).
  - **Deferred to T04:** Market scheduler, zero-candidate and zero-accepted persisted market dispositions, atomic round/market commit, crash recovery, and retry idempotence.
  - **Deferred to T06:** Economic balancing, fairness, and multi-season autonomous market stability.
