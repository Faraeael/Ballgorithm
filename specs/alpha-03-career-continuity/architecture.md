# ALPHA-03 — Architecture & Design Recommendations

**Milestone:** `ALPHA-03` (Career-Loop Continuity and Recovery)  
**Baseline:** `b1b599c86cd6c1d326e02daa272b3d611045cb6f`

---

## 1. Safe Career Replacement & Archive Isolation (`career_storage.dart`, `career_setup_screens.dart`, `career_controller.dart`)

### Current Behavior & Root Cause
- `GmCareer.fromSetupResult` generates a unique `career.id` (`'career-${seed}-${teamId}-${timestampMs}'`).
- `FileGmCareerStorage.resolveArchivePath(seasonYear, slot)` resolves to `ballgorithm_gm_career_archive_y$seasonYear.json` (or `ballgorithm_gm_career_${slot}_archive_y$seasonYear.json`)—keyed only by `(slot, seasonYear)`, ignoring `careerId`.
- `InMemoryGmCareerStorage._archives` is keyed by `(slot, seasonYear)` only.
- `CareerLeaguePreviewScreen._handleStartCareer` and `GmCareerController.startCareer` overwrite the active save (`storage.write(...)`) without isolating or archiving prior-career data, leaving Career A's `y1` archive in the shared slot namespace. When Career B finishes Year 1, `writeArchive` rejects Career B's `y1` archive as conflicting with Career A's `y1` archive.

### Recommended Architecture
1. **Career-Scoped Archive Namespace:**
   - Add an optional `String? careerId` (or derive/require `careerId` from the caller/active career) to `GmCareerArchiveStorage.writeArchive`, `readArchive`, `hasArchive`, and `clearArchives` (preserving backward-compatible default behavior when `careerId == null` or reading legacy slot-only paths as fallback).
   - Sanitize `careerId` with a strict filename-safe pattern (e.g., `^[a-zA-Z0-9_-]+$`, or hash/normalize if needed) and resolve career-scoped archive files to:
     - `slot == 'default'`: `ballgorithm_gm_career_${careerId}_archive_y$seasonYear.json`
     - `slot != 'default'`: `ballgorithm_gm_career_${slot}_${careerId}_archive_y$seasonYear.json`
   - In `InMemoryGmCareerStorage`, key `_archives` by `(slot, careerId ?? '', seasonYear)` (with fallback check on `(slot, '', seasonYear)` for legacy callers).
2. **Preserve Recoverable Old Career Data on Replacement:**
   - Before overwriting an existing active save in `startCareer` / `_handleStartCareer`, optionally snapshot/preserve the replaced active save (e.g., `ballgorithm_gm_career_${slot}_replaced_${oldCareerId}.json` or `.bak` retention) OR leave Career A's career-scoped archives intact on disk under Career A's `careerId` namespace so Career A's historical archives are never deleted and never collide with Career B.
   - `clear({slot})` continues to clear the active slot; `clearArchives` can target a specific `careerId` or all archives for `slot` when explicit reset is requested.
3. **Immutable Archive & Interrupted-Write Guarantees:**
   - Within `(slot, careerId, seasonYear)`, `writeArchive` preserves identical idempotency (same digest -> no-op), conflict rejection (different digest for same `careerId` + `seasonYear` -> `GmCareerStorageException`), `.tmp` staging + flush + SHA-256 verification, and `.corrupt.<stamp>` quarantine.
   - Backward-compatible `readArchive` checks career-scoped path first, then falls back to legacy `(slot, seasonYear)` path if `careerId` matches the legacy archive's embedded `careerId`.
4. **Owner Decision Needed:** Confirm whether `GmCareerArchiveStorage` should add `String? careerId` (non-breaking default `null`, passed by `GmCareerController`) vs. requiring `careerId` on all archive calls, and whether replacing an active save should also archive/backup the replaced active `GmCareer` JSON file alongside its season archives.

---

## 2. Independent AI Rookie Signing & Human Unsigned-Right Deferral (`career_home_screen.dart`)

### Current Behavior & Root Cause
- `OffseasonReadinessGate.evaluate` checks `RookieAiSigningService().pendingRights(career).isNotEmpty` and does **not** require `unsignedUser == 0`.
- `GmCareerHomeScreen._buildPrimaryAction` checks `if (unsignedUser > 0)` **before** `if (const RookieAiSigningService().pendingRights(career).isNotEmpty)`.
- `GmCareerHomeScreen._buildOffseasonChecklist` sets `rookiesDone = draftDone && unsignedUser == 0`.

### Recommended Architecture
1. **Unblock AI Rookie Signing on Home:**
   - When `RookieAiSigningService().pendingRights(career).isNotEmpty`, expose `Resolve AI Rookie Signing` as the Home primary action (or show it alongside a secondary `Manage Rookie Signing ($unsignedUser Unsigned)` action) so AI rookie decisions are never blocked by deferred human rights.
   - Once AI rookie signing is resolved, Home primary action advances to Free Agency / Clearance / Tip-Off based on `OffseasonReadinessGate` and `career.userTeam.roster`, while keeping `Manage Rookie Signing` accessible from the Roster/Offseason actions when `unsignedUser > 0` or carried rights exist.
2. **Offseason Checklist Alignment:**
   - Update `rookiesDone` in `_buildOffseasonChecklist` to `draftDone && const RookieAiSigningService().pendingRights(career).isEmpty` (matching `OffseasonReadinessGate`), optionally displaying `($unsignedUser deferred)` as informational status without gating `Free Agency` or `Clearance`.

---

## 3. Carried & Acquired Draft-Right Signing Access (`rookie_signing_screen.dart`, `gm_career.dart` / UI helper)

### Current Behavior & Root Cause
- `RookieSigningService.signDraftedRookie` already handles both `draftExecutionState.draftRights` (current-year) and `career.careerDraftRights` + `career.carriedUnsignedProspects` (prior-year carried or trade-acquired rights).
- `GmRookieSigningScreen` exits early if `!career.draftExecutionState.isCompleted` and only lists `draftExecutionState.selections`.

### Recommended Architecture
1. **Reuse Authoritative Signing Service:**
   - Keep `RookieSigningService.signDraftedRookie` and `GmCareerController.signDraftedRookie` unchanged as the single authoritative signing path.
2. **Surface Carried & Acquired Rights in `GmRookieSigningScreen`:**
   - Build a unified view-model list of human-owned signable rights:
     - **Carried / Acquired Rights:** entries in `career.careerDraftRights.values` where `owningTeamId == career.userFranchiseId` and `!career.rookieSigningLedger.isSigned(prospectId)`, paired with `career.carriedUnsignedProspects[prospectId.value]`.
     - **Current-Year Drafted Rights:** entries in `career.draftExecutionState.selections` (when `draft.isCompleted`) where `draft.draftRights[selection.prospectId.value]?.owningTeamId == career.userFranchiseId`.
   - Allow `GmRookieSigningScreen` to open and display carried/acquired rights even when `draftExecutionState.isCompleted == false` (showing a note that current-year draft prospects will appear after the draft completes).
   - Update `_RookieSigningSheet` to accept a lightweight prospect summary (`PlayerId`, name, `Position`, age, `overallRating`, `potentialGrade`, `draftSeasonYear`, `overallPick`) so both current-year and carried/acquired prospects share the exact same signing sheet and `controller.signDraftedRookie(...)` call.

---

## 4. Batch Simulation Interruption Policy for Incoming Trade Offers (`career_controller.dart`, `career_home_screen.dart`)

### Current Behavior & Root Cause
- `GmCareerController._saveCareerState` already detects newly created pending offers (`offer.isPending && !previousIds.contains(offer.id)`) and adds them to `_newIncomingTradeOfferIds`.
- `GmCareerController.simulateRegularSeasonBatch` loops `round = expectedStartRound .. targetRound` without checking if `_saveCareerState` detected any new pending incoming offer in that round.

### Recommended Architecture & Interruption Policy
1. **Minimal Interruption Policy (for Owner Review):**
   - At the end of each simulated round in `simulateRegularSeasonBatch`, **after** `_saveCareerState(next, slot)` succeeds durably:
     - Check whether `next` introduced any **genuinely new** pending `IncomingTradeOffer` compared to `current` (`offer.isPending && !previousOfferIds.contains(offer.id)`).
     - If yes: pause the batch cleanly at that completed-round boundary (`break;` out of the round loop).
   - **Why check per-round delta (`next` vs `current`) instead of `_newIncomingTradeOfferIds.isNotEmpty`:**
     - If a player inspects or ignores a pending offer from Round 20 and clicks "Resume / Simulate 10 Rounds" at Round 21, that previously pending offer is already in `current.incomingTradeOffers`—it will **not** re-trigger interruption at Round 21.
     - Only genuinely new offers created in the newly simulated round interrupt the batch.
2. **Edge-Case Guarantees:**
   - **Existing batch cancellation:** `_batchCancelRequested` continues to break at the next round boundary; if both cancel and a new offer occur on the same round, the batch stops cleanly at that round with the save persisted.
   - **Duplicate notification prevention:** `_newIncomingTradeOfferIds` is a `Set<String>`, and `previousIds` prevents re-adding already-known offer IDs.
   - **Round 55 offers:** At Round 55 (`completedRounds == 55`), if an offer is generated, pausing at Round 55 gives the player an immediate opportunity to inspect/respond before Round 56 closes the trade window.
   - **Save failures & `draftRecoveryRequired`:** Because interruption is evaluated **after** `await _saveCareerState(next, slot)`, a `storage.write` failure throws before interruption, sets `_draftRecoveryRequired = true`, and aborts the batch without advancing `_career`.
3. **UI Feedback:**
   - Surface a clear paused/notification banner or status on `GmCareerHomeScreen` when `controller.newIncomingTradeOfferIds.isNotEmpty` after a batch stops early, with a direct link to the Trade Inbox and option to resume simulation.

---

## 5. Accurate Player-Facing UI Guidance

| Location | Current Text | Actual Authoritative Behavior | Recommended Replacement |
|---|---|---|---|
| `lib/features/career/rookie_signing_screen.dart:110-111` | `'Unsigned draft rights occupy no roster slots. Financial terms are not modeled in this build.'` | `RookieSigningService` models contract duration, rookie salary/scale, cap room, and cash validation via `FinancialTransactionService`. | `'Unsigned draft rights occupy no roster slots. Signing a rookie applies rookie-scale salary, cap, and cash rules.'` |
| `lib/features/career/career_rotation_screen.dart:813-822` & `1607-1609` | `'AUTO uses the default lineup (first standard player at each natural position, in roster order) and the balanced nine-player rotation — the same rules as every AI team.'` / `'...uses starters, targets and roster order.'` | `CareerRotationService.automaticFor` ranks eligible standard players by `overallRating` descending (tie-broken by `player.id`), or uses the employed head coach's philosophy when coaching is enabled. | `'AUTO selects starters and a balanced nine-player rotation by overall rating at each position (or your head coach\'s philosophy when coaching is enabled).'` / `'Reserve order here does not control substitutions: the simulator uses starters, minute targets, and overall-rating rotation rules.'` |
| `lib/features/career/career_market_tab.dart:54-56` | `'Transactions are closed during ${CareerUiLabels.phaseName(career.phase)}. Draft results and the free-agent pool remain available in read-only mode until Year ${career.currentYear + 1} Offseason.'` | Regular-season trading is open during `CareerPhase.regularSeason` through Round 55 (`CareerTradeWindowPolicy`); only draft/free-agency signings (and post-Round-55 / Play-In / Playoff trades) are closed. | When `career.phase == CareerPhase.regularSeason` and trade window is open: `'Regular-season trading is open through Round 55. Free agency and the rookie draft remain in read-only mode until Year ${career.currentYear + 1} Offseason.'` Otherwise: `'Offseason signings and trades are closed during ${CareerUiLabels.phaseName(career.phase)}. Draft results and the free-agent pool remain available in read-only mode until Year ${career.currentYear + 1} Offseason.'` |
