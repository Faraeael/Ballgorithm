# ALPHA-03 T03 — Batch Simulation Interruption & Accurate Gameplay Guidance Acceptance

**Date:** 2026-12-14  
**Milestone:** `ALPHA-03` (`specs/alpha-03-career-continuity`)  
**Worktree:** `E:\ballgorithm-career-continuity`  
**Branch:** `feat/alpha-03-career-continuity`  
**Base Commit:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f` (tree `d4f67fdbe8ca5e3faaac9c79eb15bae8627dc3a0`)

---

## 1. Interruption Conditions & Precedence

- **`GmCareerController.simulateRegularSeasonBatch` (`lib/features/career/career_controller.dart`):**
  - After each round's authoritative progression (`RegularSeasonRoundService` + AI trading + incoming trade offer generation/expiration), the resulting career is durably persisted via `_saveCareerState(next, slot)` and published before evaluating interruption.
  - Novelty is computed strictly from stable `IncomingTradeOffer.id`s (`_newIncomingTradeOfferIds(previousOffers, nextOffers)` where `offer.status == IncomingTradeOfferStatus.pending` and `!previousIds.contains(offer.id)`).
  - Zero-offer checkpoints, AI-to-AI trades alone, expired offers, and previously pending offers do **not** trigger interruption.
  - Failed or uncertain durable saves abort via existing controller failure/recovery handling (`draftRecoveryRequired`) and never report a normal incoming-offer pause.
  - Deterministic boundary precedence at a committed round:
    1. `cancelled` (`_batchCancelRequested` -> `BatchSimulationOutcome.cancelled`)
    2. `pausedForIncomingOffers` (when `newOfferCount > 0 && roundsRemaining > 0`)
    3. `phaseBoundaryStopped` (when `next.phase != CareerPhase.regularSeason` or no remaining user regular-season rounds)
    4. `completed` (when `roundsCompleted >= requestedRounds`)

---

## 2. Controller Result, Continuation & Stale-State Guards

- Added `BatchSimulationOutcome` (`completed`, `pausedForIncomingOffers`, `cancelled`, `phaseBoundaryStopped`, `failed`) and `BatchSimulationResult` (`outcome`, `requestedRounds`, `completedRounds`, `remainingRounds`, `currentRound`, `newOfferIds`, `careerId`, `slot`, `errorMessage`).
- `pausedBatchResult` returns `_lastBatchResult` only while `outcome == BatchSimulationOutcome.pausedForIncomingOffers`, `remainingRounds > 0`, and the active career still matches (`career.id`, `activeSlot`, `career.phase == CareerPhase.regularSeason`, and `currentCompletedRegularSeasonRound == paused.currentRound`).
- `resumePausedBatchSimulation()` revalidates `pausedBatchResult`, prevents concurrent execution via `_runCareerCommand`, and invokes `simulateRegularSeasonBatch` for `paused.remainingRounds` from the current authoritative career state.
- `_lastBatchResult` is cleared on `loadCareer`, `startCareer`, `clearCareer`, `restoreReplacedCareer`, and `importCareerBundle`.
- Continuation state is intentionally in-memory only (no schema v33 migration); persisted `IncomingTradeOffer`s remain discoverable in the Trade Inbox after application restart.
- Single-round simulation (`simulateNextRegularSeasonRound`) retains its existing behavior.

---

## 3. Player-Facing Pause UI & Round 55 Handling

- **`CareerHomeScreen` (`lib/features/career/career_home_screen.dart`):**
  - When `controller.pausedBatchResult != null`, `_buildNextActionHero` displays `_buildBatchPausedCard` (`ValueKey('home-batch-paused-card')`) showing:
    - Simulation paused title with new pending offer count
    - Completed rounds, remaining rounds, and current completed season round
    - `Open Trade Inbox` (`ValueKey('batch-pause-open-inbox')`) — opening/closing the inbox does not auto-resume
    - `Resume Simulation` (`ValueKey('batch-pause-resume')`) — explicitly resumes remaining rounds without forcing offer resolution
- **Round 55 Trade Deadline:**
  - When Round 55 (`AutonomousTradeMarketContext.approvedCheckpoints`) produces new incoming offers during a batch, Round 55 is persisted, the batch pauses with offers actionable, and Round 56 does not start until explicit resume (at which point Round 56 closes the regular-season trade window and expires unresolved offers per `CareerTradeWindowPolicy`).

---

## 4. Corrected UI Guidance

1. **Automatic Rotation (`lib/features/career/career_rotation_screen.dart`):**
   - **Old:** Claimed AUTO selected starters `"in roster order"` / `"uses the default lineup"`.
   - **New:** Accurately states that AUTO selects starters and a balanced nine-player rotation by overall rating at each position, influenced by an employed head coach's philosophy when coaching is active.
2. **Market Trade-Window Banner (`lib/features/career/career_market_tab.dart`):**
   - **Old:** Blanket statement `"Transactions are closed during ... Complete the season to reopen offseason transactions."`
   - **New:** Driven by `CareerTradeWindowPolicy.evaluate(career)` — accurately distinguishes open regular-season trading through Round 55 (`roundsRemaining` until deadline), post-Round-55 trade deadline closed (while Play-In/Playoffs/offseason rules govern other activity), and Play-In/Playoff closure.
3. **Rookie Signing Financial Copy:** Already updated in T02 (`lib/features/career/rookie_signing_screen.dart`).

---

## 5. Focused Validation Results

All commands executed in `E:\ballgorithm-career-continuity` (with `NO_PROXY=127.0.0.1,localhost` for `flutter test`):

| Command | Result | Scope |
|---|---|---|
| `dart format --set-exit-if-changed ...` & `flutter analyze --no-pub ...` (7 T03 source & test files) | **PASS** (0 changed, 0 issues) | Clean formatting and static analysis. |
| `flutter test --no-pub test/alpha_03_t00_reproduction_test.dart` | **PASS (4/4)** | All 4 original T00 defect reproductions converted to passing regressions (T01 archive isolation, T02 AI rookie/deferral, T02 carried/acquired rights, T03 Round 10 batch pause -> Trade Inbox -> resume to Round 15). |
| `flutter test --no-pub -j 1 test/alpha_03_t03_batch_interruption_test.dart test/m010_t02_rotation_controller_test.dart test/m010_t03_rotation_editor_test.dart` | **PASS (19/19)** | T03 batch interruption & UI copy (5/5), rotation controller (4/4), rotation editor including updated AUTO copy check (10/10). |
| `flutter test --no-pub -j 1 test/m009_ux_t01c_batch_sim_and_history_test.dart test/alpha_02d_t04_trade_inbox_test.dart` | **PASS (14/14)** | Existing batch simulation, history, and Trade Inbox UI regressions. |
| `dart test test/career/alpha_02a_regular_season_trade_test.dart` (in `packages/simulation_core`) | **PASS (6/6)** | Authoritative Round 55 trade window & Round 56 deadline closure. |

Full `simulation_core` and Flutter regression suites were **NOT RUN** per T03 scope.
