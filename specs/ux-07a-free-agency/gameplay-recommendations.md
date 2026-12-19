# UX-07A Gameplay Recommendations

Analysis only. No gameplay behavior is approved or changed here. Preserve deterministic resolution and schema v35 until owner selects a later gameplay task.

## Market progression

| Alternative | Depth / agency | Mobile repetition | Realism / determinism | Exploit / AI fairness | Persistence / migration | Recommendation |
|---|---|---|---|---|---|---|
| Existing two rounds | Low-to-moderate agency; two portfolio choices | Lowest | Deterministic; no elapsed-time realism | Current resource reservations prevent portfolio overcommit; sorted-player resolution is predictable | Already persisted in v35 | Keep as baseline for first production UX. Make round transition explicit and show locked offers/reservations. |
| Expanded discrete rounds | More chances to react to remaining market | Medium/high repetitive offers | Deterministic if each round snapshots state | Repeated attempts can target weak terms; shared attempt limits help | Additional round state/history and validation; schema likely changes | Consider only with evidence that two rounds frustrate players. |
| Five-day market | More frequent checkpoints and changing market | High; five decisions per market | Calendar realism depends on schedule/time authority; can remain deterministic | Daily re-bidding/AI adaptation needs fairness constraints | Day, pending decisions, interruption and save-resume state; likely migration | Defer. No day model exists. |
| Seven-day market | More negotiation opportunities and market narrative | Highest; more repetitive actions | Similar determinism burden; not inherently more realistic without time-based player rules | More opportunities for offer spam and human advantage | Highest state/history footprint among these alternatives | Reject for mobile-first default unless each day changes gameplay materially. |
| Hybrid staged market | Few deliberate stages (open, response, close) with a clear market end | Moderate if stages resolve distinct events | Deterministic; can preserve bounded player decisions | Needs explicit stage eligibility and same rules for human/AI | New stage/event model; likely migration | Future option if owner wants more depth without seven repeated days. Define what changes at each stage first. |

## Negotiation

| Alternative | Agency / usability | Gameplay / exploit | Determinism / AI fairness | Persistence | Recommendation |
|---|---|---|---|---|---|
| Existing adjustable salary + term | Clear GM control; terms directly comparable | Real engine evaluation; no counteroffer loop | Deterministic and shared across human/AI | Existing offer models | Retain. Improve truthful request-vs-estimate copy and live financial feedback. |
| Suggested packages | Faster choices on touch | Safe only if packages map to legal salary/term values; can disguise actual offer | Deterministic; same legal evaluator | UI-only if derived | Prototype as optional presentation later; never imply player preferences. |
| Player counteroffers | Stronger dialogue/agency | More negotiation turns can create spam, exploit loops or hidden thresholds | Requires deterministic response and equal AI rules | Persist counters, turn count, deadlines/status; schema likely changes | Defer until owner defines bounded turn count and acceptance rules. |
| Individual decision timing | Adds urgency and evolving market | Can become repetitive waiting or obscure simultaneous choices | Must specify time source and AI parity | Persist due time/round and interruption recovery | Defer. Current engine resolves a sealed portfolio immediately, one player at a time. |

## Financial competition

| Alternative | Agency / safety | Exploit / fairness | Persistence / migration | Recommendation |
|---|---|---|---|---|
| Current reservation at offer submission | Prevents submitted portfolio from exceeding cap/cash/roster capacity; keeps offer pending | Conservative; resources unavailable before player accepts | Existing v35 portfolio and reservation derivation | Keep. Surface confirmed payroll, pending reserve and potential annual exposure separately. |
| Conditional overcommitment | Lets GM pursue more players than can sign | Acceptance order could favor player-ID ordering or hidden priority; risks overcommit | Needs a durable resolution policy and revalidation semantics | Do not implement without explicit priority and rollback rules. |
| GM-defined signing priority | Gives explicit control over conditional offers | Priority affects who signs and must apply consistently to AI | Requires priority fields in saved state and resolver updates | Owner decision only after deciding overcommit is desired. Not part of UX prototype mechanics. |
| Sequential legal resolution | Simple, each execution revalidates legal state | Existing resolver order is sorted player ID, not GM-selected; order may affect remaining resources | Existing cursor/outcome persistence | Keep existing order until an approved gameplay rule replaces it. Label consequences honestly. |

## Player motivation

| Factor | Existing use | Benefit if exposed/added | Risks / requirements | Recommendation |
|---|---|---|---|---|
| Salary | Primary player acceptance factor and offer ranking | Clear direct GM lever | Current estimate is not a guaranteed ask | Keep visible; call it an estimate. |
| Contract duration | Preferred duration and deterministic acceptance modifier | Adds security/term trade-off | No explicit player request | Keep selector; do not label as player request. |
| Franchise situation | Deterministic fit modifier; AI candidate ordering | Adds team-building context | Current factor is heuristic and not player-facing interest | Do not expose as numeric interest without a public rule. |
| Roster opportunity / role | Position depth and expected role influence fit | Explains why role fit may matter | No promised minutes/role contract | Show role only as valuation guidance, not guarantee. |
| Competitiveness | Team situation influences fit | Could make team context meaningful | No player-specific contender preference | Owner decision before adding personal preference state. |
| Loyalty | Not modeled | Supports continuity narratives | Needs franchise/season history and may bias teams | Defer pending gameplay specification. |
| Age / career stage | Public age affects valuation/preferred duration; AI uses age | Explainable public input | Avoid turning heuristic into unsupported personality claim | Existing behavior only. |
| Playtime / personality | Not modeled | Could distinguish players | Hidden thresholds undermine trust; AI fairness and new persisted models | Do not add without observable, documented signals and parity tests. |

## Prioritized owner decisions

| Priority | Decision | Recommendation | Consequence |
|---|---|---|---|
| 1 | Keep two rounds for UX-07B or authorize a gameplay expansion? | Keep two rounds; audit existing flow before tuning. | No schema change; later rounds require save state/history migration. |
| 2 | Should staged offers reserve resources or allow conditional overcommitment? | Retain reservations. | Prevents impossible simultaneous signings; limits portfolio breadth. |
| 3 | Should shortlists persist across save/reload? | Start session-local or career-local only after owner preference; prototype is memory-only. | Persistent shortlist requires a schema/version and migration decision. |
| 4 | Should the game add player asks, explicit interests, or counteroffers? | Do not infer them from current valuation; design one coherent public motivation model first. | Engine/persistence scope; changes acceptance and AI fairness. |
| 5 | Should market outcomes include a league-wide activity feed? | Prototype filters over existing round history; avoid duplicating separate feeds. | UI-only if current persisted records suffice. |
| 6 | Which target view should be default? | Card View is a test proposal; decide after owner review of both rendered views. | In-memory preference first; avoid premature save schema. |

No mechanics or owner decisions are approved by these recommendations.