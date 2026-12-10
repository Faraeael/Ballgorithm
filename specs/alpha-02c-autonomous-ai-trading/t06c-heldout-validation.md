# ALPHA-02C-T06C — Final Held-Out Validation

**Verdict:** PASS for the authorized technical validation scope. Recommend GO for final ALPHA-02C evidence publication. This is not a realism or Android-readiness approval.

## Baseline and seed search

- Worktree: `E:\ballgorithm-dev`; branch `feat/m009-t05c-a-season-history`; published HEAD `b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c`.
- Retained candidate generator diff identity: `dd75ee5eef259c1473c5605be79458b1c276ba4a`.
- The seed search covered ALPHA-02C specifications and telemetry, simulation-core tools and tests, and available relevant repository history. No prior `63001` or `63002` use appeared. Classification: **no known prior use in searched records**.
- Isolated baseline worktree: `E:\ballgorithm-t06c-baseline`, detached at `b1b1d00bf5e9f3be8be6ea0db0dc0e0c12e3d48c`.

## Dart execution and contradictory reports

The shell `dart` wrapper failed because its Unix-shell shim attempted to source a missing `internal/shared.sh`. PowerShell resolved the Windows wrapper, and the bundled executable worked. No SDK or system PATH changes were made.

- Flutter SDK: `C:\flutter`; `C:\flutter\bin\flutter.bat` reported Flutter `3.44.2` and Dart `3.12.2`.
- Native Dart executable: `C:\flutter\bin\cache\dart-sdk\bin\dart.exe`.
- `Get-Command dart -All` and `where.exe dart` returned `C:\flutter\bin\dart` and `C:\flutter\bin\dart.bat`; corresponding Flutter commands returned `C:\flutter\bin\flutter` and `C:\flutter\bin\flutter.bat`.
- Direct native executable: `--version` passed; a minimal Dart program printed `native-dart-ok`; `dart pub get --offline` passed in both package worktrees.
- The T06A smoke and T06C runs executed from `packages/simulation_core` with the native executable.

**Authoritative progression correction:** `RegularSeasonRoundService.simulateNextRound` is the production entry point. It simulates all scheduled games, validates and records results, then calls `AutonomousTradeMarketCoordinator.processEligibleCheckpoint` once. The T06A runner uses this entry point for every live career round, including checkpoint rounds; it uses production postseason, offseason and rollover services too. Its `_simulateRoundGamesOnly` call creates a diagnostic pre-market copy at checkpoints. T06A evaluates a separate coordinator result on that copy, then invokes `simulateNextRound` on the untouched pre-round state and verifies canonical career parity. The live career advances only with the production result. T06A therefore did **not** bypass authoritative career progression, although it performs redundant diagnostic simulation and market work on isolated state copies. Historical T06A results remain unchanged.

## Harness and execution

`packages/simulation_core/tool/t06c_authoritative_validation.dart` reuses `t06a_economic_baseline.dart` with explicit seed, situation, season-count, output, and pre-market-capture options. Candidate and baseline evaluators decode the same immutable serialized states, call the production market coordinator, and verify that evaluation leaves input career bytes unchanged. The baseline evaluator resides in the isolated baseline worktree.

The previous seed-61001 smoke remains infrastructure evidence only: one season, 82 rounds, 1,230 games, six markets, two trades, no failure. It does not count toward held-out totals.

Fresh careers used human team `team-1`, existing deterministic human offseason management, and zero discretionary human trades:

| Seed | Situation | Seasons | Rounds | Regular-season games | Markets | Autonomous trades | Human trades | Failure |
|---:|---|---:|---:|---:|---:|---:|---:|---|
| 63001 | contender | 2 | 164 | 2,460 | 12 | 3 | 0 | none |
| 63002 | tanking | 2 | 164 | 2,460 | 12 | 5 | 0 | none |
| **Total** | | **4** | **328** | **4,920** | **24** | **8** | **0** | **none** |

Every season completed 82 rounds, 1,230 game results and six checkpoint markers. Both seasons included play-in and full playoff progression; season one archive/rollover and the next offseason completed before season two. Both career telemetry records have empty `failedCareers`.

## Frozen-state comparisons

Twelve first-season states (R10, R20, R30, R40, R50, R55 for each seed) were serialized after regular-season round completion. The baseline and candidate evaluators decoded each exact same state. The merger rejects any pair whose canonical career fingerprint, season, or round differs. It also asserts twelve total pairs. Neither diagnostic result was applied to the longitudinal live career.

| Metric, 12 frozen markets | Baseline | T06B candidate |
|---|---:|---:|
| Generated proposals | 1,845 | 1,845 |
| Shortlisted proposals | 144 | 144 |
| Structural rejections | 3 | 3 |
| Initial authoritative bilateral approvals | 2 | 4 |
| Reevaluations | 0 | 0 |
| Executed transactions | 2 | 3 |
| Execution rejections | 0 | 0 |
| Mean coordinator duration, Dart VM/JIT | 6,975 ms | 7,096 ms |

Candidate added one approved and executed transaction at seed `63002`, S1 R30. Both baseline transactions remained executed. Exact canonical proposal digests and receipt assets matched for both common executed transactions; the new candidate transaction has its own matched candidate digest. Eleven of twelve markets preserved the exact receipt set; the remaining market is the documented additional transaction, not a lost baseline trade. Empty-market receipt sets account for the other identical comparisons.

The comparison reports **actual coordinator approvals**, not shortlist screening estimates. The production coordinator performs structural validation and bilateral `AutonomousTradeService.evaluate`; screening signals only order prospective candidates. Executed receipt digests are mapped back to a unique shortlist proposal by exact transferred-asset signature, and `TradeOfferService.canonicalProposalDigest` is recorded. All executed receipts in these pairs resolved to exactly one proposal digest.

## Strategy, opportunity and economics

Across each two-season career, 12 markets offered 348 eligible AI-team opportunities (29 eligible teams per market). Each career scanned 9,744 potential partner slots, selected 1,044 partners, generated 1,945/1,941 variants, and shortlisted 144 proposals. No market exhausted its generation budget. Maximum observed attempts were 170 of 174; shortlist maximum was 12. Total autonomous trades were three for the contender recipe and five for tanking. These results do not imply a trade quota or target.

Package templates and sources, per-market strategy mixes, franchise opportunity counts, shortlist participation, individual approvals, bilateral approvals, execution receipts, and season economics are in `t06c-heldout-telemetry.json`. Each team had 24 eligible-market observations across both careers. Highest executed-side counts were two apiece for teams 13, 16, 20 and 29; high partner selection counts did not translate directly into approvals or execution. The human team had zero eligible initiations, partner selections, shortlist sides, approvals or autonomous transactions.

The contender career executed one trade in S1 and two in S2; the tanking career executed two in S1 and three in S2. Candidate trade receipts include player-for-player transactions and future second-round pick packages. Full transaction assets, receipt provenance and canonical proposal digests are retained in telemetry.

## Integrity and persistence

Both careers completed all authoritative transitions with no exception. The domain validates career state during regular-season progression, market execution, offseason services, postseason progression and rollover. The market coordinator applies the human-franchise guard, one-franchise-per-market rule, two-franchise-trades-per-season limit, market cap, authoritative bilateral re-evaluation after state changes, and final `career.validate()`. Candidate generation filters current-season autonomous trade eligibility and the minimum standard roster; it retains stable rotated ordering and fixed search/shortlist budgets.

The T06C market snapshot evaluators verified canonical serialization remained byte-identical before and after their diagnostic runs. Existing focused T04 coordinator tests passed, covering save/reload idempotency, deterministic replay, empty and zero-accepted markets, transaction limits, conservation, and updated-state reevaluation. Career transitions and trade services completed without roster, finance, ownership, Stepien, draft-right or receipt validation failures. No hardship authorization was exercised in these four seasons.

Market-result API does not expose a separate transaction-limit-exclusion counter; no exclusion count is inferred. `TradeRecord` stores receipts, not a canonical proposal digest; T06C computed the unique digest from the exact matching shortlisted proposal and verified transferred assets. The diagnostic services do not write a physical career save file; codec round-trip and market persistence behavior are covered by the focused T04 tests.

## Performance and validation

Native Windows 11 Pro x64, Dart VM/JIT `3.12.2`. Full career runtime was `453,136 ms` (seed 63001) and `460,841 ms` (seed 63002); peak RSS was `398,331,904` and `394,461,184` bytes. Mean production coordinator time across the 12 longitudinal markets per career was `6,598 ms` and `7,027 ms`. Paired baseline/candidate mean was `6,975/7,096 ms` under concurrent diagnostic execution; this is a small, non-controlled JIT timing difference, not a performance gate. Fresh native Windows AOT paired evaluator timing averaged `5,152/5,315 ms` baseline/candidate (+3.16%) across 12 frozen states; per-career deltas were -0.75% and +7.15%. The extra seed-63002 R30 candidate transaction coincided with its largest timing increase; timings ran concurrently and remain diagnostic, not a controlled benchmark. T06B's accepted native AOT panel measured `4,332/4,538 ms` baseline/candidate (+4.8%); that result is reused, not repeated. Physical Android performance is unmeasured.

Validation counts:

- Native Dart probe: pass.
- Core dependency resolution, offline: pass in both worktrees.
- T06C runner/evaluators/merger Dart analysis: no issues.
- Targeted Dart formatting: no changes after formatting.
- `autonomous_trade_market_coordinator_test.dart`: all 6 groups passed, including save/reload, determinism and conservation.
- Reused T06B: 1,235/1,235 core tests; six focused Flutter tests; 2/2 balancing tests; Dart and Flutter analysis clean. Production candidate semantics were unchanged.
- Native AOT and VM/JIT evaluators produced identical per-market decisions, counts, receipt assets, and digests across all four six-market runs.
- JEV: not invoked, per instruction.

## Deferred valuation observations

No valuation code or thresholds changed. Preserve T06B Case 3 and Case 7 as future valuation-revision candidates only:

- **Case 3, team-16/team-27, S2 R10:** Teodor Eastwick, age 26, OVR 67, one remaining year, Year-2 salary 3,465 CU has `_control = 0` because the future-control loop has no years (`3..2`). Nadir Valdez, age 22, OVR 67, two years, salary `[1,630, 1,711]`, also has `_control = 0`: eligibility limit `min(4,000, 100*(67-50)) = 1,700 CU`, exceeded by 11 CU. `_finance = abs(3,465-(1,630+1,711)) ~/ 400 = 124 ~/ 400 = 0`. This is a discrete eligibility boundary.
- **Case 7, team-11 contender/team-6 rebuilding, S1 R10:** team-11 has cap room 160 CU and cash 19,000 CU; it sends Nikolai Dunmore (age 22, OVR 73, salaries 4,100/4,305 CU) plus Y2 R2 for Jalen Eastwick (age 34, OVR 74, salary 3,010 CU). The 5,395 CU cash relief yields `finance = 5,395 ~/ 400 = +13`; control is zero because 4,305 CU exceeds the 2,300 CU eligibility limit. Contender score `(13*2 + 5*0 + 10*13 + 7*(-6)) ~/ 10 = 11`, above threshold 8. Team-6 absorbs 5,395 CU (`finance = -13`); `guaranteeBurden` compares `guaranteeIncrease ~/ 400 = 13` to `nonFinancial = (8*(-4)+15*0+10*0+15*6) ~/ 10 = 5`, without directly using cap room 23,340 CU or cash 13,000 CU.

These cases are not overall valuation-accuracy evidence. Full T06B evidence and formula context remain unchanged in `t06b-strategic-candidate-balancing.md`.
