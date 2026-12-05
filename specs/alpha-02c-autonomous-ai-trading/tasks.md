# ALPHA-02C T00 — Task Breakdown

**Authorization:** T00, T01/T01R, and T02 under its T02-F reduced scope are accepted. T03–T06 require separate task-specific GO.

## T00 — Architecture and specification
**State:** Accepted. Owner-approved policy record in `spec.md`.

## T01 — Public franchise needs and asset prioritization
- **State:** Authorized; assessment only, no proposals or transactions.
- **Goal:** Deterministic pure assessment using actual public career state and existing `TradeValuationService.strategyV2ForTeam`.
- **Candidate files:** `packages/simulation_core/lib/src/career/` service/model and focused core tests; `specs/alpha-02c-autonomous-ai-trading/t01-acceptance-report.md`.
- **Acceptance:** stable ordering; shared strength projection; actual rotation/finance/contracts/draft state; canonical pick identity/original owner; no hidden potential; human omitted; no career mutation or RNG draws; no duplicate legality, strategy, financial, or valuation formulas.
- **Test:** seeded career situations and modified authoritative fixtures; serialization equivalence; projection count and runtime; all 29 AI teams.
- **Excludes:** proposals, candidate generation, scheduling, authorization, schema, UI, commit/push.


## T02 — Bounded candidate generation
**State:** Accepted under T02-F's reduced initial scope; the original broader T02R2 evidence gaps remain in the historical reports. T03 remains separately gated.
- **Goal:** Needs-driven and opportunity-driven prospective packages using bounded, canonical candidate search.
- **Candidate files:** core career trade generator, public export, focused deterministic tests, T02 evidence.
- **Acceptance:** The five active templates each have generated-package evidence; deferred pick-for-pick and reciprocal R1 replacement are unavailable. Preserve 29 initiators, 3 partners/initiator, 2 variants/partner, 174 attempts, 12 global shortlist, 2 assets/side and 4/package maximum; AI-only; read-only; exact identity; stable dedup/order. Empty candidate input produces empty candidates and shortlist without fallback or mutation.
- **Validation boundary:** candidates are prospective, not structurally validated, quoted, valued, accepted, or executable. T03 must revalidate each shortlist candidate through production trade rules before bilateral valuation.
- **Test:** Deterministic repeated output; all five template fixtures; deferred-template exclusion; empty-input shortlist behavior; budget/rejection diagnostics; human/same-season/pick ownership/window screens; checkpoint rotation; accepted cohort and performance evidence.
- **Excludes:** Autonomous pick-for-pick, reciprocal R1 replacement, materialized picks, draft rights, execution, authoritative validation, valuation, market cadence integration, schema v32, counters, three-team trades, UI.

## T03 — Bilateral v2 decision and internal authorization
- **Goal:** Evaluate each AI independently and authorize only mutually accepted legal package.
- **Candidate files:** existing core trade service/API, controller integration seam and focused core tests; avoid public human quote redesign unless required.
- **Acceptance:** both diagnostics use v2/rev2 and correct team; unilateral accept never suffices; hard rejection on either side; user team disallowed; proposal/current state/version binding; live candidate rebuild; existing human quote behavior preserved.
- **Test:** bilateral score/reason matrices, stale/reloaded/tampered authorization rejection, repeated execution, unchanged human offer regression tests.
- **Excludes:** scheduler, persistent market marker, threshold tuning.

## T04 — Market scheduling, execution, and persistence
- **Gate:** Separate owner GO after T03.
- **Acceptance:** Persist eligible checkpoint completion once when generation yields zero candidates and when generated candidates receive zero acceptances; neither path creates a forced trade. Preserve v31 migration rules, schema v32 provenance, and atomic round/market recovery.
- **Tests:** Supported full career progression; save/reload and interrupted-operation retries; both zero-result cases; investigate any reproduced schedule, cap, or finance failures without weakening invariants.


## T05 — League activity presentation
- **Goal:** Display recorded autonomous and human receipts using existing Hardwood Command patterns.
- **Candidate files:** existing career transaction/trade history UI and widget tests.
- **Acceptance:** provenance/initiator/date/round/participants/assets/pick lineage accurate; legacy unknown origin handled; unmaterialized picks show no exact slot; responsive and accessible; motivation text uses actual stored facts only.
- **Test:** widget rendering from real receipts and migrated legacy records; narrow layout/scroll states.
- **Excludes:** inbound offers, negotiation UI, trade finder/block, gameplay logic.

## T06 — Multi-season balancing and integrated acceptance
- **Goal:** Test behavior and runtime against equivalent disabled-market control.
- **Deliverables:** pre-registered protocol, deterministic multi-seed results, rejection/frequency/runtime reports, integrated E2E and owner acceptance.
- **Acceptance:** invariants pass; no asset loss/duplication; no user transfer; deterministic saves; report all requested behavior metrics; compare treated/control cohorts; disclose failures/uncertainty; owner evaluates subjective quality.
- **Test:** approved multi-seed contender/middle/rebuild workload; measured platforms; performance gates fixed before held-out runs.
- **Excludes:** claiming NBA realism or production/release readiness without separately approved evidence.
- **T06 fairness requirement:** Evaluate comparable-opportunity access and franchise concentration over multi-seed enabled/control careers. Keep relevance ranking authoritative; do not add strategy-equalization quotas.

## Cross-task gates

- Each phase has separately authorized scope and publication boundary.
- Any schema, receipt format, valuation policy, PRNG, or canonical serialization impact requires explicit version/migration analysis.
- Failures are reported; never suppress errors or reduce acceptance assertions to get a green result.
- No JEV/paid model dependency; no GitHub Actions requirement; no phone/save modifications in T00.
