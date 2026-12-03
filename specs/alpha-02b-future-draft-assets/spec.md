# ALPHA-02B — Future Draft Assets (Hardened Specification)

**Status:** Hardened specification (ALPHA-02B-R1 audit complete); awaiting explicit owner implementation authorization before `ALPHA-02B-T01`. **No production code or schema changes are authorized by this document.**

**Published baseline:** `6aa3bb8e3fe8199468175ef18d1d8834a00f1613` (`feat/m009-t05c-a-season-history`, ALPHA-02A).

**Baseline evidence:** Core Dart `1,135 passed, 0 failed`; Flutter non-endurance `385 passed, 0 failed` (with the four `endurance`-tagged tests excluded).

**Objective:** Allow franchises to trade future draft picks across a rolling four-draft horizon and build multi-season roster strategies while preserving simulation determinism, financial rules, contracts, historical archives, and all ALPHA-02A safeguards.

---

## 1. References Inspected

| Reference | Inspected material | Relevance and boundary |
|---|---|---|
| [NBA-NBPA CBA](https://nbpa.com/cba) | Collective Bargaining Agreement framework; rookie scale, draft-pick rules, and transaction boundaries. | General NBA reference only; Ballgorithm uses simplified CU cap/rookie rules, not full CBA compliance. |
| [RealGM CBA Encyclopedia — Stepien Rule](https://basketball.realgm.com/analysis/249279/CBA-Encyclopedia-Stepien-Rule) | NBA Constitution & By-Laws §7.03: prohibits trading first-round picks if the result leaves a franchise without a first-round pick in any two consecutive future drafts; forward-looking only; acquired first-rounders satisfy the rule; clears once a draft occurs. | Direct basis for Ballgorithm's Simplified Stepien Rule (§6), excluding swaps and protections. |
| [Basketball GM Manual — Customization](https://basketball-gm.com/manual/customization/) | `draftPicks` schema tracking upcoming seasons (up to 4 seasons ahead), `draftOrder`, and trade state in league JSON. | Confirms rolling 4-draft horizon and separation of future `draftPicks` from materialized `draftOrder`. |
| [Basketball GM Source (`zengm-games/zengm`)](https://github.com/zengm-games/zengm) | Core `src/worker/core/` (`draftPicks` with `tid` and `originalTid`, `ValueChangeCalculator.ts`, trade evaluation & anti-fleece multi-pick scaling). | Informed `originalOwnerTeamId` vs `currentOwnerTeamId` separation, strategy-weighted valuation, and multi-pick diminishing returns; no code copied. |
| [ZenGM Blog — Draft Pick Trade Value (Oct 2026)](https://zengm.com/blog/2026/10/draft-pick-trade-value/) | Pick valuation using projected slot range, lottery/playoff uncertainty, and contender vs rebuilding context. | Informed uncertainty mean-reversion and strategy weighting; Ballgorithm avoids per-quote full-season simulations to preserve determinism and latency. |
| Ballgorithm codebase & specs | `AGENTS.md`, `.specify/memory/constitution.md`, `specs/008-30-team-league/`, `specs/009-regular-season/`, `specs/012-trades-contract-management/spec.md`, `specs/alpha-02a-regular-season-trades/{spec,owner-policy-amendment,acceptance-report}.md`. | Governing invariants: determinism, domain isolation, single authoritative state, schema versioning. |

---

## 2. Current Architecture Findings

### Inspected Production Interfaces

- **`DraftPick` & `DraftOrder`** (`packages/simulation_core/lib/src/models/draft_pick.dart`, `draft_order.dart`): Represent only the materialized `currentYear` 2-round, 60-pick draft (`overallPick` 1–60, 30 unique `originalOwnerTeamId`s in Round 1 and 30 in Round 2).
- **`DraftExecutionState` & `DraftRights`** (`packages/simulation_core/lib/src/models/draft_execution_state.dart`, `draft_rights.dart`): Track live/completed `selections` and exclusive unsigned `draftRights` (`overallPick`, `seasonYear`, `owningTeamId`). Consumed selections and rights occupy zero roster slots.
- **`DraftExecutionService`, `RookieSigningService`, `AiRookieSigningService`, `OffseasonClearanceService`** (`packages/simulation_core/lib/src/draft/`, `career/rookie_signing_service.dart`, `career/offseason_clearance_service.dart`): Selection turns, `DraftSelection.selectingTeamId`, initial `DraftRights.owningTeamId`, rookie-scale salaries (`overallPick`), and clearance relief all operate per-pick / per-right / per-roster. None assume every franchise selects two players.
- **`CareerSetupService` & `DraftGenerator`** (`packages/simulation_core/lib/src/career/career_setup.dart`, `generation/draft_generator.dart`): Generate Year 1 `draftOrder` and `draftClass`. `GmCareer.validate` (`gm_career.dart:632-639`) verifies `draftOrder.pickAt(userOpeningDraftPick).originalOwnerTeamId == userFranchiseId` in Year 1, preserving opening-pick identity even when `currentOwnerTeamId` is traded.
- **`SeasonRolloverPlanner`, `NextSeasonPopulationService`, `SeasonRolloverService`, `SeasonMarketHistoryRecord`** (`packages/simulation_core/lib/src/career/`):
  - `NextSeasonPopulationService._buildReverseStandingsDraftOrder` (`line 385`) creates `nextDraftOrder` for `completedYear + 1` with `currentOwnerTeamId: teamId` (resetting ownership to original franchises). **Critical gap:** without resolving `FutureDraftPick` ownership during rollover, traded future picks would revert to original owners.
  - `SeasonMarketHistoryRecord` (`season_market_history_record.dart`) archives each completed season's `draftOrder`, `draftExecutionState`, and market records immutably.
- **`TradeRecord`, `PlayerTradeService`, `TradeOfferService`, `TradeValuationService`, `GmCareer.validate`, `GmCareerCodec`** (`packages/simulation_core/lib/src/career/`):
  - `TradeRecord` (`trade_record.dart:294-295`) rejects `draftYear > seasonYear` and any `pick` where `draftYear != seasonYear`.
  - `PlayerTradeService.resolvePicks` (`trade_service.dart:293-294`) restricts picks to `career.currentYear` pre-draft (`isNotStarted`).
  - **Critical lineage gap discovered:** `GmCareer.validate` (`gm_career.dart:351-355`, `436-461`) requires `asset.originalOwner == asset.from` on the first receipt under a `canonicalKey`, and validates `TradeAssetKind.pick` only by `pick:$draftYear:$overallPick`. When a `futurePick` traded in Year `Y-1` materializes into `draftOrder` in Year `Y` and is later re-traded as a materialized `pick`, `GmCareer.validate` must bridge `(draftYear, round, originalOwner)` across `futurePick -> pick` (§8).
- **Hardwood Command UI** (`lib/features/career/career_team_tab.dart`, `career_trade_screen.dart`, `career_controller.dart`): `CareerTeamTab` currently has `_TeamSubView { rosterAndDepth, capAndContracts, staff }`. `CareerTradeScreen._assets` lists only players, pre-draft current-year `draftOrder` picks, and unsigned `DraftRights`.

---

## 3. Exact Proposed Asset Model & Invariants

### `FutureDraftPick` & `FutureDraftPickInventory`

Introduce an immutable, pure-Dart value object **`FutureDraftPick`** and validated collection **`FutureDraftPickInventory`**:

```dart
final class FutureDraftPick {
  const FutureDraftPick({
    required this.draftYear,
    required this.round,
    required this.originalOwnerTeamId,
    required this.currentOwnerTeamId,
  });

  final int draftYear; // Strictly > career.currentYear, within active horizon
  final int round; // 1 or 2
  final TeamId originalOwnerTeamId;
  final TeamId currentOwnerTeamId;

  String get logicalId =>
      'logicalPick:$draftYear:r$round:${originalOwnerTeamId.value}';
}
```

### Mandatory Structural Invariants

1. **Deterministic identity:** Keyed uniquely by `(draftYear, round, originalOwnerTeamId)` with `logicalId = 'logicalPick:$draftYear:r$round:${originalOwnerTeamId.value}'`. On `TradeAssetTransfer`, `TradeAssetKind.futurePick` carries `draftYear`, `round`, `originalOwner`, `from`, `to` (`overallPick == null`) with `canonicalKey = 'futurePick:$draftYear:r$round:${originalOwner.value}'` and logical pick identity `logicalPick:$draftYear:r$round:${originalOwner.value}`.
2. **Single current owner:** Every `FutureDraftPick` has exactly one non-empty `currentOwnerTeamId` belonging to one of the 30 league franchises.
3. **Explicit origin separation:** `originalOwnerTeamId` is immutable and identifies the franchise whose standings determine draft order; `currentOwnerTeamId` identifies the franchise entitled to trade or exercise the pick.
4. **No speculative slot numbers:** `FutureDraftPick` never carries `overallPick` or `pickInRound`. Slot numbers exist only on materialized `DraftPick`s inside `DraftOrder`.
5. **No cross-collection duplication:** A draft year `y` exists **either** as 60 materialized `DraftPick`s in `draftOrder` (`y == currentYear`) **or** as 60 unmaterialized `FutureDraftPick`s in `futureDraftPicks` (`y > currentYear`), never both. `futureDraftPicks` never contains `draftYear <= currentYear`.
6. **Zero roster/contract/salary coupling:** Future picks consume zero roster slots, do not count toward standard/two-way/total roster limits, create zero current or future salary/cap/minimum-roster-reserve obligations, and do not interact with rotation eligibility.

### Canonical Asset Counts Across Lifecycle Phases (30 Teams, 2 Rounds)

| Lifecycle Phase | `draftOrder` (Year `Y`) Available / Consumed | `futureDraftPicks` Available | Total Upcoming Drafts (`H`) | Historical Archived Drafts (`< Y`) |
|---|---|---|---|---|
| **New career / Pre-draft `openingOffseason`** (`notStarted`, `selections = 0`) | 60 available / 0 consumed | 180 (`Y+1..Y+3`, 60/yr) | 240 picks across **4** drafts (`Y..Y+3`) | `Y - 1` seasons in `marketHistory` (`0` in Year 1) |
| **In-progress draft** (`inProgress`, `0 < k < 60`) | `60 - k` available / `k` consumed (+ `k` `DraftRights`) | 180 (`Y+1..Y+3`, 60/yr) | `240 - k` available across **4** drafts (`Y..Y+3`); trades locked | `Y - 1` seasons in `marketHistory` |
| **Post-draft `openingOffseason`** (`completed`, `k = 60`) | 0 available / 60 consumed (+ 60 `DraftRights` / signed) | 240 (`Y+1..Y+4`, 60/yr) | 240 available across **4** drafts (`Y+1..Y+4`) | `Y - 1` seasons in `marketHistory` |
| **Regular season** (Rounds `0..82`) | 0 available / 60 consumed (historical to `Y`) | 240 (`Y+1..Y+4`, 60/yr) | 240 available across **4** drafts (`Y+1..Y+4`); tradeable Rounds `0..55` | `Y - 1` seasons in `marketHistory` |
| **Play-In & Playoffs** | 0 available / 60 consumed (historical to `Y`) | 240 (`Y+1..Y+4`, 60/yr) | 240 available across **4** drafts (`Y+1..Y+4`); trades locked | `Y - 1` seasons in `marketHistory` |
| **Immediately after Rollover** (`Y -> Y+1`, `notStarted`) | 60 available (`Y+1` materialized) / 0 consumed | 180 (`Y+2..Y+4`, 60/yr) | 240 available across **4** drafts (`Y+1..Y+4`) | `Y` seasons in `marketHistory` |

---

## 4. Rolling Draft Horizon & Full Lifecycle Audit

### Canonical Meaning of `draftYear`

`draftYear` is the **career season year** (`GmCareer.currentYear`) of the annual rookie draft in which the pick will be exercised (`draftYear >= 1`). In Year `Y`, pre-draft `draftOrder` has `draftYear == Y`, while `futureDraftPicks` holds `Y+1..Y+3` before draft completion and `Y+1..Y+4` after draft completion.

### Lifecycle Behavior Matrix

1. **New Career Generation (`CareerSetupService` / `GmCareer`):** Starts in Year `1`, `openingOffseason`, `draftExecutionState.isNotStarted`. `draftOrder` holds Year `1` (60 picks); `futureDraftPicks` holds Years `2, 3, 4` (180 picks, `currentOwner == originalOwner`).
2. **Pre-Draft Offseason:** Both Year `1` materialized `draftOrder` picks and Years `2..4` `futureDraftPicks` are tradeable (4 upcoming drafts total).
3. **Partially Completed Draft (`inProgress`):** Trades are locked (`TradeWindowClosureReason.draftInProgress`). `futureDraftPicks` remains at Years `Y+1..Y+3` (180 picks). Save/reload preserves `selections`, `draftRights`, `draftOrder`, and `futureDraftPicks` unchanged.
4. **Completed Draft (`completed`, 60th selection):** At the exact transition `inProgress -> completed` in `DraftExecutionService._commitSelection`, Year `Y` is consumed and `futureDraftPicks` replenishes **Year `Y+4`** (60 picks, `currentOwner == originalOwner`) **exactly once**. Consumed Year `Y` picks and Year `Y` `DraftRights` cannot be traded as unused draft picks (`unavailableAsset`).
5. **Post-Draft Offseason, Regular Season (Rounds `0..55`), Trade Deadline (Round `56+`), Play-In, Playoffs:** `futureDraftPicks` holds Years `Y+1..Y+4` (240 picks). Trading remains available after completing Round 55 (`completedRounds == 55`) and closes when advancing into Round 56 (`completedRounds >= 56`), governed exclusively by the canonical `CareerTradeWindowPolicy` (no second independent trade-window policy).
6. **Season Rollover (`Y -> Y+1`):**
   - `SeasonRolloverService` archives Year `Y` immutably (`SeasonArchive` and `SeasonMarketHistoryRecord` are unchanged and never duplicate future picks).
   - `NextSeasonPopulationService._buildReverseStandingsDraftOrder(standings)` builds Year `Y+1` `nextDraftOrder` ordered strictly by `originalOwnerTeamId`'s Year `Y` regular-season standings (never the acquiring team's record), then assigns `DraftPick.currentOwnerTeamId = futurePick(Y+1, round, originalOwner).currentOwnerTeamId`.
   - Year `Y+1`'s 60 `FutureDraftPick`s are removed from `futureDraftPicks`, leaving Years `Y+2..Y+4` (180 picks) + Year `Y+1` in `draftOrder` = 4 drafts.
7. **Save/Reload & Interrupted/Repeated Rollover Attempts:**
   - Every supported phase boundary round-trips losslessly through `GmCareerCodec.encode` / `decode` with `futureDraftPicks` intact.
   - Because `SeasonRolloverPlanner` / `NextSeasonPopulationService` / `SeasonRolloverService` are pure deterministic functions on immutable `GmCareer`, and `GmCareerController.persistArchivedSeasonTransition` sets `_draftRecoveryRequired = true` on failed archive/active writes without publishing `nextCareer`, retrying rollover after recovery produces byte-identical Year `Y+1` `draftOrder` (preserving all traded owners) and `futureDraftPicks` without double-materializing or double-replenishing.

### Multi-Season Worked Example (Traded R1 + Traded R2)

- **Year 1 Pre-Draft** (`H = [1, 2, 3, 4]`): Team A (`team-1`) trades its **Year 2 R1** and **Year 3 R2** to Team B (`team-2`) for Player P + Team B's **Year 2 R2**.
  - Receipt 1 (`seasonYear: 1, phase: openingOffseason, completedRounds: null`): `futurePick:2:r1:team-1` (`A->B`), `futurePick:3:r2:team-1` (`A->B`), `futurePick:2:r2:team-2` (`B->A`).
- **Year 1 Draft Completes** (60th pick): Year 5 replenishes (`futureDraftPicks = [2, 3, 4, 5]`). Team A's Year 2 R1 remains owned by Team B; Team A's Year 3 R2 remains owned by Team B; Team B's Year 2 R2 remains owned by Team A.
- **Year 1 -> Year 2 Rollover**: Team A finishes 28th (3rd-worst); Team B finishes 4th (4th-best).
  - Year 2 `draftOrder` materializes: Team A's Year 2 R1 lands at **#3 overall** (`originalOwner: team-1, currentOwner: team-2`); Team B's Year 2 R2 lands at **#57 overall** (`originalOwner: team-2, currentOwner: team-1`).
  - `futureDraftPicks` now holds `[3, 4, 5]`, with `futurePick:3:r2:team-1` still owned by `team-2`.
- **Year 2 Draft**: Team B selects at `#3` (recording `originalOwnerTeamId: team-1, selectingTeamId: team-2`, and `DraftRights.owningTeamId: team-2`). Team A selects at `#57`. Upon completion, Year 6 replenishes (`[3, 4, 5, 6]`).
- **Year 2 -> Year 3 Rollover**: Year 3 materializes; `futurePick:3:r2:team-1` lands at Team A's Year 3 R2 slot with `currentOwnerTeamId: team-2`, where Team B exercises the pick.

---

## 5. Simplified Stepien Rule

### Atomic Post-Transaction Validator

Evaluated inside `PlayerTradeService.buildCandidate` **after** computing post-trade `nextDraftOrder` and `nextFutureDraftPicks`, for **both** participating teams (`firstTeam` and `secondTeam`), before financial/AI checks or after roster/pick resolution:

1. Determine the active 4-year horizon `H`:
   - If `!career.draftExecutionState.isCompleted`: `H = [Y, Y+1, Y+2, Y+3]`.
   - If `career.draftExecutionState.isCompleted`: `H = [Y+1, Y+2, Y+3, Y+4]`.
2. For each `teamId` in `[firstTeam, secondTeam]` and each `y` in `H`:
   - `r1Count(teamId, y)` = count of Round 1 picks where `currentOwnerTeamId == teamId`:
     - From `nextDraftOrder.round1Picks` if `y == Y && !isCompleted`.
     - From `nextFutureDraftPicks` where `draftYear == y && round == 1` otherwise.
3. For each adjacent pair `(H[i], H[i + 1])` (`i = 0, 1, 2`):
   - If `r1Count(teamId, H[i]) == 0 && r1Count(teamId, H[i + 1]) == 0`, throw `PlayerTradeRejected(PlayerTradeRejection.stepienRule, teamId: teamId, detail: 'Cannot hold zero first-round picks in consecutive drafts ${H[i]} and ${H[i + 1]}')`.

### Guarantees & Edge-Case Proofs

- **Acquired R1 picks count:** Any R1 pick owned by `teamId` in year `y` (own or acquired from another franchise) satisfies `r1Count(teamId, y) >= 1`.
- **R2 picks excluded:** `round == 2` picks never increment `r1Count`.
- **Own original R1 not required:** A team may trade away its own R1 in every year if it holds an acquired R1 in consecutive years.
- **Duplicate/stale assets rejected first:** `duplicateAsset`, `alreadyTraded`, `unavailableAsset`, and `staleOwnership` run before Stepien validation.
- **Partially completed & completed drafts:** Trades are locked during `inProgress`. Once `completed`, `Y` exits `H` and `Y+4` enters with each team owning its own `Y+4` R1 pick.
- **Horizon advancement depletion proof:** Suppose in pre-draft Year `Y` (`H = [Y, Y+1, Y+2, Y+3]`), Team T passes Stepien (no two adjacent years in `H` have `r1Count == 0`). Specifically, `(Y+1, Y+2)` and `(Y+2, Y+3)` each have at least one R1 pick. When Year `Y` completes, `H' = [Y+1, Y+2, Y+3, Y+4]`. Since `(Y+1, Y+2)` and `(Y+2, Y+3)` were already non-zero pairs, and `Y+4` is newly replenished with `r1Count(T, Y+4) == 1` (own R1), `(Y+3, Y+4)` also has `>= 1`. Therefore, **horizon advancement can never introduce a consecutive zero-R1 violation**.
- **Disclaimer:** This is Ballgorithm's simplified NBA-inspired Stepien Rule and does not implement full NBA CBA compliance (no pick swaps, protections, or multi-team contingent conveyances).

### Stepien Validation Examples

Assume Year `Y = 2`, post-draft (`H = [3, 4, 5, 6]`), Team A starts owning `{3, 4, 5, 6}` R1s:

| Case | Team A owns before | Proposed trade | Team A owns after in `H` | Result |
|---|---|---|---|---|
| 1. Consecutive R1s | `{3, 4, 5, 6}` | A sends Year 3 R1 + Year 4 R1 | `{5, 6}` (`r1(3)=0, r1(4)=0`) | **REJECTED (`stepienRule`)** |
| 2. Nonconsecutive R1s | `{3, 4, 5, 6}` | A sends Year 3 R1 + Year 5 R1 | `{4, 6}` | **ALLOWED** |
| 3. Acquired R1 replacement | `{3(A), 4(A), 5(A), 6(A), 4(B)}` | A sends Year 3 R1(A) + Year 4 R1(A) | `{4(B), 5(A), 6(A)}` (`r1(4)=1`) | **ALLOWED** |
| 4. Multiple R1s in one draft | `{3(A), 3(C), 4(A), 5(A), 6(A)}` | A sends Year 3 R1(A) only | `{3(C), 4(A), 5(A), 6(A)}` | **ALLOWED** |
| 5. Reciprocal R1 exchange | A `{4(A),5(A),6(A)}`, B `{3(B),4(B),5(B),6(B)}` | A sends `4(A)`; B sends `3(B)` | A `{3(B),5(A),6(A)}`, B `{4(A),4(B),5(B),6(B)}` (7 R1 picks conserved; neither has adjacent 0s) | **ALLOWED** |
| 6. R2-only transaction | A `{4(A),5(A),6(A)}` (no 3) | A sends Year 3 R2 + Year 4 R2 | `{4(A),5(A),6(A)}` R1s unchanged | **ALLOWED** |
| 7. Mixed multi-asset | A `{3(A),4(A),5(A),6(A)}`, B `{3(B),4(B),5(B),6(B)}` | A sends Player + `3(A)` + `4(A)`; B sends Player + `4(B)` | A `{4(B),5(A),6(A)}`, B `{3(A),3(B),4(A),5(B),6(B)}` (8 R1 picks conserved; neither has adjacent 0s) | **ALLOWED** |
| 8. Horizon advancement | Year 2 pre-draft `H=[2,3,4,5]`, A `{3,4,5}` (Year 2 R1 traded) | Pre-draft trade of Year 3 R1 fails `(2,3)=(0,0)`. After Draft 2 completes (`H=[3,4,5,6]`, `+6(A)`), trading Year 3 R1 leaves `{4,5,6}`. | Consumed Year 2 drops out of `H` | **ALLOWED** after Draft 2 completes |

---

## 6. Deterministic Trade Valuation Algorithm

Set `TradeValuation.valuationVersion = 2` (`TradeValuationService.currentValuationVersion = 2`, `currentBalancingRevision = 2`, `candidateV2BalancingRevision = 2`; historical v1 retained solely via `TradeValuationService.evaluateLegacyV1`). **Zero PRNG calls, zero hidden prospect ratings, zero per-quote season simulations.** Production `TradeValuationService.evaluate()` and `TradeOfferService.evaluate()` evaluate all legal proposals uniformly using balanced v2 revision 2.

### Step 1: Public Team Strength Ranking `rank(teamId)` (`1..30`, `1` = strongest)

Compute a deterministic prior ranking `priorRank(teamId)` (`1..30`):
- If `career.seasonHistory.isNotEmpty`: rank using `career.seasonHistory.last.regularSeasonStandings` (`standing.rank`).
- Else: rank using `TradeValuationService._rotation` starter `overallRating` sum descending, tie-broken by `team.id.value` ascending.

Then resolve `rank(teamId)`:
1. If `career.regularSeasonState != null && career.regularSeasonState!.completedRounds > 0` across `CareerPhase.regularSeason`, `CareerPhase.playIn`, or `CareerPhase.playoffs` (preventing postseason reversion after regular season ends): blend prior rank linearly into an Empirical Bayes synthetic win-percentage scale `[250..750]` with shrinkage constant `K = 24`:
   - `priorWinPct = 750 - ((priorRank - 1) * 500) ~/ 29`
   - `gp = standing.wins + standing.losses`, `liveWinPct = gp > 0 ? (standing.wins * 1000) ~/ gp : priorWinPct`
   - `rnd = career.regularSeasonState!.completedRounds`
   - `blendedScore = priorWinPct * 24 + liveWinPct * rnd`
   - Rank all 30 teams by `blendedScore` descending, tie-breaking by `pointDifferential` descending, `pointsFor` descending, `priorRank` ascending, and `teamId` ascending (`TradeProjectionRankSource.blendedPriorAndLiveStandings`).
2. Else (`completedRounds == 0` or offseason phases): return `priorRank` (`TradeProjectionRankSource.priorSeasonStandings` when `seasonHistory.isNotEmpty`, else `TradeProjectionRankSource.preSeasonStarterStrength`).

### Step 2: Pick Base Value

- **Materialized current-year pick (`yearsOut == 0`, known `overallPick`):** preserve M012 `_pickValue(overallPick)`: `<=5 -> 96`, `<=14 -> 64`, `<=30 -> 36`, `<=45 -> 14`, `>45 -> 5`.
- **Unmaterialized future pick (`yearsOut = pick.draftYear - career.currentYear`, `1..4`):** using `r = rank(pick.originalOwnerTeamId)`:
  - **Round 1 (`baseR1`):** continuous 3-segment piecewise integer curve spanning `[36, 88]`:
    - `1 <= r <= 16`: `36 + ((r - 1) * 12) ~/ 15` (`36..48`)
    - `16 < r <= 25`: `48 + ((r - 16) * 22) ~/ 9` (`50..70`)
    - `25 < r <= 30`: `70 + ((r - 25) * 18) ~/ 5` (`73..88`)
  - **Round 2 (`baseR2`):** `r >= 16 -> 14`; `1 <= r <= 15 -> 6`.

### Step 3: Uncertainty Mean Reversion & Time Discounting

Integer-truncated (`~/`) deterministic formula:
- League medians: `medianR1 = 48`, `medianR2 = 10`.
- `strengthWeightPct = const [100, 75, 55, 40, 30][yearsOut]` (`yearsOut` in `0..4`).
- `timeDiscountPct = const [100, 88, 76, 65, 55][yearsOut]`.
- `blended = (base * strengthWeightPct + median * (100 - strengthWeightPct)) ~/ 100`
- `pickPoints = (blended * timeDiscountPct) ~/ 100`

**Bounds:** Every future R1 pick evaluates in `[24, 68]`; every future R2 pick evaluates in `[4, 11]`.

### Step 4: Strategy Multiplier, Anti-Hoarding, & Tie-Breaking

1. **Adaptive v2 franchise strategy (`strategyV2ForTeam`):** Production v1 `strategyForTeam` stays static and untouched. Under v2 evaluation, derive `blendedRank` from `projectTeamRanks`: `<= 8 -> contending`, `9..20 -> middle`, `>= 21 -> rebuilding`. When `regularSeasonState != null && completedRounds < 20` and blended rank tries to flip an initial prior-derived strategy across both tiers (`contending -> rebuilding` or `rebuilding -> contending`), clamp early extremes to `middle`; after `completedRounds >= 20`, sustained divergence shifts into `contending` or `rebuilding`.
2. **Incoming R2 diminishing returns:** Sort all incoming R2 pick values (current + future) descending, tie-broken by `(draftYear asc, originalOwner asc)`. Apply integer weights `[100, 60, 30]` percent (`~/ 100`) to the top 3 incoming R2 picks and `0%` to the 4th+ incoming R2 pick; outgoing R2 picks retain `100%` value so the AI neither overvalues incoming R2 spam nor undervalues its own outgoing R2 capital.
3. **Outgoing multi-R1 reluctance:** When AI sends `k >= 2` R1 picks (current + future) with raw outgoing R1 sum `outR1`, add surcharge `(outR1 * 15 * (k - 1) + 99) ~/ 100` to outgoing draft points.
4. **`draft = incomingDraftPoints - outgoingDraftPoints`**, then apply `TradeValuationService._score(strategy, basketball, control, finance, draft)`:
   - `contending`: `(13 * b + 5 * c + 10 * f + 7 * d) ~/ 10` (threshold `> 8`)
   - `middle`: `b + c + f + d` (threshold `> 6`)
   - `rebuilding`: `(8 * b + 15 * c + 10 * f + 15 * d) ~/ 10` (threshold `> 5`)
5. **Rebuilding `eliteReplacement` exception:** Preserves M012 (`strategy == rebuilding && outgoing.length == 1 && capRelief >= 800`), satisfied by either a materialized top-5 pick OR incoming R1 picks totaling `>= 90` draft points (`draft >= 80` net). R2 picks never satisfy `eliteReplacement`.
6. **Deterministic tie-breaking & stale quotes (`TradeOfferQuote`):** Acceptance requires strict inequality `score > threshold` (exact ties reject). `TradeOfferQuote` embeds ephemeral version metadata (`valuationVersion`, `balancingRevision`), canonical `proposalId` SHA-256 digest, `initiatingFranchiseId`, `counterpartyFranchiseId`, `careerContext`, and an authoritative SHA-256 `stateFingerprint` covering trade window, picks, draft horizon, transacting rosters/contracts/finances, same-season trade history, and league-wide 30-team competitive ranking inputs (including third-party teams). `TradeOfferService.executeAccepted` enforces all metadata checks, verifies `!identical` instance reload protection, verifies `stateFingerprint`, re-evaluates live before candidate reconstruction, and rejects stale/forged quotes via `TradeQuoteRejected` (`TradeQuoteRejectionReason`) without mutating career state.

### Exploit Evaluation

| Scenario | Classification | Mitigation |
|---|---|---|
| Repeatedly exchanging picks | Exploit | Blocked by same-season anti-retrade (`alreadyTraded`) and positive `score > threshold` margin. |
| Accumulating distant `Y+3`/`Y+4` picks unfairly | Exploit | Strict monotonic decay via `[88, 76, 65, 55]` discount + mean reversion (`Y+4` contender R1 = `24` vs `Y+1` bottom-5 = `68`). |
| AI surrendering excessive R1 capital | Exploit | Stepien Rule + `+15% * (k - 1)` outgoing multi-R1 surcharge + strategy threshold. |
| Combining 4–6 R2s for an elite player | Exploit | R2 incoming diminishing returns (`100/60/30/0%`, max ~26 pts) + `eliteReplacement` requires R1/near-peer starter. |
| Acquiring a replacement R1 to enable trading own consecutive R1 | **Legal strategy** | Mirrors NBA Stepien Rule; AI still prices net pick value gap (`acquired - sent`). |

### Numerical Worked Examples (Post T04B-03B Balancing)

| Original Team Tier | Rank `r` | `baseR1` / `baseR2` | `Y+1` R1 (`75%/88%`) | `Y+2` R1 (`55%/76%`) | `Y+3` R1 (`40%/65%`) | `Y+4` R1 (`30%/55%`) | `Y+1` R2 | `Y+4` R2 |
|---|---|---|---|---|---|---|---|---|
| **Tanking** | `29` | `84` / `14` | `(84*75+48*25)~/100 = 75` -> **`66`** | `67 ->` **`50`** | `62 ->` **`40`** | `58 ->` **`31`** | `13 ->` **`11`** | `11 ->` **`6`** |
| **Play-In** | `20` | `57` / `14` | `(57*75+48*25)~/100 = 54` -> **`47`** | `52 ->` **`39`** | `51 ->` **`33`** | `50 ->` **`27`** | `13 ->` **`11`** | `11 ->` **`6`** |
| **Playoff** | `12` | `44` / `6` | `(44*75+48*25)~/100 = 45` -> **`39`** | `45 ->` **`34`** | `46 ->` **`29`** | `46 ->` **`25`** | `7 ->` **`6`** | `8 ->` **`4`** |
| **Contender** | `3` | `37` / `6` | `(37*75+48*25)~/100 = 39` -> **`34`** | `41 ->` **`31`** | `43 ->` **`27`** | `44 ->` **`24`** | `7 ->` **`6`** | `8 ->` **`4`** |

---

## 7. Trade Transaction Integration

- **`TradeAssetKind.futurePick`:** Added alongside `player`, `pick`, and `rights` on `TradeAssetTransfer` (`kind: 'futurePick'`, `draftYear`, `round`, `originalOwner`, `from`, `to`; `overallPick == null`).
- **`PlayerTradeProposal`:** Add `futurePicksFromFirst` and `futurePicksFromSecond` (sorted canonically by `(draftYear, round, originalOwnerTeamId)`), with typedef `FutureDraftPickTradeAsset = ({int draftYear, int round, TeamId originalOwner, TeamId expectedOwner})`.
- **`PlayerTradeService.buildCandidate`:**
  - `hasAssets` accepts `futurePicks` so **pick-only** and **mixed player-and-pick** trades work cleanly.
  - Resolves each `FutureDraftPickTradeAsset` against `career.futureDraftPicks`: rejects with `unavailableAsset` if missing or `round` not `1|2`, `staleOwnership` if `currentOwnerTeamId != expectedOwner || != from.id`, `alreadyTraded` if `canonicalKey` already appears in `career.tradeHistory` for `currentYear`.
  - Updates `futureDraftPicks` immutably (`currentOwnerTeamId = to.id`), runs `Stepien` check on `(nextDraftOrder, nextFutureDraftPicks)`, then runs roster/rotation/financial checks unchanged.
- **Cross-season `futurePick -> pick` lineage in `GmCareer.validate`:**
  - Track logical pick ownership keyed by `'logicalPick:$draftYear:r$round:${originalOwner.value}'` across `tradeHistory` (mapping `TradeAssetKind.pick` via `draftOrder.pickAt(overallPick).round` or `seasonHistory`/`marketHistory` `draftOrder` when `draftYear < currentYear`, and `TradeAssetKind.futurePick` directly via `(draftYear, round, originalOwner)`).
  - The first receipt for a logical pick must have `from == originalOwner`; subsequent receipts (even when transitioning from `futurePick` in Year `Y-1` to materialized `pick` in Year `Y`) must have `from == prior.to`.
  - Validate the final owner of each logical pick against `futureDraftPicks` (if `draftYear > currentYear`), `draftOrder`/`draftExecutionState.selections` (if `draftYear == currentYear`), or `marketHistory` `draftOrder`/`selections` (if `draftYear < currentYear`).
- **Controller persistence & recovery:** Reuse `GmCareerController.evaluateTrade` / `executeTrade` (`_exclusiveCommandBlocker`, `_draftRecoveryRequired`, `TradeOfferService.executeAccepted`, save-before-publish). Any rejected trade or failed save leaves `futureDraftPicks`, `draftOrder`, rosters, finances, and `tradeHistory` completely unchanged, and failed saves lock mutations via `_draftRecoveryRequired` until reload. Historical player stints (`computeRegularSeasonPlayerStats`) are completely unaffected.

---

## 8. Schema v31 Migration & Validation

Schema v30 cannot represent `futureDraftPicks` or `TradeAssetKind.futurePick` receipts. Propose **career schema v31** (deferred until implementation authorization):

### Migration Rules (`<= v30` -> `v31`)

1. Decode all prior schemas (`v1..v30`) through existing codec migration stages cleanly.
2. **Fail-closed pre-v31 guards:** Any career JSON with `schemaVersion < 31` containing `futureDraftPicks` or any `TradeRecord` with `kind == 'futurePick'` throws `FormatException`.
3. **Deterministic initialization (zero RNG):**
   - If `draftExecutionState.isCompleted`: initialize `futureDraftPicks` for `[currentYear + 1, currentYear + 2, currentYear + 3, currentYear + 4]` (240 picks, `currentOwner == originalOwner`).
   - Else (`notStarted` or `inProgress`, including partial drafts): initialize for `[currentYear + 1, currentYear + 2, currentYear + 3]` (180 picks, `currentOwner == originalOwner`).
   - Covers: pre-draft careers, partially completed drafts, completed drafts, rollover-ready `playoffs` careers, and v1–v29 saves migrating through v30.
4. **Immutability:** Preserves `draftOrder`, `draftExecutionState`, `careerDraftRights`, `carriedUnsignedProspects`, `tradeHistory`, `marketHistory`, `seasonHistory`, `SeasonArchive` digests, player identities, and simulation fingerprints byte-for-byte. Invents zero retroactive trade receipts.
5. **Round-trip & idempotency:** `GmCareerCodec.encode(GmCareerCodec.decode(v30Json))` yields canonical v31 JSON; subsequent `decode` / `encode` cycles are byte-identical.

### Schema v31 Strict Validation (Fail-Closed)

Reject (`FormatException`) if:
- `futureDraftPicks` is missing or non-list in v31 JSON.
- Any `FutureDraftPick` has malformed fields, `round` not in `{1, 2}`, unknown `originalOwnerTeamId` or `currentOwnerTeamId`, `overallPick` field present, or `draftYear` outside the exact expected 3-year (`!isCompleted`) or 4-year (`isCompleted`) horizon.
- Any expected year in the horizon does not have exactly 60 picks (30 unique `originalOwnerTeamId`s in R1 and 30 in R2), or picks are non-canonically sorted/duplicated.
- Any `TradeRecord` `futurePick` has `draftYear <= seasonYear`, `draftYear > seasonYear + 4`, `overallPick != null`, or violates ownership-chain lineage.

---

## 9. Hardwood Command UI Requirements

Preserve the existing **Hardwood Command** design system (`HardwoodCommandTokens`, `AppPressable`, `CareerTeamTab`, `CareerTradeScreen`):

- **`TEAM > Draft Assets` (`_TeamSubView.draftAssets` in `CareerTeamTab`):**
  - Year-grouped cards/sections for the 4 upcoming drafts (`draftOrder` + `futureDraftPicks`), each split into **1st Round** and **2nd Round**.
  - Show original franchise crest/abbreviation, **Own / Acquired / Traded Away** status badges, and current owner.
  - Show actual slot (`#N`) for materialized `draftOrder` picks; for unmaterialized future picks, show projected tier (`Top-5 Projected`, `Lottery Projected`, `Playoff Projected`) grounded in public rank (§6) — **never display invented exact future pick numbers**.
  - Handle empty states cleanly (e.g., if a team traded away all picks in a given year, still render the year group showing "No picks held" plus any traded-away original picks).
- **Trade Center (`CareerTradeScreen`):**
  - Add a **Future Picks** section under each team's asset selector grouped by year/round alongside players, current-year picks, and unsigned rights; show trade-eligibility status (`Already traded this season` or `Window closed`).
  - Surface clear **Stepien Rule** explanations naming the affected franchise and consecutive years (e.g., *"Cleveland (or Team X) cannot hold zero 1st-round picks in both Year 3 and Year 4."*), plus existing ALPHA-02A trade-window reasons.
  - Show mixed player-and-pick and pick-only summaries cleanly in Trade Preview and Trade History (`Year 4 • 1st Round (via ABC)`).
- **Mobile readability:** Single-column responsive layout with `Wrap` / compact chips so narrow Android viewports (360dp) have zero horizontal overflow.

---

## 10. Ordered Implementation Decomposition

| Task | Scope & Dependencies | Expected Files / Interfaces | Acceptance & Regression Gates | Exclusions |
|---|---|---|---|---|
| **ALPHA-02B-T01** | Core asset model, invariants, serialization, staged v31 migration & validation foundation. *(No prior ALPHA-02B deps; production `currentSchemaVersion = 31` activation deferred to T02 for lifecycle safety)* | `FutureDraftPick`, `FutureDraftPickInventory`, `TradeAssetKind.futurePick`, `TradeRecord` (`futurePick` support + v30 guard), `CareerSetupService` initial inventory helper, `GmCareerCodec` staged v30->v31 migration/validation primitives | Unit/codec tests: model/inventory invariants, v30->v31 migration primitives across pre-draft/partial/completed/regular-season/playoff/v1–v29 saves, strict fail-closed validation, RNG preservation, existing career-progression regression safety. | No active `schemaVersion = 31` production activation, no replenishment/rollover changes, no trade execution, Stepien, valuation, or UI changes. |
| **ALPHA-02B-T02** | Draft horizon lifecycle, rollover integration, and schema v31 production activation. *(Depends on T01)* | `GmCareer.futureDraftPicks`, `GmCareerCodec` (`currentSchemaVersion = 31`), `DraftExecutionService` (`Y+4` replenishment on 60th pick), `NextSeasonPopulationService` (materialize `Y+1` preserving `currentOwnerTeamId`), `SeasonRolloverService` | Multi-season rollover & v31 round-trip tests: no reversion on rollover, slot from `originalOwnerTeamId`, 0/3+ picks per team through draft/signing/clearance, repeated/interrupted rollover determinism, schema v31 save/load. | No Stepien, trade execution, or UI changes. |
| **ALPHA-02B-T03** | Stepien validation & atomic trade execution. *(Depends on T01, T02)* | `PlayerTradeProposal`, `PlayerTradeRejection.stepienRule`, `PlayerTradeService.buildCandidate`, `GmCareer.validate` (`futurePick -> pick` lineage bridge) | Unit tests for all 8 Stepien cases, pick-only & mixed packages, cross-season `futurePick -> pick` re-trade, anti-retrade, failed-save rollback & recovery. | No valuation tuning or UI changes. |
| **ALPHA-02B-T04** | Deterministic valuation & AI trade behavior. *(Depends on T03)* | `TradeValuation` (`valuationVersion = 2`), `TradeValuationService`, `TradeOfferService` | Deterministic valuation unit tests across Tanking/Play-In/Playoff/Contender, R2 diminishing returns, multi-R1 reluctance, zero PRNG draws, stale-quote rejection across Round 10 transition. | No AI-initiated trades, swaps, or UI changes. |
| **ALPHA-02B-T05** | Draft Assets & Trade Center UI. *(Depends on T01–T04)* | `CareerTeamTab` (`Draft Assets` subview), `CareerTradeScreen` (future-pick selector, Stepien error copy, trade history labels) | Widget tests (360dp mobile + desktop): year/round grouping, Own/Acquired/Traded badges, projected tiers (no exact future slot), Stepien messages, mixed trade flow. | No new design tokens or non-trade screens. |
| **ALPHA-02B-T06** | Integrated multi-season reliability & acceptance closeout. *(Depends on T01–T05)* | Integrated core + Flutter acceptance suites, release builds, `specs/alpha-02b-future-draft-assets/acceptance-report.md` | Full core suite, full non-endurance Flutter suite, static analysis/format, 3-season future-pick endurance/rollover proof, release artifact verification. | No ALPHA-02C / protected picks / swaps. |

---

## 11. Acceptance Scenarios

1. Year 1 pre-draft (`H=[1..4]`), partial draft (`inProgress` locked), draft completion (`+Year 5` once), and rollover (`Year 2` materialized with traded owners, `futureDraftPicks = [3..5]`).
2. Traded future R1 and R2 picks never revert on rollover; slot order follows `originalOwnerTeamId` standings while selection/rights belong to `currentOwnerTeamId`.
3. Cross-season re-trade: `futurePick` acquired in Year 1 can be traded again in Year 2 as a `futurePick`, and again in Year 3 pre-draft as a materialized `pick`.
4. All 8 Stepien Rule cases (§5) plus trade-window and emergency/hardship preservation.
5. Deterministic valuation (§6) across all 4 team tiers, R2 spam rejection, multi-R1 reluctance, zero PRNG consumption, and stale-quote invalidation.
6. Schema v31 migration from v30 (pre-draft, partial, post-draft, rollover-ready, and v1–v29 chained), fail-closed malformed/tampered JSON, and unchanged `SeasonArchive` digests.
7. Hardwood Command UI (`TEAM > Draft Assets` and Trade Center) on mobile and standard layouts with zero overflow and zero invented exact future pick positions.

---

## 12. Consolidated Owner Decisions

| Decision | Proposal | Required Gate |
|---|---|---|
| Rolling horizon | 4 upcoming drafts (`Y..Y+3` pre-draft/in-progress; `Y+1..Y+4` post-draft), replenished once on 60th draft selection. | Approve 4-draft horizon & replenishment timing. |
| Stepien Rule | Simplified forward-looking R1 rule across active 4-draft horizon; acquired R1s count; R2s excluded; swaps/protections deferred. | Approve Stepien boundary & disclaimer. |
| Valuation (`v2`) | Deterministic integer formula: public rank (Round 10+ live standings else archived/roster) -> mean-reversion -> `[100,88,76,65,55]` discount -> strategy weights + R2 `[100,60,30,0]%` + multi-R1 `+15%(k-1)` reluctance. | Approve valuation weights & anti-exploit rules. |
| Lineage bridge | Bridge `(draftYear, round, originalOwner)` across `futurePick -> pick` in `GmCareer.validate`. | Deferred to `ALPHA-02B-T03`; approve receipt-chain validation update. |
| Schema v31 | Persist `futureDraftPicks` and `TradeAssetKind.futurePick` with deterministic v30 migration. | `ALPHA-02B-T01` foundation complete (staged); production `v31` activation & rollover materialization proceed in `ALPHA-02B-T02`. |
| Deferred scope | Protected picks, pick swaps, three-team trades, AI-initiated trades, extensions, waivers, cap overhaul, draft lottery redesign. | Confirm deferral for ALPHA-02B. |
