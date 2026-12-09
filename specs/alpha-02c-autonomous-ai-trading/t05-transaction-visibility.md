# ALPHA-02C-T05: League Transaction History and Trade Visibility

## 1. Scope and Baseline

- **Task:** `ALPHA-02C-T05` (League Transaction History and Trade Visibility).
- **Baseline HEAD:** `c7f47764f84c8bd6b2083c31b7d56426bda8cc9a` (`feat(trades): activate autonomous league trade markets`) on `feat/m009-t05c-a-season-history`.
- **Preserved Constants:** Career schema `v32`, `TradeValuation` `v2`, balancing revision `2`, six regular-season market checkpoints (`10, 20, 30, 40, 50, 55`), provisional maximum `3` autonomous trades per market, `1` autonomous trade per franchise per market, `2` per franchise per season, and human franchise exclusion from autonomous trading.
- **No Schema Expansion:** Uses existing persisted `GmCareer.tradeHistory` (`TradeRecord`), `GmCareer.league.teams`, `GmCareer.finances`, `GmCareer.draftOrder`, `GmCareer.draftExecutionState`, `GmCareer.futureDraftPicks`, `GmCareer.careerDraftRights`, and `GmCareer.marketHistory`. No schema v33 introduced.

## 2. T04 Test-Hook Reachability Audit

Audited the T04 test-only surfaces before T05 presentation work:

- `AutonomousTradeMarketCoordinator` (`generateCandidatesForTesting`, `evaluateCandidateForTesting`, `executeAcceptedForTesting`): zero production callers; only `RegularSeasonRoundService` invokes `processEligibleCheckpoint(roundCareer)` in production.
- `AutonomousTradeService` (`copyWithAcceptedForTesting`, `executeAutonomousForTesting`): `executeAccepted` always re-evaluates live via `evaluate` and `executeAutonomousForTesting` routes through `PlayerTradeService._buildCandidate` with full structural and provenance validation.
- `GmCareerController.roundSimulationWorker`: `@visibleForTesting` injection point defaulting to `_defaultRoundSimulationWorker`.
- Full `packages/simulation_core` suite executed on the final candidate (**1,229 passed**, closing T04's post-test-hook full-core qualification).

## 3. Read-Only Transaction Read Model

Implemented in `lib/features/career/league_transaction_model.dart`:

- `LeagueTransactionOriginFilter` (`all`, `human`, `autonomous`, `legacyUnknown`)
- `LeagueTransactionFilter` (`seasonYear`, `teamId`, `origin`)
- `LeagueTransactionAssetView` (`kind`, `title`, `historicalDetail`, `contractSummary`)
- `LeagueTransactionEntry` (immutable two-sided transaction summary with provenance, season, phase, completed round, participating franchises, optional initiating franchise, incoming assets to first/second team, and explicit asset summary)
- `LeagueTransactionHistoryView.fromCareer(GmCareer)`

Design guarantees:

- Deterministic reverse-chronological ordering (`seasonYear` desc, `sequence` desc).
- Preserves `TradeRecordOrigin.human`, `TradeRecordOrigin.autonomous`, and `TradeRecordOrigin.legacyUnknown` without inferring missing origin on legacy receipts.
- Distinguishes historical transaction details from present-day roster/pick ownership: departed/retired players show an explicit unavailable/inactive roster state (`no longer on active league roster`), contract snapshots use persisted `startYear`/`endYear`/`termsDigest` metadata without fabricating historical OVR/salaries, and materialized vs. future picks show transaction-time ownership (`from` -> `to`) alongside draft year, round, original owner, and materialized overall pick slot where recorded.
- Strictly read-only: performs zero career mutation, zero `TradeValuationService` calls, and zero simulation RNG consumption.

## 4. UI Integration and Navigation

- **League Transactions Screen (`lib/features/career/league_transactions_screen.dart`):**
  - Displays authoritative trade-window status from `controller.tradeWindowStatus` (open vs. closed after Round 55) and `controller.marketProcessingStatus`.
  - Composable Season (`DropdownButton<int?>`), Franchise (`DropdownButton<TeamId?>`, including `"My Franchise"` option), and Origin (`ChoiceChip`) filters.
  - Reverse-chronological transaction cards with origin chip, participating franchises, season/round label, bidirectional asset summary, and navigation to `LeagueTransactionDetailScreen`.
  - Empty history and empty filtered-result states.
  - `_viewFor(GmCareer)` caches the latest `LeagueTransactionHistoryView` by `identical(career, _cachedCareer)` to avoid rebuilding on filter changes.
- **Trade Detail Screen (`LeagueTransactionDetailScreen`):**
  - Responsive two-column side-by-side layout at width `>= 720px` and stacked vertical layout below `720px`.
  - Clearly separates incoming vs. outgoing assets for both franchises, showing historical contract/draft-slot/ownership metadata without exposing internal valuation scores or thresholds.
- **Career Home (`lib/features/career/career_home_screen.dart`):**
  - Added reactive `ListenableBuilder` around `_buildRecentTransactionsCard` showing up to 3 most recent completed trades (`home-recent-transactions-card`, `home-recent-tx-<id>`) and a `View All` button (`home-open-league-transactions`).
  - Updates automatically after persisted round progression without displaying uncommitted worker-local state.
- **League & Market Tabs (`lib/features/career/career_league_tab.dart`, `lib/features/career/career_market_tab.dart`):**
  - Added `League Transactions` entry buttons (`league-open-transactions` and `market-open-transactions`).
