# ALPHA-03 — Career-Loop Continuity and Recovery Specification

**Milestone ID:** `ALPHA-03`  
**Specification Directory:** `specs/alpha-03-career-continuity`  
**Status:** DRAFT FOR OWNER REVIEW (T00)  
**Baseline Commit:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (`origin/feat/m009-t05c-a-season-history`)  
**Preceding Closed Milestones:** `ALPHA-02C`, `ALPHA-02D`, `ALPHA-02D-PUB-01`

---

## 1. Problem Statement & Scope

Owner gameplay and architectural review following `ALPHA-02D` identified four continuity/recovery defects and three misleading UI guidance strings across the multi-season career loop:

1. **Career Replacement Archive Conflict:** Replacing an existing archived career in the default save slot leaves prior-career season archives (`ballgorithm_gm_career_archive_y<N>.json`) on disk, causing the new career's Season N rollover to fail with `Conflicting historical archive already exists`.
2. **Unsigned Rookie Progression UI Block:** `GmCareerHomeScreen` prioritizes human unsigned draft rights ahead of AI rookie signing and treats `unsignedUser == 0` as required for the `Sign Rookies` checklist step, making `Resolve AI Rookie Signing` inaccessible from the Home primary action when the human GM intentionally defers signing a rookie.
3. **Carried & Acquired Draft-Right Accessibility Gap:** `RookieSigningService` and `GmCareerController.signDraftedRookie` already support signing multi-season carried and trade-acquired draft rights (`careerDraftRights` + `carriedUnsignedProspects`), but `GmRookieSigningScreen` only queries `draftExecutionState.selections` and blocks when the current-year draft is incomplete.
4. **Batch Simulation & Incoming Trade Offer Expiration:** `GmCareerController.simulateRegularSeasonBatch` runs all requested rounds without pausing when a genuinely new pending `IncomingTradeOffer` is generated and persisted, allowing offers (which expire after 5 completed rounds or at the Round 55 trade deadline) to expire or close before the player can inspect them.
5. **Misleading UI Guidance:** Three player-facing strings contradict authoritative domain behavior:
   - `GmRookieSigningScreen` claims financial terms are not modeled.
   - `CareerRotationScreen` claims `AUTO` selects starters in roster order.
   - `CareerMarketTab` claims all transactions are closed throughout non-offseason phases.

### Out of Scope
- No changes to simulation engine rules, PRNG draw order, game fingerprints, or valuation/offer-frequency/expiration/trade-limit constants.
- No new player-development system, no additional trading features, and no schema changes without explicit owner approval.

---

## 2. Functional Requirements

### FR-01: Safe Career Replacement and Archive Isolation
- **FR-01.1:** Season archives MUST be isolated per career identity (`careerId`) within a save slot, or prior-career archives MUST be preserved in a non-conflicting career-scoped namespace when a new career replaces the active save.
- **FR-01.2:** Replacing Career A with Career B MUST NOT delete Career A's recoverable archive data as a shortcut, and MUST NOT cause Career B's Season `N` archive write to collide with Career A's Season `N` archive.
- **FR-01.3:** Existing immutable archive guarantees (never overwriting a valid existing archive for the same `(careerId, seasonYear)`) and interrupted-write recovery (`.tmp` / `.bak` / `.corrupt.*` quarantine and digest verification) MUST remain intact.
- **FR-01.4:** Legacy slot-only archives (`ballgorithm_gm_career_archive_y<N>.json`) belonging to an active career MUST remain readable/recoverable (backward-compatible lookup or safe migration).

### FR-02: Independent AI Rookie Signing & Human Unsigned-Right Deferral
- **FR-02.1:** `GmCareerHomeScreen` MUST allow the human GM to resolve pending AI rookie signing decisions (`RookieAiSigningService().pendingRights(career).isNotEmpty`) even when the human franchise retains unsigned draft rights.
- **FR-02.2:** The Home offseason checklist MUST NOT require `unsignedUser == 0` to progress past `Sign Rookies` into `Free Agency`, `Clearance`, and `Tip-Off`.
- **FR-02.3:** Human unsigned draft rights MUST remain deferred and carry forward across offseason phases and into the next season in accordance with `OffseasonReadinessGate` and `SeasonRolloverService`.

### FR-03: Carried and Acquired Draft-Right Signing Access
- **FR-03.1:** `GmRookieSigningScreen` MUST surface both current-year drafted rights (`draftExecutionState.draftRights`) and carried/trade-acquired unsigned draft rights (`careerDraftRights` + `carriedUnsignedProspects`) owned by `career.userFranchiseId`.
- **FR-03.2:** Carried/acquired draft rights MUST remain accessible for signing in `GmRookieSigningScreen` even before the current-year rookie draft has started or completed.
- **FR-03.3:** Signing carried/acquired draft rights MUST reuse `GmCareerController.signDraftedRookie` -> `RookieSigningService.signDraftedRookie` with full contract, roster, and financial validation—no separate rookie-contract system.

### FR-04: Batch Simulation Interruption for Incoming Trade Offers
- **FR-04.1:** When a genuinely new pending `IncomingTradeOffer` is created and durably persisted during `simulateRegularSeasonBatch`, the batch MUST pause cleanly at that completed-round boundary.
- **FR-04.2:** The paused state MUST leave the career durably saved, clear `_batchProgress`, and preserve `_newIncomingTradeOfferIds` so the player can inspect the Trade Inbox.
- **FR-04.3:** Resuming batch simulation (or starting a new batch) while previously seen pending offers remain in the inbox MUST NOT repeatedly interrupt on those same offers; only genuinely new pending offers created in the newly simulated round trigger interruption.
- **FR-04.4:** Previously pending offers, Round 55 trade-deadline offers, batch cancellation, save failures, and `draftRecoveryRequired` states MUST be handled safely without duplicate notifications or lost saves.

### FR-05: Accurate Player-Facing UI Guidance
- **FR-05.1:** Update `GmRookieSigningScreen` copy to reflect that rookie signings model contract years, rookie-scale/salary terms, cap space, and cash validation.
- **FR-05.2:** Update `CareerRotationScreen` `AUTO` copy (and depth-chart disclaimer) to accurately describe `CareerRotationService.automaticFor` (overall-rating ranking by position, or employed head coach philosophy when coaching is enabled) rather than roster-order selection.
- **FR-05.3:** Update `CareerMarketTab` phase-restriction banner to accurately reflect that regular-season trading is open through Round 55 while free agency and draft remain offseason-only (and closed after Round 55 / Play-In / Playoffs).

---

## 3. Non-Negotiable Invariants
- `packages/simulation_core` remains pure Dart, deterministic, offline-first, and free of Flutter/`dart:io` in production code.
- `OffseasonReadinessGate` remains the single authoritative offseason readiness evaluator.
- `RookieSigningService.signDraftedRookie` remains the single authoritative rookie signing service.
- `SeasonArchiveCodec` SHA-256 integrity and `FileGmCareerStorage` atomic temp-then-promote durability remain unbroken.
