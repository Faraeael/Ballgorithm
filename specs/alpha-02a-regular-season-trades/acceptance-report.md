# ALPHA-02A — Regular-Season Trading Acceptance Report

**Status:** Accepted for publication (`feat/m009-t05c-a-season-history`)
**Baseline:** `8217de3b5c2136c6d8a01f4b07f92ac7f2de5a53`
**Governing documents:** [`spec.md`](spec.md), [`owner-policy-amendment.md`](owner-policy-amendment.md)

## 1. Acceptance Matrix

| Scenario | Requirement | Verification | Result |
|---|---|---|---|
| 1 | Eligible opening-offseason trades & explicit `emergencySettlement` closure | `m012_player_trade_test.dart`, `alpha_02a_regular_season_trade_test.dart` | PASS |
| 2 | Pre-Round-1 open (with and without schedule), open through Round 55, closed Round 56+, Play-In & playoffs | `alpha_02a_regular_season_trade_test.dart` | PASS |
| 3 | Active simulation / command / save / recovery locks trades; stale quotes rejected | `alpha_02a_trade_deadline_ui_test.dart`, `alpha_02a_regular_season_trade_test.dart` | PASS |
| 4 | `Simulate to Trade Deadline` targets Round 55, persists per round, never starts Round 56 | `alpha_02a_trade_deadline_ui_test.dart` | PASS |
| 5 | Regular-season roster legality (14–15 standard, <=3 two-way, 0 camp, <=18 total) enforced atomically | `alpha_02a_regular_season_trade_test.dart`, `m012_player_trade_test.dart` | PASS |
| 6 | Emergency-settlement & hardship-bound assets rejected with typed reasons; no relief transfer | `m012_emergency_acceptance_test.dart`, `trade_service.dart` | PASS |
| 7 | Manual rotation conflict blocks until explicit repair; coach/AUTO resolves on traded roster | `alpha_02a_regular_season_trade_test.dart` | PASS |
| 8 | Prior game results, box scores, snapshots, and fingerprints preserved byte-for-byte; incoming player appears only in subsequent rounds | `alpha_02a_regular_season_trade_test.dart` | PASS |
| 9 | Combined season totals and separate team-specific stints derived from recorded lines | `alpha_02a_player_stints_test.dart` | PASS |
| 10 | Salary schedules transfer unchanged; cap/cash/future-cap/reserve/grandfathering rules enforced | `m012_player_trade_test.dart`, `alpha_02a_regular_season_trade_test.dart` | PASS |
| 11 | Draft-rights & signing lineage valid after reload; no future-pick trading | `m012_player_trade_test.dart` | PASS |
| 12 | Schema v30 strict validation, v28/v29 legacy migration, rollover preservation, no archive duplication | `alpha_02a_regular_season_trade_test.dart`, `m012_player_trade_test.dart`, `t05c_c2_c2c_season_rollover_service_test.dart` | PASS |
| 13 | Trade Center deadline banner, future-year payroll preview, and status/rejection messages | `alpha_02a_trade_deadline_ui_test.dart`, `m012_trade_ui_test.dart` | PASS |

## 2. Round 56 Save-Failure & Recovery Evidence

Verified in `test/alpha_02a_trade_deadline_ui_test.dart` (`round 56 save-failure, recovery, reload, and committed close semantics`):
- Last durable state at Round 55 keeps `tradeWindowStatus.isOpen == true` and `roundsRemaining == 0`.
- Active Round 56 simulation locks trading with `TradeWindowClosureReason.commandInProgress` and rejects `evaluateTrade` / `executeTrade`.
- Failed Round 56 save leaves in-memory state at Round 55, sets `draftRecoveryRequired == true`, and locks trading with `TradeWindowClosureReason.recoveryRequired`.
- Reload after a non-persisted failed save restores Round 55 and reopens the deadline window.
- Uncertain write (storage persists Round 56 before throwing) still requires recovery in-memory and restores closed Round 56 (`TradeWindowClosureReason.deadlinePassed`) on reload.

## 3. Regression & Static Analysis Results

- Core `dart test` (`packages/simulation_core`): **1,135 passed, 0 failed**, exit code `0`.
- Root `flutter test --exclude-tags endurance`: **385 passed, 0 failed** (with the 4 `endurance`-tagged tests excluded), exit code `0`.
- Core `dart analyze`: **No issues found**, exit code `0`.
- Root `flutter analyze`: **No issues found**, exit code `0`.
- `dart format --output=none --set-exit-if-changed`: 0 changes across core `lib`/`test` (261 files) and root `lib`/touched `test` files (64 files), exit code `0`.
- `git diff --check`: exit code `0`.

## 4. Release Artifacts

- Android APK: `build/app/outputs/flutter-apk/app-release.apk` — `59,224,084` bytes — SHA-256 `23b35fa564eff6a084842a6a301dc8904a0c7656ee73ab8f8d8228bbb82e8c28`
- Windows EXE: `build/windows/x64/runner/Release/basketball_manager.exe` — `91,136` bytes — SHA-256 `a0d9deeb97fd678de17af80f4812534cfb0c1d579eed59a50946b6f904e5aecd`

## 5. Known Limitations

- Round 55 is a fixed simulation-round cutoff, not an NBA calendar date.
- Emergency-settlement and hardship-bound contracts remain non-tradeable during their receipt-bound season.
- Physical Android device runtime, Round 50+ endurance performance, and `endurance`-tagged suites were not executed in this closeout.
