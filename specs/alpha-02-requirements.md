# ALPHA-02 — Recorded Requirements (not implemented)

**Status:** RECORDED 2026-11-26 from owner gameplay feedback during ALPHA-01. Nothing here is authorized for implementation. Each item needs its own specification, transaction-window design and owner approval.

## R1. Regular-season trading

Owner request: allow trades during the regular season, not only in the opening offseason.

Current behavior (unchanged by ALPHA-01): `TradeService` accepts trades only in `openingOffseason`, before regular-season state exists, outside the draft, between free-agency rounds and before clearance or hardship starts.

Open design questions:
- Interaction with rotation plans, box-score history and season fingerprints once games have been played.
- Cap, cash and roster validation mid-season, including two-way and guaranteed contracts.
- AI valuation of contending versus rebuilding teams during the season.
- Save, archive and schema impact. Any schema change needs a version decision.

## R2. Trade deadline after Round 55

Owner proposal: close regular-season trading after Round 55 of 82.

Open design questions:
- Whether the deadline counts completed rounds or the round about to start.
- UI countdown and messaging when the window closes.
- Behavior during batch simulation that crosses the deadline.

## R3. Round 50+ performance (profiling required)

Owner observation: the game lags after roughly Round 50 of the regular season on Android.

Do not optimize blindly. Required next step is a dedicated profiling task:
- Reproduce on the authorized Android device with a release or profile build.
- Capture frame timings and CPU/memory traces (Flutter DevTools timeline, `flutter run --profile`).
- Compare round-transaction time, encode/decode time and UI rebuild cost at Rounds 10, 30, 50 and 70.
- Candidate hypotheses to test (not conclusions): growth of season results held in the career model, full-career save encoding per round, standings and box-score list rebuilds, and history recomputation.

Report measurements before proposing any change. Simulation results and fingerprints must stay identical.

## R4. Coaching impact feedback

Owner observation: coaching impact feels weak. Recorded for a later design review; ALPHA-01 does not change coaching effects or simulation coefficients.
