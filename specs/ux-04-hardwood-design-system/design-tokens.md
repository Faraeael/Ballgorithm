# Hardwood Design Token Architecture

## 1. Overview
The Hardwood design system extends the existing `HardwoodCommandTokens` (`ThemeExtension`) in [hardwood_command_theme.dart](file:///E:/ballgorithm-career-continuity/lib/theme/hardwood_command_theme.dart) into a three-layer architecture mounted on `ThemeData.extensions` with `NoSplash.splashFactory`:

1. **Layer A — Primitive Tokens** (`lib/theme/hardwood_primitives.dart`):
   - Surfaces: `arenaVoid (#06080D)`, `arenaCanvas (#0A0D14)`, `arenaSurface (#111622)`, `arenaElevated (#182030)`, `arenaHeader (#131A26)`, `arenaHairline (#1E2636)`, `arenaBorderStrong (#2B364B)`.
   - Brand & Accents: `gold500 (#F5A623)`, `gold400 (#FBBF24)`, `gold600 (#D97706)`, `cyan400 (#38BDF8)`, `cyan500 (#0EA5E9)`.
   - Status: `emerald500 (#10B981)`, `amber500 (#F97316)`, `crimson500 (#EF4444)`.
   - Ink: `inkPrimary (#F3F4F6)`, `inkSecondary (#9CA3AF)`, `inkMuted (#7C8EA6)`, `inkDisabled (#526075)`.
   - Spacing (`4dp` grid): `space100 (4)`, `space200 (8)`, `space300 (12)`, `space400 (16)`, `space500 (20)`, `space600 (24)`.
   - Radii: `radiusNone (0)`, `radiusSharp (2)`, `radiusControl (4)`, `radiusSm (4)`, `radiusMd (6)`, `radiusLg (8)`, `radiusPill (999)`.
   - Borders & Touch: `borderHairline (1.0)`, `borderAccent (2.0)`, `borderActiveTab (3.0)`, `touchMin (48.0)`.
   - Motion: `motionFast (90ms)`, `motionStandard (180ms)`, `motionSlow (280ms)`.

2. **Layer B — Semantic Tokens** (`HardwoodCommandTokens` + `HardwoodTypography`):
   - Accessed via `context.tokens` and `context.typeScale`.
   - Includes `bgCanvas`, `bgSurface`, `bgElevated`, `hairlineDivider`, `focusRing`, `accentPrimary`, `accentSecondary`, `teamPrimary`, `teamSecondary`, `statusSuccess*`, `statusWarning*`, `statusDanger*`, `textPrimary`, `textSecondary`, `textMuted`, `textDisabled`.
   - `HardwoodCommandTokens.withFranchise(identity)` updates team accents dynamically while preserving global hierarchy.

3. **Layer C — Component Tokens** (`HardwoodComponentTokens`):
   - Accessed via `context.componentTokens`.
   - Navigation (`navHeight: 62`, `navIndicatorThickness: 3`, `navIconSize: 20`), Matchup (`matchupAccentBar: 2`), Roster (`rosterRowMinHeight: 48`, `rosterHeaderHeight: 36`), Player Header (`playerHeaderAvatarSize: 56`, `playerWatermarkOpacity: 0.09`), Dialog (`dialogMaxWidth: 420`, `dialogAccentBorder: 2`), Progression (`primaryCtaMinHeight: 50`, `secondaryButtonMinHeight: 48`).

4. **Franchise Identity** (`HardwoodFranchiseTheme` + `HardwoodFranchiseCatalog`):
   - Maps all 30 `teamCatalog` entries from `simulation_core` without mutating domain models.
