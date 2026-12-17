# UX-03 Architecture — Offseason Progression & Durable Preparation

## 1. Domain Layer (`packages/simulation_core`)
- **`OffseasonProgressionResolver` (`lib/src/career/offseason_progression_resolver.dart`):**
  - Pure, read-only evaluator returning `OffseasonProgressionState` (`OffseasonNextActionKind`, `badgeLabel`, `statusRight`, `description`, `ctaLabel`, `draftComplete`, `rookieSigningsComplete`, `freeAgencyComplete`, `humanStandardMissing`, `humanMissingPositions`, `readyToStartSeason`).
  - Enforces `freeAgentMarket.status == FreeAgentMarketStatus.marketComplete && roundNumber == 2 && completedRounds == 2` before `freeAgencyComplete == true`.

## 2. Controller Layer (`lib/features/career/career_controller.dart`)
- **`GmCareerController.prepareAndStartSeason`:**
  - Executes inside `_runCareerCommand(action: 'start season', ...)` (exclusive command lock + `draftRecoveryRequired` fencing).
  - Pre-validates `OffseasonProgressionResolver.evaluate(current).readyToStartSeason` before any state mutation.
  - Emits truthful `preparationStatus` (`'Preparing the league for tip-off...'`, `'Finalizing team rosters...'`, `'Verifying league readiness...'`, `'Generating the season schedule...'`) with event-loop yields (`Future<void>.delayed(Duration.zero)`).
  - Persists each completed stage atomically via `_saveCareerState`, so interrupted/failed writes trigger `draftRecoveryRequired` and reload resumes cleanly from the last committed stage without replaying AI contract checkpoints or duplicating signings/liabilities.

## 3. UI Layer (`lib/features/career/`)
- **`CareerHomeScreen`:** Uses `OffseasonProgressionResolver` for both `_buildPrimaryAction` and `_buildOffseasonChecklist`; shows `Start Season` / `'Preparing...'` with duplicate-tap protection.
- **`CareerMarketTab`:** Removed routine `Offseason Clearance & Readiness` card (`market-open-clearance`).
- **`GmOffseasonClearanceScreen`:** Retitled `Team Needs & Season Readiness`; replaced raw `readiness.status.name` (`offseasonInProgress`) and diagnostic counters with plain-English headlines and a `Return to Home` escape button when offseason steps remain.
