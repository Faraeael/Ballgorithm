# ALPHA-02B-T04B — Native JEV Playground Evaluation Guide

Evaluations for `valuation-benchmark-blind.json` (`alpha-02b-t04b-v2`, 24 scenarios) use **TypeSafe AI Playground (`jev-latest`)** via native typed `state` + `questions` JSON batches under `specs/alpha-02b-future-draft-assets/jev-playground/`.

**Strict Isolation Rule:** Never expose `valuation-benchmark-engine-results.json` or `trade_valuation.dart` to the evaluator.

## Native Batch Files (Pilot + 4 Batches = 24 Scenarios)

- `jev-pilot-state.json` + `jev-pilot-questions.json`: A1, F1
- `jev-batch-01-state.json` + `jev-batch-01-questions.json`: A2, A3, A4, B1, B2, B3
- `jev-batch-02-state.json` + `jev-batch-02-questions.json`: B4, C1, C2, C3, C4, D1
- `jev-batch-03-state.json` + `jev-batch-03-questions.json`: D2, D3, D4, E1, E2
- `jev-batch-04-state.json` + `jev-batch-04-questions.json`: E3, E4, F2, F3, F4
