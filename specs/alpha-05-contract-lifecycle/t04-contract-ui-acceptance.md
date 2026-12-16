# ALPHA-05-T04 — Player-Facing Contract Management, Controller Persistence and Market Accessibility

**Status:** ACCEPTED (T04 scope complete; T05 final acceptance and publication remain)  
**Branch:** `feat/alpha-05-contract-lifecycle` (base `5a215b5f250ed765ca4901080b113254c9bf1028`, tree `09f82af1e928e5b3124145ae6b2238210e172ee3`)  
**Workspace:** `E:\ballgorithm-career-continuity`  
**Schema:** Career schema `v35`

---

## 1. T03 Follow-Up & Integrity Disposition

- **Root Flutter Analysis:** Executed `flutter analyze --no-pub` with `NO_PROXY=127.0.0.1,localhost`. Resolved the single non-exhaustive switch in `lib/features/career/career_trade_screen.dart` (`PlayerTradeRejection.releasedPlayerRestricted`), yielding **0 issues**.
- **AI Checkpoint Recovery:** Verified via `GmCareerController` + `_FaultyCareerStorage` that a write failure on Round 30 prevents partial extensions, releases, liabilities, or `aiContractCheckpoints` from publishing, activates `draftRecoveryRequired`, and retries cleanly after `loadCareer()` without duplicate markers.
- **T03 Rollover Fixture Normalization:** Confirmed `t05c_c2_b_financial_rollover_test.dart` normalization only strips ledger/checkpoint keys introduced after schema v23 in the v23-vs-v35 parity check and scopes the single-team `newlyExtractedLiabilities` count to `team1`.

---

## 2. Human Controller Commands & Persistence (`GmCareerController`)

- `prepareContractExtension(...)`: pure, non-mutating, non-oracle `ContractExtensionFinancialPreview` omitting `playerAccepts` and willingness reason codes so UI callers cannot probe acceptance without submitting a valid offer.
- `submitContractExtension(...)`: serialized via `_exclusiveCommandBlocker` + `_runCareerCommand`, human franchise only, atomically persists both `accepted` contracts and `rejectedByPlayer` attempts via `_saveCareerState`, while `invalidOrStale` leaves state unchanged and failed/uncertain writes trigger `draftRecoveryRequired`.
- `preparePlayerRelease(...)` & `submitPlayerRelease(...)`: pure preview + atomic durable release persistence.
- `signReleasedFreeAgent(...)`: narrow regular-season signing path restricted to `current.releaseLedger.hasReleasedPlayerInSeason(freeAgentId, current.currentYear)` (ordinary regular-season free agents remain blocked).

---

## 3. Player-Facing UI & Accessibility

- **Contract Tab & Dialogs (`lib/features/career/career_player_profile_screen.dart`):**
  - Live `ListenableBuilder` on `GmCareerController` for human-rostered players.
  - Displays current contract terms, annual salary schedule, `SIGNED FUTURE EXTENSION` card, remaining negotiation attempts (`X / 3`), `Extend Contract` button + `_ContractExtensionDialog` (1–4y standard / 1–2y two-way, multi-year cap/cash projections, explicit baseline-revenue note), and `Release Player` button + `_PlayerReleaseDialog` (retained current/future obligations, before/after cap & cash deltas, manual-rotation AUTO reset warning, explicit Cancel / Confirm).
- **Roster & Finance (`lib/features/career/career_team_tab.dart`):**
  - Concise `Expiring` / `Ext. Y<startYear>` indicators on roster & contract rows without duplicating players.
  - `MULTI-YEAR PAYROLL COMMITMENTS` uses `capPayrollFor` / `cashPayrollFor` (including extensions and liabilities without double-counting).
  - `DEAD SALARY & RETAINED LIABILITIES` card distinguishes `Release Dead Salary (S<originYear>)` from `Retirement Liability` and remains visible after the player signs elsewhere.
- **Market & Trade Feedback (`career_market_tab.dart`, `free_agents_screen.dart`, `free_agent_offer_screen.dart`, `career_trade_screen.dart`):**
  - Regular-season Market banner truthfully describes ordinary free agency as closed while allowing current-season released-player signing (except by the releasing franchise).
  - `GmFreeAgentsScreen` enables `Make Offer` for externally released regular-season players, disables `Re-Sign Restricted` for human-released players, and keeps ordinary free agents `Offers Locked`.

---

## 4. Verification & Screenshot Limitation

- `flutter analyze --no-pub`: **0 issues**.
- `flutter test --no-pub test/alpha_05_t04_contract_ui_test.dart`: controller persistence/recovery, UI extension/release/dead-salary/Market E2E, and responsive layouts (`320x640`, `360x740 @ 1.35x`, `393x852`, `720x900`, `1280x800`) verified with zero overflow exceptions.
- **Screenshots:** Not captured in this headless Windows test run; UI and responsive layout verification is backed by widget tests across all 5 viewport configurations.
