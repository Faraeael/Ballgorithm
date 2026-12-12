# ALPHA-02D — Incoming AI Trade Offers

**Status:** T00 accepted. T01 domain and persistence implementation is authorized; later tasks remain gated by their task authorization.

## 1. Objective

Let non-user franchises initiate structurally legal offers to the human-controlled franchise. The human GM may inspect, accept, decline, or counter an offer. Receipt never executes a transaction. Human acceptance supplies consent, not a legality exemption.

Reuse the existing career trade, valuation, roster, financial, draft, persistence, and UI systems. Do not add a second asset mover or valuation policy.

## 2. Baseline and invariants

- ALPHA-02C is accepted and closed. Career schema is v32; `TradeValuation` is v2, balancing revision 2.
- Keep all v2 thresholds and safeguards unchanged, including `eliteReplacement`, `guaranteeBurden`, `missingNaturalPosition`, and `insufficientValue`.
- `PlayerTradeProposal` already represents players, current draft picks, draft rights, and future picks. Shared domain validation owns eligibility, ownership, same-season anti-retrade, Stepien, roster, contract, payroll, cash, hardship, rotation, and receipt checks.
- `CareerTradeWindowPolicy` is authoritative. Regular-season trades remain open through completed Round 55 and close after it; do not extend this deadline.
- Regular-season rounds run through `RegularSeasonRoundService.simulateNextRound`. Eligible AI-to-AI checkpoints run after all 15 games and before the controller persists the resulting career.
- `TradeOfferService` creates an ephemeral quote for a human-originated proposal. It evaluates the AI counterparty, binds quote to career/proposal state, and must remain unchanged for that flow.
- The human franchise remains excluded from autonomous AI-to-AI generation and execution.
- Domain state remains pure Dart, deterministic, offline-first, immutable, and versioned.

## 3. Scope

### Included

- Generate zero to three incoming AI offers after each existing checkpoint: R10, R20, R30, R40, R50, R55.
- Keep at most five pending offers. No player, contract, pick, or draft right is reserved.
- Persist proposal assets, identity, checkpoint, lifecycle state, and resolution details.
- Show pending and resolved offers in an in-game Trade Inbox.
- Revalidate an accepted offer against current career state and current AI willingness.
- Execute through the shared structural trade builder and normal save-before-publish controller path.
- Reuse the existing human trade builder for one counteroffer attempt.

### Excluded

- Autonomous acceptance, execution, or approval on behalf of the human franchise.
- Changes to valuation, balancing, financial hardship policy, roster policy, or current human-initiated trade behavior.
- New asset classes, swaps, protections, conditional assets, pick-for-pick packages, or three-team trades.
- Asset reservations, AI negotiation chains, trade finder, trade blocks, push notifications, remote services, or minimum offer/trade quotas.
- Historical backfill of offers for already processed checkpoints.

## 4. Offer generation policy

1. Run the existing AI-to-AI market first. Build offers from its resulting authoritative career state.
2. The AI initiator is always a non-user franchise. The human franchise is always the recipient and counterparty.
3. Build fresh `TradeFranchiseAssessment` and `TradeEvaluationContext` instances from the post-AI-market career. Never reuse the coordinator's pre-transaction assessments or context.
4. Use public career data, `TradeFranchiseAssessmentService`, authoritative rotation inputs, shared trade validation, and `TradeValuationService.diagnoseV2`.
5. Lightweight screens may rank candidate packages only. A proposal becomes an offer only after structural validation and an accepted authoritative v2 evaluation for the proposing AI.
6. Do not evaluate the human franchise's strategic value. Human consent can accept a strategically unfavorable but structurally legal trade.
7. Reuse only the five approved ALPHA-02C templates: player-for-player, player-for-future-R1, player-for-future-R2, player-for-multiple-future-picks, and player-plus-future-pick-for-player. Current materialized picks and unsigned rights remain excluded from the initial generator, as in ALPHA-02C-T02. The shared proposal/validation model remains capable of representing its supported asset types.
8. Generate no offer when the pending cap or remaining approved transaction capacity is exhausted. Zero offers is valid.
9. Candidate and offer ordering must be deterministic. No gameplay RNG, wall clock, unordered map iteration, or outcome-based seed selection.

### Approved separate workload ceiling

- Assess at most 29 AI proposing franchises per checkpoint.
- Consider at most 16 lightweight package variants per franchise, including all templates; retain at most two variants per franchise.
- Bound official candidate attempts to 58, global shortlist to six proposals, and authoritative AI-side evaluations to six.
- Generate at most three offers per checkpoint and one per proposing franchise per checkpoint; retain at most five pending offers.
- Zero offers are valid. Offers reserve no assets. These budgets remain independent of AI-to-AI generation budgets.

## 5. Processing order and deadline

For each completed round, process in this order:

1. Simulate and validate all 15 regular-season games.
2. Run the existing AI-to-AI coordinator once if the completed round is an eligible checkpoint.
3. Expire existing pending offers whose five-round boundary or trade-window boundary has been reached.
4. At an eligible checkpoint, generate new AI-to-human offers from the post-AI-market career, then append the incoming-offer completion marker.
5. Return one immutable result. The career controller saves round results, autonomous receipts, offer ledger, and both checkpoint markers in one existing career write.
6. Publish UI notifications only after that save succeeds.

`expiresAfterCompletedRound = createdCompletedRound + 5`. An offer is actionable only while `completedRounds < expiresAfterCompletedRound` and `CareerTradeWindowPolicy.evaluate(career).isOpen`.

Thus an R10 offer expires when R15 completes. At R55, the coordinator runs while the existing policy still reports an open window. It expires older offers first, then may generate an R55 offer. That offer remains actionable after the R55 save. Completing R56 closes the window and expires remaining offers in the same saved round result; the deadline does not move.

## 6. Offer lifecycle

States: `pending`, `accepted`, `declined`, `expired`, `invalidated`, `superseded`.

Allowed transitions:

- `pending -> accepted` only with a saved authoritative receipt.
- `pending -> declined` on explicit human decline.
- `pending -> expired` at the five-additional-round boundary or trade-window closure.
- `pending -> invalidated` when live ownership, legality, or AI willingness no longer supports the offer.
- `pending -> superseded` only after a human counteroffer executes successfully.

Terminal states never return to pending. Repeated accept/decline commands reject as not-pending and cannot create another receipt. Failed storage leaves the durable offer pending or unresolved; controller recovery blocks further mutations until reload. Expiration follows persisted completed-round progression and authoritative window closure, never transient command or recovery locks.

Each offer stores a stable SHA-256 ID derived from career ID, creation checkpoint, proposing franchise, and canonical proposal digest. It stores the canonical digest and original proposal as an offer identity, not an execution authorization. Quotes and evaluation contexts are never persisted.

- Resolved offers from current and previous seasons remain; prune older resolved offers at rollover. Never prune receipts from permanent `tradeHistory`, and do not require receipts to retain offer references.

Conflicting offers may coexist because offers reserve nothing. Acceptance revalidates assets and AI limits. A successful transaction invalidates other pending offers that share transferred assets; unrelated offers remain pending until accepted, declined, expired, or invalidated by a later live check.

## 7. Acceptance and execution

On accept, one serialized controller command must:

1. Require the identified offer to be pending, addressed to `userFranchiseId`, in the same season, unexpired, and within the authoritative trade window.
2. Rebuild a fresh `PlayerTradeProposal` from the stored assets using the current `tradeHistory.length`; stored generation metadata cannot authorize execution.
3. Rebuild the post-trade career through the shared `PlayerTradeService` structural path. Recheck both franchises' live asset/contract ownership, asset availability, same-season restrictions, roster rules, financial rules, draft eligibility, Stepien, and manual-rotation legality.
4. Reevaluate the proposing AI's current v2 decision with `diagnoseV2(..., evaluatingTeamId: proposingFranchiseId)`. Reject or invalidate if safeguards or current willingness fail. Do not require a human-side valuation acceptance.
5. Create one immutable career containing asset transfers, receipt, offer resolution, receipt association, and any conflicting-offer invalidations.
6. Encode and save once through the existing controller/storage recovery path. Publish the new career and UI state only after successful persistence.

The existing public human quote is not reused as incoming-offer authorization: its provenance says the human initiated the proposal. Add a typed production incoming-offer service with private authorization; never expose a caller-supplied initiator or testing authorization flag.

## 8. Transaction limits — approved

- An AI-originated executed transaction counts once against the proposing AI's limit for its source checkpoint and season.
- AI-to-AI transactions count both AI franchises. AI-initiated human-approved transactions count only the proposer.
- The ceiling is one AI-initiated execution per AI franchise per source checkpoint and two per AI franchise per season.
- The existing maximum three autonomous AI-to-AI executions per market remains separate.
- Creating, declining, expiring, or invalidating an offer consumes no limit.
- Human-initiated transactions and genuinely modified human counteroffers retain existing human-trade behavior. Resubmitting an unchanged original offer through the counteroffer UI cannot evade AI-originated limits.
- Recheck limits at execution. Pending offers reserve no capacity.

## 9. Persistence and provenance

Schema v33 is required. Schema v32 cannot represent offer lifecycle, generation completion, or AI-proposed/human-authorized receipt provenance without overloading existing fields.

Existing saves migrate with an empty offer ledger. For the active season, mark every already-passed scheduled offer checkpoint through `completedRounds` as `skippedByMigration`; do not create offers retroactively. Future checkpoints remain eligible. Historical receipts and existing market markers remain unchanged.

- Add distinct receipt origin `aiOfferedHumanAccepted`. Store proposer as initiator, human authorizer, source offer ID, and source market checkpoint separately from autonomous `marketContext`. The accepted offer stores its resulting receipt ID. Historical origins remain unchanged.

Offer invariants include unique IDs, canonical proposal digest, non-user proposer, user recipient, valid checkpoint/expiry, bounded pending and resolved counts, terminal-state immutability, and receipt association only for receipt-producing resolutions.

## 10. Trade Inbox

Use a dedicated screen, not a sixth global navigation tab. Reach it from a pending-offer count/action card on Career Home and a Trade Inbox card on the Market tab. Keep the existing five-tab shell.

Show pending count; proposer; creation checkpoint; expiration; exact assets each franchise sends/receives; player OVR, age, position, contract schedule and guarantees; pick year, round, original franchise and current owner; standard/two-way roster changes; and cap/cash payroll projections. Show exact future-pick lineage without inventing an overall slot. Provide Accept, Decline, and Counter actions, plus resolved/expired/invalidated status and resolution reason.

Reuse existing asset details, `TradeTeamPreview`-style projections, player profile routes, Hardwood components, and responsive stacked/side-by-side layouts. Keep valuation score and thresholds hidden. No platform notification service was found; use persisted in-app count/notification only.

## 11. Counteroffer

Counter opens the existing trade builder prepopulated with the incoming proposal and proposer. Editing or abandoning changes no offer state. Submit the modified package through the existing human-originated `TradeOfferService` quote; the AI side must currently accept it. Do not auto-accept.

If the counter is rejected or becomes stale, leave the original pending until the GM resolves or it expires. If the counter executes, save its human-originated receipt and transition the original to `superseded` with the resulting receipt ID in the same career write. No multi-round negotiation engine.

## 12. Acceptance criteria

- A completed checkpoint can persist zero offers exactly once.
- Generated offers show only after the authoritative round/market save.
- Each generated offer passed current structural validation and an AI-side v2 acceptance.
- Human franchise never participates in autonomous execution and never receives an automatic transaction.
- Valid human acceptance produces one legal receipt and preserves ownership, roster, financial, hardship, draft, Stepien, and provenance invariants.
- Decline changes no assets or receipts.
- Stale ownership, changed AI willingness, financial rejection, and expired/deadline offers cannot execute.
- Repeated commands, conflicting offers, save/reload, failed persistence, and checkpoint replay do not duplicate receipts or offers.
- Counters reuse human quote and execution, with original-offer lifecycle as specified.
- Inbox remains responsive on mobile and desktop and separates offer history from executed trade history.
- Tests use deterministic production paths and require no minimum offer/trade count.

## 13. Owner decisions

T01 policy decisions are approved by ALPHA-02D-T01. No remaining policy decision blocks T01. Later task-specific implementation gates still apply.
