# ALPHA-02C T00 — Architecture Audit and Proposed Design

**Evidence baseline:** `17b334b0ea4e2b4593b94acfe8d594386bb31b89`; ALPHA-02B acceptance report `specs/alpha-02b-future-draft-assets/t06-final-acceptance-report.md`. Findings below are observed unless labeled proposal.

## 1. Actual architecture and reuse

| Concern | Observed implementation | Implication |
|---|---|---|
| Career/state | `GmCareer` stores league, finances/contracts, trade history, draft order/future picks/rights, season phase/rounds, standings, season history, roster/rotation and staff state. Codec currently schema v31. | Existing immutable career is authoritative state. Keep business rules in pure Dart core. |
| Candidate legality | `PlayerTradeService.buildCandidate` constructs immutable post-trade career and rejects AI-AI because one side must equal user franchise. Checks asset ownership/contract IDs, duplicates, season anti-retrade, draft state, Stepien, roster/finance and related restrictions. | Reuse this validator and candidate construction; change participant authorization deliberately, not by bypassing it. |
| Quote/exec | `TradeOfferService` returns an ephemeral private-authenticated `TradeOfferQuote`, binds exact career/proposal instances, digest, context, versions and SHA-256 state fingerprint. `executeAccepted` performs live evaluation, candidate rebuild, then controller persistence. Human-only counterparty enforcement is explicit. | Do not forge or persist `TradeOfferQuote`; create separate typed AI authorization in same production trade path. Preserve live state checks. |
| Valuation | `TradeValuationService.evaluate` evaluates non-user side only. `diagnoseV2` accepts `evaluatingTeamId` constrained to proposal participants, uses `strategyV2ForTeam`, and returns reason/score/threshold/breakdown. Active version v2/revision 2. | Call `diagnoseV2` twice on same candidate. Both `accepted` must be true; retain strict existing safeguards. |
| Receipts | `TradeRecord` carries season, sequence, phase, completed round, two teams, sorted transferred assets, and first-team payroll impact. It validates contexts/asset classes and serializes into schema. No origin/initiator/market id. | Add provenance and market-key design only with schema migration and legacy default decision. |
| Trade window | `CareerTradeWindowPolicy` handles command/recovery blockers, eligible offseason/regular-season phases, draft/other offseason activities and deadline. `TradeRecord.lastRegularSeasonTradeRound == 55`. | Single source of window legality; market scheduler must not extend it. |
| Draft assets | `PlayerTradeProposal` already supports players, materialized picks, rights, future picks. Stepien and same-season anti-retrade are in core. ALPHA-02B accepted identity/materialization/history lifecycle. | No new asset types or valuation arithmetic. Candidate builder must use exact canonical ownership IDs. |
| Controller | `GmCareerController` serializes commands, tracks in-flight/recovery state, and saves before publishing. `simulateNextRegularSeasonRound` simulates one full round then `_saveCareerState`; batch loop advances and persists one round at a time. Rollover archive/next-save has explicit failure recovery. | Place market operation at explicit durable boundary; batch must stop at market checkpoint. Never commit market side effects separately from opportunity marker. |
| Storage | Active career save, backup/temp recovery, archive storage; load decodes active/backup. Failed career commands retain old in-memory career and recovery gate. | Persist transaction + processed-opportunity key together in one career save. Deterministic retry from last saved input. |
| AI precedent | `AiFreeAgentOfferPolicy` generates public-information-only offers for non-user teams, sorts team priority deterministically from `roundNumber` and team ID using FNV-1a, assesses roster-position/minimum-size needs, and accounts for payroll/cash before offer generation. | Reuse these constraints and deterministic rotation pattern as precedent, not its contract-specific valuation or free-agent execution code. |
| Staff/rotation | `CareerRotationSettings` is explicitly human-franchise preference; `StaffState` is present but no inspected trade valuation dependency uses coaching/staff. `strategyV2ForTeam` is existing franchise trade tier. | Do not create coach-driven trade mechanics or interpret human-only rotation settings as AI need data. |
| UI | Hardwood Command career/team/trade screens and trade history exist. Existing human offer preview/confirm relies on quote and object identity. | Reuse components and display persisted receipt provenance; no UI work in T00. |

## 2. Existing human-only assumptions

1. `TradeOfferService.counterpartyFor` treats the side other than `userFranchiseId` as AI. Valuation `evaluate` uses same shortcut.
2. `PlayerTradeService.buildCandidate` explicitly rejects when neither participant is the user franchise.
3. `TradeOfferQuote` authenticates a human-facing transaction and requires a quote bound to exact instances. AI-to-AI is explicitly rejected; no current bilateral production authorization exists.
4. Controller trade command surface accepts quote/proposal associated with human offer flow.
5. Trade records encode participants/assets but not transaction origin or market opportunity. Existing receipts cannot prove that a zero-result market checkpoint was processed.

Required adaptation: an internal `AutonomousTradeAuthorization`/service path with explicit team identities, no user participant, two v2 evaluations, proposal digest/version/state binding, production structural rebuild, and same save/recovery pathway. Retain human quote path unchanged. Do not make an autonomous service that transfers assets itself.

## 3. Proposed component contract

**Proposal only; no existing interface is claimed.**

- `FranchiseTradeNeedsAssessment`: pure projections from `GmCareer` public data, strategy v2, and current eligibility. Returns ordered position/asset priorities, not persisted player labels.
- `AutonomousTradeCandidateGenerator`: bounded canonical search, using supplied budget. T02 returns prospective `PlayerTradeProposal` descriptors only; it does not invoke the human-only structural builder, quote service, or valuation. Initial active templates: player/player; player/future R1; player/future R2; player/multiple future picks; player+future pick/player. Autonomous pick/pick and reciprocal R1 replacement are disabled; materialized picks and rights are deferred.
- `AutonomousTradeEvaluator`: T03 must rebuild each shortlisted package through authoritative `PlayerTradeService`, then invoke `TradeValuationService.diagnoseV2` once per participant on the same live before/after state. Both independent diagnostics and all structural safeguards must pass.
- `AutonomousTradeMarketService`: later deterministic scheduling/selection and sequential application. Immediately before execute, re-run structure and bilateral evaluation against latest state; use existing receipt builder.
- `GmCareerController` integration: serial operation; checkpoint round save, then market transaction applying transaction(s) plus processed-opportunity marker saved atomically. On save failure, publish nothing and set recovery-required. Human trade APIs remain stable.

Do not expose broad generic quote APIs or build framework abstractions for hypothetical future inbox features.

## 4. Bounded algorithm and complexity

For 29 non-user franchises, T02 provisional budget: `I=29` initiators; `P=3` selected partners per initiator; `V=2` package variants per selected partner; `G=174` generated packages; `N=12` global shortlist; `A=2` assets per side. Partner comparisons are bounded by `I × 28 = 812`; package attempts by `I × P × V = 174`. T02 performs only cheap deterministic screens, not full trade valuation or proposal construction through the human-only production validator.

T02 output can include at most 12 shortlisted candidates, not 12 accepted or legal trades. T03 performs authoritative structural validation and up to 24 bilateral v2 evaluations; failed candidates produce no transaction.

Worst-case T02 search is 812 potential partner comparisons and 174 package attempts before deduplication. At most 12 unique candidates reach T03; T03 may perform at most 24 independent v2 evaluations for those shortlisted packages. Full structural validation and bilateral valuation are not part of T02.

At supplied 68 ms Windows / 155 ms emulator valuation timing, 24 valuations estimate 1.632s / 3.72s; 4,176 estimate 283.97s / 647.28s; 20,184 estimate 1,372.5s / 3,128.5s. Costs exclude structural build, hashing, execution, and UI. Timings came from separate valuation/profile contexts and are planning estimates only. Avoid repeated state fingerprint creation per discarded package; preserve strict production revalidation for finalists.

## 5. Scheduling and interruption contract

Options:

- **Every 10 rounds, six checkpoints through R55 (recommended proposal):** predictable, fair cycles; six opportunities, workload bounded. Increases movement risk.
- **Fewer fixed checkpoints (e.g. R20/R40/R55):** less churn/runtime, slower response.
- **Event-driven (record/strategy change):** responsive but complicated trigger persistence and potentially expensive/repetitive; not recommended initially.
- **No schedule / explicit action:** no passive AI activity; does not meet autonomous GM objective.

Proposed round sequence: simulate and save checkpoint round, then process its market opportunity and persist the resulting career plus opportunity key atomically. T04 must verify both an eligible checkpoint with zero candidates and one with generated candidates but zero accepted trades; neither may force a transaction. T04 must also prove the approved round/market single-save boundary, command blocking, and crash/retry behavior. If constructing the combined result is not possible through the current controller, stop and return for owner review; do not silently use two saves.

No scheduled market after Round 55; defer offseason market until window/phase lifecycle tests identify a single unambiguous eligible opening. No market during active draft, playoffs/play-in, clearance, hardship/emergency operations, or recovery-required state.

## 6. Bilateral safety and receipts

Both teams have independent strategy, score, threshold, and hard rejection checks. One acceptance never overrides the other's rejection. `missingNaturalPosition`, `eliteReplacement`, `guaranteeBurden`, Stepien, legal ownership, cap/roster and window failures remain hard stop. Same-season traded assets remain unavailable through current validator.

Execution stages: (1) assert neither participant is human; (2) verify version/revision, digest, state identity/fingerprint; (3) structural candidate rebuild on current career; (4) compute both v2 diagnostics against same before/after; (5) reject unless both accept; (6) commit immutable candidate via controller save-before-publish; (7) return new career only after successful save. Any changed career invalidates authorization. Re-run stages 2–5 after any prior transaction in same market.

Proposed provenance: receipt `origin` enum and `initiatingTeamId`; market key is separate from receipt because zero trades create no receipt. Legacy record decode needs explicit legacy value and round-trip preservation. Receipt sequence remains globally deterministic. User-involved trades are never marked autonomous.

## 7. Persistence and schema proposal

Schema v32 is required in a later authorized phase. It must persist canonical processed market-opportunity keys even when a checkpoint yields no trades, plus explicit origin/initiator for newly recorded receipts. Atomic market-plus-round persistence is approved in principle; T04 must prove crash and retry behavior.

Migration must preserve v31 career state and never retroactively execute opportunities. For the current migrated season, mark scheduled rounds `<= completedRounds` processed; earlier seasons are historical and receive no newly simulated markets. Preserve old receipt provenance as `legacyUnknown` unless evidence explicitly identifies it. Never infer autonomous origin from participant IDs or receipt shape. No schema change is part of T01.

Failure cases:
- Crash before market save: last durable career unchanged; rerun same checkpoint deterministically.
- Crash after atomic save: market key and all receipts/assets persist together; reload skips duplicate.
- Save failure after candidate computation: old career remains published, recovery lock blocks mutations, reload then retries from durable state.
- State changes between search and execution: authorization rejected/recomputed; no stale candidate transfer.
- Repeated command: persisted market key makes it no-op/reject; receipts sequence and conservation remain stable.

## 8. Fairness, stability, and balance

Deterministic franchise order rotates across canonical non-user teams by season/checkpoint. Approved limits: one trade/franchise/checkpoint, two/franchise/season, six/market, twelve unique packages in the later global shortlist. These are adjustable calibration policies. No minimum trade count or counteroffers. T02 demonstrates reproducible checkpoint ordering, not equal-opportunity shortlist fairness; T06 must assess comparable opportunity and franchise concentration without strategy-equalization quotas.

Later workload: multi-seed league situations (contender, middle, rebuilding), treatment with market enabled vs identical disabled baseline. Record trades/season and franchise, zero-result markets, both-side accept rates and rejection reasons, candidate counts, moved players/picks, superstar movement, age, roster/position strength, payroll/guarantees, draft capital, standings parity, repeated pair/exploit rates, asset conservation, time and memory. Invariants (asset conservation, legal trade, no user transfer, deterministic replay, no duplicate market key, archive integrity) are separate from subjective target bands. Do not call outcomes NBA-realistic absent owner-reviewed external evidence.

## 9. Human-facing presentation

Later T05 extends existing league transaction/trade history. Each row should show season/date or round, origin, initiating franchise, other franchise, moved players and picks, original/current pick owner as relevant. Never show invented exact slots for unmaterialized picks. Motivations may be surfaced only as recorded input explanations (strategy, need, score/reason); not natural-language hallucination. AI offers to human, inbox, counteroffers, trade finder and block are deferred.

## 10. Unresolved owner decisions

1. T04 must detail schema v32 migration encoding for `legacyUnknown` receipts and processed checkpoint history.
2. T04 must demonstrate atomic round-plus-market persistence, including zero-trade completion and interruption recovery.
3. T06 must evaluate equal-opportunity shortlist access and concentration without quotas that suppress relevant candidates.
4. No offseason market in initial implementation. Any later offseason scope needs amendment.
5. T01 must expose only assessment data and never create or execute proposals.
6. T04 must verify zero-candidate and zero-accepted market completion without forced transactions, and investigate reproduced schedule, cap, or finance failures through supported career progression.

## 11. T03 implemented domain delta

The architecture table and proposals above describe the T00/schema-v31 baseline. T03 now implements shared structural preparation through the existing `PlayerTradeService` asset-transfer path, private human/autonomous authorization, two independent v2 diagnostics, and an internal exact-state-bound autonomous decision. Public human quote construction and execution remain unchanged.

Current career schema is v32. Receipts preserve `legacyUnknown`, `human`, or `autonomous` provenance and initiator; append-only market checkpoint dispositions preserve completed zero-trade opportunities and migration skips. A v31 migration records only current-season checkpoints already passed as skipped, never as executed.

T03 is **PARTIAL**: 57 structurally valid generated candidates received 114 individual v2 evaluations across five controlled markets; zero passed both sides. No successful autonomous receipt or asset application was demonstrated. T04 scheduling, controller integration, atomic persistence/recovery, and ordinary progression activation are not implemented. See `t03-acceptance-report.md` for test and limitation evidence.
