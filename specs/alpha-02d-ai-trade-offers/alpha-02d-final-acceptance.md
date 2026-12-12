# ALPHA-02D — Final Acceptance

**Status:** PASS. Mandatory regressions, analysis, and formatting passed; this record authorizes ALPHA-02D publication.

## Baseline and scope

- Workspace: `E:\ballgorithm-dev`; branch: `feat/m009-t05c-a-season-history`.
- Published HEAD/tree: `e076833140ba1794052102f2246ef523d1d95806` / `4910289a638c6a270c486ecd07b7bae3193e8bcb`.
- ALPHA-02D adds incoming AI offers, schema-v33 persistence, authoritative acceptance/decline, Trade Inbox, notifications, and counteroffers through the existing trade builder.
- TradeValuation remains v2, balancing revision 2. No valuation, financial-hardship, or AI-to-AI balancing policy changed.

## Architecture and integrity

- The dedicated incoming generator uses independent approved budgets, validates current AI proposer willingness, and never executes or reserves assets.
- Generation caps are 29 assessed proposers, 16 variants/proposer, two retained/proposer, 58 attempts, six shortlisted proposals, six authoritative AI evaluations, three offers/checkpoint, one/proposer/checkpoint, and five pending. Zero offers are valid; offers reserve no assets.
- AI-originated executions count one per proposing/participating AI per source checkpoint and two per season. The separate three-execution AI-to-AI market cap remains unchanged.
- Production round progression processes AI-to-AI markets first, then expiration and incoming offers, then returns one career state for persistence. Incoming checkpoints remain independent and idempotent, including zero-offer outcomes.
- Offers expire at R+5 or the existing deadline. R55 offers remain actionable until the R56 deadline transition. Resolved offers retain current/previous-season history; executed receipts remain permanent.
- Acceptance resolves the persisted offer by identity, reconstructs the exact proposal, and revalidates current ownership, roster, contract, financial, draft, Stepien, window, limit, and AI-willingness rules. Human valuation does not gate acceptance.
- Controller commands save asset transfers, receipt provenance, and offer resolution atomically. Decline creates no receipt or asset mutation. AI-originated execution limits use the source checkpoint; modified counteroffers retain human-origin transaction behavior.
- Counteroffers reuse the existing builder and fresh human quote path. Quotes bind to the career and source offer; ordinary execution cannot consume counteroffer-bound quotes. Unchanged packages cannot bypass AI-origin limits; modified packages need fresh AI willingness and explicit human confirmation. Success supersedes the source offer atomically.

## Persistence and compatibility

- Career schema is v33. v32 migration creates no offers or consent and marks completed incoming checkpoints skipped. Existing receipt origins and active hardship authorizations remain intact.
- Persisted offers contain no quote token or reusable execution authorization. Terminal lifecycle fields and receipt associations are validated.
- v32 readers cannot load v33 saves; no down-migration exists. Migration does not replace a save before validation. Older builds may also reject saves with active grandfathered emergency authorizations; v33 migration preserves those authorizations.

## Accepted gameplay evidence

- T02 genuine offer: seed `20261028`, tanking, human `team-1`, Round 10; AI proposer `team-12`; authoritative structural and proposer-side valuation passed without asset or financial mutation.
- T04 production UI flow advanced ten rounds and 150 games, persisted a generated offer, accepted through the Inbox, and verified receipt, asset directions, financial effects, history, reload equivalence, and duplicate prevention. A separate offer was declined without mutation.
- T05 production UI flow demonstrated a genuine AI rejection preserving the pending offer, then a modified AI-approved counteroffer accepted explicitly. Receipt `trade-1-2` moved the tested players and future picks, retained `human` provenance, superseded the source offer, survived reload, and rejected duplicate execution.
- Responsive widget coverage includes 360×740, 720×900, and 1280×800.

## Screenshots

Widget-rendered screenshots, not physical-device captures, are stored outside the repository:

- `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha-02d-final-review\populated-inbox.png`
- `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha-02d-final-review\incoming-offer-details.png`
- `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha-02d-final-review\counteroffer-builder.png`
- `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha-02d-final-review\ai-rejection.png`
- `C:\Users\Pia Romualdo\AppData\Local\Temp\alpha-02d-final-review\resolved-offer-history.png`

Widget-test screenshots use the test font, so text appears as blocks; they demonstrate layout, not typography or readable copy. Physical Android behavior and performance remain unverified.

## Repository hygiene

- Preserved outside the commit under `packages/simulation_core/`: `t06c-baseline-{63001,63002}.json`, `t06c-baseline-aot-{63001,63002}.json`, `t06c-candidate-{63001,63002}.json`, `t06c-candidate-aot-{63001,63002}.json`, `t06c-capture-{63001,63002}/`, `t06c-run-{63001,63002}/`, `t06c-smoke-temp/`, and `t06c_candidate_aot.exe`.
- Excluded and preserved `.agents/`, `skills-lock.json`, and `specs/008-30-team-league/t08g-p1-allocation-current.md`.
- Review screenshots remain in the external temporary review directory; no screenshots or logs are committed.
- No broad cleanup command was used.


## Final verification

- `dart analyze` in `packages/simulation_core`: PASS, no issues. Root `flutter analyze`: PASS, no issues (latest run 11.7 s). Targeted `dart format --set-exit-if-changed`: 62 intended Dart files, zero changed.

The final serial Flutter suite passed **425 tests, 0 failed**, exit code 0. Tool wall time was 5,480.31 s; runner elapsed was 91:09. The runner reported “All tests passed”; it did not print a skipped-test count.

Earlier full-suite attempts: **419 passed, 6 failed** before legacy-fixture and lazy-scroll corrections; then **423 passed, 2 failed** before T08H scroll/migration corrections; then **423 passed, 2 timed out**; concurrency four produced **424 passed, 1 timeout**. The serial run passed all tests.

Isolated commands, from repository root: `flutter test test/alpha_02c_t04_market_integration_test.dart --plain-name "full 82-game regular season through all 6 checkpoints, Play-In/Playoffs, rollover, and Year 2 R10"` and `flutter test test/t05c_d3b_windows_fault_test.dart --plain-name "Real Windows RandomAccessFile contention probe across active, .bak, .tmp, archive, and archive .tmp"`. Both used the native Flutter wrapper with `NO_PROXY=localhost,127.0.0.1`.
The default full Flutter command was `cmd.exe /c "set NO_PROXY=localhost,127.0.0.1 && C:\flutter\bin\flutter.bat test --reporter expanded"` from repository root. The full simulation-core command was `cmd.exe /c "C:\flutter\bin\cache\dart-sdk\bin\dart.exe test --reporter expanded"` from `packages/simulation_core`; exit code 0, 1,269 passed.

The bounded run command was `powershell.exe -NoProfile -Command '$env:NO_PROXY="localhost,127.0.0.1"; & "C:\flutter\bin\flutter.bat" test --concurrency=4 --reporter expanded'`; it ran 2,513.40 s and reported 424 passed, one failed.
The final Flutter command was `powershell.exe -NoProfile -Command '$env:NO_PROXY="localhost,127.0.0.1"; & "C:\flutter\bin\flutter.bat" test --concurrency=1 --reporter expanded'`; exit code 0.


Workspace command policy prohibited `git diff --check` and `git diff --cached --check`; neither command was run, and no bypass was attempted. The selective commit tool is the publication review path.

The interrupted overlapping suite attempts are not acceptance evidence. Two schema-v27 rollover projection tests were updated to exclude v33-only inbox fields; focused rerun passed **7/7**. Legacy v1–v31 fixtures now omit v33 offer fields; the v5 rookie-signing fixture also omits v32 autonomous markers. Focused rookie migration passed **25/25**; focused legacy migrations passed **12/12**. These changes affect fixtures and projection hashing only.

The final standalone core rerun used `cmd.exe /c "C:\flutter\bin\cache\dart-sdk\bin\dart.exe test --reporter expanded"` from `packages/simulation_core` and passed **1,269 tests**, exit code 0. Earlier failures were two legacy v21/v23 migration equality fixtures missing required six `skippedByMigration` incoming-checkpoint markers. Fixture comparisons now omit that marker field, like the autonomous marker; focused migration rerun passed **12/12**, with T01 tests separately asserting incoming markers. No production code changed.
No ALPHA-02D telemetry JSON exists; JSON validation is not applicable. T06C JSON remains excluded.
## Deferred qualifications

- Economic calibration remains limited to the accepted T06B/T06C samples; offer volume is not a quality claim.
- ALPHA-02C's 15-market AOT panel measured `4,332 → 4,538 ms` mean market time (`+4.8%`); its 12 paired frozen states measured `5,152 → 5,315 ms` (`+3.16%`) under concurrent diagnostic timing. T02's single Windows Dart VM run measured `93,135 µs` screening/context, `175,605 µs` across six AI evaluations, and `382,558 µs` total checkpoint processing. These are diagnostic observations, not controlled benchmarks. Physical Android and peak memory remain unmeasured.
- No exact transaction-limit exclusion counter is available. Current/previous-season offer retention intentionally does not retain source offer records permanently; transaction receipts do.

## Publication

The selective candidate is restricted to ALPHA-02D career/core source, tests, migration fixtures, and specification paths. It excludes the five T06C capture files flagged for review, all other T06C outputs, `.agents/`, `skills-lock.json`, the T08 current spec, and unrelated worktree paths. No broad cleanup was used. Commit identity and final synchronization are reported separately.
