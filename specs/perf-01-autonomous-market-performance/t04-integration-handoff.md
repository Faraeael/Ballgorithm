# PERF-01 — ALPHA-02C-T04 Integration Handoff

> **Status:** Handoff prepared under `PERF-01-F`. **`ALPHA-02C-T04` remains unauthorized and unstarted.**

---

## 1. Confirmed Performance Improvements (Windows Dart `3.12.2` JIT)

Across the 8-cohort benchmark (`5` T03D + `3` held-out T03R2):
- **Combined market average:** `30.919 s/market` → `3.609 s/market` (`88.33%` reduction, `8.57x` speedup; `5/8` cohorts `< 3 s`).
- **Candidate generation (`generate()`):** `23.333 s/market` → `0.041 s/market` (`562.96x` speedup, beating `< 1 s` target by `24x`).
- **Behavioral parity:** `8/8` cohorts match pre-optimization `reference-hashes.json` SHA-256 digests identically.

---

## 2. Remaining Authoritative Candidate-Construction Bottleneck

`93.9%` of remaining runtime (`1.55 s` at R10 up to `6.93 s` at R55; slowest warm median `7.334 s`) resides in `AutonomousTradeService.evaluate` (`12` shortlist candidates × `PlayerTradeService._buildCandidate` constructing and validating full `GmCareer` and `CareerFinances` instances, scaling linearly with `regularSeasonState.gameResults` length).

---

## 3. Evaluation-Context Lifetime & Post-Transaction Revalidation

- **Strict binding:** `TradeEvaluationContext.forCareer(career)` is bound to `identical(this.career, candidateCareer)`, `valuationVersion == 2`, and `balancingRevision == 2`.
- **Invalidation:** Any career mutation, accepted trade execution, round advance, or save/reload (`GmCareerCodec.decode`) creates a new `GmCareer` instance and invalidates prior contexts (`StateError`).
- **Live revalidation:** After each accepted transaction, any subsequent candidate evaluation or `AutonomousTradeService.executeAccepted` MUST discard the prior `TradeEvaluationContext`, construct a fresh context only for the new `GmCareer` if re-evaluating remaining shortlist entries, and run live structural validation (`PlayerTradeService._buildCandidate`) and live bilateral approval (`diagnoseV2`).

---

## 4. Budgets & T04 Reevaluation Recommendation

- **Initial shortlist budget (preserved):** `29` AI initiators, `<= 3` partners/initiator, `<= 2` variants/partner, `<= 174` official `packageVariantsAttempted`, `<= 12` shortlisted packages (`8` needs, `4` opportunity), `<= 12` bilateral evaluations (`<= 24` `diagnoseV2` calls).
- **Recommended T04 reevaluation/execution budget (not implemented):**
  - At most `<= 3` accepted autonomous trades per market checkpoint.
  - At most `1` `TradeEvaluationContext` rebuild per accepted trade when revalidating remaining shortlisted candidates (never regenerating or expanding beyond the initial `12`-candidate shortlist).
- **Zero-candidate & zero-accepted markets:** Markets with `0` generated candidates or `0` bilateral acceptances (such as the `0/32` held-out cohorts) must complete cleanly, record the checkpoint disposition, and return without retries or state leakage.

---

## 5. Verification, Memory, & UI Requirements Before T04 Sign-Off

- **Desktop profile / AOT verification:** Current timings are Windows Dart JIT test-process measurements and do **not** establish desktop release/profile or mobile performance.
- **Physical Android verification:** Target `~5 s` per market checkpoint on physical Android hardware remains **unmeasured** and must be benchmarked (CPU, memory, battery, thermal behavior).
- **Memory:** Peak `MaxRSS` remained `370.4 MB` (`RSS` `275.8 MB` → `305.2 MB`). `TradeEvaluationContext` is scoped to 30 teams and rostered players and must not be retained across rounds or saves.
- **UI responsiveness & feedback:** Because R30–R55 checkpoints take `4.1–7.3 s` in JIT, T04 must execute market processing off the UI thread (e.g., background isolate or explicit async boundary) with clear processing-feedback UI and command-serialization protection.
