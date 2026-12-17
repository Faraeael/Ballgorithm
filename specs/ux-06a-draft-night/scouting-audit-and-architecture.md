# UX-06A — Scouting System Audit & Future Architecture Proposal (T03 & T04)

## 1. Current Production Scouting Audit (T03)

Audited directly against `packages/simulation_core/lib/src/models/public_prospect_scouting_view.dart`, `draft_board_screen.dart`, `rookie_signing_screen.dart`, and `career_player_profile_screen.dart`:

- **What Exists Today:**
  - `PublicProspectScoutingView` exposes `id`, `firstName`, `lastName`, `position`, `age`, **all 12 exact `PlayerAttributes`**, exact `overallRating`, `projectedRank`, qualitative `estimatedPotentialGrade` (`A+`..`D`), and `estimatedPotentialRange` (e.g., `83–89`).
  - Strictly omits true hidden `potential` and `DevelopmentTrajectory` across Draft Board, Rookie Signing, Unsigned Draft Rights, and `DraftProspectPlayerDossier`.
- **What Does NOT Exist Today:**
  - Per-prospect scouting progress: **Not implemented.**
  - Per-attribute discovery / `?` masking: **Not implemented.**
  - Scouting assignments: **Not implemented.**
  - Scouting staff: **Not implemented.**
  - Scouting budgets: **Not implemented.**
  - Persistent scouting reports: **Not implemented.**
  - Pre-offseason / regular-season scouting: **Not implemented.**

*(Note: All Unscouted / Partially Scouted / Fully Scouted screens in UX-06A are explicitly marked prototype-only fixtures and do not fabricate production scouting progress.)*

---

## 2. Proposed Future Scouting Architecture (T04 — Design Only)

### A. Domain Model (Future Schema Increment, Pure Dart in `simulation_core`)
- `ProspectScoutingRecord` (persisted per `(careerId, draftYear, prospectId)`):
  - `int scoutingPointsInvested` (`0..100`)
  - `Set<PlayerAttributeKey> revealedAttributes` (subset of the 12 `PlayerAttributes` keys)
  - `bool overallRevealed`
  - `bool potentialGradeRevealed`
- `ScoutingVisibilityProjection` (pure read-only view returned to Flutter UI):
  - Exposes `Map<PlayerAttributeKey, int?>` (`null` -> rendered as `?` with empty/unfilled bar).
  - Exposes `int? estimatedOverall` (`null` -> `?`) and `String? qualitativePotentialGrade` (`null` -> `?`).
  - **Anti-leakage contract:** Unrevealed attributes are `null` at the projection boundary before reaching Flutter; sorting, filtering, tooltips, and accessibility semantics operate ONLY on `ScoutingVisibilityProjection` and can never infer hidden values.
  - True internal `potential` and `DevelopmentTrajectory` remain permanently excluded even at 100% scouted.

### B. Three Progressive Visibility States
1. **Unscouted (`0%`):** Name, position, age, and consensus rank visible; all 12 attributes display `?` with empty bar tracks; estimated rating and qualitative `POT` display `?`.
2. **Partially Scouted (`1–99%`):** Revealed subset of attributes (e.g., 5–6 attributes unlocked deterministically via seeded scouting discovery order) display values and bars; unrevealed attributes remain `?` with empty bars; qualitative `POT` may unlock at mid-tier threshold.
3. **Fully Scouted (`100%`):** All 12 attributes, permitted estimated rating, and qualitative `POT` grade visible; exact internal potential and trajectory remain hidden.

### C. Future Gameplay Hooks (Deferred)
- Pre-offseason & regular-season scouting point pool (with optional future scouting staff / budget modifiers) allocated by the GM to specific prospects before Draft Night, persisted atomically alongside `GmCareer`.
