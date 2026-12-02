# ALPHA-02B-T03 Acceptance Report — Future-Pick Trading, Simplified Stepien Rule, and Cross-Season Lineage

**Milestone / Task:** ALPHA-02B-T03 / ALPHA-02B-T03-F
**Published Baseline Before T03:** `79a19ca45d426dcdd10c4b3f800c615394423014` (`feat/m009-t05c-a-season-history`)
**Specification Reference:** [spec.md](spec.md)
**Verdict:** **ACCEPTED AND APPROVED FOR PUBLICATION**

---

## 1. Change Inventory

This publication reconciles the conditional T03 candidate (**11 paths**: `5` production files, `4` modified existing test files, `2` new T03 test files) plus the T03-F audit hardening (`trade_record.dart` `regularSeason` materialized-pick receipt guard, additional audit scenarios in `alpha_02b_t03_future_pick_trade_test.dart`, and this acceptance report), totaling **13 committed paths**:

- **Modified production files (6):**
  - `packages/simulation_core/lib/simulation_core.dart` — exports `FutureDraftPickTradeAsset` cleanly without exposing `PlayerTradeService` in the public barrel.
  - `packages/simulation_core/lib/src/career/trade_service.dart` — adds `FutureDraftPickTradeAsset`, canonical `futurePicksFromFirst` / `futurePicksFromSecond` on `PlayerTradeProposal`, `PlayerTradeRejection.stepienRule`, logical-pick deduplication and anti-retrade (`logicalPickId`), `resolveFuturePicks`, `_validateStepienRule`, `nextFutureDraftPicks.transferBatch`, and `TradeAssetTransfer.futurePick` receipt creation.
  - `packages/simulation_core/lib/src/career/trade_record.dart` — closes impossible `TradeAssetKind.pick` receipts stamped with `CareerPhase.regularSeason` in `TradeRecord.validate()` (`trade_record.dart`).
  - `packages/simulation_core/lib/src/career/gm_career.dart` — enables valid `TradeAssetKind.futurePick` receipts under schema v31 (`_validateTradeHistory`), enforces active pre-completion `Y+3` bound on current-year `futurePick` receipts, bridges logical pick provenance across `futurePick -> pick`, and runs unconditional bidirectional provenance reconciliation against `futureDraftPicks`, `draftOrder`, `draftExecutionState.selections`, and `marketHistory`.
  - `packages/simulation_core/lib/src/career/trade_valuation.dart` — gates `TradeValuationService.evaluate` with `UnsupportedError` whenever future picks are present pending `TradeValuation v2` (`T04`).
  - `lib/features/career/career_trade_screen.dart` — exhaustiveness mapping only for `PlayerTradeRejection.stepienRule` in `_legalReason`; zero new Trade Center UI controls.
- **Modified existing regression test files (4):**
  - `packages/simulation_core/test/career/alpha_02b_t01_future_pick_foundation_test.dart`
  - `packages/simulation_core/test/career/alpha_02b_t02_lifecycle_rollover_test.dart`
  - `packages/simulation_core/test/draft/draft_integrity_test.dart`
  - `test/alpha_02b_t02_persistence_recovery_test.dart`
- **New T03 test files (2):**
  - `packages/simulation_core/test/career/alpha_02b_t03_future_pick_trade_test.dart`
  - `test/alpha_02b_t03_persistence_recovery_test.dart`
- **Acceptance report (1):**
  - `specs/alpha-02b-future-draft-assets/t03-acceptance-report.md`

Preserved unrelated untracked paths: `.agents/`, `skills-lock.json`, and `specs/008-30-team-league/t08g-p1-allocation-current.md`.

---

## 2. Same-Season Retrading Policy (`alreadyTraded`)

- Prior to T03 (`M012` -> `ALPHA-02A`), `PlayerTradeService.buildCandidate` and `GmCareer._validateTradeHistory` restricted same-season retrading by `canonicalKey` across all tradeable asset kinds (`player`, `pick`, `rights`) scoped strictly to `career.currentYear` / `record.seasonYear` across all phases within that season.
- `ALPHA-02B` explicitly extends `alreadyTraded` to future draft assets (`spec.md` §6–§7). T03 enforces uniqueness in both `canonicalKey` and `logicalPickId` per `seasonYear`.
- Behavioral matrix verified in `alpha_02b_t03_future_pick_trade_test.dart`:
  1. Team A trades a future pick to Team B -> allowed (receipt `seasonYear: Y`).
  2. Recipient attempts to re-trade the same pick to Team C in the same `seasonYear` (same or later phase in `Y`) -> rejected (`PlayerTradeRejection.alreadyTraded`).
  3. Recipient trades the pick in `Y + 1` -> allowed (prior `seasonYear == Y` receipts do not block `Y + 1`).
  4. Recipient attempts to flip the pick back to Team A in the same `seasonYear` -> rejected (`alreadyTraded` when `expectedTradeCount` updated; `staleProposal` on stale quote/proposal).
  5. Future pick acquired in `Y` materializes at rollover into `Y + 1` `draftOrder` -> tradeable in `Y + 1` pre-draft as `DraftPickTradeAsset` (`TradeAssetKind.pick`).

---

## 3. Historical Save Compatibility & Logical Ownership Lineage

- Schema remains **v31** (`GmCareer.currentSchemaVersion == 31`, `GmCareerCodec.currentSchemaVersion == 31`). Pre-v31 guards rejecting `futureDraftPicks` and `futurePick` receipts remain unchanged.
- `GmCareer._validateTradeHistory` executes unconditionally (including empty `tradeHistory`), preventing unreceipted non-original owners from bypassing validation while keeping all legitimate pre-T03 saves (`v1..v30` migrations, v31 empty-history saves, v31 materialized-pick saves, consumed selections, historical `DraftRights`, and multi-season `marketHistory` archives) loadable without fabricated receipts or blanket exceptions.
- Unified logical identity (`logicalPick:$draftYear:r$round:${originalOwner.value}`) bridges `TradeAssetKind.futurePick` -> `TradeAssetKind.pick` across seasons:
  - First receipt for any pick must originate with `originalOwner == from`.
  - Subsequent receipts must satisfy `prior.to == from`, immutable `(originalOwner, draftYear, round)`, monotonic `futurePick -> pick` transition, and invariant `overallPick` once materialized.
  - Final provenance reconciles bidirectionally with `futureDraftPicks` (`> currentYear`), `draftOrder` and `draftExecutionState.selections` (`== currentYear`), and `marketHistory` (`< currentYear`).

---

## 4. Receipt Chronology & Lifecycle Validation

- Distinguishes receipt `seasonYear`, target `draftYear`, current `GmCareer.currentYear`, and completion state:
  - Active `currentYear` `futurePick` receipts enforce `draftYear <= currentYear + 3` when `!draftExecutionState.isCompleted`, and allow `currentYear + 4` once `isCompleted == true`.
  - Historical `seasonYear < currentYear` `futurePick` receipts remain valid across rollover into pre-draft `Y + 1` (`!draftExecutionState.isCompleted`, `draftYear == Y + 4 == (Y + 1) + 3`), verified with Year 1 post-draft `draftYear: 5` -> save/reload -> Year 2 rollover.
  - `TradeAssetKind.pick` receipts require `draftYear == seasonYear` and `phase != CareerPhase.regularSeason`.
- *Documented limitation:* Past `CareerPhase.openingOffseason` receipts do not persist a pre-draft vs. post-FA sub-phase bit, so retrospective validation cannot prove whether a past `openingOffseason` trade occurred pre-draft or post-FA; `TradeRecord.phase == regularSeason` strictly establishes draft completion.

---

## 5. Simplified Stepien Rule, Atomic Execution & Multi-Season Continuity

- `_validateStepienRule` evaluates post-trade `nextDraftOrder` and `nextFutureDraftPicks` atomically across both participating franchises after structural, duplicate, same-season, and ownership checks succeed.
- Active 4-draft horizon: `[Y, Y+1, Y+2, Y+3]` before draft completion; `[Y+1, Y+2, Y+3, Y+4]` once completed. Acquired R1 picks count, multiple R1s in a year count, R2 picks are excluded, and adjacent empty R1 pairs return `PlayerTradeRejection.stepienRule` naming the offending `teamId` and both years. Explicitly documented as Ballgorithm's simplified NBA-inspired forward-looking rule.
- Verified 4-season multi-hop transaction continuity (`team-5 -> team-1` Y1 `futurePick`, reload, Draft 1, Year 2 regular-season `team-1 -> team-2` `futurePick`, Year 3 rollover materialization at `team-5` slot owned by `team-2`, Year 3 pre-draft materialized `pick` `team-2 -> team-1`, Draft 3 selection and `DraftRights` for `team-1`, Year 4 rollover preserving `marketHistory[3]` and archives) plus global conservation (`60` picks/year).

---

## 6. Production Valuation Gate, Persistence Recovery & Test Audit

- **Production Gate:** `PlayerTradeService.buildCandidate` executes future-pick domain transactions; `TradeValuationService.evaluate`, `TradeOfferService.evaluate` / `executeAccepted`, and `GmCareerController.evaluateTrade` / `executeTrade` remain explicitly gated (`UnsupportedError` on legal future-pick packages, `TradeOfferStatus.illegal` on Stepien/structural errors, `TradeQuoteRejected` on mismatched/forged/stale quotes). Zero zero-value pick loopholes, zero UI future-pick controls, and zero autonomous AI future-pick trades exist.
- **Persistence Recovery:** Verified in `test/alpha_02b_t03_persistence_recovery_test.dart`: controller Stepien illegal + `UnsupportedError` valuation gate with 0 writes, mixed player+future-pick `FileGmCareerStorage` write-failure preservation/retry/replay block, and full controller `executeTrade` save-failure / `draftRecoveryRequired` / reload / retry / replay guard across cross-season `futurePick -> pick` lineage.
- **Regression Integrity Audit:** Synthetic unreceipted ownership mutations in `alpha_02b_t01_future_pick_foundation_test.dart`, `alpha_02b_t02_lifecycle_rollover_test.dart`, `draft_integrity_test.dart`, and `alpha_02b_t02_persistence_recovery_test.dart` were replaced with two-sided `PlayerTradeService.buildCandidate` receipts preserving all assertions and strengthening multi-hop provenance without skipping tests or bypassing validation.

---

## 7. Verification Summary

- `packages/simulation_core`:
  - `dart analyze` -> **No issues found**
  - `dart format --output=none --set-exit-if-changed lib test` -> **Formatted 268 files (0 changed)**
  - `dart test test/career/alpha_02b_t03_future_pick_trade_test.dart --reporter expanded` -> **8 passed, 0 failed**
  - `dart test` (full package suite) -> **1,160 passed, 0 failed**
- Root Flutter:
  - `flutter analyze` -> **No issues found**
  - `dart format --output=none --set-exit-if-changed lib/features/career/career_trade_screen.dart test/alpha_02b_t02_persistence_recovery_test.dart test/alpha_02b_t03_persistence_recovery_test.dart` -> **Formatted 3 files (0 changed)**
  - `flutter test -j 1 test/alpha_02b_t02_persistence_recovery_test.dart test/alpha_02b_t03_persistence_recovery_test.dart --reporter expanded` -> **4 passed, 0 failed**
  - `flutter test -j 1 --exclude-tags endurance` -> **389 passed, 0 failed** (`4` `endurance`-tagged tests intentionally excluded: `1` in `test/t05c_d3a_multiseason_endurance_test.dart`, `3` in `test/t08h_p2_active_human_diagnostics_test.dart`).
- `git diff --check` -> **PASS** (`exit code 0`)

---

## 8. Explicit T04 Handoff Requirements (`TradeValuation v2` & Quote Safety)

1. Implement deterministic integer `TradeValuation v2` (`valuationVersion = 2`) in `TradeValuationService`: rank (live Round 10+ standings -> `seasonHistory` rank -> starter OVR), mean reversion, time discount `[100, 88, 76, 65, 55]%`, `[100, 60, 30, 0]%` incoming R2 diminishing returns, `+15%*(k-1)` outgoing multi-R1 reluctance, strategy weights, zero PRNG draws, and zero hidden prospect ratings.
2. Bind `TradeOfferQuote` to `valuationVersion` plus live-career state preconditions (including Round 10+ standings boundary invalidation, future-pick horizon/ownership shifts, and `executeAccepted` re-evaluation) before lifting the T03 `UnsupportedError` gate in `TradeValuationService.evaluate`.
3. Keep `ALPHA-02B-T05` UI work (`Draft Assets` subview & Trade Center future-pick controls) separate unless explicitly authorized.
