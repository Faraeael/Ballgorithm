# ALPHA-02D Published-Source Correction

## Disposition

PASS — reconstructed test-source correction validated against committed source. Candidate source commit: `861e926c6550ed049658b6551dadbf9fddf5d213`; tree: `307575349e9847095ab64ed0003b711009224267`.

## Defect and correction

Published tests removed schema v33 migration fields outside the legacy fixture construction scope. The correction removes `incomingTradeOffers` and `incomingTradeOfferCheckpoints` from the intended legacy fixture maps, preserving current-schema behavior and production migration code.

Exactly 17 authorized test files changed:

| Path | Published SHA-256 | Corrected SHA-256 | Correction disposition |
|---|---|---|---|
| `packages/simulation_core/test/career/draft_execution_migration_test.dart` | `296f4fc99650d9f2c95272633d1650e863489f6b4b15965ea1868ace0e5f92e2` | `a7163b78af7ae36c408ce3b78a5d87231bad1733e37976ce1256b3968a1b9dcd` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/financial_foundation_test.dart` | `6d53cc52964d6d23c11b048177bb72ae58ab343b497188fba7d6058ec7abf62b` | `85f6f75e49876533a4ebcf951525862bb5655b057440482dfaa2bbf4e7a12d70` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/free_agent_acquisition_test.dart` | `d324910dc8f907a6df25a920e5beb7c501a667607d81d427660ec673f04ec937` | `9bdbe252594085d7635fabcc5e48830a66fc0e1312a5bfc53113ae254c25fd70` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/free_agent_market_round_test.dart` | `828f46b30d338630ef63f7bcbe8b506451acae4bc0c9f8634c5819bbab5e5b2a` | `9ee289b302eaf8ff7a2273250fbf80e769e7d6b0be6faeed63282a61c652a29d` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/free_agent_offer_test.dart` | `f4ea738b2a7835498f9598df1e60f5dd685dd7d17f389c545f4b513cdeb38b87` | `fbc212ab9fdaac41d88285397c311d3443821db05cbdb25df3ba134c5e0a4563` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/free_agent_pool_test.dart` | `2ffe06a98a482cee85f261293326e5771253127a53895c31f34f7fb70cb936ba` | `f6081783854fb0f26ac6d3134ead3a2cab455281697b390b9d6a59bbe82a2348` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/hardship_settlement_test.dart` | `4aada572e0b492f6625ef64db7ee6d43aa360a140ae69041a90db829e8b846f5` | `3b8d5607a547eae961894629dd5c168024b67490f9e5f2758f44e6d755e81ca7` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/offseason_readiness_test.dart` | `bb606b3d6bf19513b216a739d5b3f4462b4b8cb41e2eae3dfefb813530415608` | `c15bf57ea9b8a714fd8dc7606f564e47854ad2f80af1ff1e296fbb6bdc5f3430` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/p2c1a_chunked_fingerprint_test.dart` | `7248cee197356d6a41e642401533702db58af3ec40309e333a11fb29a16534ec` | `ba896624e3387b570f4882ac199c27b7022ef266b76850f1b83eb9e7cc60f8aa` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/regular_season_entry_test.dart` | `2a496ec7d72b4bf7ebb9a1842bea0b115d2b278784993b699a064fbee3f0d195` | `35ff0f0b445cd134bfcb076f32e2296180047c95acb12f03103c45554c8915b7` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/rookie_signing_test.dart` | `e0e95b4d41be569e52d13299133996b99f08321cbcc75af57d075017556d6ec2` | `30a24498ab9bd60ca7677ab8e8bd416c77726486b785b4531efa7268ed8aab42` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/roster_persistence_integrity_test.dart` | `141da5423109195c0aced70f9be407a0b65930f63b435b1b8161d18b2511ea6d` | `aa4d52968d842290a81af69fcdf25bbd2e7b20de2429a54fa9f3aa8a45015e70` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/career/t05c_a_season_history_test.dart` | `4a97a419b4f5fe95ccc17b69b4e9048d44686ebd25e36667aef1727337746472` | `fbc665616745ba23a35da367c7b8ce433073908e18309c6dc388538c41ae06cf` | Reconstructed from published `08ed840`; all five published test sections and assertions retained. Removed misplaced top-level statements; placed v33 field removals inside v20, v21, and v17 legacy fixtures. Kept `badV20` rejection assertion; formatter corrected its cast/cascade layout only. |
| `packages/simulation_core/test/draft/draft_execution_test.dart` | `4e73f385d398eba129ae6a5080121771b60b682db025a42ca0c27c2304db5fa4` | `62c532cdf671e6270575268c35e04b1162ba52c87d8b73e1fb92d97b7bde5a12` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/generation/rookie_draft_test.dart` | `88c8a1c0ce536002819fa60595f34df7fc5b5b47ed7bdd7f2a0de34b2e1fd938` | `fc0cd71672413b0146a7ef60706d319158905e2352c1907dcb68e1745745c952` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `packages/simulation_core/test/models/dynamic_roster_test.dart` | `47a17bf6577d3e87ef24bb19529a794be015af62891f7837f6b8f6afcc6628ad` | `d45dedc818a6af48556316f4973edd379d7ff4342ba443408bd4de2fd07330f9` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |
| `test/rookie_draft_flow_test.dart` | `062c1b400736b8cb35df50cf8a0aa0131b02e420ddc21aec8a9c7cd463bdddfb` | `93aeb72b1fd45195bcc5cf4b8face4cb6ba23d2de3b56bf427842746df73c029` | Legacy fixture field removals moved into fixture construction; published tests and assertions retained. |

All 17 published assertions remain; no tests were deleted or skipped, and no assertion was weakened. SHA-256 values are raw file content hashes. Corrected files in the isolated worktree match committed file contents. The pre-existing shared-index entries were left untouched by the selective commit workflow; they are not part of the committed tree.

## Season-history reconstruction

Compared pre-ALPHA-02D commit `e076833140ba1794052102f2246ef523d1d95806`, published baseline `08ed8401c16502fe363076dfc5e88089c564874c`, and the active working copy. Reconstructed from the current published version. All five published season-history sections remain. No working-copy-only sections were imported. The schema v33 removals now belong to the fixture maps they adapt. No expected domain behavior changed.

## Production and workspace preservation

No production source changed in the candidate. `git diff HEAD -- packages/simulation_core/lib` was empty before and after validation. The active `trade_api.dart` edit remains untouched. The candidate changes only the 17 authorized test paths; generated Flutter plugin files from dependency resolution remain uncommitted and excluded.

The active workspace is `E:\ballgorithm-dev`, branch `feat/m009-t05c-a-season-history`, still at baseline `08ed8401c16502fe363076dfc5e88089c564874c` / tree `a16d20aa7b1d240e3642a184f319c1f23afa98a6`. The recorded SHA-256 manifest for its 18 modified tracked files verified `OK` for every path after validation. All untracked diagnostics remain preserved.

## Validation evidence

All commands ran with native Dart/Flutter from `C:\flutter` in `E:\ballalgorithm-pub01-repair`, branch `repair/alpha-02d-pub-01`, candidate commit `861e926c6550ed049658b6551dadbf9fddf5d213` and tree `307575349e9847095ab64ed0003b711009224267`.

- Targeted core tests: all 16 affected core test files passed, `183` tests.
- Targeted Flutter test: `C:/flutter/bin/flutter.bat test test/rookie_draft_flow_test.dart`; `3` passed.
- Core suite: `C:/flutter/bin/cache/dart-sdk/bin/dart.exe test` from `packages/simulation_core`; `1269` passed, exit `0`.
- Flutter suite: `C:/flutter/bin/flutter.bat test --concurrency=1`; `425` passed, exit `0`, elapsed `5685.67s`. An earlier identical run hit the command's 3600-second deadline at test `+379`, without test failures. The complete rerun finished successfully.
- Core analysis: `C:/flutter/bin/cache/dart-sdk/bin/dart.exe analyze packages/simulation_core`; no issues.
- Root analysis: `C:/flutter/bin/flutter.bat analyze`; no issues.
- Formatting: `C:/flutter/bin/cache/dart-sdk/bin/dart.exe format --set-exit-if-changed` on all 17 files; `17 files`, `0 changed`.
- After validation, the 17 test paths and core production source still matched candidate `HEAD`. Flutter dependency resolution modified generated plugin files only; they are not committed.

## Publication status

Validated executable/test candidate is commit `861e926c6550ed049658b6551dadbf9fddf5d213`, tree `307575349e9847095ab64ed0003b711009224267`. Normal non-force pushes published the candidate and report-only commits `72e00b71b5d23489fe9b63bcb42996480efaca6d` and `08f5ec375a2d9cb6b45fea67ab95783a58dfb91b`. Immediately before this final report-only revision, `origin/feat/m009-t05c-a-season-history` and its local remote-tracking ref both equaled `08f5ec375a2d9cb6b45fea67ab95783a58dfb91b`, tree `85c7f2ef3726b790cc3b99cff655f6c58a4c3eae`. Both report commits changed only this report. The published executable/test files match tested commit `861e926c6550ed049658b6551dadbf9fddf5d213`; no production source changed.

## Limits

No Android device performance or realism claim is made. No JEV was used; it was not indicated for this source-publication correction. The full Flutter suite exceeded the standard one-hour command deadline once, then passed in the unrestricted rerun. The protected active branch remains at baseline `08ed8401c16502fe363076dfc5e88089c564874c`; its modified test paths overlap the published correction, so no merge or checkout was attempted. After separately preserving or committing active changes, fetch the branch and use a fast-forward-only merge; do not discard or overwrite current files.
