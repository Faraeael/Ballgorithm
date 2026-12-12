# ALPHA-02D-T05 — Counteroffer Integration Acceptance

**Status:** Owner accepted. T05 implementation and focused validation complete.

## Architecture

- `TradeInboxScreen` opens pending offers in the existing `CareerTradeScreen`, passing the stable offer ID.
- The builder resolves the offer from the current career, checks current validity and AI willingness, locks the original AI partner, and preselects both sides’ exact assets in human-relative directions.
- The player edits the existing player, current-pick, draft-right and future-pick selection. Existing structural, roster, financial, contract, draft and Stepien validation remains authoritative.
- `TradeOfferService.evaluate` receives an ephemeral counteroffer offer ID. It validates the original pending offer, then obtains a fresh ordinary human-trade quote against the current career. The AI evaluates the modified package; human valuation does not gate execution.
- Opening, editing, returning to the Inbox, and an AI rejection do not resolve the original offer. Rejected quotes transfer no assets and create no receipt.
- A counteroffer quote cannot use ordinary `executeAccepted`; ordinary quotes cannot enter counteroffer execution. `executeAcceptedCounteroffer` binds the quote to the same source ID, revalidates the source, uses the existing trade candidate path, and marks the source `superseded` only after a modified package produces a human-origin receipt.
- Trade candidate overlap invalidation remains authoritative for other offers. Source supersession takes precedence for the originating offer. The controller saves the resulting transaction, receipt and offer state in one career write.
- Quotes and execution authority remain in memory only. No schema change, quote token, asset reservation or parallel negotiation engine was added.

## Unchanged-package protection

Human trade execution compares economic assets as an order-independent set of `(asset identity, from, to)` entries and accepts either team orientation. Player identity ignores incidental contract-list ordering; picks compare logical pick identity across materialized and future-pick forms; draft rights use year and player identity. The offer season must match the receipt season. An unchanged pending offer returns `incomingOfferRequiresAcceptance`, including when submitted through the counteroffer builder. A quote associated with an incoming offer ID is rejected by the ordinary execution entry point.

Existing T03 regressions cover unchanged and reversed proposals. The new T05 domain test verifies that an unchanged package remains blocked and that counteroffer-only quotes cannot execute through ordinary human trade execution.

## Genuine gameplay evidence

The Flutter integration test used seed `20261028`, `FranchiseSituation.tanking`, human `team-1`, and the production `GmCareerController.simulateNextRegularSeasonRound` path. Ten rounds completed with 150 recorded games. The controller persisted Round 10 after the production autonomous market and incoming-offer coordinator; no market was manually rerun.

The test opened the generated pending offer from Trade Inbox, opened Counteroffer, verified original player assets were selected on both `YOU SEND` and `YOU RECEIVE` sides, returned to the Inbox, and confirmed the offer remained pending with unchanged transaction history. It then used genuine package edits and production AI evaluation:

- A modified package received an authoritative AI rejection. The source offer stayed pending; transaction history did not change.
- A different modified package received an authoritative AI acceptance. The player explicitly confirmed execution in the existing builder.

Executed receipt: `trade-1-2`. Source offer: `incoming-fc3585e724869d29abdc1600efbfbf6d1f63d2e8c2445a2b458ea75549b09973`.

Receipt assets, with direction:

- `player:prospect-y1-1`: `team-1` → `team-18`
- `player:prospect-y1-58`: `team-18` → `team-1`
- `futurePick:2:r2:team-1`: `team-1` → `team-18`
- `futurePick:2:r2:team-18`: `team-18` → `team-1`

The receipt retained `human` provenance and `team-1` initiation. It carried no AI-offer receipt origin or incoming-offer metadata. The source offer became `superseded`, linked to `trade-1-2`, with reason `counterofferExecuted`. The committed player contracts named the receipt destinations. Save/decode equality passed. Reload preserved the superseded status; duplicate acceptance was rejected without another receipt.

The test also rendered the builder at `360×740`, `720×900`, and `1280×800`; no widget exception occurred. No screenshots or physical-device run were produced.

## Existing T04 warning disposition

The two unused-element warnings came from T04 replacing the Home rotation-attention card while leaving its helper methods. T05 restored the existing conditional rotation-attention card rather than deleting unrelated behavior. The Inbox import also now directly imports the theme extension it uses. Root Flutter analysis reports no issues.

## Validation

- Focused T05 core tests, including direct cash-reserve, roster, and Stepien counteroffer rejection: `dart test test/career/alpha_02d_t05_counteroffer_test.dart` — **5/5 passed**. The combined T05+T03 result is recorded in T06 acceptance.
- Core transaction regression including `m012_player_trade_test.dart`: earlier combined command passed **27/27** before supersession was moved behind the private counteroffer execution path.
- Flutter counteroffer and existing controller tests after that refactor: `flutter test test/alpha_02d_t05_counteroffer_test.dart test/alpha_02d_t03_offer_controller_test.dart` — **6/6 passed**.
- Flutter UI regressions: `flutter test test/alpha_02d_t05_counteroffer_test.dart test/m012_trade_ui_test.dart` — **10/10 passed**; `flutter test test/alpha_02d_t05_counteroffer_test.dart test/alpha_02d_t03_offer_controller_test.dart test/alpha_02d_t04_trade_inbox_test.dart` — **12/12 passed**. The latter ran before the additional viewport widget test; the 10-test run included both T05 widgets.
- `dart analyze` in `packages/simulation_core` — **no issues found**.
- `flutter analyze` at repository root — **no issues found**.
- Targeted `dart format --set-exit-if-changed` — **no files changed**.
- Full core and Flutter suites were not run; they remain for T06. `git diff --check` was not run because workspace policy prohibits Git-based diff checks. No commit or push was made.

## Limitations and next gate

No multiround negotiation, AI counter-counter offer, negotiation cooldown, independent offer persistence, schema v34, or hidden AI valuation display. The original offer must remain current and AI-willing throughout editing. Physical Android validation and full regression suites remain unverified. T06 can begin after owner acceptance of T05.
