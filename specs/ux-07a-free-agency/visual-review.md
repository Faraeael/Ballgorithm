# UX-07A Visual Review

Status: rendered and inspected; prototype-only visual review complete. Not production acceptance or owner approval.

## Reference availability

Superseded by UX-07A-R1 below: the five reference files were later supplied and opened. The UX-07A pass itself was made without them.

Existing accepted Hardwood evidence was inspected before prototype work:

- `E:\ballgorithm-releases\UX-05B\04-production-career-home-roadmap.png`
- `E:\ballgorithm-releases\UX-05B\09-production-free-agent-neutral-headshot.png`

These establish the product system, not substitute references.

## Skills and critique workflows applied

- Game UI/UX: hierarchical GM decisions, compact mobile market rows, safe-area anchoring, scrollable content, contextual profile/offer actions, text/icon statuses and touch targets.
- Flutter Custom Design System: `HardwoodCommandTheme` extensions/tokens, Barlow fonts, franchise catalog/logo, neutral headshot, rating, section heading, primary CTA, `AppPressable` and Material icons. No new production components or assets.
- Impeccable v4.1.3 Operate: manually applied audit, adapt, normalize, critique and polish workflows to rendered routes. Normalize pass grouped CU values, corrected singular-year labels and kept the shared offers scenario arithmetically consistent. Critique/polish separated desktop negotiation into two columns and preserved mobile scrolling. Native browser automation was unavailable; PNG inspection was used instead.
- Ponytail: shared one test-only session and reused current design components; no production abstraction or duplicated trade-like UI.
- Caveman: concise, non-instructional player-facing labels; no long tutorial prose.
- Additional installed skills read/applied: `ui-ux-pro-max`, `design-system`, `investigate-first`, `verify-and-stop`.

## Render and inspect

- Output: `E:\ballgorithm-releases\UX-07A\`.
- 45 nonempty PNGs: all 33 required screens, four current-engine alternatives and eight review sheets. The passing capture test checks all filenames and sizes.
- Opened and visually inspected all 45 actual PNGs, including production routes, responsive variants and review sheets. Inventory: `screenshot-inventory.md`.
- Capture uses Flutter widget rendering and loads the app `FontManifest.json`; this avoids Ahem text and missing Material icon glyphs in test captures.
- Responsive cases: 320×640, 360×800, 393×852, 412×915 and 1280×800. Text scale 1.0, 1.25 and 1.5 exercised. No widget exceptions/overflow reported by the prototype cases.

## Critique and refinement

1. First render exposed Ahem/empty Material glyphs. Test harness now loads bundled Barlow and MaterialIcons before rendering.
2. Early financial warning paired `$18,500` capacity with unrelated offer cards. Target warning now uses the exact three illustrative offers: `12,500 + 9,200 + 7,800 = 29,500 CU`; `18,500 − 29,500 = −11,000 CU`. Current engine limits are disclosed.
3. Annual values now use grouped CU formatting; one-year labels use singular form.
4. Long List names now wrap to two lines instead of truncating after one.
5. Desktop negotiation now uses a constrained two-column player/request and offer/summary layout, verified at 1280×800.
6. Replaced unsupported arrow text in the target round sheet with explicit `Next:` copy.
7. Career Home shortage/readiness actions say “Review”; they do not imply target fixtures execute recovery or start a season.

Final renders retain dark Hardwood surfaces, Barlow hierarchy, canonical franchise artwork, neutral existing headshots, gold OVR/primary actions and cyan interaction/status accents. Card/List share query, filters, sort, shortlist and market offset. No generic dashboard chrome, new brand mark, external portraits, gradients/glow or oversized broadcast graphics.

## Remaining visual findings and limits

- The supplied Reference A–E binaries were unavailable. Visual direction follows only their written descriptions; no direct fidelity claim.
- Existing `GmLeagueMarketSummaryScreen` production capture displays `→` as unsupported glyph boxes in the test render (`lib/features/career/league_market_summary_screen.dart`, acquisition row). Production edits are not authorized here; UX-07B should replace it with a supported icon or text separator.
- Existing production pending-offer heading has low contrast on its dark surface in `GmFreeAgentsScreen`; production edits are outside scope.
- `HardwoodPlayerHeadshot` draws the existing neutral silhouette, not individual photorealistic player portraits. No replacement portraits were available or created.
- Screenshot inspection establishes prototype rendering only. It does not establish owner approval, physical-device behavior or production acceptance.

## UX-07A-R1 reconciliation

Status: references inspected; refined prototypes rendered to `E:\ballgorithm-releases\UX-07A-R1\` and opened. Not production acceptance or owner approval.

- References A-E (`UX-07A-References\`) opened; classified differences in `reference-analysis.md`.
- Opened all five three-column comparison sheets (`01`-`05`), the seven refined review sheets, and the individual refined screens (cards, list, profile, negotiation valid/invalid/adjusted/confirm, offers, results, progression, completion, desktop, 320x640, 1.5x text).
- Refinements (test-side only): larger portrait/OVR/name hierarchy in Card View; aligned PLAYER / OVR / ASK column header in List View; negotiation Cancel/Send Offer pinned and asserted visible without scrolling at 393x852; results header with franchise and SIGNED / PENDING / UNSUCCESSFUL / CONFIRMED ANNUAL / CAP ROOM AFTER SIGNING metrics; hypothetical-exposure label on the over-cap offers sample.
- Arithmetic corrected versus references: `12,500 + 9,200 + 7,800 = 29,500 CU`; `18,500 - 29,500 = -11,000 CU` (hypothetical); `18,500 - 7,800 = 10,700 CU` after one 7,800 signing.
- `VIEW ROUND 2 MARKET` only navigates; no pending-next-round outcome in current-engine captures.

Remaining visual limits:
- Reference portraits, orange gradients, wood texture and Ballgorithm wordmark intentionally not reproduced (existing neutral Hardwood art, no new assets).
- At 320x640 the Signed tab clips off the scrollable tab row (reachable by scroll; bottom nav also exposes it) and long names truncate in Card View.
- My Offers has no round-advance CTA (reference D has one); advance remains on Market.
- Production issues documented, not fixed (UX-07B): `->` glyph rendered as boxes in `league_market_summary_screen.dart`; low-contrast pending-offer heading in `free_agents_screen.dart`.
- Physical-device behavior not verified.
