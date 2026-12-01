# ALPHA-01 — Game Presentation and UI/UX Polish

**Status:** IMPLEMENTED, uncommitted. Baseline `352898ab2a463f27c00efe99e7a983c1b14df6e0`. Presentation only: no gameplay, financial-rule, simulation, transaction-window or schema change (career schema stays v29).

## Skills applied

| Skill | Source | How it was applied |
|---|---|---|
| `flutter-custom-design-system` | OMP skill | Reused the Hardwood Command `ThemeExtension` (`context.tokens`) and house components (`AppPressable`, `HardwoodPrimaryCta`, `HardwoodSecondaryButton`, `FranchiseCrestBadge`, `OverallRatingBadge`); no raw hex colors added; interactive controls keep or gain `ValueKey`s. |
| `game-ui-ux` | OMP skill | Engine-neutral rules used: status never by color alone (icon + label), 48dp targets, screen flow as a stack (bottom sheet for details), safe-area `SafeArea` content. Its Godot/Unity code and resolution sweep do not apply to Flutter and were not used. |
| `ui-ux-pro-max` | OMP skill | Ran `search.py "error versus rejection status messaging" --domain ux`; applied "errors must be announced" by making the trade verdict a live region, plus its app checklist (touch targets, no emoji icons, disabled clarity). |

No requested skill was missing.

## Audit (before)

- **Trade Center:** one long administrative list; dropdown, raw checkbox cards with full salary schedules inline, plain text verdicts that looked the same for illegal and AI-rejected offers, and finance rows full of "CU" figures.
- **Draft:** stock Material `Card`/`ListTile`/`FilledButton`; draft status as plain text; little sense of who is on the clock.
- **Finance:** "CU" suffixes everywhere; home finance card was four text lines with no visual sense of cap usage.
- **Home / League / Coaching:** Home already followed the D02 hero layout with franchise header; League and Coaching were left structurally unchanged in this pass. Coaching impact feedback is recorded for ALPHA-02 (no effect changes here).

## Changes (after)

1. **Money component** (`widgets/hardwood_components.dart`): `formatMoneyAmount`, `moneySpan`, `moneyChangeSpan`, `MoneyAmount`, `MoneyLine`. Gold coin icon plus grouped amount; screen readers hear "N Credit Units". Visible "CU" suffixes removed from Home, Trade Center, Team/Cap, Player Profile, Staff, Free Agents, Free Agent Offer, League Market Summary, Offseason Clearance and Regular Season Overview. Amounts and rules are unchanged; `CareerUiLabels.formatCu` was removed.
2. **Trade Center:** Partner → Package → Response step strip; numbered sections; partner identity with crest, roster count and cap room; compact asset tiles with salary coin and an info button opening contract details in a bottom sheet; package summary tray; distinct verdict panels:
   - Illegal — danger panel, gavel icon, "BREAKS LEAGUE RULES".
   - AI-rejected — warning panel, thumbs-down icon, "<TEAM> SAYS NO".
   - Accepted — success panel, handshake icon, "DEAL AGREED".
   Key figures (cap room, projected cash after debt) stay visible; payroll, guarantees, roster reserve, slots and positions sit in an expandable "More financial and roster detail". History cards show both crests. Engine calls, quote staleness, save-before-publish and recovery are unchanged.
3. **Draft:** draft-clock hero (status pill, on-the-clock crest, progress bar, latest pick with crest), pick rows with crests and YOUR PICK / ON THE CLOCK tags, prospect cards with rank pill, rating badge and potential chip. Rules and selection flow unchanged.
4. **Home finance card:** cap-room headline with icon, cap-usage bar with accessible percentage, payroll/cash/projection with the coin.

## Verification

Windows x64, 2026-11-26: 18 targeted widget test files, 108 passed, exit 0 (four endurance-tagged tests excluded). `flutter analyze`: no issues. `dart format --set-exit-if-changed` on `lib` and the changed tests: 0 changed. `git diff --check`: exit 0. `flutter build apk --release`: built `build/app/outputs/flutter-apk/app-release.apk` (56.4 MB, SHA-256 `f445355089fdbda346508478b56d6611f77154182efbfd2c26d2fd1c084563e6`). The core package, simulation and schema are unchanged. Full suites, endurance tests and Android runtime were not run.

## ALPHA-01B — Reference-driven box score

**Owner feedback:** The presentation improved, but still felt unlike a basketball game; the box score remained hard to read. The owner required screenshot-driven design.

References inspected as actual images are stored outside the repository at `E:\Ballgorithm-UX-Reference\ALPHA-01B\references\`. Their source URLs are recorded in that directory's `source-urls.txt`.

| Reference | Inspection record |
|---|---|
| Basketball Legacy Manager 26 | Google Play screenshots and two Steam screenshots inspected. SteamDB's supplied screenshot page returned 403; Steam screenshots were retrieved separately. |
| Pocket GM: Basketball Sim | App Store screenshots inspected. |
| NBA 2K MyNBA | MyNBA Prep Hub imagery inspected. |
| ESPN | Box-score image inspected. |
| Basketball GM | Four Factors article image inspected; live site showed a browser check. Source repository also reviewed. |

Adopted patterns: scoreboard-first hierarchy, franchise identity and crests, quarter scoring, familiar stat labels, tabular aligned numerals, fixed player-name column, horizontally scrollable statistics, and explicit unavailable states. No proprietary artwork, logos, portraits, or code copied.

## ALPHA-01C — Unified historical Game Center

Completed and historical results now share the Game Center presentation across immediate results, regular season, schedule history, Play-In, playoffs, and archived seasons. Source adapters preserve recorded player and franchise identities. Missing starters, bench roles, DNP, plus/minus, periods, and team totals are not inferred; unsupported sections remain unavailable or hidden.

Flutter headless rendering produced `E:\Ballgorithm-UX-Reference\ALPHA-01C\fixture-historical-boxscore-360x640.png`. Capture stalled while scrolling into the statistical table. No 393×852, scrolled-table, or shooting-stat image was captured. These are evidence limits, not visual acceptance.

## Closeout verification and acceptance limits

- ALPHA-01: 108 targeted widget tests, previously recorded in this report.
- ALPHA-01B: focused game-result and mobile-layout tests, previously accepted; no additional suite run for closeout.
- ALPHA-01C: 27 Game Center/result tests and 3 participation/layout tests passed.
- Flutter analysis and Android release build passed in the existing ALPHA-01C run. The APK was not rebuilt for closeout.
- Existing release APK SHA-256 at closeout: `b68012747ace300ffe63cb8efccf5116ba5544746bc5bfc042b46d48435dcf0c`.
- Android device performance, accessibility behavior, and gameplay acceptance remain deferred. Screenshots do not establish Android acceptance.
- No simulation, financial, trade, schema, or save-format changes. Career schema remains v29; saved records remain unchanged.

## Owner feedback and ALPHA-02 gates

Owner feedback: presentation still needs a recognizable basketball-game identity; box-score readability needs improvement. Later feedback also noted weak coaching impact and Android lag after approximately Round 50.

ALPHA-02 requirements remain recorded, unimplemented, and unauthorized in `specs/alpha-02-requirements.md`:

- Review regular-season trading and define a proposed Round 55 deadline.
- Profile the Round 50+ Android performance concern at Rounds 10, 30, 50, and 70 before optimizing.
- Review coaching impact without changing simulation coefficients absent a reviewed specification and owner approval.

No ALPHA-02 implementation is authorized by this closeout.


## Recorded follow-ups

See `specs/alpha-02-requirements.md`: regular-season trading, Round 55 deadline, Round 50+ performance profiling, coaching-impact review.
