# UX-07A-R2 Player Identity Findings

## Why every portrait was the same silhouette

Classification: **B (intentional limitation of the component)** plus **A (prototype integration)**.

- `HardwoodPlayerHeadshot` (`lib/features/career/widgets/hardwood_artwork.dart`) accepts only `identity` and `lightSurface`. It paints one fixed head-and-shoulders silhouette; `identity` adds a franchise-colored collar, backdrop tint and border. With `identity == null` (its documented free-agent / prospect state) every player renders identically.
- No portrait asset, skin/hair/number input, or per-player appearance field exists in the model (C and D: nothing to drive variation).
- R1 never passed `identity`, so even the existing variation was unused (A). R2 passes the fixture's former franchise, so most players now show a franchise-tinted collar and backdrop. Players with no former franchise (every fifth fixture) stay neutral.
- Current-engine captures (29-32) are production routes and stay neutral by design.

## Experiment (test only)

`28-headshot-investigation.png`: A production, no identity; B production with former franchise; C a test-only painter driven by player id and franchise colors (skin tone, hair, jersey colors and number). C shows that identity cues beyond a collar would help scanning a 90-player market. It uses no assets, packages or services and is not a production design.

## Recommendation

1. Keep neutral silhouettes plus franchise tint until the owner decides on art.
2. If portraits are wanted, add an appearance record to the free-agent profile (skin tone, hair, jersey number) generated deterministically, then render it behind the same `HardwoodPlayerHeadshot` slot. Needs an owner decision and a migration review; not done here.
3. Photographic portraits need a licensed asset plan.

## Numeric name suffixes

`Noah Benton 20`, `Jalen Cross 90`, `Marcus Rowan 55`, `Malik Rivers 74` came from the **test fixture** (`'${_names[i % len]} ${i + 1}'` for players after the 13th). Production `FreeAgentGenerator` draws names from `name_corpus.dart`; the only numeric value it creates is the id (`free-agent-N`). R2 fixtures use unique first/last name combinations with no digits; the 13 representative names, including the long-name stress case `Theodore Montgomery North`, are unchanged. A fixture test asserts unique, digit-free names. Player ids are unchanged.

## Consistency

One fixture source (`test/ux_07a/fixtures.dart`) feeds market, shortlist, profile, negotiation, offers and results. A widget test checks name, OVR, position and headshot identity for one player across all of them.
