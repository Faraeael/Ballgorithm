# ALPHA-02A Owner Policy Amendment

**Status:** Owner approved for implementation by the ALPHA-02A implementation authorization. The authorization did not state a calendar date.

**Governing specification:** [`spec.md`](spec.md), baseline `8217de3b5c2136c6d8a01f4b07f92ac7f2de5a53`.

This amendment records the owner's implementation decisions before production changes. It supersedes conflicting recommendations in the design specification only where stated below. M009, M010, M011 and M012 invariants remain in force except for the specifically authorized regular-season trade extension and career schema v30.

## 1. Trade-window policy

- Preserve M012's eligible opening-offseason window.
- Open regular-season trades before Round 1 and after each fully completed round through Round 55. Round 55 is the final eligible state; close trading before Round 56 begins.
- Permit a pre-Round-1 trade when `CareerPhase.regularSeason` has zero completed rounds, including before schedule generation when the regular-season state has no schedule.
- Lock trading during queued or active simulation, save, recovery, or season transition. A failed Round 56 save follows existing recovery semantics; do not reopen trades until the controller has reconciled the durable career.
- Keep trading closed after Round 56 commits, throughout the rest of the regular season, Play-In and playoffs. Reopen only in the existing eligible opening-offseason window.
- Use one core window policy for quote/preview, execution, controller status and UI. A single serialized M012 transaction remains authoritative; each accepted offer revalidates against the current career, persists before publish, and rejects stale state.
- `Simulate to Trade Deadline` targets completed Round 55, never starts Round 56, retains cancellation and per-round durability, and warns when a selected batch crosses the deadline. Existing simulation choices remain available.

## 2. Contract and financial policy

- Reuse M012's atomic transaction service. Preserve player, contract and asset identities, exact contract terms, annual salary schedules, guarantees, original signing provenance, approved valuation weights, draft-rights lineage and existing same-season anti-retrade behavior.
- Preserve the 41,000 CU base cap, existing hardship and emergency policies, grandfathering, cap/cash/debt checks, reserve rules and all valuation weights. Add no salary proration, matching, relief, cash movement, future picks, new AI trades or signing pass.
- Emergency contracts with active restricted authorization are ineligible. Relief remains bound to its exact authorized emergency acquisition and franchise; it never transfers or becomes trade spending authority.
- Hardship authorization remains exact and nonfungible. It cannot fund unrelated acquisitions or transfer to another franchise. Preserve existing hardship validators; return a typed rejection when their owner-bound authorization makes an asset ineligible. Do not broaden the rejection rule beyond those existing constraints without approval.
- Do not add a blanket clearance-origin restriction. Preserve any active clearance cap exception on its original franchise and reject only a proposed result that fails the existing receipt/financial/roster validators. Never transfer or reuse an exception as trade spending authority.
- Both franchises must satisfy regular-season roster count, category, capacity and mandatory-position coverage after the complete transaction. Retain legal grandfathering; do not manufacture cap room.

## 3. Historical results and rotations

- Completed games, game-time evidence, player participation, box scores, standings, team records, schedule, archives, individual totals and career totals remain authoritative and immutable.
- Transfer affects only subsequent games. Derive combined player totals and team-specific stints from recorded player participation and recorded team ID. Do not infer statistics or eligibility from current rosters, omit a stint, double-count a game or fabricate data.
- Preserve `userRotation`, including `retainedManual`. A departure that invalidates the active manual plan blocks trade/simulation until existing explicit repair or mode change and validation. Incoming players receive no inherited targets. AUTO and coach-controlled rotation resolve from the current roster for later games. Add no coaching gameplay effects.

## 4. Schema and archive policy

- Career schema v30 is approved. Persist season year, phase, completed round at execution, and existing canonical receipt sequence. Offseason receipts use `phase: openingOffseason` and no completed round. Regular-season receipts use `phase: regularSeason` and completed round `0..55` (`0` means before Round 1).
- Migrate supported v28/v29 trade receipts as historical opening-offseason receipts with no round. Do not infer historical round numbers. Preserve all earlier migrations and reject impossible phase/round pairs, non-monotonic chronology, broken ownership lineage, future-season receipts and regular-season receipts after the deadline.
- Preserve career-wide trade history through rollover. Keep `SeasonArchive` payloads and digests unchanged; do not rebaseline archive hashes. Only explained career-save serialization hashes may change because schema v30 adds transaction context and schema version.

## 5. Scope and verification gate

Authorized implementation includes necessary dependent source, migration, fixture and regression-test corrections across core and Flutter. Acceptance A–T in `spec.md` are required, including real transaction/simulation services and save-failure/recovery paths. No full-season replay, full regression suite or release build is authorized for this implementation. No ALPHA-02B work, commit, push, desktop interaction or Android interaction.
