# ALPHA-02C T00 — Dependency-Ordered Plan

**Status:** T00 accepted; T01/T01R accepted; T02 authorized for read-only candidate generation and focused tests. T03+ remain separately gated.

## Phase sequence

| Phase | Scope and dependencies | Expected paths/interfaces (provisional) | Acceptance and tests | Exclusions / publication boundary |
|---|---|---|---|---|
| **T00 — Architecture/spec** | Audit current v31 trade/valuation/controller/storage contracts; define unresolved choices. Complete. | `specs/alpha-02c-autonomous-ai-trading/{spec,architecture,plan,tasks,acceptance-matrix}.md` | Source-backed findings, explicit proposals/owner gates, no production files. Publish docs only after owner review. | No code, migration, test edits, commit/push. |
| **T01 — Needs and asset assessment** | Authorized now; reuse v2 strategy, public state, rotation/finance/draft helpers. | Pure Dart assessment service/model and focused core tests. | Deterministic 29-AI summaries; no human entry, writes, proposals, trade valuation, duplicated strategy, or new persistence. | No schedule, candidate generation, execution, schema, or UI. |
| **T02 — Candidate generation** | T01 handoff and owner-approved budgets; accepted under T02-F's reduced scope. | Pure core generator; prospective `PlayerTradeProposal` descriptors; candidate tests and evidence. | Five retained templates reached through generator; deterministic dedup/order, read-only state, human exclusion, empty-input shortlist behavior; 29 initiators, 3 partners, 2 variants, 174 attempts, 12 global shortlist; 2 assets/side and 4/package maximum. | Autonomous pick-for-pick and reciprocal R1 replacement disabled; materialized picks, rights, quotes, valuation, execution, scheduler, schema, counters, and UI deferred. |
| **T03 — Bilateral evaluation and authorization** | T02; owner approves internal AI authorization boundary. | Extend existing core `PlayerTradeService`/`TradeOfferService` only where appropriate; proposed typed internal authorization; preserve human quote API. | Both v2/rev-2 diagnostics independently accepted; all hard safeguards; no user participant; stale state/forgery/replay rejected; existing human quote tests unchanged. | No market scheduler/persistence migration. No acceptance threshold changes. Publish independently tested bilateral evaluator. |
| **T04 — Schedule, execution, persistence** | T03; checkpoints R10/20/30/40/50/55; no offseason; schema v32 required; round+market atomicity approved subject to proof. | Core career state/codec, `TradeRecord`, controller round/batch commands, storage/recovery tests. | Persist exactly once when eligible generation returns zero candidates and when candidates exist but zero transactions are accepted; neither forces a trade. Prove migrated checkpoint replay guard and atomic trade+marker+round commit. Exercise supported career progression and diagnose any reproduced schedule/cap/financial failures. | No offseason or threshold tuning. Separate T04 GO required. |
| **T05 — League activity UI** | T04 persisted provenance and owner design approval. | Existing Hardwood Command screens/history components in `lib/features/career`; no new design system. | Human vs autonomous provenance, date/round, teams/assets, pick lineage; responsive/accessibility and widget tests; no fabricated motivation. | No AI-human offers, finder/block/inbox unless new authorization. Separate UI publication. |
| **T06 — Integrated balancing and acceptance** | T01–T05; pre-registered seeds, metrics, thresholds and machine/runtime budget. | Core deterministic workload harness and focused Flutter/controller integration evidence; acceptance docs. | Multi-seed enabled-vs-disabled comparison; invariant suite; runtime; frequency and exploit metrics; comparable-opportunity access and franchise concentration without strategy-equalization quotas; owner review of subjective goals. | No threshold retuning after holdout inspection; no production release approval implied. Publish final evidence and owner decision. |

## Order rationale

Split pure information assessment from candidate generation, bilateral decision from execution, and persistence from UI. T04 carries greatest risk: zero-trade checkpoint idempotency, exact save boundaries, and schema migration. Do not parallelize T01 and T02 unless their shared public-input contract is frozen. T03 must retain the established human quote pathway. T06 evaluates gameplay outcomes; structural pass alone does not approve trade quality.

## Global implementation constraints

- At each task start, recheck HEAD, dirty paths, current accepted specs, actual symbol references and API exports.
- No gameplay changes without frozen/approved spec and exact owner task authorization.
- No possession RNG draws; no hidden information or external AI.
- Keep v2/rev2 and all legal controls unchanged absent separate amendment.
- Stage only authorized paths; never overwrite unrelated user changes.
- Every phase ends at its own acceptance/publication gate. No automatic start of next phase.
