# ALPHA-02C T00 — Acceptance Matrix

Status legend: **Observed** = verified current contract; **Approved** = owner-approved initial gameplay policy; **Proposed** = future implementation detail or adjustable calibration; **T01** = accepted assessment scope; **T02** = authorized candidate-generation scope.

| ID | Requirement | Evidence / acceptance condition | Status / phase |
|---|---|---|---|
| AM01 | Baseline | HEAD `17b334b0ea4e2b4593b94acfe8d594386bb31b89`; v31; TradeValuation v2/rev2. | Observed |
| AM02 | Existing legality and human quote behavior | `PlayerTradeService` remains authoritative; AI authorization later must not forge human `TradeOfferQuote`. | T03 |
| AM03 | Bilateral acceptance | Both AI teams independently pass existing v2/rev2 threshold and safeguards. | T03 |
| AM04 | Human exclusion | T01 omits human franchise; all future autonomous paths reject human involvement. | Approved / T01-T04 |
| AM05 | Deterministic public assessment | Use roster/rotation, public career age, contracts/finances, standings/history, picks, current strategy; no hidden potential, RNG, network, or mutations. | T01 |
| AM06 | Strategy reuse | Use `strategyV2ForTeam`; no parallel tiers or valuation. Share projection input across league. | T01 |
| AM07 | Asset identity | Preserve original/current owners and canonical future pick identity; materialized picks remain exact slots. | T01 |
| AM08 | T02 handoff | Structured ordered objectives, roster/position/contract/finance constraints, assets, draft context, and priority metadata; no proposals. | T01 |
| AM09 | Market schedule | After R10, R20, R30, R40, R50, R55; no initial offseason market. | Approved / T04 |
| AM10 | Trade frequency | 1/franchise/checkpoint; 2/franchise/season; 6/market; no minimum and no counters. Adjustable calibration. | Approved / T02-T04 |
| AM11 | Candidate shortlist | Twelve unique prospective packages globally per market; candidate search uses approved deterministic bounds. | Approved / T02 |
| AM12 | Schema and provenance | v32 later; processed checkpoints persist even on zero trades; new receipts record autonomous origin/initiator; old provenance `legacyUnknown` unless proven. | Approved / T04 |
| AM13 | Migration replay guard | Mark prior scheduled checkpoints through migrated current completed round as processed; never execute past opportunities. | Approved / T04 |
| AM14 | Atomic market persistence | Commit round result, market effects, and checkpoint marker atomically; T04 must verify interrupted save/recovery. | Approved requirement / T04 |
| AM15 | Bounded performance | T01 measures 29 assessments and shared projection count; T02/T03 validate shortlist timing. | T01-T03 |
| AM16 | UI and balancing | Reuse existing history UI; truthful provenance; multi-season enabled/control evidence. | Deferred / T05-T06 |
| AM17 | T01 boundary | Read-only assessment/tests/docs; no candidate generation, execution, scheduling, schema, UI, commit, or push. | Accepted / T01 |
| AM18 | T02 boundary and acceptance | Read-only prospective AI packages; no validation, quotes, valuation, execution, scheduler, schema, or UI. T02 accepted for five retained templates and owner-approved deferrals; empty-input behavior covered, full eligible empty market deferred to T04. | Accepted / T02-F |
| AM19 | Deferred package paths | Autonomous pick-for-pick and reciprocal R1 replacement are not emitted; materialized picks, unsigned rights, counters, and three-team transactions remain deferred. | Approved / T02-F |
| AM20 | Zero-result market handling | T04 proves eligible zero-candidate and generated-but-zero-accepted opportunities persist exactly once with no forced trade. | Required / T04 |
| AM21 | Fairness evidence | T02 proves deterministic checkpoint rotation only; comparable-opportunity access and franchise concentration are measured without strategy-equalization quotas. | Required / T06 |

## T02 entry gate

T01/T01R are accepted. T02 is accepted only under the owner-approved reduced scope: five generated package templates, deferred autonomous pick-for-pick and reciprocal R1 replacement, bounded deterministic search, and empty-input handling. Full eligible zero-candidate and zero-accepted market completion remain T04 gates. T03 remains separately gated.

## Final ALPHA-02C acceptance gate

Do not declare ALPHA-02C engineering complete until all phase gates pass, all tests and migration evidence are recorded, balance cohorts are owner-reviewed, physical/runtime requirements are independently resolved, and final owner acceptance is explicit. No gameplay realism or public release claim follows from deterministic invariant tests alone.
