# ALPHA-02D-T04 — Trade Inbox Acceptance

**Status: PASS.** T04 UI and genuine gameplay flow pass focused validation. T03 limit, financial, Stepien, roster, contract and reversed-direction coverage gaps are closed with focused tests. T05 may proceed.

## Baseline and scope

- Branch: `feat/m009-t05c-a-season-history`.
- Published HEAD/tree: `e076833140ba1794052102f2246ef523d1d95806` / `4910289a638c6a270c486ecd07b7bae3193e8bcb`.
- No commit or push. T01–T03 work, ALPHA-02C evidence and unrelated paths remain in the worktree.
- Added inbox presentation and notification behavior. No counteroffer, schema, valuation, or candidate-generation changes.

## T03 coverage-gap disposition

- Fixed the ordinary human-trade bypass for an unchanged incoming package when proposal direction is reversed. `PlayerTradeService` compares exact canonical teams and asset directions against pending incoming offers.
- Added mixed autonomous/incoming receipt accounting, live cash-reserve rejection, and stale persisted contract-identity rejection through incoming acceptance. The stale contract test resolves as `assetUnavailable` without a receipt.
- Added a deterministic same-origin-checkpoint exhaustion test using production AI market receipts and incoming acceptance.
- Added the seasonal execution-limit rejection test using two persisted, valid autonomous-origin receipt records from separate checkpoints. The receipts are test history fixtures, not claims of end-to-end autonomous execution.
- Added an offer-specific Stepien rejection test and a roster-overflow rejection test through shared structural validation and incoming acceptance. The roster fixture signs a minimum-salary free agent to bring the human roster to 15, then verifies that acquiring a second AI standard player with only one standard outgoing player is rejected.
- The five-pending coordinator fixture remains waived as unreachable under approved cadence. The defensive capacity guard remains.
- Unchanged original packages cannot use the ordinary human quote path, including reversed direction. Modified human packages remain a distinct human-initiated path. T05 must associate genuine counteroffers with their source offer and supersede only after successful execution; do not impose a general ban on independent human trades.

## Inbox architecture and behavior

- Added `TradeInboxScreen` with pending-first deterministic ordering, Pending/Resolved filters, empty states, offer status, proposer, creation and expiry checkpoint, and separated `YOU RECEIVE` / `YOU SEND` sections.
- Offer details show immutable historical player/pick snapshots beside current player, contract, roster category, owner and pick ownership where available. Missing live contract state is shown as unavailable, not fabricated.
- Payroll, cap room and standard/two-way roster projections are read-only views of current career state. They do not create a quote or execution authorization. Human-side valuation is not shown as an acceptance gate.
- Career Home exposes pending count and new-offer notice. Market tab links to the same inbox. The existing five-tab navigation remains unchanged.
- Controller tracks new offer IDs only after the incoming checkpoint save succeeds. Reload clears this transient notice; rebuilds do not repeat it.
- Accept and Decline use explicit confirmation and `CareerController` commands. Busy and recovery-required states disable both actions. Success appears only after the controller confirms the persisted terminal status. Resolved offers are read-only; accepted receipts remain in the existing transaction history.

## Genuine Round 10 gameplay evidence

Recipe: seed `20261028`, `FranchiseSituation.tanking`, human franchise `team-1`.

The widget integration test advances the controller through Rounds 1–10 using `RegularSeasonRoundService.simulateNextRound`; career state contains 10 completed rounds and 150 league games. Production checkpoint processing creates pending offers and persists them. The Home notice and Inbox show those offers.

The test opens a generated offer, inspects both directions and current-year projection, confirms acceptance through the UI, then verifies accepted status, one `aiOfferedHumanAccepted` receipt, offer/receipt association, transaction-history visibility, and exact save/reload codec equivalence. Re-acceptance after reload is rejected without another receipt.

The accepted receipt's exact asset directions are compared with the offer. The test verifies current contract ownership, future-pick ownership where offered, and the human franchise's cash-payroll delta against transferred contract salaries.

A separate controller loaded from the saved Round 10 career declines an offer through the UI. The offer resolves as Declined; league, finances, and receipt IDs remain unchanged. Reload preserves Declined status.

## Validation

- T04 widget/gameplay/responsive tests: **7/7 passed**. Includes empty inbox, genuine Round 10 accept/decline and persistence, busy action disabling, save-failure recovery presentation, and layout assertions at 360×740, 720×900 and 1280×800.
- Existing focused offer-controller, human trade-controller, Trade Center and transaction-history tests: **12/12 passed**.
- T03 core offer-resolution tests: **17/17 passed** in the latest focused run.
- T01/T02 incoming-offer and autonomous market regression group: **24/24 passed**.
- Accepted T06B regression evidence reused without rerun: full core 1,235/1,235; focused Flutter 6/6; balancing 2/2.
- Targeted format checks passed: seven T04 Dart files and final T03 test file, no unformatted changes.
- `dart analyze` in `packages/simulation_core`: no issues.
- `flutter analyze`: two unused-element warnings in `career_home_screen.dart` for pre-existing `_rotationNeedsAttention` and `_buildRotationAttention`; not removed because unrelated.
- Physical Android behavior/performance: not measured.
- `git diff --check`: not run; workspace tool policy prohibits Git-based diff validation.

## Screenshot and responsive evidence

A Flutter widget-rendered mobile screenshot is available at `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha02d-t04-mobile.png` (360×740). The image came from the generated-offer inbox widget, not a physical device. The screenshot renderer produced the PNG, but its test process did not return cleanly after `RenderRepaintBoundary.toImage`; screenshot capture was removed from the passing test suite. Tablet and desktop screenshot files are unavailable. All three viewport layout widget assertions pass.

## Changed paths in T04

- `lib/features/career/career_controller.dart`
- `lib/features/career/career_home_screen.dart`
- `lib/features/career/career_market_tab.dart`
- `lib/features/career/trade_inbox_screen.dart`
- `packages/simulation_core/lib/src/career/trade_service.dart`
- `packages/simulation_core/test/career/alpha_02d_t03_offer_resolution_test.dart`
- `test/alpha_02d_t04_trade_inbox_test.dart`
- `specs/alpha-02d-ai-trade-offers/tasks.md`
- `specs/alpha-02d-ai-trade-offers/t04-trade-inbox-acceptance.md`

## Remaining qualifications

The seasonal-limit test uses valid persisted autonomous-origin receipt fixtures; it proves authoritative accounting and rejection, not two end-to-end autonomous executions. The five-pending coordinator fixture remains waived because normal cadence makes it unreachable; the defensive capacity guard remains. The mobile screenshot is widget-rendered, tablet and desktop screenshots are unavailable, and physical Android behavior/performance remains unverified.