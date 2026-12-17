# UX-05 — Owner Playtest Audit & Potential Exposure Inventory

- **Source Checkpoint:** `44432030a25b12dd989657b6ddb94c2b77592b30` (`fix(career): prevent schedule ordering dead ends and recover unscheduled seasons`)
- **Save Schema:** `v35` (unchanged)
- **Production UX Changes:** None (prototype & approval gate only)

---

## 1. Owner Feedback Audit (Exact Source Locations)

### A. Franchise Preview (`lib/features/career/career_setup_screens.dart`)
- **Unclear right-hand numerical values:** `CareerLeaguePreviewScreen` (lines `447–464`) renders 12 `HardwoodRosterRow` items with **no column header**. Each row (`hardwood_editorial_components.dart:908–921`) places `overall` (`52px`) and `potential` (`48px`) as two unlabeled numbers on the right.
- **Clipped & hard-to-read mobile player details:** `career_setup_screens.dart:459` packs `'Age ${profile?.age ?? "-"} • ${profile?.trajectory.displayName ?? "-"}'` into `contractSummary` (`flex: 2`, right-aligned), competing with `playerName` (`flex: 3`) and `140px` of fixed columns (`40 + 52 + 48`). On `320–393px` screens, both player names and `Age • Trajectory` truncate aggressively. Additionally, displaying `profile.trajectory.displayName` leaks hidden `DevelopmentTrajectory` before career start.
- **Non-interactive player rows:** `HardwoodRosterRow.onTap` is omitted (`null`) at `career_setup_screens.dart:455–462`, so players cannot be tapped to view a read-only dossier.
- **Unnecessary bottom section:** `career_setup_screens.dart:465–487` renders `30-Team Competitive Tiers` (`Championship Contenders`, `Playoff Teams`, `Play-In Contenders`, `Tanking Teams`), which adds clutter without helping choose a franchise.
- **Authoritative rating sources:** All displayed player ratings trace directly to `player.attributes.overallRating` (`simulation_core`); team-level preview metrics in prototypes use only real derived values from `result.league.teams`, `result.userOpeningDraftPick`, and `result.finances` (no fabricated ratings).

### B. Career Home Offseason Checklist & League Readiness (`lib/features/career/career_home_screen.dart`)
- **Checklist wrapping defect:** `_buildOffseasonChecklist` (`career_home_screen.dart:973–1058`) lays out 4 chips (`1. Draft`, `2. Sign Rookies`, `3. Free Agency`, `4. Tip-Off`) inside a `Wrap`. On `360–393px` mobile widths, items 1–3 sit on line 1 while `4. Tip-Off` wraps alone onto line 2.
- **Routine League Readiness diagnostics:** `career_home_screen.dart:1294–1325` always renders `LEAGUE READINESS (30 TEAMS)` (`X/30 Ready`) during opening offseason even when no human GM blocker exists.

### C. Existing Player Artwork (`lib/features/career/widgets/hardwood_artwork.dart`)
- `HardwoodPlayerPortrait` (`hardwood_artwork.dart:564`) exists for larger editorial headers, but no compact neutral headshot placeholder is integrated into roster rows, Franchise Preview rows, or pre-career dossiers.

---

## 2. Complete Player Potential Exposure Audit (T04)

| Surface / File | Lines | Current Exposure | Classification & UX-05 Action |
|---|---|---|---|
| `career_setup_screens.dart` | `459–461` | Passes `profile?.potential ?? overall` + `trajectory.displayName` to `HardwoodRosterRow` | **EXPOSED (Remove)** — hide numerical potential and hidden trajectory |
| `career_team_tab.dart` | `559–574, 785` | `potentialOf(p)` sort + `HardwoodRosterSortColumn.potential` + `'POT ${profile?.potential}'` | **EXPOSED (Remove)** — remove `POT` column, sort option, and inline text |
| `career_player_profile_screen.dart` | `495` | `_statTile(t, 'Potential', '${profile.potential}')` | **EXPOSED (Remove)** — omit exact numerical `Potential` tile |
| `offseason_overview_screen.dart` | `505` | `'POT ${profile?.potential ?? "-"}'` for signed rookies | **EXPOSED (Remove)** — hide numerical potential |
| `hardwood_editorial_components.dart` | `681, 754–759, 825, 919` | `HardwoodRosterSortColumn.potential`, `POT` header, `HardwoodRosterRow.potential` | **EXPOSED (Remove)** — remove from shared roster header/row |
| `hardwood_design_gallery_screen.dart` | `301, 310, 319` | Demo rows pass `potential: 75/81/68` | **EXPOSED (Update)** — align with hidden-potential row |
| `draft_board_screen.dart` | `193–194, 946, 1197, 1200` | `Est. POT: ${estimatedPotentialGrade} (${estimatedPotentialRange})` | **PERMITTED (Preserve)** — qualitative public scouting |
| `career_player_profile_screen.dart` | `523–524` | `'Scouted Potential'` (`estimatedPotentialGrade` + range) for unsigned prospects | **PERMITTED (Preserve)** — qualitative public scouting |
| `rookie_signing_screen.dart` | `388–389` | `Est. POT: ${estimatedPotentialGrade} (${estimatedPotentialRange})` | **PERMITTED (Preserve)** — qualitative public scouting |
| `career_trade_screen.dart` | `310, 312` | `public grade ${estimatedPotentialGrade}` | **PERMITTED (Preserve)** — qualitative public scouting |
| `league_readiness_screen.dart` | `441–442` | `Est. POT ${estimatedPotentialGrade} (${estimatedPotentialRange})` | **PERMITTED (Preserve)** — qualitative public scouting |
| `offseason_overview_screen.dart` | `506` | `Est. ${rookie.estimatedPotentialGrade}` (unsigned rookies) | **PERMITTED (Preserve)** — qualitative public scouting |
| `career_rotation_screen.dart` | — | None | **CLEAN (Preserve)** |
| `free_agents_screen.dart` | — | None | **CLEAN (Preserve)** |
| `player_development_report_screen.dart` | `30` | Explicitly omits hidden `potential`, `trajectory`, `isBreakout` | **CLEAN (Preserve)** |

---

## 3. Player Headshot Integration Inventory (T05)

1. **Franchise Preview (`CareerLeaguePreviewScreen`):** `36px` circular/rounded-square neutral headshot in each player row.
2. **Pre-Career & Active Player Dossier (`CareerPlayerProfileScreen`):** `72px` portrait header paired with franchise crest and OVR badge.
3. **Roster Management (`CareerTeamTab`):** `32px` compact headshot left of player name/position, preserving existing row height (`>=48dp`) and column alignment.
4. **Rotation Editor (`CareerRotationScreen`):** Optional `28–32px` headshot or preserved compact row geometry without displacing starter/minute controls.
5. **Free Agency & Trade Center (`FreeAgentsScreen`, `CareerTradeScreen`, `TradeInboxScreen`):** `32px` headshot on player cards (deferred to post-approval integration pass).
