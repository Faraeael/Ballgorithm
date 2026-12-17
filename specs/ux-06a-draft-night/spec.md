# UX-06A — Simplified Draft Night Prototype Specification

- **Status:** **PROTOTYPE / OWNER VISUAL APPROVAL GATE** (no production Draft route replacement, no schema changes, no commit/push)
- **Baseline:** `feat/alpha-05-contract-lifecycle` @ `62c2c8debb6bd82a16edf6672c127437edb95943` (tree `9c9e35f8a9466e7de443f445ad2ee2a6483b22a0`, schema `v35`)
- **Skills Applied:** `game-ui-ux` (anchor/container layout, safe areas, stack navigation, event-driven HUD), `flutter-custom-design-system` (`ThemeExtension` tokens via `context.tokens` / `context.typeScale`, `AppPressable` + `NoSplash`, zero stock Material chrome), `impeccable` v4.1.3 (`Operate` mode: scanability, consistency, restrained craft, bounded verification).
- **Hardwood Components Reused:** `buildHardwoodCommandTheme`, `HardwoodCommandTokens`, `HardwoodComponentTokens`, `HardwoodFranchiseCatalog`, `HardwoodFranchiseLogo`, `HardwoodPlayerHeadshot`, `HardwoodRatingValue`, `HardwoodPrimaryCta`, `AppPressable`, bundled `Barlow` & `BarlowCondensed` typography.

---

## 1. Two-Screen Architecture (Supersedes Broadcast / War Room Concepts)

### Screen 1: Main Draft Screen
- **Compact Header:** Displays only `Draft Night`, current round (`Round 1` / `Round 2`), current pick (`Pick #N`), franchise on the clock (`HardwoodFranchiseLogo` + name), and optional countdown timer (`02:00` / `01:00` when enabled) with Pause/Resume control.
- **Ordered Draft List (All 60 Picks Across Rounds 1–2):**
  - **Before selection:** Pick number (`#1`), `HardwoodFranchiseLogo`, franchise name, and `Trade` button (`Trade Pick` for unexercised pick).
  - **After selection (same row updates in-place):** Pick number, `HardwoodFranchiseLogo` + franchise abbreviation/name, `HardwoodPlayerHeadshot` (with selecting team's franchise accent), selected player name, and `Trade` button (`Trade Rights` for already-selected rookie rights).
  - **Active pick highlight:** Subtle gold border + tinted surface using existing `t.accentPrimaryTint` / `t.borderActive` tokens; auto-scrolls into view while preserving manual scroll.
  - **Trade Entry Semantics:** Clearly distinguishes (a) trading for an unexercised pick, (b) trading for an already-selected player's draft rights, and (c) negotiating with a franchise over other eligible assets. Never implies an exercised pick remains tradable as an unexercised pick. Prototype trade button opens a non-mutating trade-context sheet only.
- **Sticky Bottom Primary Controls:**
  - **When Human Owns Active Pick:** `Select Player` (primary gold CTA) + `Pause/Resume Clock` (when timer enabled). Simulation controls never silently skip a human pick.
  - **When AI Owns Active Pick:** `Simulate Next Pick` + `Simulate to My Pick` + `Pause/Resume Clock` (when timer enabled). `Select Player` is disabled/hidden.
- **Desktop Adaptation (`>= 900dp`):** Same simple two-pane layout — ordered pick list on the left, active-pick header + controls + selected-pick summary on the right (no competing broadcast dashboard).

### Screen 2: Select Player Screen
- Opened from `Select Player` on the Main Draft Screen.
- **Scrollable Available Prospects List:**
  - Each row (`minHeight >= 56dp`): neutral `HardwoodPlayerHeadshot`, full name, position, age, permitted estimated rating (`OVR` or `?` if unscouted), and qualitative `POT` grade (`A+`, `A`, `B+`, or `?` if unscouted — **never** numerical potential or numerical potential ranges).
  - Position filter chips (`ALL`, `PG`, `SG`, `SF`, `PF`, `C`) and sorting strictly by GM-visible fields (Projected Rank, Position, Age, Name — never hidden internal potential or unrevealed attributes).
- **Prospect Detail Panel (on tap — does NOT immediately draft):**
  - Displays neutral `HardwoodPlayerHeadshot`, full name, position, age, permitted scouting rating, qualitative `POT` grade, and all 12 basketball attributes (supporting Unscouted `?`, Partially Scouted, and Fully Scouted visual states).
  - Explicit `Draft Player` CTA (returns to Main Draft Screen in future production integration).
