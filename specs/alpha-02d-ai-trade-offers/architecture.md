# ALPHA-02D — Architecture Assessment and Proposal

**Status:** T00 accepted; T01 implementation authorized.

## 1. Verified existing architecture

| Concern | Current implementation | ALPHA-02D implication |
|---|---|---|
| Proposal assets | `PlayerTradeProposal` in `packages/simulation_core/lib/src/career/trade_service.dart` canonicalizes player, current pick, rights, and future-pick lists. | Persist the exact proposal asset identity. Do not add asset types. Initial generator reuses the five ALPHA-02C templates. |
| Structural trade | `PlayerTradeService._buildCandidate` builds an immutable post-trade career and owns ownership, contract, duplicate, same-season, pick/right, Stepien, roster, financial, hardship, and rotation checks. Public `buildCandidate` uses private human authorization. | Add a private incoming-offer authorization within the existing `trade_service.dart` library/part boundary. Reuse the same structural builder and receipt creation. Do not create another asset mover. |
| Human quote | `TradeOfferService.evaluate` builds a candidate and evaluates the AI counterparty. `executeAccepted` binds quote to exact career/proposal, digest, versions, and full state fingerprint, then re-evaluates live. `GmCareerController.evaluateTrade` and `executeTrade` are its current callers. | Preserve this path unchanged. Incoming offers need a separate persisted-offer ID boundary and ephemeral live revalidation; counters use the existing human quote. |
| Valuation | `TradeValuationService.evaluateV2` / `diagnoseV2` accept `evaluatingTeamId`; `TradeValuationService.evaluate` chooses the non-user AI side. Current policy is v2 / revision 2. | Generation and acceptance each require only the proposing AI's authoritative acceptance. Cheap screens rank; they never authorize. Human strategic acceptance is unrestricted. |
| Candidate generation | `AutonomousTradeCandidateGenerator` excludes `userFranchiseId`, consumes 29/3/2/174/12 budgets, and currently emits five approved player/future-pick templates. | Build a dedicated target-specific generator. Do not remove the exclusion or spend AI-to-AI budget. Use AI assessment plus a lightweight human roster/asset view, not a fictitious human strategy. |
| Franchise/rotation assessment | `TradeFranchiseAssessmentService.assessLeague` excludes the human franchise. It uses `CareerRotationService.autoDecisionFor`, public roster, finance, standings, pick, age, and strategy inputs. `TradeEvaluationContext` shares rank/strategy/rotation snapshots. | Reuse assessments for AI proposers. Read the human's actual roster and authoritative rotation only for structural/depth screening. Do not assign the human an AI strategy or evaluate human willingness. |
| Market progression | `RegularSeasonRoundService` finishes and validates every fixture, then calls `AutonomousTradeMarketCoordinator.processEligibleCheckpoint`. That coordinator completes zero-result checkpoints and returns updated state. The controller's round and batch methods call the same worker and save once. | Compose incoming-offer expiry/generation after the AI coordinator in the same `RegularSeasonRoundService` result. Do not invoke the AI market twice. Process offer expiry on non-checkpoint rounds too. |
| Deadline | `CareerTradeWindowPolicy` closes regular-season trades only when `completedRounds > 55`; R55 processing precedes closure at R56. | Generate R55 offers after R55 save while window remains open. They expire at the authoritative R56 deadline transition. |
| Existing limits | Autonomous coordinator uses up to 3 executions/market, 1 participating franchise/market, and 2 participating franchises/season. Both AI participants count for AI-to-AI receipts. | AI-originated executed transactions count proposer once per source checkpoint and twice per season; AI-to-AI counts both. Incoming transactions count proposer only. Existing max 3 autonomous AI-to-AI executions/market remains separate. |
| Receipt provenance | `TradeRecordOrigin` is `legacyUnknown`, `human`, or `autonomous`. | Add `aiOfferedHumanAccepted`, with proposer, human authorizer, source offer and source checkpoint fields. Keep existing origins and autonomous `marketContext` unchanged. |
| Career persistence | `GmCareer` is immutable and validates history. `GmCareerCodec` is v33 after T01. The controller saves before publishing memory state; file storage uses flushed staging and recovery. | Persist offers/checkpoint markers and receipts in one career write. Preserve migration-skipped historical checkpoints. |
| Transaction history | `LeagueTransactionHistoryView.fromCareer` derives a read-only list from `tradeHistory`; Career Home and League/Market screens link to it. The existing shell has five tabs. | Keep offer lifecycle in a separate bounded offer ledger and inbox. Executed transactions remain in `tradeHistory`. Add an origin label/filter for the new receipt source. |
| Trade builder | `CareerTradeScreen._makeProposal` already supports each proposal asset type. It shows player position, age, OVR, contract category, salary schedule, guarantee years, pick lineage, and player profiles. Its quote/confirm path is ephemeral and career-bound. | Add an optional prepopulation path for a counter. Reuse its asset/quote/preview UI. Do not rebuild a second counteroffer builder. |
| Notifications | Search of career UI found no inbox or notification service. | Use an offline in-app pending count and Home/Market entry points. No OS notification or new navigation tab. |

## 2. Proposed domain boundary

Add immutable core types:

- `IncomingTradeOffer`: stable ID, canonical proposal digest, persisted proposal, proposer, human recipient, creation checkpoint, expiry round, generation valuation/revision, lifecycle status, resolution context/reason, and optional resulting receipt ID.
- `IncomingTradeOfferCheckpoint`: `(seasonYear, completedRound)` plus `completed` or `skippedByMigration` disposition. This is distinct from the existing AI-to-AI checkpoint marker.
- `GmCareer.incomingTradeOffers` and `GmCareer.incomingTradeOfferCheckpoints`, included in `copyWith`, validation, and `GmCareerCodec`.

The generated proposal uses `firstTeam = proposer` and `secondTeam = userFranchiseId` for stable asset direction. The current `expectedTradeCount` and proposal digest describe generation identity only. On acceptance, construct a fresh proposal with current season/trade count and the same canonical assets.

Stable ID input: canonical JSON containing career ID, `AutonomousTradeMarketContext.key`, proposing team ID, and `TradeOfferService.canonicalProposalDigest(proposal)`. No wall clock or random ID.

Keep quotes, evaluation contexts, and state-bound authorization objects ephemeral. The persisted offer is a request plus audit data, never a permission token.

## 3. Dedicated incoming generation

Add a target-specific generator and coordinator; keep `AutonomousTradeCandidateGenerator` untouched.

1. After AI-to-AI execution, build one fresh league assessment and `TradeEvaluationContext` from the resulting career. Never reuse pre-transaction assessments/context; candidate roster, contracts, cap room and pick inventory may have changed.
2. Use public human roster, contracts, finance, rotation and picks only to screen matching opportunities and legal package shape.
3. Select the AI proposer through deterministic rotated ordering. Consider at most 16 lightweight variants per proposer, retaining at most two.
4. Apply cheap package screening and canonical deduplication. Bound official candidate attempts to 58; do not fingerprint or value discarded candidates.
5. Shortlist at most six proposals. Build each through the private incoming authorization and shared structural builder; run at most six authoritative v2 evaluations globally.
6. Persist only current structurally legal proposals whose proposer accepts. Rank accepted results deterministically. Generate at most three offers/checkpoint, one/proposer/checkpoint, and never exceed five pending.
7. Zero pending capacity, zero candidates, zero structural approvals, and zero AI approvals all complete the incoming checkpoint without an offer.

The human is an asset counterparty, never a candidate initiator. Screening estimates do not approve offers. No human-side v2 diagnostic runs.

## 4. Authoritative processing order

`RegularSeasonRoundService._simulateNextRound` should return the composed result:

`simulate and validate 15 games -> AutonomousTradeMarketCoordinator.processEligibleCheckpoint -> IncomingTradeOfferCoordinator.processCompletedRound -> career.validate -> controller single save`.

The incoming coordinator first expires existing pending offers for the newly completed round/window. It then generates at eligible open checkpoints and adds its own completion marker, including empty results. It must not call the AI coordinator.

For batch simulation, the existing controller saves each round result before proceeding. Thus each offer checkpoint is durable before the next round and UI sees only saved state. A failed save leaves the prior durable round and both prior markers; replay recomputes deterministically. A successful save contains all changes together.

At R55, `CareerTradeWindowPolicy` still returns open. Process AI-to-AI trades, expire older offers, then create R55 offers. The human can act after the R55 save. When R56 completes, close the existing window and expire remaining offers in that same saved result.

## 5. Lifecycle and conflict behavior

`expiresAfterCompletedRound = createdCompletedRound + 5`; pending requires current completed round strictly below this boundary and an open authoritative window. The first completed round satisfying `completedRounds >= expiresAfterCompletedRound` expires the offer. Window closure expires sooner.

Each controller action is serialized. Accept/decline requires `pending`; a terminal offer returns a typed not-pending error without mutation. Offer status and transaction receipt change in one immutable career, one save. Storage failure leaves the previous published career and activates existing recovery-required behavior.

Offers never reserve assets. Duplicate/conflicting proposals can be pending simultaneously. A successful trade invalidates other pending proposals that contain any transferred canonical asset. Other proposals are checked lazily on acceptance: stale ownership, legal rejection, quota exhaustion, or negative current AI evaluation transitions them to `invalidated` with a reason. They cannot execute on stale metadata.

Retain resolved offers from current and previous seasons; prune older resolved offers at rollover. Never prune permanent `tradeHistory` receipts or require receipts to retain offer references.

## 6. Acceptance service and provenance

Add a production `IncomingTradeOfferService` inside the existing `trade_service.dart` library/part family so it can use private structural authorization. Its public entry points accept a career and stored offer ID/state; they do not accept caller-supplied initiator authorization or testing flags.

`accept` verifies recipient, pending status, current year, deadline, expiry, offer identity, asset/contract ownership, existing same-season exclusions, roster and all current financial/draft/Stepien/rotation restrictions. It rebuilds structural candidate, recomputes AI willingness with current v2/rev-2 policy, then applies the shared move/receipt path. Human consent is the only recipient authorization; no human valuation acceptance is required.

Add receipt origin `aiOfferedHumanAccepted`, with proposing AI as `initiatingTeamId`. Persist human authorizer, source offer ID, and source checkpoint in dedicated fields. Keep existing `marketContext` reserved for existing autonomous receipt semantics. `TradeRecord.completedRounds` records actual acceptance round. `LeagueTransactionHistoryView` labels this as an AI-originated offer accepted by the GM.

The offer stores its accepted receipt ID. For a successfully executed human counter, mark the original offer `superseded` and store the counter receipt ID. The counter receipt remains `human` with human initiator.

## 7. Schema v33 migration

Version `GmCareer` and `GmCareerCodec` to v33. Do not overload current fields.

- v33 encode requires offer list and offer checkpoint list, including empty arrays.
- v32 and older decode to empty offer history. For the active season, create incoming-offer `skippedByMigration` markers for approved checkpoints already passed through current `completedRounds`; keep future checkpoints eligible.
- Preserve v32 autonomous market markers and all existing trade receipts verbatim. New receipt origin/source fields are accepted only in v33; v32 receipt defaults remain unchanged.
- Validate deterministic chronology, unique checkpoint keys and offer IDs, recipient/proposer roles, proposal digest, asset direction, expiry, pending cap, terminal transitions, and accepted/superseded receipt references.
- A v32 application cannot read v33 saves. Document the existing forward-save compatibility limitation; do not add a down-migration or silently write v32.

## 8. UI integration

Add `TradeInboxScreen` under `lib/features/career`. Reach it from a pending-count action/card on Career Home and a dedicated card in the existing Market tab. Do not add a sixth shell destination or an OS notification dependency.

The inbox reads persisted `GmCareer.incomingTradeOffers`; accept/decline routes through new serialized controller methods. The count and offer become visible only after `_saveCareerState` succeeds. Pending offer review reuses current asset/profile information and quote previews, but does not display internal valuation score or threshold.

Use existing Hardwood cards/buttons, `CareerTradeScreen` player/contract detail routes, and a responsive stacked/side-by-side detail layout. Keep pending offer history separate from the existing reverse-chronological receipt history.

## 9. Counteroffer extension

Add optional initial-proposal/partner setup to `CareerTradeScreen`; translate the persisted proposal assets into existing selection keys. The human may edit supported assets and inspect a fresh preview. Submit through existing `TradeOfferService.evaluate` and `GmCareerController.executeTrade`.

Opening or abandoning a counter has no persistent effect. An AI rejection leaves the original offer pending. A successful counter writes the normal human-origin receipt and original-offer `superseded` resolution atomically. The counter is one proposal, not a negotiation session.

## 10. Cost and limits

Use independent incoming-offer budgets: at most 29 proposer assessments, 16 lightweight variants/proposer, two retained variants/proposer, 58 official attempts, six global shortlist proposals, six authoritative AI-side evaluations, three offers/checkpoint, one/proposer/checkpoint, and five pending. Zero offers remain valid; assets are never reserved.

Approved execution accounting: at most one AI-originated execution per proposer per source checkpoint and two per proposer per season. Count both participants for AI-to-AI and only proposer for human-approved inbound trades. Keep the existing three-per-market autonomous execution limit separate. Offer lifecycle outcomes before execution do not count. Human-initiated and genuinely modified counteroffers keep existing human behavior; unchanged original proposals cannot bypass AI limits.

## 11. Verification strategy

No twelve-season experiment. Use deterministic fixtures and focused production paths:

- Generation: accepted proposer-side v2, candidate structural rejection, zero candidates, zero pending slots, max budgets, stable ordering/IDs, and human exclusion from autonomous executions.
- Lifecycle: accepted, declined, age-expired, deadline-expired, invalidated by ownership, invalidated by changed AI willingness, financial rejection, and terminal duplicate actions.
- Limits: generated offer consumes no quota; accepted offer respects source-market/franchise/season ceilings; concurrent pending offers cannot bypass caps.
- Persistence: v32 migration, v33 deterministic encode/decode, pending/resolved state, receipt links, both checkpoint markers, failed-save recovery/reload, and replay without duplicate offer/receipt.
- Trade correctness: player and future-pick assets, current ownership and lineage, standard/two-way roster, contracts and guarantees, hardship restrictions, actual Stepien validation, human authorization, AI willingness and transaction provenance.
- UI: pending count, proposer, all assets/terms/lineage, roster/payroll preview, accept/decline outcomes, resolved status, responsive mobile/desktop, counter abandon/reject/success.
- Final acceptance: one bounded production career through an eligible checkpoint and offer resolution. Zero generated offers remain valid; no quota or multi-season experiment.

## 12. Likely file inventory

Core likely changes: new incoming offer model/generator/coordinator; `gm_career.dart`; `gm_career_codec.dart`; `trade_service.dart` and a new part; `trade_record.dart`; `regular_season_round_service.dart`; `simulation_core.dart` exports; focused core tests.

Flutter likely changes: `career_controller.dart`; new `trade_inbox_screen.dart`; `career_home_screen.dart`; `career_market_tab.dart`; `career_trade_screen.dart`; `league_transaction_model.dart` and `league_transactions_screen.dart`; focused widget/controller tests.

T00 changed no production files. T01 owns schema-v33 model, codec, migration, and receipt-provenance foundations; generation, lifecycle execution, and UI remain deferred.
