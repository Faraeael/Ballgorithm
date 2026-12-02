# ALPHA-02A — Regular-Season Trading

**Status:** Proposed specification; production implementation is not authorized by this document.

**Baseline:** `8217de3b5c2136c6d8a01f4b07f92ac7f2de5a53`.

**Objective:** Extend the existing M012 trade workflow into the regular season without changing simulation, financial rules, contracts, save history, or the season-result ledger.

## 1. References actually inspected

| Reference | Inspected material | Relevance and boundary |
|---|---|---|
| [NBA 2026–27 key dates](https://www.nba.com/news/key-dates) | Official season calendar; 2026–27 deadline listed as February 11. The page does not give its time. Its 2025–26 historical entry lists February 5 at 3 p.m. ET. | NBA deadlines use a dated league calendar. Ballalgorithm has no calendar dates, so Round 55 is an original game rule, not an NBA-date conversion. |
| [NBPA 2023 CBA landing page](https://nbpa.com/cba) and [official CBA PDF](https://imgix.cosmicjs.com/25da5eb0-15eb-11ee-b5b3-fbd321202bdf-Final-2023-NBA-Collective-Bargaining-Agreement-6-28-23.pdf) | Article VII §6(j), salary-cap trade exceptions; Article VII §8(a)–(g), trade rules, consent, contract assignment, and restrictions. | NBA contract, cap, exception and eligibility rules are materially more detailed. This proposal does not claim NBA CBA compliance. |
| [Basketball GM manual](https://basketball-gm.com/manual/) | Gameplay phases, Play Menu, simplified NBA-like league rules, salary cap and contract overview. | General reference only; the manual does not provide a complete trade-rule specification. Source code supplied trade mechanics evidence. |
| [Basketball GM source, commit `c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2`](https://github.com/zengm-games/zengm/tree/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2) | [`src/common/transactionPhases.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/common/transactionPhases.ts), [`trade/isUntradable.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/isUntradable.ts), [`trade/processTrade.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/processTrade.ts), [`trade/updatePlayers.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/updatePlayers.ts), [`trade/summary.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/summary.ts), [`trade/makeItWork.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/makeItWork.ts), [`trade/betweenAiTeams.ts`](https://github.com/zengm-games/zengm/blob/c7fceef5437f273cf9ee2c4f95ff60397f0b3fd2/src/worker/core/trade/betweenAiTeams.ts). | Source inspected at the pinned commit. No code was copied. |
| Ballalgorithm M012 and M009 | `specs/012-trades-contract-management/spec.md`; `specs/009-regular-season/{t01-season-entry-spec,t02-schedule-generation-spec,t03-game-simulation-spec,t05a-play-in-spec,t05b-playoffs-spec,t05c-b-archive-contract,t05c-c-rollover-contract}.md`. | Governing game, transaction, result, archive and migration contracts. |

NBA comparison: the official calendar defines a date/time cutoff. CBA Article VII includes player-consent and newly-signed-contract restrictions, trade exceptions and cap matching. Basketball GM exposes phase-aware trading, recently-acquired-player restrictions, transaction history, roster changes and configured cap checks. Its manual explicitly describes simplified league rules. Ballalgorithm remains a fictional, deterministic simulation with its own approved CU cap and transaction gates.

## 2. NBA rules versus Ballalgorithm policy

| Topic | NBA/reference behavior | Proposed Ballalgorithm behavior |
|---|---|---|
| Deadline | NBA publishes a calendar date/time; CBA §8(c) also restricts particular expiring/option contracts after the deadline. | Close before Round 56. Round 55 is a fixed simulation-round cutoff, not a calendar date. |
| Contract eligibility | NBA applies consent, signing-date, option and other contract-specific restrictions. Basketball GM also blocks some recent acquisitions. | Keep M012 active-contract, exact contract-ID, ownership, provenance and same-season anti-retrade checks. Do not add CBA-style signing waits without a separate approved rule. |
| Salary | NBA uses cap/apron rules and trade exceptions; Basketball GM supports configurable simplified matching. | Preserve M012’s existing cap/cash/grandfathering logic. No salary matching, cash consideration, prorating or new exception. |
| AI | Basketball GM performs probabilistic AI trade attempts and uses its own value-change logic. | Keep human-proposed trades and the existing deterministic AI accept/reject valuation. No AI-initiated trades or random draws. |
| Results | Trade systems maintain transaction and team-stint context. | Keep game results immutable. Derive player totals and team stints from existing fixture-bound result lines. |

## 3. Current Ballalgorithm audit

### Trade execution and financial checks

- `PlayerTradeService._windowOpen` in `packages/simulation_core/lib/src/career/trade_service.dart` accepts only `openingOffseason` and requires no regular-season state. It also checks draft completion, market status, clearance and hardship status. `CareerTradeScreen._windowReason` duplicates this offseason-only explanation.
- The current `_windowOpen` does not directly test `emergencySettlement`; require no active emergency settlement explicitly rather than relying on phase ordering.
- `TradeOfferService` provides a read-only quote, team financial/roster previews, stale-quote rejection and live re-evaluation. `GmCareerController.executeTrade` serializes execution, rejects while simulation/save work is active, and persists before publishing.
- Player execution replaces the existing `PlayerContract` and `ContractFinancials` together, changing only `teamId`; salaries, years, guarantees, source and rookie link remain. `TradeRecord` records transfers and payroll impact. Same-season asset reuse is rejected.
- `_rosterAfter` currently validates with `CareerPhase.openingOffseason`. `GmCareer.validate` checks in-season roster structure and position coverage, but it does not itself enforce the 14-player minimum after each transaction. The trade must explicitly preserve full regular-season roster legality.
- Existing finance rules include the 41,000 CU cap, strict reduction when already over cap (with the narrow existing grandfathered draft-only exception), future-year cap checks, projected cash after debt and minimum-roster reserve. These remain unchanged. Staff, facilities, debt and prior liabilities do not move with a player.
- `TradeValuationService` uses the latest archived standings when available; otherwise it ranks current rosters by ratings. It does not use live current-season standings. M012 labels its heuristic uncalibrated. Preserve its approved weights and do not claim calibrated NBA strategy.

### Seasons, results and statistics

- `RegularSeasonState.completedRounds` derives from the contiguous completed fixture prefix. The 82-round schedule is immutable and has no dates.
- `RegularSeasonRoundService` builds one full 15-game round locally, validates it, then returns one career state. The controller saves each round before publishing. Batch simulation serializes commands, persists each complete round, supports cancellation between rounds and exposes progress.
- Native v29 game results are validated against their stored game-time league snapshot and input evidence, not the current roster. Each player line stores its historical `teamId`. Archives validate against the same historical evidence. Past results, standings inputs and schedules need no rewrite for trades.
- Current season standings derive from fixture results. `SeasonPlayerTotals` exists, but the career-profile helper `computeRegularSeasonPlayerTotals` aggregates every line for a `playerId` and labels the combined total with one supplied `teamId`. After a trade this can combine both teams’ stints while presenting one team identity. Current result data supports a correct projection; no new stat recording is needed.
- No career-wide player-stint ledger or persisted league-leader aggregate exists. `SeasonArchive` stores game states/results, not `GmCareer.tradeHistory`.

### Contracts, rotations, coaching and validation

- M012 preserves original acquisition/signing provenance through validated receipt chains. `CareerFinances` remains the authority for current ownership and salary schedules.
- Manual rotation settings are ID-based. `GmCareer.validate` rejects an in-season roster that no longer resolves a manual starter or positive-minute target. `CareerRotationService.proposeRepair` offers an explicit repair; it does not apply it. AUTO and coach-controlled lineups resolve from the current standard roster for each later game. Past game inputs preserve prior choices.
- Current-season hardship and emergency validators bind the active contract’s team to the original authorized offer team. Clearance cap-exception validation reconstructs the original roster from current rosters and acquisition receipts. These receipts do not support freely transferring their relief authority.

### Persistence gap

- `TradeRecord.toJson` writes `phase: openingOffseason`; `TradeRecord.fromJson` rejects any other phase. The receipt has no round field. Schema v29 therefore cannot safely represent or audit a regular-season trade’s completion round.
- The game-result schema can already preserve traded players’ historical games. The transaction receipt—not the game result or archive—requires a career-schema migration.

## 4. Recommended transaction window and deadline semantics

**Regular-season window:** open only when all conditions hold:

1. `career.phase == CareerPhase.regularSeason`.
2. A valid regular-season schedule exists.
3. `0 <= regularSeasonState.completedRounds <= 55`.
4. No command, save, round simulation or batch simulation is active or queued.

A trade executes only against the current immutable career between fully completed rounds. `completedRounds == 55` remains open after Round 55 is durably saved; the market closes before Round 56 starts. `completedRounds >= 56` is closed. A batch running toward Round 55 keeps trading locked until it finishes or cancels between rounds.

**Other phases:** retain M012’s existing eligible `openingOffseason` gates. Explicitly require no active emergency settlement; the current trade gate does not check that state directly. Close trading after the offseason clearance/hardship process begins. Keep trading closed through the rest of regular season, Play-In and playoffs. Reopen only after rollover returns the career to the existing eligible opening-offseason window.

**Is phase state sufficient?** No. `CareerPhase` identifies regular season but not deadline position or active work. Derive the window from `completedRounds`; use the controller’s existing serialized-command/recovery lock for in-flight work. Do not persist a duplicate `tradeWindowOpen` flag.

**Deadline action:** recommend a confirm-gated `Simulate to Trade Deadline` action that reuses `simulateRegularSeasonBatch`. Set its target to Round 55, persist each complete round, retain cancellation/progress behavior, and stop before Round 56. At Round 55, report that trading closes before the next simulation. Do not run a combined trade/simulation transaction. Round-50+ performance remains unmeasured and must not be implied by this design.

## 5. Midseason player, stats and schedule behavior

- Preserve one player identity. Move the player’s active roster membership, contract and salary schedule together. Do not clone, re-identify or re-sign the player.
- Preserve all completed game results, box-score lines, team IDs, opening franchise identities, snapshots, fingerprints, standings and remaining fixtures byte-for-byte. Do not regenerate seeds or change who appeared in a past game.
- A traded player contributes to the recipient only in games simulated after the saved trade. The game-time input snapshot for each new game records the current roster and lineup.
- Derive three distinct views from result lines: (1) player’s season total across all franchises, keyed by player ID; (2) one team stint keyed by `(playerId, teamId)`; and (3) team totals from the recorded game lines. League leaders rank the player’s combined season total once, not once per team. Do not label a cross-team total as the current team’s stint.
- Use recorded player lines and their `teamId`; never infer old participation, starters, DNP, minutes or statistics from the live roster. Do not persist a competing aggregate ledger. Team records remain derived from the immutable schedule/results.
- Keep career trade receipts in career-wide `tradeHistory` across rollover. Do not add them to `SeasonArchive` in this task. Standalone archive transaction history remains unavailable unless separately specified; archived game results and identities remain complete.

## 6. Roster, financial and emergency policies

### Roster legality

Both franchises must pass the existing regular-season entry/readiness rules after the complete proposed trade: 14–15 standard players, no more than 3 two-way players, no training-camp players, no more than 18 total, and valid position/lineup coverage. Validate the final two-team state, never an intermediate removal/addition. Preserve player category. No trade may create an active-roster shortage, even if current structural validation would accept fewer than 14 standard players.

Allow only assets already supported by M012: eligible contracted standard/two-way players and valid unsigned draft rights. A regular-season draft is already complete, so there are no unconsumed current-year picks; future picks remain deferred. Keep the existing requirement that both sides send an asset and no asset transfers twice in one season.

### Money and obligations

- Apply the current M012 financial checks unchanged to both franchises and all years in the transferred salary schedule. Recompute from `CareerFinances`; preserve existing contract category, schedule, guarantee years and contract lineage.
- The recipient assumes the full existing current-year and future salary schedule. Do not prorate by completed rounds or split an annual salary. The current-year payroll delta continues to use the existing annual schedule.
- Do not transfer staff, facilities, debt, separate guaranteed liabilities, cap exceptions or hardship/emergency relief. Existing guaranteed liabilities stay with their responsible franchise.
- Do not use ordinary, hardship, clearance or emergency relief as trade spending authority. Preserve grandfathered payroll rules exactly; do not introduce new matching, taxes, exemptions or cash movement.

### Receipt-bound acquisitions

Reject a current-season trade involving an emergency- or hardship-settlement acquisition. Current v29 validators require its active contract to remain with the original authorized franchise. Also reject a clearance acquisition backed by a current team cap exception until its receipt can validate a transferred player without reassigning that authority. Return a specific typed reason; do not fall through to a generic invalid-career failure. This conservative rule preserves the current bounded relief model. Any broader eligibility requires a separate owner-approved receipt/authority design.

## 7. Rotation, coaching and AI behavior

- Before quoting a trade that would remove a human MANUAL starter or positive-minute target, show the exact conflict and direct the GM to Lineup & Rotation. Require explicit repair or rotation-mode change, then a fresh quote. Do not silently repair, redistribute seconds or erase retained manual settings.
- AUTO and coach-controlled lineups recompute from the resulting standard roster for subsequent games. Coaches and staff commitments stay with their franchise. Stored prior game inputs remain authoritative.
- Keep M012’s deterministic AI accept/reject evaluator and its existing strategy/value calculations unchanged. It does not use live current-season standings and is not calibrated. No AI-initiated trades, counters, randomness or hidden evaluation inputs.
- A later Trade Finder may reuse `TradeValuationService` to rank read-only candidates. It must not auto-execute, imply valuation calibration or bypass fresh legality/confirmation.

## 8. Persistence and schema compatibility

**Recommendation: schema v29 is insufficient; propose career schema v30, subject to explicit owner approval before implementation.**

Add transaction context to each `TradeRecord`:

- `phase`: `openingOffseason` or `regularSeason`.
- `completedRounds`: null for offseason; `0..55` for a regular-season transaction, recording the last fully committed round.

Validate phase/round combinations, current-year deadline bounds, monotonic receipt sequence and season ordering. Keep the existing asset lineage, terms digest, financial impact and same-season anti-retrade checks. Do not store another window-status flag.

Migrate v29 receipts as `openingOffseason` with `completedRounds: null`; v29 could not contain a valid regular-season receipt. Preserve all v29 emergency settlement data, contracts, game results, archives and existing trade assets. Do not infer a round for old receipts. Do not change simulation, event, fingerprint, schedule, result, archive or financial-rule versions. Any changed canonical career-save hashes require the normal migration evidence; do not rebaseline unrelated fixtures.

If the owner declines schema v30, keep regular-season trading blocked. Do not silently extend strict v29 JSON or omit the round from durable history.

**Independent decision check:** TypeSafe JEV favored the v30 phase/round receipt over changing the strict v29 contract (choice B, confidence 0.86; probability 0.93). This is design support, not owner authorization.

## 9. Trade Center presentation

Reuse the ALPHA-01 presentation and existing `CareerTradeScreen`/`TradeOfferService`; do not create a second trade workflow.

- Show an explicit open/closed status and reason. In-season status displays “Open through Round 55” plus rounds remaining; at completed Round 55, display “Deadline now — trades close before Round 56.” Never use color alone.
- Disable all mutation controls during simulation, batch work, save or recovery lock. Quotes remain read-only and stale quotes require fresh review.
- Preserve the existing three-step partner/package/response flow and save-before-publish behavior.
- Preview both teams’ standard/two-way counts, positional coverage, outgoing/incoming players, current and future salaries, cash-after-debt, grandfathering/relief constraints and manual-rotation consequences. Clearly explain any rejected package.
- Show transaction history with season year and “Offseason” or “After Round N.” Keep history readable after rollover. No fake calendar countdown.
- Reminders at Round 50 and after Round 55 are appropriate; the exact final warning must occur before Round 56 simulation.

## 10. Acceptance scenarios

1. Existing eligible opening-offseason trades still obey every M012 gate; trades remain blocked during market rounds, clearance, hardship, and emergency settlement. Test emergency settlement explicitly because `_windowOpen` currently has no direct check.
2. Regular-season trades are allowed after Round 1 and through the fully saved Round 55 state; Round 56 and later reject. Play-In and playoffs reject.
3. Trades reject while a single round, batch, save, reload recovery or season transition is active. Quotes cannot commit after any career change.
4. `Simulate to Trade Deadline` stops at Round 55, persists each full round, remains cancellable between rounds and never starts Round 56.
5. Both teams remain fully regular-season legal after one-for-one, multi-player, player/rights, and boundary roster trades. Below-minimum, over-limit, uncovered-position and training-camp outcomes reject atomically.
6. Current-season hardship/emergency assets and clearance assets protected by cap-exception receipts reject with a clear reason. No relief moves or becomes reusable.
7. Manual starter/target departure blocks until explicit rotation repair or mode change. AUTO and coaching use the resulting roster only for later games.
8. A trade between rounds preserves all earlier result bytes, fingerprints, box scores, team records, standings, schedule fixtures and archive digests. The player appears for the receiving team only in subsequent results.
9. Player season totals reconcile across both stints; team stints remain separate; current-team totals do not include the prior team’s games. League leaders count the player once. Results remain the sole source.
10. Current/future salary schedules transfer unchanged; liabilities, staff, debt and relief stay with their original franchise. Existing cap, cash, grandfathering and reserve limits remain enforced.
11. Unsigned draft-rights lineage and historical signing/selection ownership remain valid after reload. No current/future draft-pick trading or new AI signing pass appears.
12. Schema v29 no-trade and trade-bearing saves migrate without lost receipts, emergency evidence, contracts, results or archives. Old offseason receipts receive no invented round. Schema v30 rejects impossible phase/round values and any regular-season receipt after Round 55.
13. Narrow Android layouts, large text, status reasons, manual-rotation warnings and Round 55/56 boundary labels remain readable and accessible.

## 11. Scope boundaries and known limitations

No simulation or statistical-recording changes; no financial-rule, trade-valuation, contract, tax, save-format or archive-content changes beyond an approved career-schema migration. No future draft-pick trading, contract extensions, waivers, regular-season free agency, luxury tax, cap overhaul, conferences/divisions, AI-initiated deals or automatic counteroffers. Trade Finder remains a later task.

Round 55 is not an NBA calendar date. Current player-season profile aggregation conflates team stints and needs a derived-view correction. Emergency/hardship/relief-backed assets remain conservatively non-tradeable during their receipt-bound season. Round-50+ simulation performance and Android acceptance are unmeasured.

## 12. Consolidated owner decisions

| Decision | Recommendation | Required gate |
|---|---|---|
| Regular-season window | Open after 0–55 completed rounds; close before Round 56; only between saved rounds. | Approve this exact inclusive boundary. |
| Batch action | Add a confirm-gated, cancellable “Simulate to Trade Deadline” reusing current batch behavior; stop at Round 55. | Approve the UI action; performance remains a separate measured concern. |
| Eligible assets | Existing contracted players and validated unsigned rights; no future picks; preserve same-season anti-retrade. | Approve scope. |
| Relief-backed players | Block hardship/emergency assets and clearance assets tied to active cap exceptions for the receipt-bound season. | Approve conservative restriction or separately authorize receipt redesign. |
| Historical statistics | Preserve game results; derive player total and team stints from player ID plus recorded team ID; correct current profile aggregation. | Approve derived presentation behavior; no new persisted stats. |
| Schema | Career schema v30 for transaction phase and completed-round context. | Explicit migration/implementation authorization required. v29 remains unchanged until then. |
| AI/valuation | Keep deterministic M012 acceptance rules; no AI initiation or Trade Finder now. | No additional decision unless valuation policy changes. |
