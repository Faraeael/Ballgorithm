# ALPHA-02C T02 — Deterministic Candidate Generation

## Baseline and integrity record

- Authorization: read-only prospective package generation; no autonomous trades or execution.
- Workspace: `E:\ballgorithm-dev`; branch `feat/m009-t05c-a-season-history`.
- Local and remote HEAD before T02 edits: `17b334b0ea4e2b4593b94acfe8d594386bb31b89`.
- Career schema v31; TradeValuation v2, balancing revision 2.
- Accepted T01R cohort: 928 assessments; baseline 863/65/0 zero/one/multiple objectives; corrected 836/92/0. T01R focused tests: 17 passed. Full core: 1,198 passed before final additive test-only fixture; fixture passed separately.
- These hashes were recorded before T02 source edits. SHA-256 covers exact file bytes.

| Baseline file | SHA-256 |
|---|---|
| `specs/alpha-02c-autonomous-ai-trading/spec.md` | `9ef64b9dd95d577a1d656e182ed1a91513d4473f7d00242e70b9675aa27c0429` |
| `specs/alpha-02c-autonomous-ai-trading/architecture.md` | `96ec3048b142063fb7d20c37fa6ac4c1d945e674b0e59fea6e99b79c8bc41b72` |
| `specs/alpha-02c-autonomous-ai-trading/plan.md` | `22394f8c49c67fdaebd61ccd3b1d2d45c6587c4b656291099130e5de3d70e362` |
| `specs/alpha-02c-autonomous-ai-trading/tasks.md` | `9a3c404d4508700308741db98d1bfdd836c242f7496276160ef53fa9caf3c29c` |
| `specs/alpha-02c-autonomous-ai-trading/acceptance-matrix.md` | `2a0f5a0bb410ad2c8275de42742b96783315f9f5b98b755f9ae203a01b52cf2e` |
| `specs/alpha-02c-autonomous-ai-trading/t01-acceptance-report.md` | `daf255ee8906589a7dbbedd4353fd3b70b5b391dbe7ba491bd4c4527c99448fc` |
| `specs/alpha-02c-autonomous-ai-trading/t01r-behavioral-diagnostics.md` | `cdd2b75757881c224af3954c86ff82c7701182410b699c5dbbc5048c4cc40464` |
| `packages/simulation_core/lib/simulation_core.dart` | `d6dab676b53cbcc4ddb992138e19b9d5cf2fbdab93a78376401821d473ea320e` |
| `packages/simulation_core/lib/src/career/trade_service.dart` | `220e7c2b7d8620c8fde20436a079fd337fec149239ea23c67494b7f5aef9cb23` |
| `packages/simulation_core/lib/src/career/trade_valuation.dart` | `530f9ad068cf4566a08484aa60ee892f4db52342f6bacce4a3efcdd60a4d3d79` |
| `packages/simulation_core/lib/src/career/trade_franchise_assessment.dart` | `af12e10f580ebd0e921ce407ca8e21d84fb156cd70c60f6728198f550ec4eb5e` |
| `packages/simulation_core/test/support/career_season_fixtures.dart` | `6e734df24b51f46bb78673784d98b2482502410d2941b00b032f6d9ea7591195` |
| `packages/simulation_core/test/career/trade_franchise_assessment_test.dart` | `42fbf3a238c69ceca23f822cc5806c9435f36ff64824267255d11b84cf768604` |

## Architecture findings

The generator is a pure Dart core service exported from `simulation_core.dart`. It consumes a live `GmCareer`, approved regular-season checkpoint, current T01 assessments, explicit budgets, and an optional diagnostic timing observer. It returns immutable prospective `PlayerTradeProposal` descriptors, a global shortlist, and bounded search diagnostics. It does not construct a candidate `GmCareer`, transfer assets, issue quotes, value packages, mutate or persist state, or consume RNG.

Production constraints remain untouched:

- `PlayerTradeService.buildCandidate` rejects AI-to-AI participants at `trade_service.dart:255-257`.
- `TradeOfferService` is bound to the human franchise; `executeAccepted` enforces human participation and quote identity at `trade_api.dart:721-727`.
- `GmCareer._validateTradeHistory` rejects receipts without `userFranchiseId` at `gm_career.dart:351-353`.
- T02 does not bypass any guard or call the production candidate builder. T03 must add a typed authorization path, rebuild each finalist through existing legality, and preserve the authenticated human quote path.
- T02 reuses `PlayerTradeProposal`, `TradeOfferService.canonicalProposalDigest`, `PlayerTradeService.playerAssetEligibility`, T01 assessment traits and existing pick/contract identities. It does not add an asset-transfer engine or valuation formula.

The generator supports six prospective templates: player-for-player; player-for-future-R1; player-for-future-R2; player-for-multiple-future-picks; player-plus-future-pick-for-player; and future-pick-for-future-pick. It limits each side to two assets and each package to four. Materialized selections and unsigned draft rights remain deferred.

Search limits are explicit and deterministic: at most 29 initiators, three selected partners per initiator, two package variants per partner, 174 package attempts before deduplication, and 12 unique global shortlist packages. Partner comparisons cap at `29 × 28 = 812`; selected initiator-partner pairs cap at 87. Each shortlist candidate has a distinct initiating franchise. Shortlist source allocation prefers up to eight needs-driven and four opportunity-driven candidates; unused capacity is filled from the other source. Opportunity-driven slots cycle through available strategy categories in the same season/checkpoint rotation, preventing objective-free strategies from permanent starvation without reserving a slot when no candidate exists.

Need-driven discovery uses ranked T01 objectives. Opportunity-driven discovery also runs for objective-free AI teams: contenders may explore meaningful player upgrades, middle teams young productive players, and rebuilding teams first-round capital or young production. Counterparties need not have T01 objectives. Candidate source records the discovery path, not legality or acceptance.

Partner screening uses observed positional/start/rotation quality, young productive traits, active contract salary and years, existing financial objectives, first-round projected quality bands, pick preferences, and the other team's eligible assets. The only partner-fit score orders screening work: 16 for a first-round tier upgrade, 8 for mutual player interest, 4 for a player/pick complement. These are provisional ranking weights, not monetary value, acceptance probability, or TradeValuation. No projection uses hidden potential.

Asset screens reject human/nonparticipant ownership, ineligible or already-transferred players, unavailable or already-transferred future picks, unsupported materialized picks/rights, duplicate logical assets, stale ownership, and packages leaving either team below `RosterRules.minRegularSeasonStandard`. They preserve future-pick original owner and current owner. Stepien remains package-level T03 validation; an outgoing R1 is not screened categorically, and an incoming R1 is only evidence that a later legal package may replace it.

Canonical deduplication normalizes participant direction before calling the existing proposal digest; candidate initiation/discovery provenance remains separate. Stable ordering uses needs before opportunity, objective rank, count of evidence signals, rotating team rank, template, then canonical digest. Rotation starts at `(seasonYear + checkpointOrdinal) mod 29` over sorted non-user team IDs. No team ID influences strategic value. Diagnostics include attempts, raw packages, duplicates, rejection counts, template/source counts, shortlist, and initiation order.

## Candidate workload and observations

The reproducible cohort workload and detailed performance evidence are in `t02-candidate-distribution.md`. Thirteen seeds were attempted across four starting situations. Thirty valid synthetic Round-10 markets assessed 870 non-user franchises; 22 fixture setups failed for schedule, cap, or financial-validity reasons and were excluded. They were not repaired or counted.

The assessment distribution remained sparse in T01 objectives: 691 zero, 146 one, and 33 multiple-objective assessments. Candidate generation produced 3,918 raw packages; 225 canonical duplicates left 3,693 unique packages: 695 needs-driven and 2,998 opportunity-driven. Thirty markets examined 24,360 partner comparisons and selected 2,610 initiator/partner pairs. All 30 saturated the 12-package shortlist; maximum attempts were 167/174.

Initial selection starved rebuilding teams from all 30 identical checkpoint contexts despite 694 rebuilding-originated candidates. Shortlist opportunity slots now rotate across available strategy categories. The corrected cohort selected rebuilding-originated candidates in all 30 markets, without reserving empty slots. This is candidate diversity, not a trade guarantee. Maximum initiator concentration was 26 of 30 markets for teams 11 and 12, with one candidate per initiator per market.

Observed unique package templates in the 30 baseline cohorts were player-for-player (2,610 raw variants) and player-plus-future-pick-for-player (1,308 raw variants). The dedicated objective-free rebuilding fixture generated and shortlisted an offer containing an incoming future first-round pick. The cohort did not exercise all six templates; no candidate was accepted, quoted, or structurally authorized.

Windows desktop test-process timing varied: latest isolated candidate generation averaged 14.203ms across cohorts, with 20.944ms repeated and 57.244ms first measured; the full-suite cohort averaged 29.015ms, with 30.787ms repeated and 116.562ms first measured. Full-league assessment averaged 98.914ms in the isolated cohort. One league team-rank projection and one v2 strategy pass prepare assessments; candidate generation invokes neither projection nor valuation. Detailed timing and output sizes are in `t02-candidate-distribution.md`; these are not Android or profile guarantees.

## Candidate behavior and limitations

- Needs-driven and opportunity-driven sources both produce packages; a rebuilding team with no T01 objective still generated a future-first opportunity after an authoritative free-agent acquisition made its roster package-eligible.
- Candidate diagnostics distinguish generated packages, screening rejections, unique candidates, and shortlisted candidates awaiting authoritative validation. No state claims legality, bilateral acceptance, or execution.
- Candidate and package bounds passed the tested workload: 29-initiator ceiling, 812 partner-comparison ceiling, 87 selected initiator/partner pairs, 174 package attempts, 12 global shortlist positions, one shortlisted package per initiator, at most two assets per franchise, and four per package.
- Human-owned franchises and their assets are excluded; test assertions inspect participants, player contract ownership, and future-pick current ownership.
- A same-season transferred acquired first-round pick retains original/current-owner provenance in assessment and is screened from proposals. Candidate serialization preserves logical original-owner identity for available picks.
- Individual R1 picks remain candidate-screenable. `requiresPackageLevelStepienValidation` flags an R1-containing package for later authoritative validation; it does not certify legality.
- Canonical IDs reuse `TradeOfferService.canonicalProposalDigest` after direction normalization. T02R asserts exact reversed-direction identity, one surviving package, and stable retained discovery provenance.
- The baseline cohorts did not produce player-for-R2, player-for-multiple-picks, future-pick-for-future-pick, an incoming-R1 Stepien replacement, or a natural eligible empty market. The acquired-pick fixture proves same-season rejection, not generation from a previously acquired pick.

These evidence gaps make T02 **PARTIAL** and T03 **NO-GO**. Add targeted authoritative fixtures for each deferred package and empty-market behavior before bilateral execution work. Do not infer acceptance quality from candidate counts.

## T03 authorization boundary

Shortlist entries provide initiating/counterparty AI IDs, canonical ID, proposal asset identities, discovery source, relevant objective/opportunity, screening evidence, deterministic priority, market context, and `shortlistedAwaitingAuthoritativeValidation` state.

T03 must revalidate against current career state, then invoke canonical structural rules and both teams' independent TradeValuation v2 evaluations. A 12-candidate shortlist permits at most 24 bilateral evaluations per market, only for structurally legal candidates; T02 performs none. Neither side's approval can override the other's rejection. After any transaction changes rosters or pick ownership, stale candidates must be discarded or revalidated; no candidate may execute against a prior snapshot.

Existing human-only boundaries remain intentional: `PlayerTradeService.buildCandidate` requires human participation; `TradeOfferService` requires the user franchise and authentic quote identity; `GmCareer._validateTradeHistory` rejects AI-to-AI receipts. T03 needs a separate narrowly scoped AI authorization/provenance path bound to both live evaluations and the candidate identity. It must reuse existing legality and asset-transfer logic, never forge a human quote, bypass validation, or add an unrestricted AI bypass flag. Schema v32 and market-completion persistence remain deferred to the authorized execution/persistence phase.

## Validation

Full `dart test` from `packages/simulation_core`: 1,207 passed, 0 failed. It covered T01/T01R, valuation v2, balancing, future-pick/Stepien, trade-transaction, and T02 tests. Afterward, only test-output aggregation counters changed; the affected distribution test reran and passed 1/1. No production source changed after the full suite. `dart analyze` → `No issues found!`; formatting verification on four changed Dart files → 0 changed. Final diff checks are recorded after documentation edits. Prior accepted core evidence was 1,198 tests before the final T01 additive fixture; this full run adds that fixture and eight T02 tests. No Flutter, endurance, Android, full-season, or bilateral-acceptance claim is made.

## T02 verdict

Candidate generation is deterministic, read-only, bounded, and useful for needs-driven plus objective-free opportunity discovery. **T02 remains PARTIAL because required package-template, Stepien-replacement, acquired-pick-generation, and eligible-empty-market fixtures are missing. T03: NO-GO.**

## T02R evidence closure

The candidate distribution report now records fixture-stage diagnosis for all 52 original seed/situation attempts. Thirty reached the generator; 22 failed before generation: 14 greedy schedule-order failures, three `capBreach` failures during `preFreeAgencyOffseason`, and five `financialTeamInvalid` failures during `clearOffseason`. The schedule error occurs when no remaining pairing round avoids a consecutive rematch. Full validation issue messages were not captured for cap/clearance failures; those causes remain unresolved and are not represented as candidate-generation failures.

Focused tests now assert exact reverse-direction canonical identity, one retained duplicate, stable retained discovery provenance, deterministic rotation across all six checkpoint identities, and contracted `prospect-*` player separation from unsigned draft rights. A prior-season acquired-pick generation fixture was attempted through actual trade, season completion, rollover, draft and rookie signing; supported year-two clearance stopped with `financialTeamInvalid`, before market generation. That fixture was removed, not counted as passing.

The full candidate source still declares six templates, but T02R does not provide positive generated-package evidence for player-for-future-R2, player-for-multiple-future-picks, or future-pick-for-future-pick. Reciprocal R1 replacement and eligible zero-candidate market evidence also remain absent. Six-checkpoint rotation was exercised in one season only; no cross-season shortlist fairness conclusion is supported. Detailed counts and test output are recorded in `t02-candidate-distribution.md`.

The rejection count `draftRightsDeferred` is generated from authoritative assessment rights, not `prospect-*` ID prefixes. Screen rejection totals count events, not distinct assets. Repeated partner evaluation can revisit an asset; this is bounded by the configured partner and package budgets.

### T02R outcome

**PARTIAL.** The exact reverse-direction duplicate and same-season checks are covered; missing package-template, acquired-pick-generation, Stepien-replacement and eligible-empty-market fixtures prevent full acceptance. No AI-to-AI structural validation or valuation was added. T03 remains **NO-GO**.

### Validation delta

- `autonomous_trade_candidate_generator_test.dart`: 8 passed, including six-checkpoint rotation, reversed-direction deduplication, same-season pick screening, and prospect/right distinction.
- `autonomous_trade_candidate_distribution_test.dart`: 1 passed after adding roster/name/contract detail to representative output; all 30 successful cohorts and 22 setup failures reported.
- Package analysis: no issues. Final formatting verification follows the diagnostic-output-only test edit.
- Full `dart test`: 1,208 passed, 0 failed before that final test-output-only edit. Generator production source did not change afterward; the affected distribution test reran 1/1. Counts overlap; do not sum focused runs with full-suite results.

## T02R2 targeted branch closure

### Template reachability

The two-attempt partner budget does not make the R2 or multi-pick branches unreachable. `_packagePlans` checks templates in this order: future R1-for-R1 tier upgrade, player-for-player, player-for-multiple-picks, player-for-R1, player-for-R2, and player-plus-pick-for-player. At most two applicable plans survive per partner.

The R2 plan requires an initiator with `wantsSecondRound`, a non-null round-2 `_pickInterest`, a partner-owned eligible R2, and an initiator player `_bestPlayerFor(partner)`. It is appended only while fewer than two plans exist. The multiple-pick plan requires an initiator with `wantsFirstRound`, a non-null round-1 interest, an initiator player wanted by the partner, and both partner R1/R2 assets. It follows applicable pick-swap and player-for-player plans.

- **Player for future R2 — PASS.** The controlled `seed=41022`, tanking-career fixture uses the objective-free rebuilding assessment. A valid human/AI `PlayerTradeService.buildCandidate` exchange moves the partner's future R1 inventory to the human franchise in the current season. Same-season eligibility screens those R1 assets; the partner retains transferable R2 assets. The real generator emits the rebuilding player's outgoing asset for one partner-owned R2. The package remains prospective, not structurally validated.
- **Player for multiple future picks — PASS.** The same real generator emits three packages for the objective-free rebuilding initiator. Each carries two distinct partner-owned picks: one R1 and one R2. The test verifies logical identities, current ownership, two assets on that side, and the four-asset package limit. No earlier applicable plan consumes the two-variant budget in this fixture.
- **Future pick for future pick — PROPOSED DEFERRAL.** Exact trigger: both teams want R1; each has an eligible desired R1; counterparty's best `qualityBand.index` is strictly better than initiator's. This plan is first, so the variant limit does not starve it when its predicate holds. Ordinary cohorts lack this band separation among interested rebuilding teams. More importantly, the plan records only the initiating team's projected-tier improvement; the counterparty gives up a better-band R1 without an observable compensating objective. Do not present this template as strategically complete. Owner approval is required to defer it or authorize a supported counterparty rationale.

### Acquired-pick lineage and clearance diagnosis

**Acquired-pick generation — PASS.** The focused fixture acquires a future R1 through the existing human-facing `PlayerTradeService`, completes a season with `completeSeason`, rolls over through `SeasonRolloverService`, completes the next draft and uses the shared `clearOffseason` fixture path. The next-season assessment and generated proposal preserve original owner, current owner, year, round, and `logicalPick` identity. The acquired pick is ineligible for generation in its acquisition season and eligible after rollover. No finance or rollover production code changed.

The previous `financialTeamInvalid` surfaced at `OffseasonClearanceService.markCleared`, which rejects a career whose readiness gate is not `readyForConfirmation`. The old diagnostic did not preserve `gate.reasons`, so its exact team-level reason cannot be reconstructed. The supported T03 lifecycle path now passes; this does not prove the earlier fixture's missing readiness detail.

### Other required evidence

- **Reciprocal R1 replacement — BLOCKED.** No generated package demonstrates an outgoing R1 whose isolated transfer fails `PlayerTradeService.evaluateStepienStatus` but whose incoming R1 replacement restores compliance. The only package template that moves R1s in both directions is the deferred pick-for-pick template. T03 legality remains untouched.
- **Reversed-direction deduplication — PASS.** Existing generator assertions verify identical canonical identity for reversed discovery, one retained package, first rotating initiator provenance, distinct generated compensation identities for the same participant pair, and unique shortlist IDs.
- **Eligible zero-candidate market — BLOCKED.** No controlled full-budget regular-season fixture returned zero candidates. A uniform high-OVR/older-roster attempt still generated contract-efficiency packages from observable financial circumstances. It was not retained as a passing fixture. No fallback proposal or production behavior change was added.
- **Controlled fairness — PASS for ordering, PARTIAL for equal opportunities.** Six approved checkpoint identities return six distinct deterministic first initiators. A controlled same-strategy/source/objective/evidence tie across multiple initiating teams selects the lowest rotating rank, and identical context reproduces its shortlist. A valid next-season lifecycle shifts R10 priority. No equal-asset or cross-season shortlist-concentration claim is made.
- **Cohort reconciliation — PASS.** All 52 attempts remain accounted for: 30 reached candidate generation; 22 failed before generation (14 schedule ordering, three `capBreach`, five `financialTeamInvalid`). The exact seed/situation inventory remains in `t02-candidate-distribution.md`; none of the 22 is counted as a candidate result.
- **Budgets and diagnostics — PRESERVED.** Default search still caps 29 initiators, three selected partners each, two attempted variants per partner, 174 total attempts, 12 global shortlist entries, two assets per side, and four per package. No production generator behavior changed.

### T02R2 outcome

T02 remains **PARTIAL**. Player-for-R2, mixed multiple-pick generation, acquired-pick lineage, deduplication, and bounded fairness ordering now have focused evidence. Reciprocal Stepien replacement and an eligible full-search empty market remain unproven. Future-pick-for-future-pick needs an owner decision because its counterparty rationale is absent. **T03 remains NO-GO.**

### Final T02R2 validation

- `autonomous_trade_candidate_generator_test.dart`: 10 passed after final formatting.
- T01/T01R assessment, TradeValuation v2, and balancing regression files: 28 passed total (4, 8, and 16 respectively).
- Focused future-pick/Stepien transaction and lifecycle selection: 5 passed.
- Reused the accepted full simulation_core result: 1,208 passed before this test/documentation-only delta. Reused the unchanged distribution diagnostic: 1 passed; its 30 successful cohorts and 22 pre-generator setup failures were not rerun.
- `dart analyze`: no issues. Final Dart formatting check: 0 changed. `git diff --check` and `git diff --cached --check`: no whitespace errors. Git emitted existing LF-to-CRLF warnings for modified `trade_service.dart`, `trade_valuation.dart`, and `career_season_fixtures.dart`.
- No production source changed during T02R2. Focused test totals are separate from, and not added to, the reused full-suite count.

## T02-F — Final reduced-scope acceptance

Owner approved five active prospective templates: player-for-player, player-for-future-R1, player-for-future-R2, player-for-multiple-future-picks, and player-plus-future-pick-for-player. The generator no longer exposes or ranks autonomous pick-for-pick packages; reciprocal R1 replacement is unavailable. Materialized picks, draft rights, counters, and three-team transactions remain deferred. Human-initiated trade paths and their validation/digest behavior are unchanged.

Focused generator fixtures exercise all five retained templates. A valid regular-season career with a zero-initiator budget passes an empty candidate collection through deduplication and shortlist selection: candidates and shortlist stay empty, no fallback appears, and career serialization remains unchanged. This does not establish a full-budget eligible zero-candidate market.

T02 proves deterministic initiating rotation across R10/R20/R30/R40/R50/R55. Equivalent-opportunity access and franchise concentration are deferred to T06; strategy-equalization quotas are not approved, and candidate relevance remains authoritative. The 52 setup attempts remain 30 successful markets plus 22 pre-generator failures (14 schedule, 3 `capBreach`, 5 `financialTeamInvalid`). Only the 30 successful cohorts support candidate-distribution conclusions. The earlier acquired-pick setup failure remains without recoverable gate details.

T04 must test durable completion when an eligible market yields zero candidates and when it yields candidates but accepts zero transactions. Neither result may force a trade. T04/T06 must exercise supported career progression and diagnose any reproduced schedule, cap, or financial failures. T03 still owns authoritative structural validation, bilateral v2 acceptance, live revalidation, and autonomous receipt authorization. **T02 is accepted under this reduced initial scope; T03 is not authorized.**

### T02-F final verification

- `dart test --reporter expanded` from `packages/simulation_core`: 1,210 passed, 0 failed. This includes T01/T01R, all T02 generator and distribution tests, valuation, future-pick, Stepien, and trade transaction regressions. The distribution test repeated all 52 cohort setups; 30 reached generation and 22 failed before generation.
- Post-change generator-focused runs: one targeted test passed, then two targeted tests passed. These overlap the 1,210 suite count and are not added.
- `dart analyze`: clean. `dart format --set-exit-if-changed` on all nine changed Dart files: 0 changed. `git diff --check` and `git diff --cached --check`: clean. Git emitted existing `core.autocrlf=true` LF-to-CRLF warnings for three modified Dart files.
- T02-F removed autonomous pick-for-pick and reciprocal R1-replacement generation. Cohort totals stayed identical to the accepted 30-market distribution; no full-suite results were reused after this production behavior change.
- No schema, Flutter/UI, scheduler, transaction execution, quote, receipt, valuation parameter, or human trade behavior changes. T04 still must prove durable eligible zero-candidate and zero-accepted market completion. T06 still owns equal-opportunity and concentration balancing.
