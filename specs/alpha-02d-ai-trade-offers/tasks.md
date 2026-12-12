# ALPHA-02D — Staged Implementation Tasks

**Status:** T00–T05 accepted and complete; T06 final acceptance and publication in progress.

## Dependency order

`T01 -> T02 -> T03 -> T04 -> T05 -> T06`

T04 depends on T03's stable controller/view APIs. T05 reuses T04's offer detail and trade builder. T06 closes all prior tasks.

## T01 — Domain models, persistence, migration

**Scope**

- Add immutable offer, lifecycle, historical asset snapshot, and incoming-checkpoint models.
- Add bounded offer history and checkpoint fields to `GmCareer`, validation, `copyWith`, and canonical `GmCareerCodec` v33.
- Define `TradeRecordOrigin.aiOfferedHumanAccepted` with proposer, human authorizer, source offer/checkpoint, and receipt association fields.
- Migrate v32 saves to empty offers and `skippedByMigration` markers for passed active-season checkpoints; preserve receipts and active emergency authorization.
- Export intended public domain APIs from `simulation_core.dart`.

**Likely files**

- New `packages/simulation_core/lib/src/career/incoming_trade_offer.dart`.
- `packages/simulation_core/lib/src/career/gm_career.dart`.
- `packages/simulation_core/lib/src/career/gm_career_codec.dart`.
- `packages/simulation_core/lib/src/career/trade_record.dart`.
- `packages/simulation_core/lib/simulation_core.dart`.
- Focused career codec/model/receipt tests.

**Required tests**

- v32 fixtures migrate without offers and preserve old receipts, market markers, and active emergency authorization.
- Passed current-season checkpoints cannot generate retroactive offers; future ones remain eligible.
- v33 encode/decode is deterministic and preserves pending, terminal, checkpoint, and receipt-link state.
- Malformed IDs/digests, duplicate checkpoints, invalid proposer/recipient, expiry/status/receipt link, cap overflow, and illegal transitions reject.
- Existing receipt origins remain unchanged.

**Acceptance**

- Schema v33 round-trips all offer state canonically.
- Existing v32 saves load without fabricated offers or transactions.
- Offer identity/state validation is deterministic and bounded.

**Exclusions**

- Candidate generation, acceptance execution, UI, counteroffers, valuation changes, and new assets.

**Gate**

- T01 is complete. Generation, checkpoint integration, execution, and UI require their separate task authorization.

## T02 — AI-to-human generation and checkpoint integration

**Scope**

- Add a dedicated incoming candidate generator with independent budgets: at most 29 proposers, 16 lightweight variants/proposer, two retained variants/proposer, 58 official attempts, six global shortlist proposals, six authoritative AI-side evaluations, three offers/checkpoint, one/proposer/checkpoint, and five pending.
- Reuse current AI assessments, rotation context, approved package templates, cheap screens, and authoritative structural validation.
- Require current AI-side v2 acceptance before persisting an offer.
- Add incoming checkpoint coordinator after existing AI-to-AI processing; expire old offers before checkpoint generation.
- Process pending-offer age/deadline expiry after every completed round, including non-checkpoints.
- Save completed round, AI market, incoming offers, and checkpoint markers once.

**Likely files**

- Extend `autonomous_trade_candidate_generator.dart` with dedicated incoming generation; add `incoming_trade_offer_coordinator.dart`.
- `autonomous_trade_service.dart`, `trade_franchise_assessment.dart`, and `trade_record.dart`.
- `regular_season_round_service.dart` and `season_rollover_service.dart`.
- `simulation_core.dart` exports and focused generator/coordinator tests.

**Required tests**

- Deterministic order, proposal digest, offer ID, package attempts, and budget ceilings.
- Only genuine structurally legal, AI-accepted proposals persist.
- Human remains excluded from AI initiator and autonomous execution.
- Zero offers complete a checkpoint once; replay/save-reload does not duplicate offers.
- Market runs before offer generation against resulting career state.
- R55 generates while window is open; R56 expires all pending offers without extending deadline.
- AI-to-AI budget and market execution counts remain unchanged.

**Acceptance**

- A production round returns one immutable state with AI market then incoming offers and separate markers.
- Zero offer outcomes remain valid; no minimum quota.

**Evidence:** `t02-offer-generation-acceptance.md`. T02 accepted with documented qualifications.

**Exclusions**

- Offer acceptance/decline controller commands, UI, counteroffers, new balancing, and additional candidate templates.

## T03 — Lifecycle, acceptance, execution

**Scope**

- Add private typed incoming-offer authorization and production accept/decline service methods inside existing trade service library boundaries.
- Add serialized controller commands and live expiry/window, ownership, contract, roster, financial, draft, Stepien, same-season, limit, and current AI-willingness checks.
- Build accepted transaction through shared `PlayerTradeService` structural/receipt path.
- Update offer status, receipt, source metadata, and conflicting offers in one career snapshot and one controller save.
- Keep quote/evaluation context ephemeral. Preserve save failure recovery semantics.

**Likely files**

- `trade_service.dart` and new `incoming_trade_offer_service.dart` part.
- `trade_record.dart` and `gm_career.dart` only if T01 left required receipt validation hooks.
- `career_controller.dart`.
- Focused domain/controller/persistence tests.

**Required tests**

- Valid offer accepts once; receipt origin distinguishes AI proposal from human authorization.
- Decline leaves assets and receipt history unchanged.
- Changed asset ownership, contract, trade window, financial legality, Stepien, roster readiness, or AI willingness prevents execution and records invalidation.
- User may accept an offer the AI accepts even when a human-side internal value would be unfavorable.
- Duplicate accept/decline, conflicting pending offers, and quota boundary cannot double execute or bypass limits.
- Save failure leaves published career unchanged, sets recovery-required, and reload reveals either previous or fully committed state.
- Revalidation uses updated state; no stale authorization survives a state change.

**Acceptance**

- One serialized action atomically persists accepted receipt and offer resolution.

- No test-only authorization path or arbitrary initiator parameter is exposed.

**Evidence:** `t03-offer-resolution-acceptance.md`. T03 implementation complete; focused verification and known coverage qualifications are recorded there.

**Status:** Conditionally accepted by the owner before T04. T04 closes the reverse-direction human-quote bypass and adds same-checkpoint exhaustion, persisted seasonal-limit history, stale-contract identity, Stepien, roster-overflow, and live financial rejection tests. The seasonal test uses valid persisted receipt fixtures rather than claiming production end-to-end execution.

**Exclusions**

- Inbox presentation, counteroffers, financial-policy changes, and new valuation policy.

## T04 — Flutter Trade Inbox and notifications

**Scope**

- Add a responsive inbox reading persisted offer state.
- Add pending-count/action entry from Career Home and a Trade Inbox card in the existing Market tab. Keep the five-tab shell.
- Show proposer, create/expiry checkpoint, assets by direction, player ratings/age/position/contracts, pick lineage, roster/payroll projections, accept/decline, and terminal reasons.
- Show state only after controller persistence succeeds. Keep offer history separate from executed transaction history.
- Present new receipt provenance in league transaction history.

**Likely files**

- New `lib/features/career/trade_inbox_screen.dart`.
- `career_home_screen.dart`, `career_market_tab.dart`, `career_controller.dart`.
- `league_transaction_model.dart`, `league_transactions_screen.dart`.
- Focused Flutter widget/controller tests.

**Required tests**

- Pending count, details, status, and buttons reflect persisted career state.
- Player/contract and future-pick lineage fields use authoritative career values.
- Accept/decline route only through controller commands; busy/recovery/window states disable unsafe actions.
- Small-width stacked and wide-width layouts remain usable and accessible.
- No OS notification or new navigation destination is required.

**Acceptance**

- A human can inspect and resolve an incoming offer from Home/Market on mobile and desktop layouts.

**Evidence:** `t04-trade-inbox-acceptance.md`. The authoritative Round 10 UI flow and seven focused Inbox widget tests pass.

**Status:** Owner accepted T04. Implementation and focused validation are complete; T03 integrity gaps identified during T04 are covered. T05 is complete pending owner acceptance.

**Exclusions**

- Counteroffer builder seeding, platform notifications, new global tab, and valuation score display.

## T05 — Counteroffer integration

**Scope**

- Add optional proposal/partner prepopulation to the existing `CareerTradeScreen`.
- Launch from inbox; reuse existing asset picker, quote preview, contract details, and `TradeOfferService` AI response.
- Keep original pending while counter is opened, edited, abandoned, or rejected.
- On successful human-origin execution, atomically mark original `superseded` and link the resulting receipt.
- No automatic acceptance or multiround negotiation.

**Likely files**

- `career_trade_screen.dart`, `trade_inbox_screen.dart`, `career_controller.dart`, and the existing Home screen.
- `packages/simulation_core/lib/src/career/trade_api.dart`, `trade_service.dart`, and `autonomous_trade_service.dart`.
- Focused core, controller, trade-builder and inbox widget tests.

**Required tests**

- Original player, pick, rights and future-pick assets prepopulate in human-relative directions and remain editable.
- Abandonment and genuine AI rejection preserve the pending source offer and create no receipt.
- Canonical economic package checks cover identity, direction, order, team orientation and logical pick identity; unchanged packages cannot use ordinary human execution.
- A stale quote or changed source offer cannot execute; fresh proposer evaluation is required.
- Successful modified execution creates one human-origin receipt and supersedes the source with that receipt association in the same saved career.

**Acceptance**

- One counter proposal uses existing human quote/execution; no parallel negotiation service exists.

- Owner accepted T05. The production Round 10 Inbox flow demonstrated genuine rejection, explicit acceptance, receipt provenance, supersession, save/reload and duplicate-command prevention. Focused counteroffer financial, roster and Stepien safeguards are covered.

**Status:** PASS. Full core suite passed 1,269 tests; full Flutter suite passed 425 with zero failures. Dart/Flutter analysis and targeted format checks are clean. The ALPHA-02D publication commit is authorized.
**Exclusions**

- More than one counter round, AI counter-counter offers, guaranteed negotiation acceptance, and new trade templates.

## T06 — Focused gameplay acceptance and publication

**Scope**

- Run the complete `simulation_core` and Flutter test suites once, then run core and root analysis, targeted format verification, and applicable JSON validation.
- Reuse owner-accepted T02–T05 gameplay evidence. Repeat a bounded gameplay scenario only if a concrete final defect requires it.
- Inspect every changed and untracked path. Publish only intended ALPHA-02D files; preserve unrelated work and excluded diagnostic artifacts.
- Review the complete selective commit diff before committing and pushing normally.

**Likely files**

- Focused test files and `specs/alpha-02d-ai-trade-offers/` evidence only.

**Required tests/evidence**

- Exact commands and pass/fail/skip counts, source identity, analysis/format/JSON results, and documented tool restrictions.
- Accepted production career and UI evidence from T02–T05; no reroll or offer quota.
- Verified migration, lifecycle, deadline, authorization, receipt, recovery, responsive UI, and performance evidence.

**Acceptance**

- Mandatory regression suites pass; analysis and formatting are clean; no critical integrity defect remains.
- Reviewed publication diff contains only intended ALPHA-02D implementation, tests, and durable evidence.
- Owner accepts documented economic and hardware limitations.


**Exclusions**

- Twelve-season calibration cohort, valuation tuning, automated offer quotas, paid JEV, GitHub Actions, commit/push without authorization, and ALPHA-02E work.
