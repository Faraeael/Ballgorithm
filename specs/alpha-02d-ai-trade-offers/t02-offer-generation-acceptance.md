# ALPHA-02D-T02 — Offer Generation Acceptance

**Status:** T02 implementation and focused evidence complete; T03 remains separately gated.

## Baseline and scope

- Workspace: `E:\ballgorithm-dev`
- Branch: `feat/m009-t05c-a-season-history`
- Published HEAD: `e076833140ba1794052102f2246ef523d1d95806`
- Published tree: `4910289a638c6a270c486ecd07b7bae3193e8bcb`
- Dart: `C:\flutter\bin\cache\dart-sdk\bin\dart.exe`
- Schema remains v33. TradeValuation remains v2 / balancing revision 2.
- No incoming-offer acceptance, decline, counteroffer, or UI behavior was added.

T02 added a distinct incoming-offer generation path. Existing AI-to-AI candidate generation remains the default path and keeps its human-franchise exclusion. No valuation constants, thresholds, safeguards, financial policies, or AI-to-AI market budgets changed.

## Architecture

`IncomingTradeCandidateGenerator` lives beside `AutonomousTradeCandidateGenerator` in `autonomous_trade_candidate_generator.dart`. This reuses private team views, rotation and positional analysis, package templates, structural screens, candidate identity, and stable market ordering without creating a second package planner.

The incoming path sets an explicit human-recipient mode. It allows the human franchise only as the counterparty; it does not alter AI-to-AI defaults. Candidate screens rank packages using the proposing AI's lightweight screen. The generator does not require human valuation acceptance or run the recipient-side screen as a veto.

`IncomingTradeOfferService.evaluate` rebuilds a temporary hypothetical through `PlayerTradeService.buildCandidate`, which applies authoritative structural, roster, financial, player, and pick checks. The hypothetical career and its ephemeral human-origin preview receipt never leave evaluation. `TradeValuationService.diagnoseV2` then evaluates only the AI proposer. The service returns the authoritative AI willingness result and exact transfer assets; it does not execute or persist a receipt.

`IncomingTradeOfferCoordinator` runs after `AutonomousTradeMarketCoordinator`. It expires eligible pending offers, rebuilds context and assessments from the post-market career, screens and evaluates candidates, appends accepted offers and the checkpoint marker, then validates one resulting career. It performs no independent save. `RegularSeasonRoundService` calls the AI market once, then the incoming coordinator once.

Offer creation uses T01 stable IDs, canonical proposal digests, historical asset snapshots, and incoming-market markers. Offers reserve no assets. AI execution limits use existing receipt participation accounting: one AI-initiated execution per proposer at the originating checkpoint and two per AI per season. Offer creation does not consume either limit.

`SeasonRolloverService` expires unresolved offers, retains resolved offers for the current and previous seasons, and preserves all receipts and incoming checkpoint markers. Checkpoint markers remain because permanent receipt provenance can reference an originating market after its offer record is pruned.

## Budgets and deterministic ordering

Independent T02 limits are enforced:

| Limit | Configured ceiling | Positive-control observation |
|---|---:|---:|
| AI proposers assessed | 29 | 29 |
| Lightweight variants per proposer | 16 | 277 total across 29 proposers |
| Retained variants per proposer | 2 | At most 2 |
| Official candidate attempts | 58 | 42 |
| Global shortlist | 6 | 6 |
| Authoritative candidate evaluations | 6 | 6 |
| Authoritative proposer valuations | 6 | 6 |
| Offers per checkpoint | 3 | 3 |
| Offers per proposer/checkpoint | 1 | 1 |
| Pending offers | 5 | Not reached in positive control |
| Minimum offers | 0 | No quota |

The 277 screened variants were distributed across templates as follows: player-for-player 252; player-for-future-second 3; player-for-future-first 3; player-for-multiple-future-picks 3; player-and-future-pick-for-player 16. Unique generated candidate strategy counts were rebuilding 12 and middle 24. The generator returns an empty shortlist when configured with a zero shortlist budget.

Ordering is deterministic: stable proposer order derived from market context, then candidate source, objective, evidence, proposer-only screen, margin, proposer rank, template, and canonical candidate identity. Offers append in proposer-ID order. Repeated generation from the same immutable career produced identical candidate and shortlist identities.

## Positive control

The deterministic fixture used seed `20261028`, `FranchiseSituation.tanking`, human `team-1`, completed Round 10. The existing AI coordinator completed the market with `maxTransactionsPerMarket: 0` to isolate incoming generation and preserve the fixture's assets. The production incoming generator and coordinator created three offers after six authoritative proposer evaluations.

One persisted offer:

- ID: `incoming-08702ce79a6ccf96d93acbe2d72c5dbabe5e5965981c1281dbb3cf9fb811e803`
- Proposer: `team-12`
- Recipient: `team-1`
- Checkpoint: season 1, completed Round 10
- Human-to-AI asset: Rafael Jansen, SF, age 19, overall 61; contract `contract-prospect-y1-1-1`, salary 1800, guaranteed through Year 2.
- AI-to-human asset: Elias Whitlock, C, age 19, overall 50; contract `contract-prospect-y1-24-1`, salary 700, guaranteed through Year 4.

Each persisted proposal was independently re-evaluated and passed authoritative structural validation and proposer-side valuation. Generation left the live league, finances, regular-season state, trade history, and future-pick inventory unchanged. It created no transaction receipt. Historical snapshots preserve asset display data.

## Progression, expiration, and persistence

Focused tests exercised:

- Actual `RegularSeasonRoundService.simulateNextRound` from Round 9 to Round 10. It recorded 15 games, the completed AI market checkpoint, and the incoming checkpoint exactly once. No AI-offer receipt was created.
- Round 10 offers remained pending through completed Round 14 and expired at Round 15 with `ageBoundaryReached`.
- A Round 55 pending offer remained actionable in the completed-Round-55 career and expired during the authoritative Round 56 transition with `tradeWindowClosed`. If the deterministic Round 55 generator returned no offer, the boundary test supplied a T01 model fixture solely to exercise expiry; it did not count as generation evidence.
- A migration-skipped checkpoint did not generate retroactive offers.
- Save/reload and replay retained offer identities and created zero duplicate offers.
- A repeated already-processed checkpoint created zero additional offers.

The positive control proves real generation. The regular-round fixture proves production checkpoint integration; it does not represent a multi-season career or an economic sample.

## Performance observation

One Windows Dart VM positive-control run measured:

- Context construction plus incoming screening/generation: `93,135 µs`.
- Six authoritative proposer evaluations: `175,605 µs`.
- Total incoming checkpoint processing: `382,558 µs`.

These are diagnostic single-run timings, not a benchmark distribution. Peak memory and physical Android performance were not measured. Candidate-generation timing includes post-market context and assessment construction.

## Validation evidence

Using the native Dart executable:

- `dart test test/career/alpha_02d_t02_incoming_offer_generation_test.dart` — **4/4 passed**. Covers positive generation, repeated deterministic identities, no asset/financial mutation, persistence replay, Round 10–15 expiry, Round 55–56 expiry, migration-skipped checkpoint, and production Round 10 progression.
- Focused regression command across `alpha_02d_t01_offer_persistence_test.dart`, `autonomous_trade_market_coordinator_test.dart`, `autonomous_trade_service_test.dart`, and `t05c_c2_c2c_season_rollover_service_test.dart` — **25/25 passed**. This includes existing AI-to-AI market, limits, migration, transaction, and rollover coverage.
- Package analysis — **no issues** after final correction.
- Flutter analysis — **no issues** (`flutter analyze`, 72.9 s).
- Targeted Dart format check — **10 files, no changes required**.

No full core or Flutter test suite, multi-season experiment, or Android-device run was performed.

## Remaining limitations and handoff

- No full-season economic calibration was authorized or run.
- No dedicated naturally empty first-time incoming-market fixture was forced. Zero shortlist and zero-create replay are covered; the coordinator records processed checkpoints even when no offer survives generation.
- The pending-capacity ceiling of five is enforced, but the normal six-checkpoint/expiry cadence did not naturally fill it in this focused fixture.
- Current AI willingness is checked at offer creation. Live ownership, willingness, trade-window, and financial revalidation at human acceptance belong to T03.
- Flutter inbox, decline, execution, counteroffers, atomic command persistence, and user-facing receipt history remain unimplemented.
- Physical Android performance and peak memory remain unmeasured.

**Recommendation:** GO for T03. T03 must add live acceptance/decline checks and focused atomicity tests; it must not interpret an offer as durable execution authorization.
