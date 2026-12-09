# ALPHA-02C-T06A: Acceptance Report — Multi-Season Autonomous Trade Market Economic Baseline

## 1. Verdict

**PARTIAL / QUALIFIED PASS** — The economic baseline telemetry, blind evaluation packets, engine comparison sheet, T05-F test-hook safety closure, and all permanent regression suites **PASS** on the unmodified `d4474ccde03d91b5f9048d1887f441f1e8d24488` production baseline. Of the 4 planned 3-season careers (`12` seasons), `9` complete seasons (`738` rounds, `11,070` games, `54` markets, `17` autonomous trades) completed cleanly, while `Career-Contender` (`seed=61001`) stopped in Season 1 `openingOffseason` on a pre-existing AI `capGrandfathered` hardship deadlock (`VFT` `team-30`) which is preserved and reported rather than silently skipped.

**GO for T06B** (targeted trade balancing design/implementation), with the `seed=61001` `VFT` offseason clearance defect tracked separately.

## 2. T05-F Test-Hook Safety Qualification

- Verified via workspace search that `executeAutonomousTradeForTesting`, `copyWithAcceptedForTesting`, `generateCandidatesForTesting`, `evaluateCandidateForTesting`, and `executeAcceptedForTesting` have **zero** callers in `lib/` or `packages/simulation_core/lib/`.
- Confirmed that removing `executeAutonomousForTesting` from `AutonomousTradeService` / `simulation_core.dart` barrel exports prevents accidental public access, though direct `package:simulation_core/src/career/trade_service.dart` imports remain reachable inside the workspace (Dart library-export convention, not a language-level access boundary).
- Confirmed production `AutonomousTradeService.executeAccepted` requires live `evaluate(...)` bilateral approval.

## 3. Baseline Summary

- **Completed:** `9` seasons (`Career-Playoff` S1–S3, `Career-PlayIn` S1–S3, `Career-Tanking` S1–S3), `738` rounds, `11,070` games, `54` markets, `17` autonomous trades (`min=0, max=4, median=2, mean=1.889` trades/season; `1` zero-trade season; `37/54` zero-transaction markets).
- **Funnel:** `8,524` generated (`8,071` unique), `648` shortlisted (`624` structurally legal = `96.3%`, `24` structurally rejected = `3.7%`), `294` initiator accepted (`45.4%`), `151` counterparty accepted (`23.3%`), `36` bilateral accepted (`5.6%`), `17` executed (`0` execution rejections).
- **Safeguard/Rejection Counts:** `insufficientValue: 501`, `eliteReplacement: 209`, `guaranteeBurden: 93`.
- **Native Windows AOT Performance:** Total baseline runtime `1,775,238 ms` (~29.6 min), Peak RSS `277.7 MB`, mean market time `5,295.3 ms` (`median 4,820.4 ms`, early `R10/R20` mean `2,583.5 ms`, late `R50/R55` mean `7,949.6 ms`).

## 4. Regression Validation (Published Production Baseline)

| Gate | Outcome | Notes |
|---|---|---|
| `dart format --output=none --set-exit-if-changed tool/t06a_economic_baseline.dart` | **PASS** | 0 changed |
| `dart analyze` (`packages/simulation_core`) | **PASS** | 0 issues |
| `flutter analyze` | **PASS** | 0 issues |
| `git diff --check` | **PASS** | Exit code 0 (re-verified below) |
| Full `packages/simulation_core` suite (`dart test`) | **PASS (1,229/1,229)** | 22m59s on `d4474ccde03d91b5f9048d1887f441f1e8d24488` |
| Focused Flutter integration (`test/alpha_02c_t05_transaction_visibility_test.dart` + `test/alpha_02c_t04_market_integration_test.dart`) | **PASS (6/6)** | 9m45s with `NO_PROXY=127.0.0.1,localhost` |
