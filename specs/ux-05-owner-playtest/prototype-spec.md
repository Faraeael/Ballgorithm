# UX-05 — Mobile Usability Prototype Specification

Status: **PROTOTYPE / OWNER VISUAL APPROVAL GATE** (no production UX routes modified).

## 1. Franchise Preview Prototype (T02)
- Preserve canonical `HardwoodFranchiseLogo` and franchise accent palette from `HardwoodFranchiseCatalog`.
- Display a compact, clearly labeled **Franchise Snapshot** strip using authoritative `CareerSetupResult` data only: **Avg OVR**, **Top 5 Avg**, **Opening Pick**, and **Roster Size** (`12` initial players).
- Add an explicit column header (`PLAYER`, `OVR`) above the 12-player roster list.
- Each player row (`minHeight >= 52dp`) shows:
  - Neutral headshot placeholder (`36px`).
  - Position tag (`PG`/`SG`/`SF`/`PF`/`C`) + full player name (clean `ellipsis` only after generous flex space) + secondary line `Age <N> • <Contract / Role>` (NO hidden `DevelopmentTrajectory`, NO numerical `POT`).
  - Right-aligned clearly labeled `OVR` value + subtle chevron (`Icons.chevron_right`) signaling tappability.
- Tapping any row opens a **read-only Pre-Career Player Dossier** showing headshot, franchise identity, position, age, `OVR`, and all 12 permitted basketball attributes (zero numerical potential, zero trajectory, zero mutations), returning to the exact selected franchise and starting situation.
- Remove the `30-Team Competitive Tiers` section completely.

## 2. Career Home Offseason Roadmap Prototype (T03)
- Replace the wrapping 4-chip `OFFSEASON CHECKLIST` with a **responsive offseason roadmap**:
  - **Narrow mobile (`< 600dp`):** Vertical 4-step timeline using authoritative `OffseasonProgressionResolver` phases (`1. Draft`, `2. Sign Rookies`, `3. Free Agency`, `4. Tip-Off`) with clear visual state (**Completed**, **Current**, **Upcoming**), step summary, and primary CTA for the active phase.
  - **Desktop / wide (`>= 600dp`):** Clean 4-column horizontal stepper where all 4 steps fit on one row with equal width.
- **Hide routine `LEAGUE READINESS (30 TEAMS)` diagnostics** from normal Career Home.
- **Preserve all underlying validation and blockers:** when `OffseasonProgressionResolver` reports a genuine GM blocker (`resolveTeamNeeds`, `repairRotation`, `reviewRookieSignings`, `recoveryRequired`), surface a focused **Action Required** banner with plain-English GM guidance (e.g., *"Complete your roster"*, *"Set a valid rotation"*, *"Resolve rookie signing decisions"*) and a direct navigation button.

## 3. Player Potential Visibility Policy (T04)
- Hide exact numerical `potential` across all normal gameplay surfaces, sort headers, tooltips, and accessibility labels.
- Preserve internal `potential` values, simulation behavior, player-development engine, and save schema `v35` unchanged.
- Preserve existing qualitative `estimatedPotentialGrade` / `estimatedPotentialRange` strictly in Draft / unsigned-prospect scouting contexts.

## 4. Neutral Player Headshot Placeholders (T05)
Two pure-vector local `CustomPainter` alternatives (no paid assets, no external images, no procedural facial attributes):
- **Alternative A — Neutral Basketball Silhouette:** Clean geometric head-and-shoulders jersey silhouette in neutral slate/ivory tones with subtle court-line arc; works on both light and dark franchise backgrounds without competing with franchise logos.
- **Alternative B — Stylized Portrait with Restrained Franchise Accent:** Athletic basketball torso/head silhouette with a subtle franchise-primary collar trim and muted tonal backdrop ring, maintaining restrained contrast so franchise crests remain visually dominant.
