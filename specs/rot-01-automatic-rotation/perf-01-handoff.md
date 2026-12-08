# PERF-01 — Autonomous Trade Candidate Generation & Screening Performance Handoff

> **Status:** Handoff prepared under `ROT-01-F` (`PERF-01` implementation remains unauthorized in this task).

---

## 1. Observed Baseline Measurements

From `ALPHA-02C-T03F` across 5 T03D cohorts (`20261028/R10`, `20261030/R20`, `20261032/R40`, `20261031/R55`, `41022/R10`):

- **Total across 5 markets:**
  - Franchise assessment (`assessLeague` x5): `1,187,076 us` (~`0.237 s`/market)
  - Candidate generation & shared screening (`generate` x5): `120,684,372 us` (~`24.137 s`/market; `packageConstruction` alone `119,995,325 us`)
  - Bilateral evaluation (`AutonomousTradeService.evaluate` x60, `106` `diagnoseV2` calls): `33,092,377 us` (~`6.618 s`/market)
  - Combined per-market average: ~`30.992 s`/market
  - Successful execution (`executeAccepted` x1): `566,193 us` (`0.566 s`)

From `ROT-01` rotation microbenchmarks (`3,000` calls across 30 standard teams):
- `CareerRotationService.automaticFor`: `95,063 us` (**`31.69 us/call`**)
- `TradeValuationService.authoritativeRotation`: `89,027 us` (**`29.68 us/call`**)

*(Note: These are desktop diagnostic observations, not controlled comparisons or release-device benchmarks.)*

---

## 2. Identified Bottlenecks

1. **Primary bottleneck (`packageConstruction`, ~99.4% of `generate()` time):**
   - Inside `AutonomousTradeCandidateGenerator._packagePlans`, up to `4 x 4 = 16` `(outgoing, incoming)` player pairs per `(initiator, partner)` pair (across up to `87` pairs) invoke `TradeValuationService.screenPackageSide` twice per candidate plan (`~5,500+` calls/market).
   - Inside `screenPackageSide`, `_evaluateV2DraftPackage` scans `career.futureDraftPicks.picks` and re-sorts/re-computes `beforeRot` (`_rotation(teamBefore)`) on every plan instead of reusing precomputed per-team rotation, payroll, and pick-value caches.
2. **Secondary bottleneck (`_rotation` / `authoritativeRotation` repeated calls):**
   - `TradeValuationService.diagnoseV2` (`~0.31s`/call including `PlayerTradeService.buildCandidate` + `GmCareer` clone) and `screenPackageSide` recompute `_rotation(teamBefore)` on every invocation rather than caching per-team pre-trade rotations and 5-year salary sums for the market pass.

---

## 3. Recommended `PERF-01` Scope

- Precompute per-team pre-trade `_Rotation`, 5-year salary/guarantee sums, and future-pick point tables once per `generate()` pass instead of inside each `screenPackageSide` call.
- Measure before-and-after `generate()` and `evaluate()` latencies with unchanged semantic outputs (identical `canonicalId`s, scores, and shortlist) before authorizing `ALPHA-02C-T04`.
