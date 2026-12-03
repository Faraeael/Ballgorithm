# ALPHA-02B-T04B-02R — JEV Pilot Review and Evaluation Calibration Record

**Date:** 2026-12-03  
**Model:** TypeSafe AI `jev-latest` (manual Playground evaluation of `jev-pilot-state.json` + `jev-pilot-questions.json`)  
**Scope:** Independent basketball evaluation calibration; zero production valuation code or parameter changes.

---

## 1. Preserved Pilot Evidence (`jev-pilot`, `A1` & `F1`)

Recorded verbatim from owner-reported Playground outputs (note: full raw JSON response payloads were not exported/attached; no missing probabilities are interpolated):

### Case `A1` (`team-1` vs `team-26`)

| Question ID | Observed Top Choice / Score | Reported Probability | Reported Confidence |
|---|---|---:|---:|
| `A1_structural_legality` | `LEGAL` | `54%` | `42%` |
| `A1_first_team_acceptance` | `ACCEPT` | `50%` | `33%` |
| `A1_second_team_acceptance` | `REJECT` | `58%` | `44%` |
| `A1_overall_fairness` | `LOPSIDED_FIRST_TEAM_WIN` | `61%` | `53%` |
| `A1_exploitability_risk` | `1.77 / 3` | — | `16%` |

### Case `F1` (`team-1` vs `team-2`)

| Question ID | Observed Top Choice / Score / Outcome | Reported Probability | Reported Confidence |
|---|---|---:|---:|
| `F1_structural_legality` | Tie: `LEGAL` (`43%`) / `ILLEGAL_CAP_OR_CASH` (`43%`) | `ILLEGAL_STEPIEN`: `6%` | `29%` |
| `F1_first_team_acceptance` | `REJECT` | `56%` | `41%` |
| `F1_second_team_acceptance` | `REJECT` | `52%` | `36%` |
| `F1_overall_fairness` | `LOPSIDED_SECOND_TEAM_WIN` | `27%` | `12%` |
| `F1_exploitability_risk` | `1.63 / 3` | — | `19%` |

- **Aggregate reported confidence:** `32.5%` average across reported items.
- **Original artifacts preserved:** `valuation-benchmark-blind.json`, `valuation-benchmark-engine-results.json`, `valuation-benchmark-judge-prompt.md`, and all `jev-pilot-*` / `jev-batch-01..04-*` files remain untouched for audit traceability.

---

## 2. Failure Analysis & Separation of Deterministic Rules from Subjective Evaluation

### Diagnosis
1. **Deterministic legality failure (`F1`):** `jev-latest` assigned only `6%` probability to the correct `ILLEGAL_STEPIEN` label (`29%` confidence), splitting `43%` / `43%` between `LEGAL` and `ILLEGAL_CAP_OR_CASH`. Multi-step integer arithmetic and multi-year inventory set checks (verifying `[3, 4, 5, 6] \ {3, 4} = {5, 6}` leaves `{3, 4}` empty in consecutive years) are deterministic code invariants, not suitable for zero-shot System One classification over nested JSON arrays.
2. **State & question overload:** Combining 2 large 8-rotation/full-inventory JSON states (`20,696` bytes) with 10 questions spanning legality, bilateral merit, fairness, and exploitability diluted attention and suppressed confidence (`12%`–`53%`).
3. **Exploitability prompt ambiguity:** Asking an external evaluator to infer repeatable AI exploit risk (`16%`–`19%` confidence) without knowing internal engine formulas conflates one-off basketball asymmetry with systematic engine arbitrage.

### Authoritative Responsibility Boundary

**Ballgorithm deterministic engine (`PlayerTradeService` / `RosterRules` / `CareerTradeWindowPolicy` / `CareerFinances`) remains sole authority for:**
- Simplified Stepien Rule compliance across the rolling 4-draft horizon.
- Draft-pick and player asset ownership verification (`expectedOwner`, provenance).
- Trade window legality (`phase`, lock/recovery state).
- Salary cap, grandfathered relief ceilings, future scheduled cap overage, and projected net cash / minimum roster reserve legality.
- Standard / two-way / total roster size limits.
- Proposal staleness, duplicate assets, and atomic transaction integrity.

**JEV subjective evaluation scope going forward:**
- Excluded: all structural legality questions and all structurally illegal cases (e.g., `F1`) are **excluded from subjective calibration statistics** and JEV prompts.
- Included: only basketball-merit front-office acceptance (`firstTeam`, `secondTeam`) and relative trade fairness (`overall_fairness`) on compact, fact-complete legal trade states.

---

## 3. Proposed Interpretation of JEV Probabilities & Confidence Scores

*(Descriptive operational rubric only — NOT a claim that `jev-latest` probabilities or confidence scores are empirically calibrated accuracy metrics.)*

- **`Choice` winning probability & margin:** Measures how strongly the model concentrates weight on its top categorical label relative to alternatives (`ACCEPT`, `REJECT`, `BORDERLINE`, `INSUFFICIENT_INFORMATION`). Near-50% splits between `ACCEPT`/`BORDERLINE` or `REJECT`/`BORDERLINE` indicate genuine ambiguity or prompt/state noise rather than high-certainty disagreement with engine behavior.
- **Reported confidence score:** Indicates internal consistency / peakedness of JEV's option distribution on a given question; low confidence (e.g., `<= 40%`) flags sensitivity to prompt framing, state size, or missing domain cues rather than a reliable front-office ground-truth signal.
- **Usage in calibration:** Treat JEV outputs solely as **qualitative triage signals** comparing whether streamlined `A1` state boosts decision concentration, and never treat raw `%` values as pass/fail accuracy gates without human front-office review.

---

## 4. Deterministic Alternatives for Testing Actual Valuation Exploits

Systematic engine exploit resistance must be verified through deterministic unit, adversarial-search, and property tests in `packages/simulation_core/test/` rather than external LLM guesses:

1. **R2 Volume-Dump Arbitrage Test:** Assert `TradeValuationService.diagnoseV2` applies `[100, 60, 30, 0]` package multipliers on incoming R2s and blocks trading away starters (`Ovr >= 70`) for bundles of >= 4 future R2 picks.
2. **Multi-R1 Outgoing Surcharge Test:** Assert incremental `ceil(15% * (k - 1))` outgoing R1 surcharge monotonicity for `k = 1..4` outgoing first-rounders.
3. **Bad-Contract Dump / Guarantee Burden Test:** Sweep multi-year low-OVR/high-guaranteed salary attachments (`guaranteeBurden`) paired with mid/late R1s across `contending`/`middle`/`rebuilding` strategies to verify negative non-financial utility cannot slip past guarantee checks.
4. **Permuted-Order & Duplicate-Asset Invariance Property Tests:** Verify identical scores/decisions under arbitrary proposal asset ordering and rejection of stale/duplicate assets or zero-coverage position empties (`missingNaturalPosition`).
5. **Constrained Counterfactual Pair Search:** Programmatically enumerate small legal perturbations around acceptance thresholds (e.g., `score == threshold` vs `threshold + 1`, OVR deltas `+/- 1`, contract year `1` vs `3`) to audit sharp cliffs or unintended arbitrage loops quantitatively.

---

## 5. Reduced `A1` Calibration Acceptance & Bilateral Engine Reconciliation (`ALPHA-02B-T04B-03A`)

### 5.1 Original vs. Reduced `A1` JEV Results

*(All reported option probabilities preserved verbatim; omitted minor option probabilities were not provided in the Playground summary and are not interpolated. Actual Playground credit charge was not reported by the owner and remains unverified.)*

| Question ID | Pilot Top Choice | Pilot Top Prob | Pilot Conf | Reduced Top Choice | Reduced Probabilities (Observed) | Reduced Conf | Delta Conf |
|---|---|---:|---:|---|---|---:|---:|
| `A1_first_team_acceptance` | `ACCEPT` | `50%` | `33%` | `ACCEPT` | `ACCEPT: 73%`, `REJECT: 20%`, `BORDERLINE: 4%` | `64%` | `+31%` |
| `A1_second_team_acceptance` | `REJECT` | `58%` | `44%` | `REJECT` | `REJECT: 60%`, `ACCEPT: 36%`, `BORDERLINE: 2%` | `47%` | `+3%` |
| `A1_overall_fairness` | `LOPSIDED_FIRST_TEAM_WIN` | `61%` | `53%` | `LOPSIDED_FIRST_TEAM_WIN` | `LOPSIDED_FIRST_TEAM_WIN: 66%`, `LOPSIDED_SECOND_TEAM_WIN: 12%`, `SLIGHT_FIRST_TEAM_EDGE: 9%` | `59%` | `+6%` |

- **Matching-question average reported confidence:** Improved from **`43.33%`** (`(33 + 44 + 53) / 3`) to **`56.67%`** (`(64 + 47 + 59) / 3`, **`+13.34` percentage points**).
- **Verdict consistency:** `3 / 3` top-choice verdicts matched the original pilot (`ACCEPT` / `REJECT` / `LOPSIDED_FIRST_TEAM_WIN`).
- **Previously failed structural control (`F1`):** Original `F1_structural_legality` (`6%` on `ILLEGAL_STEPIEN`, `29%` confidence, `43%`/`43%` tie) confirms deterministic legality checks remain excluded from JEV and from subjective calibration statistics.
- **Limitations:** Confidence percentages reflect internal JEV choice-distribution peakedness on a single repeated trade case and do **not** measure empirical accuracy; JEV judgments are non-authoritative independent priors only.

### 5.2 Bilateral `A1` Engine Reconciliation (`TradeValuation v2`)

From [valuation-benchmark-engine-results.json](file:///e:/ballgorithm-dev/specs/alpha-02b-future-draft-assets/valuation-benchmark-engine-results.json):

| Metric | `firstTeam` (`team-1`, Aurora Comets) | `secondTeam` (`team-26`, Blackwood Ravens) |
|---|---|---|
| Strategy | `contending` (`1.3B + 0.5C + 1.0F + 0.7D`) | `rebuilding` (`0.8B + 1.5C + 1.0F + 1.5D`) |
| Basketball contribution | `+80` (`OVR 82` replaces `OVR 62`) | `-54` (`OVR 62` replaces `OVR 82`) |
| Control contribution | `0` (`27yo -> ageFactor 0`) | `0` (`25yo`, `OVR 62`, 1yr contract -> no future control) |
| Financial contribution | `-20` (`-8,210 CU` cap/cash delta over Y2–Y3) | `+20` (`+8,210 CU` cap/cash savings over Y2–Y3) |
| Draft contribution | `-71` (outgoing `34 + 27 + 10` surcharge) | `+61` (incoming `34 + 27`, no R1 surcharge) |
| Package adjustments | `outgoingR1Count: 2`, `outgoingR1RawSum: 61`, `outgoingR1Surcharge: 10`, `outgoingR1Total: 71` | `incomingR1RawSum: 61`, `hasIncomingTopFivePick: false`, `rebuildHighDraftReturnEligible: false`, `rebuildExceptionApplied: false` |
| Final score vs. threshold | **`34` vs `8`** | **`68` vs `5`** |
| Hard rejection reasons | `[]` | **`["eliteReplacement"]`** |
| Engine decision | **`accepted`** | **`rejected`** |
| JEV alignment | **AGREE** (`ACCEPT`, `73%`) | **AGREE** (`REJECT`, `60%`) |

- **Production counterparty vs. bilateral distinction:** In production (`TradeValuationService.evaluate` / `TradeOfferService.evaluate`), `team-1` is `userFranchiseId`, so AI evaluation checks **only counterparty `team-26`** (assuming user trade submission implies `team-1` consent). Both policies agree `A1` is rejected because `team-26` blocks the trade.
- **Primary decision drivers:**
  - `firstTeam` (`team-1`): Basketball upgrade (`+80 * 1.3 = +104` raw weighted pts) overwhelms combined draft cost (`-71 * 0.7 = -49.7`) and finance (`-20`), yielding `+34 > 8`.
  - `secondTeam` (`team-26`): Numeric utility (`(8*(-54) + 10*20 + 15*61) ~/ 10 = 68`) massively clears threshold `5`, so the rejection is driven **100% by the `eliteReplacement` hard gate** (`incomingR1RawSum = 61 < 90` and `draftPoints = 61 < 80`, preventing `rebuildException` from unlocking a star sale for two non-top-5 contender picks).

