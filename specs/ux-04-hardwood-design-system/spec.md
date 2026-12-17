# UX-04A Specification — Hardwood Production Design System and Representative Game Artwork

## 1. Purpose
Establish the production **Hardwood** sports-editorial and broadcast-inspired Flutter design system, bundled cross-platform typography, franchise identity architecture, representative original basketball artwork, and an isolated component gallery without replacing existing production screens or modifying simulation/gameplay logic.

## 2. Scope & Boundaries
- **In Scope:**
  - Three-layer `ThemeExtension`-based design token architecture (`HardwoodPrimitives`, `HardwoodCommandTokens`, `HardwoodTypography`, `HardwoodComponentTokens`, `HardwoodFranchiseTheme`).
  - Offline-first bundled SIL OFL 1.1 `Barlow` and `BarlowCondensed` `.ttf` fonts (`assets/fonts/`).
  - Franchise identity mapping aligned to `simulation_core`'s `teamCatalog` (`HardwoodFranchiseCatalog`).
  - Representative procedural vector/CustomPaint basketball artwork (`HardwoodArtwork`).
  - 17 reusable Hardwood UI components + 4-destination `HardwoodBottomNavBar` (`Home`, `My Team`, `Market`, `League`).
  - Isolated `HardwoodDesignGalleryScreen` (illustrative data only, not default production entry point).
  - Responsive (`320x640` through `1280x800`) and genuine `1.0x` vs `1.35x` text-scaling verification.
- **Out of Scope:**
  - Replacing existing production career screens (deferred to UX-04B/UX-04C).
  - Any changes to `simulation_core` gameplay, schema `v35`, or UX-03 automatic offseason preparation.
  - Paid AI image generation.
