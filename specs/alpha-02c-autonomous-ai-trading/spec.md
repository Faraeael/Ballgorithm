# ALPHA-02C — Autonomous AI-to-AI Trading

**Status:** T00–T02 accepted; T03 domain work is **PARTIAL**. Bilateral evaluation has produced one-sided decisions but no accepted generated package or executable transaction. T04 is not authorized.

**Historical T02 baseline:** branch `feat/m009-t05c-a-season-history`; published HEAD `17b334b0ea4e2b4593b94acfe8d594386bb31b89`; career schema v31; production `TradeValuationService` v2 / balancing revision 2. T03 candidate state adds schema v32 without changing valuation policy.

## 1. Objective and boundaries

Enable non-user franchises to independently assess needs, discover trade partners, form bounded offers, evaluate both sides, and execute legal mutually acceptable trades. Reuse production trade validation, valuation, ownership records, finance, and persistence. Do not create another asset mover or valuation engine.

Initial scope is AI-to-AI only. Never transfer a human franchise's assets autonomously. No external AI, gameplay RNG, hidden prospect attributes, new player/pick mechanics, or automatic minimum trade count. T01 authorizes read-only assessment only.

## 2. Verified existing contract

- `PlayerTradeProposal` carries canonicalized player, current materialized pick, unsigned rights, and future-pick packages.
- `PlayerTradeService.buildCandidate` is the pure structural transaction constructor. It enforces user participation today, asset ownership/contracts, duplicate assets, same-season anti-retrade, draft eligibility, Stepien, and existing roster/financial constraints. It is not a second policy to duplicate.
- `CareerTradeWindowPolicy` is authoritative; regular-season trading ends after Round 55. Draft, clearance, recovery, and other phase locks already apply.
- `TradeValuationService.evaluate` chooses the non-user counterparty and scores only that franchise. `diagnoseV2(..., evaluatingTeamId:)` evaluates either participant using the active deterministic v2/rev-2 policy and `strategyV2ForTeam`.
- `TradeOfferService` creates an ephemeral authenticated human-facing quote. It binds human/counterparty identity, exact proposal and career instances, canonical digest, version, and full state fingerprint. Evaluation/execution currently rejects AI-to-AI use. Do not forge this quote for automation.
- `GmCareerController.evaluateTrade`/`executeTrade` preserve quote authenticity and save-before-publish/recovery behavior. Regular-season round commands persist one complete round at a time; batch mode repeats those operations. Season archive transition writes immutable archive then next career and sets recovery-required if writing fails.
- `TradeRecord` stores sequence, season, phase, round context, two teams, transferred-asset receipts, and payroll impact. It has no explicit human/autonomous origin or market-opportunity identifier.
- Schema v31 includes future-pick ownership and history; same-season asset re-trading is blocked. Trade quotes are not persisted.

## 3. Normative existing invariants

Existing legality remains authoritative: trade-window phase/deadline, participant identity, active contracts, salary/finance and roster rules, Stepien, asset ownership/conservation, duplicate rejection, current-season anti-retrade, draft/rights eligibility, receipt lineage, and recovery locks. Valuation remains v2/rev 2; both franchises must independently pass its existing strict threshold and hard safeguards. No valuation coefficient or threshold tuning is in scope.

## 4. Approved initial policies and T01 design

### Franchise needs

Use `strategyV2ForTeam` and public state, not a parallel contender/middle/rebuild classifier. A deterministic needs assessment may rank roster gaps using current players, eligible rotation/depth data, age, contractual years/salaries, guaranteed liabilities, payroll flexibility, public standings/record, and owned draft capital. Distinguish objective inputs from subjective priorities; keep all weights provisional.

- **Contending:** prioritize useful starter/rotation improvement and positional coverage; spend future capital only when v2 acceptance and safeguards pass.
- **Middle:** seek sustainable role coverage, young controllable players, and contract efficiency while retaining future options.
- **Rebuilding:** prioritize future picks, young players, and flexibility; move costly veterans only when legal and both v2 evaluations pass; preserve playable roster depth.

No second valuation arithmetic. Avoid categorically worthless low-OVR players; ALPHA-02B's documented broader low-OVR valuation limitation remains deferred. Staff/coaching have no demonstrated authorized trade-value mechanism; do not add one in T01 without separate evidence and approval.

### Targets and candidate search

Asset classes are transient rankings, not persisted player statuses: core, starter, tradable veteran, developmental, rotation, excess depth, financial burden, and eligible draft asset. Screen public roster/contract/position/age/finance/pick data cheaply. Use exact production asset identities. No hidden scouting/prospect data or fabricated pick slot projections.

**Approved initial limits:** one autonomous transaction per franchise per checkpoint; two per franchise per season; six transactions per market; twelve unique candidate packages in the global shortlist. No minimum trades. No counteroffers. Limits are provisional calibration policies. T01 assesses franchises only; T02 generates prospective packages without executing or authoritatively validating them.

T02's accepted initial templates are player-for-player, player-for-future-R1, player-for-future-R2, player-for-multiple-future-picks, and player-plus-future-pick-for-player. Autonomous pick-for-pick exchanges and reciprocal R1 replacement packages are deferred and unavailable in the generator. Materialized picks, unsigned draft rights, counters, and three-team transactions are also deferred. The 29-initiator, three-partner, two-variant, 174-attempt, 12-shortlist, eight-needs/four-opportunity, and 2-assets-per-side/4-total bounds remain unchanged. Candidates are prospective only; they have not passed authoritative legality or valuation.
Within the opportunity-driven shortlist share, cycle through available initiating strategies in deterministic season/checkpoint order. Keep this a soft diversity rule: do not reserve a slot when no defensible candidate exists.

### Bilateral authorization/execution

Add a dedicated internal autonomous transaction path in the existing core, not a human quote or separate asset mover. Proposed API accepts an explicit AI initiating team and bilateral proposal; it verifies both participants are non-user, performs structural build, computes both independent v2 diagnostics, enforces both acceptances, revalidates against current state, then uses the same candidate/receipt construction and controller save/recovery path. The state fingerprint/authentic quote contract must be extended or replaced by an internal typed authorization carrying exact current-state identity, proposal digest, version/revision, and both results. Only controller/service may execute it. Human offers continue through existing APIs unchanged.

Any changed authoritative career invalidates candidate authorization. After each committed transaction, regenerate or revalidate later candidates against the latest career; never execute a stale queue. Each receipt needs explicit origin and initiating franchise for history. Proposed receipt extension: `origin` (`human` / `autonomous`) plus `initiatingTeamId`; existing receipts retain `legacyUnknown` provenance unless authoritative records prove origin. Decide exact encoding before T04.

### Negotiation

Defer counteroffers from initial implementation. First establish candidate generation and bilateral acceptance without changing thresholds. If later approved: at most one deterministic adjustment per partner, compensation only from eligible screened assets, no repeated canonical proposal digest, hard legal/valuation safeguards terminate immediately, and exhausted/no-improvement negotiation ends with no trade.

## 5. Scheduling and persistence proposal

Regular-season market opportunities are approved after completed Rounds 10, 20, 30, 40, 50, and 55. No autonomous offseason market in the initial implementation. No market outside the authoritative trade window.

T04 must verify an eligible market checkpoint that generates no candidates and one that generates candidates but accepts zero transactions. Persist either completion exactly once; neither outcome may force a trade.

Schema v32 is required later for processed market opportunities and transaction provenance. Migration must not retroactively execute past checkpoints: initialize prior scheduled checkpoints through the migrated career's completed round as processed. T04 must preserve v31 saves, prove deterministic replay and commit market result plus marker atomically.

## 6. Determinism, fairness, frequency

Process non-user teams in deterministic rotating order derived from season and approved checkpoint context, not fixed lowest ID first. Partners/assets/packages use canonical stable ordering; no unordered iteration, wall clock, or possession RNG. Stable digest breaks exact ties. Candidate decisions are pure functions of public authoritative state and active versions. T02 proves ordering rotation only; equal-opportunity access and franchise concentration remain T06 balancing requirements. Do not add strategy-equalization quotas; retain candidate relevance.

Approved initial controls: one trade per franchise/checkpoint, two per franchise/season, six per market, and a twelve-package global shortlist. These remain adjustable calibration parameters. No forced trade count. T02/T03 must validate computation budgets.

## 7. Human and UI boundaries

Reject autonomous proposals involving `userFranchiseId`, including indirect asset movement. Human participation requires existing explicit UI approval and current quote validation. Later milestone may design inbound AI offers, inbox/counteroffers, trade finder/block; none belong in T01-T06 without owner amendment.

Use Hardwood Command's existing trade history/transaction presentation. Future feed needs receipt origin, initiating team, date/season/round, participants, exact moved assets, and original/current pick ownership. Show only recorded decision inputs as motivation; do not generate fictional narrative.

## 8. Schema and performance

Career schema v32 is required in a later authorized phase. Persist canonical processed market-opportunity keys even when no trade occurs, plus transaction origin and initiating franchise. v31 migration must initialize past checkpoints through current `completedRounds` as already processed; never replay historical opportunities. Historical receipt provenance remains `legacyUnknown` unless authoritative records prove origin. New autonomous receipts record explicit autonomous origin and initiator. T02 does not implement the migration.

Evidence: existing profile production valuation measured ~68.395 ms Windows and ~155.044 ms Android emulator; these are observations, not guarantees. Existing diagnostic desktop JIT evaluation ~66.5–113.9 ms and fingerprint ~45.4–62.3 ms depending package; Android emulator is not physical hardware. Proposed cap example: 29 AI initiators × 6 partners × 12 full candidate quotes × 2 valuations = 25,056 team evaluations/checkpoint, approximately 1,705 seconds Windows or 3,883 seconds emulator using supplied 68/155 ms baselines. This is unacceptable. Therefore candidate generation must avoid full quote/fingerprint per candidate: cheap prefilter and cheap deterministic scoring only for shortlist, then full production structural + bilateral evaluation for at most 12 candidates per market, i.e. 24 valuations, estimated 1.6s Windows / 3.7s emulator at those per-evaluation baselines, plus execution/revalidation. Measure actual AOT devices; never weaken validation. No speculative persistent valuation cache.

## 9. Acceptance boundary

T01/T01R provide read-only franchise assessments. T02 acceptance covers five retained prospective package templates, deterministic bounds, empty-input handling, and the owner-approved deferrals recorded in T02-F. T02 never executes trades or changes schema, scheduling, bilateral authorization, counteroffers, or UI. T03 remains separately gated.

## 10. T03 domain implementation status

T03 adds a private autonomous authorization inside the existing `PlayerTradeService` path. Public human candidate construction still requires `userFranchiseId`; autonomous authorization accepts exactly two distinct non-user participants and the five T02-approved player/future-pick templates. Both routes use the same structural candidate builder and asset transfer implementation.

`AutonomousTradeService.evaluate` verifies shortlisted candidate identity, market phase/checkpoint, human exclusion, current proposal and trade-history state, then builds the authoritative structural candidate. Only structurally valid candidates receive two independent `diagnoseV2` evaluations against the same before/after state. Both existing v2/rev-2 results must accept. T03 does not change thresholds, parameters, the T02 generator, or human quote semantics.

The private decision binds candidate/proposal identity, evaluated career identity, canonical proposal digest, current full state fingerprint, valuation/balancing versions, market context, structural result, and both evaluations. `executeAccepted` rejects stale or reconstructed state, re-evaluates both teams, and applies the prepared candidate through the shared transaction path. This is controlled domain execution only. No ordinary career progression invokes it.

Career schema v32 persists `legacyUnknown`/`human`/`autonomous` receipt provenance and append-only market checkpoint dispositions. A v31 migration marks only already-passed current-season checkpoints as `skippedByMigration`; it does not fabricate completed markets or execute historical opportunities. T04 must own actual scheduling, completion markers, round persistence, and recovery.

**T03 acceptance remains PARTIAL** until a real generated package passes both independent production evaluations and executes through the authorized domain boundary. No acceptance-frequency or threshold change is allowed to manufacture that evidence. Until then, no-go for T04.