# Ballgorithm Alpha-05 Owner Playtest Checklist

## 1. Starting a New Career
- [ ] Launch the app and verify Main Menu renders cleanly.
- [ ] Start a new career, choose a franchise and starting situation (`tanking`, `playIn`, `playoff`, `contender`), and inspect initial roster & financial cap/cash state.
- [ ] Review/adjust rotation (`Auto` or `Manual`) and clear opening offseason (draft, rookie signings, free agency, clearance) to enter the regular season.

## 2. Core Gameplay & ALPHA-03 / 04 / 05 Verification
- [ ] **Regular-Season Simulation & Batch Interruption:** Run single rounds and a multi-round batch; verify batch pauses cleanly when genuinely new incoming trade offers arrive, and remaining rounds can be resumed or cancelled.
- [ ] **Trade Market & Offers:** Inspect, accept, decline, or counter incoming trade offers; verify Round 55 deadline behavior and Round 56 window closure.
- [ ] **Contract Extensions (ALPHA-05):** Open a final-year eligible player's Contract tab, preview an extension, submit an offer, verify 3-attempt limit and sequential future contract commitment display.
- [ ] **Player Releases & Dead Salary (ALPHA-05):** Release an eligible player, verify immediate return to Market free-agent pool, dead-salary `GuaranteedLiability` display on Cap/Contracts tab, and same-season re-signing/trade restriction for the releasing team.
- [ ] **Season Rollover & Career Continuity (ALPHA-03):** Complete a season through Play-In/Playoffs, roll over to Season 2, verify Season 1 archive creation and Career B replacement safety.
- [ ] **Player Development Report (ALPHA-04):** Inspect the Opening Offseason Development Report, roster OVR change badges, and player-profile development history (verifying unsigned prospects omit hidden OVR).
- [ ] **Save & Reload:** Close and reopen the app; confirm career phase, completed round, contracts, and archives reload intact.

## 3. Reporting Issues
When reporting a bug, include:
1. Platform & device (Windows / Android model + OS version).
2. Career year, phase, and completed round.
3. Exact screen/action and expected vs. actual behavior.
4. Reproduction steps + screenshot/recording (if available).
5. Whether the save remains loadable/recoverable after restart.
