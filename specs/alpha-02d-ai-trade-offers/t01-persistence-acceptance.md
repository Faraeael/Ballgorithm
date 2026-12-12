# ALPHA-02D-T01 — Persistence Acceptance

**Status:** T01 implementation complete; candidate generation and offer execution remain deferred.

## Persisted model

Schema v33 adds two `GmCareer` arrays:

- `incomingTradeOffers`: immutable offers with `id`, `careerId`, canonical `proposalDigest`, ordered `firstTeam`/`secondTeam`, `proposingTeamId`, `recipientTeamId`, `seasonYear`, `createdCompletedRound`, `originatingMarket`, `expiresAfterCompletedRound`, exact directional `TradeAssetTransfer` entries, immutable `historicalAssets` snapshots (`assetKey`, `displayName`, `details`), `status`, resolution season/round/reason, and optional transaction receipt ID.
- `incomingTradeOfferCheckpoints`: `context` plus `processed` or `skippedByMigration` disposition. A processed checkpoint records zero-offer outcomes as well as generated offers.

Offer identity is deterministic SHA-256 over career, originating checkpoint, proposer, and canonical proposal digest. The digest covers career, season, team direction, and canonical serialized assets. Expiration is fixed at creation round + 5. Model validation delegates asset structural rules to `TradeRecord`; save validation checks franchise references but deliberately does not require pending assets to remain currently owned.

No quote, credential, authorization capability, or reusable approval token is persisted.

## Lifecycle and retention

Statuses are `pending`, `accepted`, `declined`, `expired`, `invalidated`, and `superseded`. Pending offers have no resolution fields. Accepted and superseded offers require a transaction receipt ID. Declined, expired, and invalidated offers forbid receipt association and require a compatible resolution reason. A terminal offer cannot be resolved again. `GmCareer.copyWith` permits only pending-to-terminal resolution, append-only checkpoint history, and pruning of resolved offers older than the previous season.

Resolved history retention uses resolution season where present, otherwise creation season. `IncomingTradeOffer.retainCurrentAndPreviousSeason` retains pending offers and resolved offers from current and previous seasons. Rollover invocation remains deferred; executed receipts remain in permanent `tradeHistory` and do not require their source offer to remain retained.

R+5 is the expiration boundary. R55 offers remain actionable after the R55 save; the authoritative R56 deadline transition expires remaining offers. Failed round persistence must not independently commit an expiration; round and offer transitions will be integrated atomically in T02/T03.

## Migration and compatibility

`GmCareerCodec` writes schema v33. Schema v32 and older saves initialize empty offer history and never fabricate offers or human consent. For each approved incoming-offer checkpoint already reached in the active season, migration writes `skippedByMigration`; future checkpoints remain unmarked. Existing transaction receipts, autonomous market markers, and active emergency settlement authorization remain unchanged.

A v32 reader rejects v33 saves as newer than its supported schema. No down-migration exists. The active emergency authorization migration case is covered in `m012_emergency_acceptance_test.dart`.

## Transaction provenance and limit accounting

`TradeRecordOrigin.aiOfferedHumanAccepted` is distinct from `human`, `autonomous`, and `legacyUnknown`. Its persisted fields are `initiatingTeamId` (AI proposer), `authorizingHumanTeamId`, `incomingOfferId`, and `incomingOfferMarketContext`. Autonomous `marketContext` retains its existing meaning. Career validation links accepted offers to exact receipt direction and assets; history remains permanent if offer records are later pruned.

`TradeRecord.aiPrimaryParticipant`, `aiSecondaryParticipant`, `aiParticipationCountsFor`, and `aiParticipationCountsForMarket` encode accounting semantics. Season-limit readers now count accepted inbound AI-originated receipts for the proposer only; AI-to-AI receipts count both franchises. The approved per-source-checkpoint one-transaction limit and two-per-season limit apply only to executed AI-originated transactions. The existing three-per-market AI-to-AI cap remains separate. Execution acceptance integration is not part of T01.

## Approved T02 generation budgets

T00 specifications now record independent caps: 29 proposer assessments; 16 lightweight variants per proposer, retaining at most two; 58 official attempts; six global shortlisted proposals; six authoritative AI-side evaluations; three new offers per checkpoint; one per proposer per checkpoint; five pending; zero minimum; no asset reservation.

T00 documents also record current/previous-season retention, the receipt origin name, approved limit accounting, and counteroffer semantics: opening/editing/abandoning or rejection leaves the original pending; successful execution supersedes it; an unchanged original cannot bypass AI limits.

## Validation evidence

- `dart test test/career/alpha_02d_t01_offer_persistence_test.dart`: **8/8 passed**. Covers v32 migration/skips, deterministic round-trip, exact asset directions and pick lineage, stale pending ownership, all lifecycle states, invalid expiry/checkpoint, duplicate identities/checkpoints, per-proposer and pending caps, unknown franchises, zero-offer checkpoints, accepted receipt provenance/accounting, and retention.
- Focused migration/receipt regression batch initially reported **64 passed / 3 failed**. Failures were outdated v32 migration expectations or fixtures retaining v33 fields. Updated affected tests; the three corrected migration cases then passed **3/3**.
- The regression batch included existing emergency settlement acceptance/migration tests; they passed, including v32 preservation of `humanApproved` authorization.
- `flutter test test/alpha_02d_t01_receipt_history_test.dart`: **1/1 passed**; verified dedicated history label and origin filter.
- Native Dart `3.12.2 windows_x64`: package `dart analyze` **PASS, no issues found**. Root `flutter analyze`: **PASS, no issues found**.
- `dart format --set-exit-if-changed` on all modified Dart files: **PASS, zero files changed**.
- Full core and Flutter test suites, multi-season simulation, candidate generation, offer execution, and inbox UI behavior were not run or implemented.
