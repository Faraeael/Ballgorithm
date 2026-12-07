# ALPHA-02C-T03J — Independent JEV Playground Evaluation Results

- **Model:** `jev-latest`
- **Protocol:** Manual blind submission of the four evaluation packets (`t03j-blind-case-b.md`, `t03j-blind-case-a-r2.md`, `t03j-blind-case-c-r2.md`, `t03j-blind-case-c-r1.md`) without revealing Ballgorithm valuation scores, acceptance thresholds, hard safeguard names, or engine decisions.

---

## 1. Recorded Independent JEV Results

### Case B (`team-21` Wildwood Raptors / `team-27` Ironshore Leviathans)
- **Initiator (`team-21`):** Reject 84%, Accept 15%, Insufficient information 1%; Confidence 76%.
- **Counterparty (`team-27`):** Reject 54%, Accept 45%, Insufficient information 1%; Confidence 31%.
- **Mutual benefit (Noul):** 38%.

### Case A-R2 (`team-11` Southpeak Apex / `team-14` Goldcoast Sun)
- **Initiator (`team-11`):** Reject 81%, Accept 18%, Insufficient information 1%; Confidence 72%.
- **Counterparty (`team-14`):** Reject 70%, Accept 29%, Insufficient information 1%; Confidence 55%.
- **Mutual benefit (Noul):** 29%.

### Case C-R2 (`team-27` Ironshore Leviathans / `team-4` Redstone Coyotes)
- **Initiator (`team-27`):** Reject 72%, Accept 27%, Insufficient information 1%; Confidence 58%.
- **Counterparty (`team-4`):** Reject 84%, Accept 15%, Insufficient information 1%; Confidence 76%.
- **Mutual benefit (Noul):** 27%.

### Case C-R1 (`team-27` Ironshore Leviathans / `team-4` Redstone Coyotes)
- **Initiator (`team-27`):** Accept 55%, Reject 44%, Insufficient information 1%; Confidence 33%.
- **Counterparty (`team-4`):** Reject 86%, Accept 13%, Insufficient information 1%; Confidence 79%.
- **Mutual benefit (Noul):** 39%.

---

## 2. Comparison Against Sealed Engine Comparison (`t03j-engine-comparison.md`)

| Case & Side | JEV Majority Decision | JEV Probabilities (A / R / I) | JEV Confidence | Engine v2 Decision (Score / Thresh / Margin / Reason) | Agreement |
|---|---|---|---|---|---|
| **Case B — Initiator (`team-21`)** | Reject | 15% / 84% / 1% | 76% | Reject (`0 / 5 / -5`, `insufficientValue`) | **Agree** |
| **Case B — Counterparty (`team-27`)** | Reject | 45% / 54% / 1% | 31% | Accept (`6 / 5 / +1`, `accepted`) | **Disagree** (low JEV confidence: 31%) |
| **Case B — Bilateral** | **Reject** | Noul: 38% | — | **Reject** (`bilateral = false`) | **Agree** |
| **Case A-R2 — Initiator (`team-11`)** | Reject | 18% / 81% / 1% | 72% | Reject (`-7 / 8 / -15`, `guaranteeBurden`) | **Agree** |
| **Case A-R2 — Counterparty (`team-14`)** | Reject | 29% / 70% / 1% | 55% | Reject (`-9 / 5 / -14`, `insufficientValue`) | **Agree** |
| **Case A-R2 — Bilateral** | **Reject** | Noul: 29% | — | **Reject** (`bilateral = false`) | **Agree** |
| **Case C-R2 — Initiator (`team-27`)** | Reject | 27% / 72% / 1% | 58% | Reject (`0 / 5 / -5`, `eliteReplacement`) | **Agree** |
| **Case C-R2 — Counterparty (`team-4`)** | Reject | 15% / 84% / 1% | 76% | Reject (`-8 / 8 / -16`, `guaranteeBurden`) | **Agree** |
| **Case C-R2 — Bilateral** | **Reject** | Noul: 27% | — | **Reject** (`bilateral = false`) | **Agree** |
| **Case C-R1 — Initiator (`team-27`)** | Accept | 55% / 44% / 1% | 33% | Reject (`45 / 5 / +40`, `eliteReplacement`) | **Disagree** (low JEV confidence: 33%) |
| **Case C-R1 — Counterparty (`team-4`)** | Reject | 13% / 86% / 1% | 79% | Reject (`-29 / 8 / -37`, `guaranteeBurden`) | **Agree** |
| **Case C-R1 — Bilateral** | **Reject** | Noul: 39% | — | **Reject** (`bilateral = false`) | **Agree** |

### Summary
- **Individual decision agreement:** **6 / 8** (75%). Both disagreements (`Case B` counterparty `team-27` and `Case C-R1` initiator `team-27`) occur on low-confidence, near-50/50 JEV judgments (confidence 31% and 33%, respectively). Note that on `Case C-R1` initiator, JEV's slim majority accept (55% vs 44%) aligns directionally with the engine's raw score (`+45` vs threshold `5`), whereas the engine's hard `eliteReplacement` safeguard rejected the trade because `team-27` loses a top-two starter without a replacement player or top-5 / >=90-point R1 return.
- **Bilateral outcome agreement:** **4 / 4** (100% — all four packages rejected bilaterally).
- **Interpretation:** These results support retaining current rejection safeguards and thresholds for the sampled packages. They do **not** prove overall valuation correctness or bilateral feasibility across the broader autonomous market.
