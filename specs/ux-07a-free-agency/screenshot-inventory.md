# UX-07A Screenshot Inventory

Output: `E:\ballgorithm-releases\UX-07A\`
Files: 33 requested screens + 4 current-engine alternatives + 8 review sheets = 45 non-empty PNGs. The acceptance test checks every expected filename and nonzero size. All 45 actual PNGs were opened and visually inspected. Capture density is 1.5 pixels per logical pixel.

Reference IDs below refer to the written brief: A card market, B list market, C negotiation, D offers, E results. No source image for A–E was accessible; matches are composition-only, not pixel comparisons. "Target" always means test-fixture simulation, never production capability.

## Screens

| File | Screen / viewport / scale | Mode; fixture-only content | Ref | Visual validation |
|---|---|---|---|---|
| `01-current-production-market.png` | Production free-agent board; 393×852; 1.0 | Current engine; none | None | Opened; actual production route; no prototype claims |
| `02-current-production-negotiation.png` | Production offer form; 393×852; 1.0 | Current engine; isolated in-memory career | C, description only | Opened; actual production route |
| `03-target-market-card-view.png` | Market cards; 393×852; 1.0 | Target; POT, archetype, asking salary, interest | A, description only | Opened; Hardwood cards, OVR, CTA and identity verified |
| `04-target-market-list-view.png` | Market list; 393×852; 1.0 | Target; POT and asking salary | B, description only | Opened; aligned OVR/salary columns and compact rows |
| `05-market-search-and-filters.png` | Search, position, salary sort; 393×852; 1.0 | Target; fictional names and asking salaries | A/B, descriptions only | Opened; long name wraps to two lines |
| `06-market-shortlist.png` | Populated shortlist; 393×852; 1.0 | Target; signed-elsewhere destination | A/D, descriptions only | Opened; unavailable player retained and labeled |
| `07-market-shortlist-empty.png` | Empty shortlist; 393×852; 1.0 | Target; none | A, description only | Opened; clear empty state and return action |
| `08-free-agent-profile.png` | Player profile; 393×852; 1.0 | Target; stats, former team, POT, archetype and contract outlook | C, description only | Opened; 12 public attributes; no hidden trajectory |
| `09-contract-negotiation-valid.png` | Valid offer; 393×852; 1.0 | Target; player request, interest and roster/finance fixture | C, description only | Opened; salary, duration, TCV and impact hierarchy |
| `10-contract-negotiation-invalid.png` | Above-limit salary; 393×852; 1.0 | Target; invalid salary fixture | C, description only | Opened; invalid state blocks Send Offer |
| `11-contract-negotiation-adjusted.png` | Adjusted salary and term; 393×852; 1.0 | Target; request and finance fixture | C, description only | Opened; live terms update |
| `12-contract-submission-confirmation.png` | Send-offer confirmation; 393×852; 1.0 | Target; fictional offer terms | C, description only | Opened; pending offer is not called a contract |
| `13-my-offers-pending.png` | Active offers; 393×852; 1.0 | Target; fictional players, statuses, terms and interest | D, description only | Opened; annual offer, term and TCV shown |
| `14-my-offers-financial-warning.png` | Exposure warning; 393×852; 1.0 | Target; 12,500 + 9,200 + 7,800 CU vs 18,500 CU | D, description only | Opened; 29,500 annual exposure and −11,000 remaining reconcile |
| `15-my-offers-edit.png` | Edit-offer form; 393×852; 1.0 | Target; fictional offer | C/D, descriptions only | Opened; fixture-only edit route |
| `16-my-offers-withdraw-confirmation.png` | Withdraw confirmation; 393×852; 1.0 | Target; fictional offer | D, description only | Opened; cancellation is explicit |
| `17-my-offers-empty.png` | Empty offers; 393×852; 1.0 | Target; none | D, description only | Opened; empty state and market return |
| `18-round-advancement-confirmation.png` | Round 1 confirmation; 393×852; 1.0 | Target; pending offer and roster need | D/E, descriptions only | Opened; precise next stage; no unsupported arrow glyph |
| `19-round-results-your-team.png` | Team results; 393×852; 1.0 | Target; pending/declined/signed/unavailable examples | E, description only | Opened; distinct text/icon statuses |
| `20-round-results-league-signings.png` | League signings; 393×852; 1.0 | Target; fictional destinations and contracts | E, description only | Opened; canonical franchise identity used |
| `21-signed-market-history.png` | All-activity history; 393×852; 1.0 | Target; signed-elsewhere outcome | E, description only | Opened; destination and terms shown |
| `22-final-round-market.png` | Final-round market; 393×852; 1.0 | Target; all market asks/interests are fixture data | A/E, descriptions only | Opened; unmistakable final-round state |
| `23-final-round-confirmation.png` | Final-round confirmation; 393×852; 1.0 | Target; pending offers and roster need | D/E, descriptions only | Opened; explicit completion action |
| `24-free-agency-complete.png` | Ready completion; 393×852; 1.0 | Target; fictional signings and finance outcome | E, description only | Opened; clear readiness summary |
| `25-roster-shortage-recovery.png` | Shortage completion; 393×852; 1.0 | Target; 12-player shortage outcome | E, description only | Opened; existing bounded recovery described, not fabricated or executed |
| `26-ready-for-next-season.png` | Readiness outcome; 393×852; 1.0 | Target; fictional roster/finance outcome | E, description only | Opened; contextual review action |
| `27-career-home-free-agency.png` | Career Home in-progress; 393×852; 1.0 | Target; prototype stage | None | Opened; UX-05B roadmap language retained |
| `28-desktop-market-adaptation.png` | Market split panel; 1280×800; 1.0 | Target; fixture market and selected-player panel | A/B, descriptions only | Opened; constrained desktop list/detail layout |
| `29-desktop-negotiation-adaptation.png` | Two-column negotiation; 1280×800; 1.0 | Target; fixture request and terms | C, description only | Opened; player/request left, offer/summary right |
| `30-small-phone-market.png` | Market; 320×640; 1.0 | Target; fixture market | A, description only | Opened; scrollable rows and anchored actions |
| `31-small-phone-negotiation.png` | Negotiation; 320×640; 1.0 | Target; fixture request and terms | C, description only | Opened; scrollable controls; no overflow exception |
| `32-large-text-market.png` | Market; 393×852; 1.5 | Target; fixture market | A, description only | Opened; text scales; content scrolls behind fixed actions |
| `33-large-text-negotiation.png` | Negotiation; 393×852; 1.5 | Target; fixture request and terms | C, description only | Opened; content remains scrollable; actions follow form |
| `current-engine-compatible-market.png` | Open round market; 393×852; 1.0 | Current engine; isolated generated career | None | Opened; production route; existing filter row is horizontally scrollable |
| `current-engine-compatible-negotiation.png` | Production offer; 393×852; 1.0 | Current engine; actual valuation and financial projection | C, description only | Opened; offer route; no target fixture fields |
| `current-engine-compatible-offers.png` | Pending offer board; 393×852; 1.0 | Current engine; one real staged isolated offer | D, description only | Opened; existing `Pending offers` heading has poor dark-theme contrast |
| `current-engine-compatible-results.png` | League market summary; 393×852; 1.0 | Current engine; actual completed round | E, description only | Opened; existing `→` separator renders as unsupported glyph boxes in test capture |

## Review sheets

| File | Contents / viewport | Validation |
|---|---|---|
| `ux-07a-market-comparison.png` | Four market screens; mixed phone/desktop; 804 px wide | Opened; card/list and engine/target comparison readable |
| `ux-07a-negotiation-flow.png` | Eight negotiation screens; mixed viewport/scale; 804 px wide | Opened; includes production, invalid, adjusted, confirmation, desktop and responsive variants |
| `ux-07a-offers-flow.png` | Five offer screens; 393×852 source captures; 804 px wide | Opened; financial warning math legible at source size |
| `ux-07a-results-flow.png` | Four result screens including current production summary; mixed; 804 px wide | Opened; production glyph defect visible in source capture |
| `ux-07a-progression-flow.png` | Seven market, final-round, completion and Career Home screens; mixed; 804 px wide | Opened; shortage and ready outcomes distinct |
| `ux-07a-responsive-review.png` | Six responsive captures; 320/393/1280 widths and 1.5 scale; 804 px wide | Opened; desktop and phone adaptations visible |
| `ux-07a-engine-vs-target.png` | Four current-engine and four target screens; 393×852; 804 px wide | Opened; current/fixture boundary visible |
| `ux-07a-owner-review.png` | Twelve selected target screens; mixed; 804 px wide | Opened; review sheet is a selection, not owner approval |

## Additional responsive checks

The widget test also pumps Market and Negotiation at 360×800 with 1.0 text and 412×915 with 1.25 text. Screenshot capture checks 320×640, 393×852, 1280×800, and 1.5 text without widget exceptions. `test/free_agents_ui_test.dart` independently covers existing production routes at 360×640 and 393×852.

## Visual limitation

The original Reference A–E image files were unavailable. The supplied descriptions informed layout, but direct image fidelity is not validated. The current-engine results glyph and pending-offer contrast are pre-existing production findings; production edits are outside UX-07A scope.

## UX-07A-R1 output

Directory `E:\ballgorithm-releases\UX-07A-R1\` (original `UX-07A\` preserved). 49 PNGs: 5 reference comparisons (`01`-`05`, OWNER REFERENCE | ORIGINAL UX-07A | REFINED UX-07A-R1, aspect ratios preserved), 7 refined review sheets (`06`-`12`), 33 refined screens (`01`-`33` named as in UX-07A) and 4 current-engine-compatible screens. Viewports: 393x852 default; 320x640 (30, 31); 1280x800 (28, 29); 1.5x text (32, 33); 360x800 and 412x915 (and 1.25x) exercised in widget tests without exceptions. Fixture-only fields in target-mode screens: POT grade, archetype, ask, interest, former franchise, shortlist, cross-round pending, illustrative three-offer exposure, league signings. Current-engine screens use only authoritative data.

## UX-07A-R2 output

Directory `E:\ballgorithm-releases\UX-07A-R2\` (R1 and original directories preserved). 32 numbered captures (`01`-`32`), 10 comparison/review sheets and `layout-metrics.json`. Captures are 1.5x pixel ratio of the logical size.

| Files | Screen | Viewport / text | Mode | Fixture-only |
|---|---|---|---|---|
| 01 | Market list | 393x852 / 1.0 | Target | asks, interest, POT, former-franchise tint |
| 02 | Market cards | 393x852 / 1.0 | Target | same, plus archetype |
| 03-07 | List 320, 360, 412; cards 320, 360 | as named | Target | same |
| 08 | `C` selected | 393x852 | Target | same |
| 09-14 | Search, sort sheet, filter sheet, filters applied, empty results, last player | 393x852 | Target | same |
| 15, 16 | Large text list; 320x640 cards | 393x852 and 320x640 / 1.5 | Target | same |
| 17-20 | Profile; negotiation valid, adjusted, invalid | 393x852 | Target | ask, interest, POT |
| 21, 22 | My Offers; finances after a withdrawal (360x800) | | Target | offers, interest |
| 23, 24 | Results (your results); league signings | | Target | outcomes and league signings |
| 25, 26 | Complete (ready); roster recovery | | Target | signing outcomes |
| 27 | Desktop market | 1280x800 | Target | same |
| 28 | Headshot investigation | 393x1130 | Test-only experiment | column C |
| 29-32 | Production market, negotiation, offers, results | 393x852 | Current engine | none |
| `R1-vs-R2-*`, `owner-reference-vs-R2-market`, `position-filter-responsive-review`, `advanced-filter-interaction-review`, `financial-consistency-review`, `owner-review` | Sheets | native aspect ratios | | |
