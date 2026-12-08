# ALPHA-02C-T04 — Autonomous Trade Market Integration Architecture

## 1. Authoritative Coordination Boundary

All regular-season round advancement paths (`GmCareerController.simulateNextRegularSeasonRound`, `GmCareerController.simulateRegularSeasonBatch`, and direct `RegularSeasonRoundService.simulateNextRound` callers) route through a single deterministic boundary:

`RegularSeasonRoundService._simulateNextRound` → `AutonomousTradeMarketCoordinator.processEligibleCheckpoint(roundCareer)` ([autonomous_trade_market_coordinator.dart](file:///e:/ballgorithm-dev/packages/simulation_core/lib/src/career/autonomous_trade_market_coordinator.dart)).

Loading a career, offseason phases, Play-In, playoffs, and non-checkpoint rounds (`!= 10, 20, 30, 40, 50, 55`) never trigger autonomous markets.

---

## 2. Scheduled Checkpoint Lifecycle & Provisional Activation Policies

- **Eligible Checkpoints:** Regular-season rounds `10, 20, 30, 40, 50, 55` after all 15 round fixtures are finalized, `CareerTradeWindowPolicy.evaluate(career).isOpen` is `true` (Round 55 executes before the deadline closes prior to Round 56), and no prior `completed` or `skippedByMigration` checkpoint exists for `(seasonYear, completedRound)`.
- **Budgets & Limits:**
  - Search budgets preserved: `29` AI initiators, `<= 3` partners/initiator, `<= 2` variants/partner, `<= 174` official attempts, `<= 12` shortlist (`8` needs, `4` opportunity).
  - Franchise limits preserved: `1` autonomous trade/franchise/market, `2` autonomous trades/franchise/season, human franchise excluded.
  - **Provisional Activation Amendment:** `provisionalMaxTransactionsPerMarket = 3` (retaining `architecturalMaxTransactionsPerMarket = 6`), `maxShortlistEvaluations = 12`, and `maxReevaluationsPerMarket = 12` (at most one `TradeEvaluationContext` rebuild per accepted trade; zero candidate regeneration or counteroffers).
- **Zero-Trade Completion:** Markets with `0` candidates or `0` bilateral acceptances record `AutonomousTradeMarketDisposition.completed` cleanly without forcing trades.

---

## 3. Atomic Persistence, Isolate Worker Ownership, & UI Feedback

- **Background Isolate:** `GmCareerController` executes `_simulateRegularSeasonRound` via `compute(...)` on a worker isolate. `TradeEvaluationContext` and all ephemeral `AutonomousTradeDecision` authorizations are created and discarded inside the worker isolate; only the validated immutable `GmCareer` crosses the isolate boundary.
- **Single Atomic Save:** Completed round results, executed autonomous `TradeRecord`s (`origin: TradeRecordOrigin.autonomous`), asset/contract transfers, and the `AutonomousTradeMarketCheckpoint(completed)` marker are persisted together in one `_saveCareerState(next, slot)` write.
- **Recovery & Stale Protection:** Failure before or during `storage.write` sets `draftRecoveryRequired = true`, leaves `_career` at the pre-round state, and blocks mutations until `loadCareer()` reloads durable state. Retrying is idempotent.
- **Minimal UI Feedback:** `GmCareerController.marketProcessingStatus` surfaces `'Processing league trade market...'` during eligible checkpoint processing in [career_home_screen.dart](file:///e:/ballgorithm-dev/lib/features/career/career_home_screen.dart), while `_tradeCommandInProgress` disables conflicting mutations.

---

## 4. Remaining T05 & T06 Scope

- **T05 (deferred):** Transaction history UI, provenance display, and league trade feed presentation.
- **T06 (deferred):** Economic/valuation balancing, long-horizon cohort distribution analysis, and review of provisional `maxTransactionsPerMarket = 3` / `maxReevaluationsPerMarket = 12` limits.
