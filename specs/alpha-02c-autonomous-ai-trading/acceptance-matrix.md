# ALPHA-02C T00 — Acceptance Matrix

Status legend: **Observed** = verified current contract; **Approved** = owner-approved initial gameplay policy; **Proposed** = future implementation detail or adjustable calibration; **T01** = accepted assessment scope; **T02** = authorized candidate-generation scope.

| ID | Requirement | Evidence / acceptance condition | Status / phase |
|---|---|---|---|
| AM01 | Baseline | Published T02 HEAD `17b334b0ea4e2b4593b94acfe8d594386bb31b89`; T02 used v31; T03 adds schema v32; TradeValuation v2/rev2. | Observed |
| AM02 | Existing legality and human quote behavior | Shared authoritative candidate builder; human public path still requires human participation and authenticated quote. | Core regressions pass; isolated archive/recovery file passed 10 tests; full Flutter run had one timeout |
| AM03 | Bilateral acceptance | Both AI teams independently pass existing v2/rev2 threshold and safeguards. | T03 partial: 0 both-accepted from 57 structurally valid generated candidates |
| AM04 | Human exclusion | T01 omits human franchise; all autonomous evaluation and execution paths reject human involvement. | Approved / T01-T03 |
| AM05 | Deterministic public assessment | Use roster/rotation, public career age, contracts/finances, standings/history, picks, current strategy; no hidden potential, RNG, network, or mutations. | T01 |
| AM06 | Strategy reuse | Use `strategyV2ForTeam`; no parallel tiers or valuation. Share projection input across league. | T01 |
| AM07 | Asset identity | Preserve original/current owners and canonical future pick identity; materialized picks remain exact slots. | T01-T03 |
| AM08 | T02 handoff | Structured ordered objectives, roster/position/contract/finance constraints, assets, draft context, and priority metadata; no proposals. | T01 |
| AM09 | Market schedule | After R10, R20, R30, R40, R50, R55; no initial offseason market. | Approved / T04 |
| AM10 | Trade frequency | 1/franchise/checkpoint; 2/franchise/season; 6/market; no minimum and no counters. Adjustable calibration. | Approved / T02-T04 |
| AM11 | Candidate shortlist | Twelve unique prospective packages globally per market; candidate search uses approved deterministic bounds. | Approved / T02 |
| AM12 | Schema and provenance | v32 stores explicit new receipt origin and checkpoint disposition; old receipts migrate to `legacyUnknown`; zero-trade checkpoint completion API is append-only. | T03 implemented; T04 scheduling pending |
| AM13 | Migration replay guard | v31 migration marks only already-passed current-season checkpoints skipped; no retroactive trade execution. | T03 implemented; simulation_core passed 1,215; Flutter archive/recovery file passed 10 |
| AM14 | Atomic market persistence | Commit round result, market effects, and checkpoint marker atomically; interrupted save/recovery tested. | Required / T04 |
| AM15 | Bounded performance | T01 measures 29 assessments and shared projection count; T02/T03 validate shortlist work counts. | T01-T03 |
| AM16 | UI and balancing | Reuse existing history UI; truthful provenance; multi-season enabled/control evidence. | Deferred / T05-T06 |
| AM17 | T01 boundary | Read-only assessment/tests/docs; no candidate generation, execution, scheduling, schema, UI, commit, or push. | Accepted / T01 |
| AM18 | T02 boundary and acceptance | Read-only prospective AI packages; no validation, quotes, valuation, execution, scheduler, schema, or UI. T02 accepted for five retained templates and owner-approved deferrals; empty-input behavior covered, full eligible empty market deferred to T04. | Accepted / T02-F |
| AM19 | Deferred package paths | Autonomous pick-for-pick and reciprocal R1 replacement are not emitted; materialized picks, unsigned rights, counters, and three-team transactions remain deferred. | Approved / T02-F |
| AM20 | Zero-result market handling | T04 proves eligible zero-candidate and generated-but-zero-accepted opportunities persist exactly once with no forced trade. | Required / T04 |
| AM21 | Fairness evidence | T02 proves deterministic checkpoint rotation only; comparable-opportunity access and franchise concentration are measured without strategy-equalization quotas. | Required / T06 |
| AM22 | T03 execution authorization | Exact decision/candidate/career identity, proposal digest, state fingerprint, versions, live revalidation, shared asset application; no human quote or public AI bypass. | T03 implemented; successful bilateral execution unproven |

## T02 entry gate

T01/T01R are accepted. T02 is accepted only under the owner-approved reduced scope: five generated package templates, deferred autonomous pick-for-pick and reciprocal R1 replacement, bounded deterministic search, and empty-input handling. Full eligible zero-candidate and zero-accepted market completion remain T04 gates. T03 is separately authorized and currently partial.

## Final ALPHA-02C acceptance gate

Do not declare ALPHA-02C engineering complete until all phase gates pass, all tests and migration evidence are recorded, balance cohorts are owner-reviewed, physical/runtime requirements are independently resolved, and final owner acceptance is explicit. No gameplay realism or public release claim follows from deterministic invariant tests alone.

## T03 gate

The T03 implementation is not accepted until real shortlisted packages demonstrate structural validation and bilateral v2 decisions, at least one package is accepted by both teams and executed through the internal domain path, schema and migration regressions pass, and human quote behavior remains unchanged. No T04 scheduler or automatic career activation is included in T03.
