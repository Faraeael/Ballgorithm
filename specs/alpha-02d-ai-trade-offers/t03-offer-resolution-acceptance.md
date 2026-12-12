# ALPHA-02D-T03 — Incoming Offer Resolution Acceptance

**Status:** T03 implementation complete; owner acceptance pending.

## Scope

Implemented human acceptance and decline for persisted AI-to-human offers. No inbox, counteroffer, schema v34, valuation, or AI-to-AI balancing changes were made.

## Commands and authorization

- `IncomingTradeOfferService.accept(career, offerId)` resolves the pending offer from the current career. It accepts no caller proposal, cached evaluation, quote token, or execution authorization.
- `IncomingTradeOfferService.decline(career, offerId)` resolves only the addressed human's pending offer.
- `CareerController.acceptIncomingTradeOffer` and `declineIncomingTradeOffer` route commands through existing busy/recovery guards and `_runCareerCommand` persistence.
- The internal incoming authorization is private to the trade-service library. Ordinary human trade quotes reject an unchanged pending offer with `incomingOfferRequiresAcceptance`.

Acceptance reconstructs the exact proposal from persisted asset directions, rebuilds structural and financial state from the live career, and runs a fresh `TradeEvaluationContext` / `TradeValuationService.diagnoseV2` for the AI proposer. Human-side internal valuation is not a gate. Receipt assets must exactly match the immutable offer snapshot before the resulting career is created.

## Atomic execution and provenance

The existing `PlayerTradeService._buildCandidate` path performs structural validation, ownership/contract/roster/financial/draft checks, transfer, receipt creation, offer resolution, and overlapping-offer invalidation in one new `GmCareer`. The controller saves that single result. It does not publish a successful command before durable save succeeds.

Accepted receipts use `aiOfferedHumanAccepted` and preserve initiating AI, authorizing human, offer ID, originating market, actual execution round, and source checkpoint. The offer stores the resulting receipt ID. Declines and permanent invalidations create no receipt and consume no AI execution limit.

The shared limit check counts only the proposing AI for incoming offers, and uses the offer's originating checkpoint rather than the later acceptance round. A genuine Round 10 offer accepted at Round 13 was recorded against Round 10. Duplicate resolution is rejected because only pending offers can resolve.

## Invalidation and expiry

Acceptance rechecks career/recipient identity, current trade window, age boundary, shared AI limits, exact asset direction, current availability, structural legality, and proposer willingness. Permanently unavailable or structurally invalid offers are invalidated; closed or aged offers expire. Changed proposer valuation invalidates without a receipt. A temporary persistence failure is handled by controller recovery, not offer invalidation.

Successful incoming trades invalidate other pending offers whose transferred assets overlap by canonical asset identity or logical future-pick identity. Unrelated pending offers remain pending. This resolution is part of the same resulting career snapshot.

T02's authoritative progression tests cover expiration at completed Round 15 and Round 56; its production Round 55 fixture verifies offers can be acted on while Round 55 remains open. T03 acceptance tests verify a genuine Round 10 offer can execute at Round 13.

## T02 coverage gap disposition

- **Per-proposer 16-variant budget:** diagnostics now expose `variantsConsideredByProposer`; generation tests assert each proposer stays within 16.
- **First-time zero-offer checkpoint:** a non-exported test adapter skips only candidate generation and exercises the real coordinator's expiry, checkpoint marker, and persistence path. Reprocessing is idempotent. It grants no transaction authorization.
- **Round 55:** covered through authoritative regular-season progression; an offer is generated at Round 55, accepted before the window closes, and an unaccepted copy expires on Round 56.
- **Five-pending capacity through coordinator:** not exercisable from a valid live career under the approved policy. At most three offers are created at a checkpoint; the next checkpoint is at least five completed rounds later, and offers expire before that checkpoint generates. The independent five-pending invariant remains enforced by generator/career validation. No policy was altered to manufacture this state.

## Evidence

- Genuine positive control: seed `20261028`, tanking situation, human `team-1`, Round 10. The production T02 generator produced the offer; T03 acceptance created one authoritative receipt, transferred the exact offered assets, and resolved the offer as accepted. Codec round-trip preserved receipt and offer association; duplicate acceptance failed.
- A changed AI-side valuation invalidated the offer without creating a receipt. A separate test accepted a proposal rejected by human-side internal valuation.
- Decline changed offer history only. Controller tests covered one-save acceptance/decline, duplicate command suppression, durable-save failure, uncertain-write recovery, and reload behavior.
- The genuine modified human package test confirms changed package terms cannot execute as the original offer and invalidate conflicting pending offers.
- A normal human trade quote cannot execute an unchanged pending incoming offer.

Focused core validation ran six files and passed **40 tests** (command exit 0): `dart test test/career/alpha_02d_t02_incoming_offer_generation_test.dart test/career/alpha_02d_t03_offer_resolution_test.dart test/career/alpha_02d_t01_offer_persistence_test.dart test/career/alpha_02a_regular_season_trade_test.dart test/career/autonomous_trade_service_test.dart test/career/alpha_02b_t02_lifecycle_rollover_test.dart`. After adding explicit Round 56 acceptance rejection, the T02 generation/deadline file was rerun separately: **4 tests passed** (exit 0).

Focused Flutter validation passed **10 tests** (command exit 0): `flutter test --reporter expanded test/alpha_02d_t03_offer_controller_test.dart test/m012_trade_controller_test.dart test/alpha_02b_t03_persistence_recovery_test.dart`.

`dart analyze` in `packages/simulation_core` and root `flutter analyze` both reported zero issues. Targeted `dart format --set-exit-if-changed` passed for 11 affected Dart files (0 changed). Full core and Flutter suites were not run. `git diff --check` was not run because workspace tool policy prohibits Git-based diff validation.

## Remaining qualifications

- Transaction-limit logic is exercised at a genuine later acceptance round, but maximum two-per-season and same-origin-checkpoint rejection do not have isolated incoming-offer exhaustion fixtures.
- Financial, roster, Stepien, and contract rejection rely on the shared authoritative `PlayerTradeService` path; this task did not duplicate every existing transaction fixture through the incoming command.
- Five-pending coordinator capacity is policy-unreachable from a valid live checkpoint schedule; model/generator guards remain in place.
- Physical Android performance is outside T03 and unmeasured.
- T04 must add the Flutter Trade Inbox; T05 remains counteroffer integration.
