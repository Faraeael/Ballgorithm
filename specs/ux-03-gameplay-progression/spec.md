# UX-03 Specification — Automatic Offseason Preparation & Gameplay Progression Simplification

- **Milestone:** `UX-03`
- **Baseline:** `c2d067e499dbfb57264c7ac9cdd1a1618dcfcf23` (`feat/alpha-05-contract-lifecycle`), schema `v35`
- **Skills Applied:** `game-ui-ux` (interaction flow & phase-aware progression), `impeccable` (cognitive-load reduction & dead-end elimination), `brand` (plain basketball terminology).

## 1. P0 Defect Cause
In `CareerHomeScreen` (`lib/features/career/career_home_screen.dart`), `_buildOffseasonChecklist` marked `Free Agency` complete (`done: rookiesDone && userRosterReady`) and `_buildPrimaryAction` routed to `GmOffseasonClearanceScreen` whenever `userTeam.roster.standardCount >= 14` across all 5 positions, **without checking** `career.freeAgentMarket.status == FreeAgentMarketStatus.marketComplete`. As a result, a franchise with 14+ standard players after rookie signings saw `Free Agency ✓` and was directed to `Offseason Clearance`, which evaluated `OffseasonReadinessGate` -> `offseasonInProgress` (`Both free-agency market rounds are not complete`) with no actionable button.

## 2. Simplified Player-Facing Progression
- **Authoritative Resolver (`OffseasonProgressionResolver`):** Maps `GmCareer` + `recoveryRequired` to `Enter Draft`, `Continue Draft`, `Review Rookie Signings`, `Enter Free Agency`, `Complete Free Agency`, `Resolve Team Needs`, `Update Rotation`, or `Start Season`.
- **4-Step Home Checklist:** `Draft` -> `Sign Rookies` -> `Free Agency` (`freeAgencyComplete` only when `marketComplete`) -> `Tip-Off`. Routine `Clearance` is removed from Home and `CareerMarketTab`.
- **Automated `Start Season` (`GmCareerController.prepareAndStartSeason`):** When all human decisions and human roster/rotation rules are satisfied, tapping `Start Season` automatically executes AI clearance start (`AiContractManagementService.processOpeningOffseasonCheckpoint` + `_grantApprovedExceptions`), AI clearance offer preparation & resolution, AI-only hardship & emergency handling, `markCleared`, regular-season entry, and 82-round schedule generation across durable saved checkpoints.
- **Human Decision Preservation:** Never auto-drafts, auto-signs human rookies/free agents, extends/releases human players, or overwrites manual rotations. Human shortages route to `Resolve Team Needs` with plain-English requirements.
