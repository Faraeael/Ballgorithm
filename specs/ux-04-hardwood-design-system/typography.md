# Hardwood Typography Specification

## 1. Selected Font Pairing & License
- **Display / Headlines / High-Impact Numerals:** `BarlowCondensed` (weights 400, 500, 600, 700, 800)
- **Body / UI / Compact Tabular Data:** `Barlow` (weights 400, 500, 600, 700, 800)
- **Source & License:** Official `jpt/barlow` repository (`https://github.com/jpt/barlow`), licensed under **SIL Open Font License, Version 1.1 (`OFL-1.1`)**, bundled directly in `assets/fonts/` (`OFL.txt` included) and declared in `pubspec.yaml`.
- **Cross-Platform & Offline Guarantee:** No reliance on Windows `Bahnschrift Condensed` / `Segoe UI` or runtime network font fetching (`google_fonts` not added). Identical rendering on Android, Windows, and headless Flutter tests (`FontLoader`).
- **Tabular Numerals:** `FontFeature.tabularFigures()` enabled on `overallRating`, `largeStatistic`, `tableData`, and `secondaryLabel`.

## 2. Semantic Roles (`HardwoodTypography`)
| Role | Family | Size | Weight | Notes |
|---|---|---|---|---|
| `gameWordmark` | `BarlowCondensed` | 34 | 800 | `BALLGORITHM` lockup |
| `sportsHeadline` | `BarlowCondensed` | 24 | 800 | Broadcast section/hero headlines |
| `screenTitle` | `BarlowCondensed` | 20 | 800 | Franchise header & dialog titles |
| `playerName` | `Barlow` | 20 | 800 | Player profile header name |
| `sectionHeading` | `BarlowCondensed` | 15 | 700 | Section headers |
| `overallRating` | `BarlowCondensed` | 32 | 800 | Tabular numerals |
| `largeStatistic` | `BarlowCondensed` | 22 | 700 | Tabular numerals |
| `tableData` | `Barlow` | 13 | 600 | Tabular numerals |
| `bodyText` | `Barlow` | 14 | 400 | Line height 1.38 |
| `buttonLabel` | `BarlowCondensed` | 15.5 | 800 | Primary CTA label |
| `secondaryLabel` | `Barlow` | 12 | 500 | Tabular numerals |
