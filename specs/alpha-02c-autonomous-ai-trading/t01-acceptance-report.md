# ALPHA-02C T01 — Franchise Needs and Asset Assessment

**Status:** T01R behavioral evidence complete; engineering acceptance recommendation **PASS**. T02 remains unauthorized pending a separate owner GO.

## Authorization and baseline

- T01 authorized read-only domain assessment, focused tests, and this report only.
- Baseline: branch `feat/m009-t05c-a-season-history`, local and remote baseline `17b334b0ea4e2b4593b94acfe8d594386bb31b89`.
- Current career schema remains v31. TradeValuation remains v2 / balancing revision 2.
- T00 policies retained: checkpoints R10/R20/R30/R40/R50/R55; no offseason market; schema v32 later; atomic round/market persistence required; 1 transaction/franchise/checkpoint, 2/franchise/season, 6/market, 12 unique global shortlist packages; no minimum trades or counteroffers.
- No autonomous trade, market scheduler, UI, migration, candidate package, or transaction authorization was added.

## Reused production interfaces

- `TradeValuationService.projectTeamRanks` computes one shared public league rank projection per league assessment.
- `TradeValuationService.strategyV2ForTeams` applies existing v2 strategy-tier logic from that projection; tests compare each result with `strategyV2ForTeam`.
- `TradeValuationService.qualityBandForFuturePick` supplies the existing future-pick quality band. No pick-value formula was duplicated.
- `CareerRotationService.autoDecisionFor` and `RegularSeasonGameAdapter.standardTeamFor` supply each AI team's actual automated/coached lineup and target seconds. Human manual rotation settings are not read for AI teams.
- `CareerFinances` supplies contract schedules, payroll, guaranteed liabilities, projected end cash, and debt. The displayed nominal cap difference is descriptive, not a legality result.
- `FutureDraftPickInventory`, pre-draft `DraftOrder` slots when `draftExecutionState.isNotStarted`, `DraftRights`, canonical trade receipt identities, and `PlayerTradeService.evaluateStepienStatus` supply draft capital state.
- `PlayerTradeService.playerAssetEligibility` centralizes individual player-asset checks already used by candidate validation. Package-level payroll, roster, Stepien, and other rules remain with `buildCandidate`.
- `CareerTradeWindowPolicy` and current-season trade receipts supply the assessment's screening flags. A positive screen is not proof that a complete package is legal.

## Assessment contract

`TradeFranchiseAssessmentService.assessLeague(career)` returns stable, immutable summaries for all 29 non-user franchises, ordered by team ID. `assessTeam` rejects `userFranchiseId`. Both methods are pure: no career edits, proposals, RNG, wall-clock access, network requests, or persistent state.

Each summary exposes existing v2 strategy, projected rank, standard-roster average overall, actual starting-lineup and rotation ratings, per-position depth, public player age/overall/contract traits, five financial years, current and previous records where present, future/materialized picks, unsigned draft rights, Stepien status, trade-window status, and ordered objectives.

Player characteristics are transient screening flags, not persisted asset statuses:

- `starter` and `starterSlot` use the authoritative AI AUTO/coaching lineup; `rotationContributor` means positive target seconds.
- `youngProductive` means age below the league-wide median and current overall at or above the player's franchise mean; `veteran` means age above the league-wide median. No potential or trajectory is read.
- `positionalSurplus` requires at least four natural-position players, a nonstarter, and zero target rotation seconds. `significantCommitment` flags salary at or above the franchise's third-highest roster salary, including ties; it does not label the contract bad.
- `assetScreenEligible` combines existing individual player eligibility, open window, and no same-season player transfer. Draft-pick screens use current ownership/window/transfer state. Rights are listed by current owner; production candidate validation remains authoritative.

`TradePositionQualityAssessment` separates natural depth from quality: it reports actual natural depth, lineup-slot starter, best natural-position overall, league median overall for that natural position, and rotation overall when a valid rotation exists. A starter is quality-weak at `starterOverall <= leagueMedianOverall - 5`; the five-point screen is provisional, not valuation. `limitedCoverage` means exactly one natural player; `missingCoverage` means zero. Two or more means numerical coverage, not adequate quality. When any standard position is missing, `rotationAvailable` is false; no lineup/rotation objective is inferred from zero placeholder values.

Age and position medians use the sorted lower-middle element, index `(count - 1) ~/ 2`, for even or odd samples. Inputs are current roster players only.

Objective predicates now use actual conditions. Financial constraint means current-year projected end cash below zero, debt above zero, or nominal cap difference below `FinancialRules.minimumSalary`; this is an assessment screen, not independent cap legality.

- Contending: improve lineup if lineup overall is below roster average or any starter is at least five points below the league position median; improve coverage at depth `<= 1`; improve rotation when available rotation overall is at least five below starter overall; improve contract efficiency under the financial constraint.
- Middle: the same coverage and lineup screens; acquire young production when no current player meets the league-age / team-overall definition; improve contract efficiency under the financial constraint.
- Rebuilding: the same coverage screen; acquire young production when none is present; acquire first-round capital only when no future first is currently owned; improve contract efficiency under the financial constraint; consider a veteran departure only when constrained and a significant-commitment veteran is neither a starter nor in the rotation; protect playable depth at eight or fewer standard players.
- `preserveFutureFlexibility` remains an enum value but is not emitted: existing authoritative financial snapshots do not support a defensible additional threshold. T02 must use the provided strategy, five-year finances, contracts, and picks as a protection constraint rather than inventing an objective or financial formula.

Draft capital retains original owner, current owner, acquired status, canonical `logicalPick:<year>:r<round>:<originalOwner>` identity, and current-season transfer screening. Future picks have no exact overall slot and use the production quality-band helper. Current materialized slots appear only while the existing validator considers that draft state eligible (`isNotStarted`); exact overall slots come from authoritative `DraftOrder`, never estimates. Rights show actual unsigned prospect ID, season, pick number, and current owner; they expose no prospect potential. Stepien output comes from the existing status helper; package validation remains authoritative, so an individually held first is not labeled categorically untradeable.

## Determinism and human protection

Teams sort by stable team ID; players sort by player ID; positions use enum order; picks and rights sort by year, round/pick, then canonical identity; objectives follow fixed branch order. The league assessment computes one shared projection. All strategy ranks include the public league, including the human team's public strength, but the human team receives no assessment entry and cannot enter any candidate or execution path from T01. Assessment signatures accept no RNG or external service.

## Representative fixed-seed assessments

Seed `41027`, four actual `FranchiseSituation` setup fixtures. These are adaptive strategy examples, not hand-assigned tiers. The three chosen teams remain valid empty-objective cases:

| Existing strategy | Team | Rank | Roster / starters / rotation OVR | Depth PG/SG/SF/PF/C | Cap payroll | Projected cash | Objectives | Picks |
|---|---:|---:|---:|---|---:|---:|---|---:|
| Contending | team-13 | 4 | 64 / 71 / 67 | 3/3/2/2/2 | 34,800 | 28,900 | none | 8 |
| Middle | team-10 | 14 | 57 / 62 / 59 | 3/3/2/2/2 | 22,500 | 33,200 | none | 8 |
| Rebuilding | team-12 | 26 | 45 / 48 / 46 | 3/3/2/2/2 | 8,400 | 31,300 | none | 8 |

Seed `41021`, tanking setup, provides a positive example: contending `team-12`, rank 1, roster/starter/rotation 65/73/68, depth 3/3/2/2/2, `improveRotation`. Its weighted rotation overall is five points below starter overall. The full eight-seed/four-situation after table and original baseline are preserved in `t01r-behavioral-diagnostics.md`.

## Behavioral corrections and fixture evidence

The baseline 928-franchise cohort had 863 empty, 65 one-objective, and zero multi-objective assessments. After correction it had 836 empty, 92 one-objective, and zero multi-objective. By existing strategy: contenders 168/76/0; middle 360/16/0; rebuilding 308/0/0. Objective counts: 76 rotation, 2 starting-lineup, and 14 young-production screens. All remaining categories occurred zero times in generated cohorts; dedicated fixtures cover quality, financial, and missing-position paths.

Corrections separate natural-position depth from quality. A controlled 30-point reduction to only a PG starter preserves natural depth but crosses the provisional league-position-median gap and adds `improveStartingLineup`. A valid year-two roster missing a natural position reports `rotationAvailable: false` and positional-coverage need, not a false zero-rated rotation.

Dedicated tests cover an age-36 contender (strategy and contracts remain; age alone does not suggest departure), age-20 rebuilders (young-productivity uses current OVR only and below-average players remain listed), debt-constrained rebuilders (debt 500 adds `improveContractEfficiency` without changing cap payroll), and 64,000 in next-year guaranteed liabilities separated from active payroll.

A controlled, same-roster 82-0 versus 0-82 recorded-season fixture changes the existing v2 classification from contending to rebuilding; this is a deterministic standings fixture, not simulated season endurance. A year-two rollover assessment matches prior record to archived standings and lists unsigned draft rights separately from contracted players and picks. Existing receipt tests preserve acquired first-round original/current owner, canonical identity, and same-season exclusion.

The healthy rebuilding `team-10` case remains empty: rank 27, 44/48/46 roster/starter/rotation, 3/3/2/2/2 depth, five young-productivity flags, four owned first assets, 31,550 projected cash, no debt or guarantees. The former veteran-departure example `team-24` still has an expensive nonstarting veteran, but positive cash and no debt; departure is no longer suggested. No objective-rate target was imposed.

## Determinism, human protection, and performance

Teams, players, picks, rights, positions, and objectives use stable canonical ordering. Tests prove repeated JSON equivalence, save/reload equivalence, no encoded career mutation, exact strategy reuse, and exclusion of `userFranchiseId`. The service has no RNG argument or random calls, wall-clock access, filesystem/network use, or external AI. League assessment computes a shared rank projection and strategy map once; no runtime projection counter is instrumented.

Windows x64 Dart VM, seed `41028`: full-core first/repeated single assessment 17.397/18.203 ms and 29-team league assessment 32.260/39.312 ms; latest focused run measured 15.396/15.553 ms and 28.988/33.054 ms. Encoded output: 247,922 bytes. These are test-process diagnostics, not physical Android measurements or cold OS-start guarantees. Recent repeated league results ranged 29.642–54.860 ms; latest was 12.6% below the earlier 37.803 ms baseline. Timing is noisy; no consistent material regression appears. Output grew from 209,615 bytes with explicit positional quality and rotation availability.

## Validation

T01 focused tests: 17 passed, 0 failed. Full simulation_core `dart test`: 1,198 passed, 0 failed before the final additive test-only fixture; that fixture passed separately. No production source changed after the full-core run. `dart analyze`: clean. Formatting check: 4 Dart files checked, 0 changed. `git diff --check` and `git diff --cached --check`: clean. No Flutter, Android, endurance, GitHub Actions, paid JEV, commit, or push.

## T02 handoff and limits

`TradeFranchiseAssessment` exposes initiator identity, v2 strategy/rank, ordered objectives, per-position depth and quality, lineup/rotation availability, all current players and transient traits, individual player eligibility, contracts, five-year authoritative finances, records/history, owned/acquired/materialized picks with lineage and quality band, draft rights, Stepien status, and trade-window state. These are screening inputs, not legal authorization. Rights have no separate public eligibility helper; T02 must use production `PlayerTradeService.buildCandidate` as final authority. T02 should use strategy plus finances/contracts/picks as a flexibility guardrail; `preserveFutureFlexibility` exists in the enum but is not emitted because no evidence-backed threshold is defined.

Current `GmCareer._validateTradeHistory` rejects receipts without the human franchise. The limited-capital fixture models a human-participant receipt that passes career-history validation only; it does not prove full package legality. Later AI-to-AI receipts need authorized provenance/schema integration.

T01R adds no proposals, partner ranking, asset transfer, scheduling, schema migration, bilateral authorization, or UI. Five-point quality gaps and eight-player playable-depth cutoff remain provisional screens. Sampled rebuilders already held young players and first-round capital, so no rebuilding objective appeared in the cohort; this is not proof that every rebuilding team is satisfied. No sampled rebuilding team lacked all future firsts; an all-zero state would violate the active Stepien horizon unless an incoming replacement exists. Broader capital-target rules need owner-approved calibration.

**T01 engineering recommendation:** PASS, subject to owner acceptance. **T02 authorization:** NO-GO until separate owner GO.
