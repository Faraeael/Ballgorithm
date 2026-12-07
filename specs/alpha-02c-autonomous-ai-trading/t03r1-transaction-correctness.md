# ALPHA-02C T03R1 — Transaction Correctness Closure

## Verdict

**BLOCKED. T03 remains PARTIAL; T04 remains NO-GO.** The bounded controlled-fixture search did not produce a genuine bilateral acceptance, so no autonomous transaction was executed. No production code, valuation parameter, schema, candidate-generation behavior, or human trade behavior changed during T03R1.

## Baseline and integrity limits

- Workspace: `E:\ballgorithm-dev`; branch: `feat/m009-t05c-a-season-history`.
- Local and remote HEAD were both `7e70a3a7ce9078b6d76e1547b2859f3069d3a2db` at task start.
- Schema v32, TradeValuation v2, and balancing revision 2 remain the candidate baseline.
- Initial inventory showed the existing uncommitted T03 source, test, specification, and acceptance-report changes, plus the preserved untracked `.agents/`, `skills-lock.json`, and `specs/008-30-team-league/t08g-p1-allocation-current.md` paths.
- Complete Git diff, final status, and Git whitespace checks were not run. Therefore the complete compatibility-test diff and final worktree inventory are not certified here.

## Authorization and transaction boundary audit

`PlayerTradeService.buildCandidate` always creates private human authorization bound to `userFranchiseId`; callers cannot supply an origin or authorization. Its private shared builder applies the existing participant, asset, ownership, eligibility, anti-retrade, roster, rotation, financial, salary, Stepien, and career validations, then applies assets and creates the receipt.

`AutonomousTradeService.evaluate` accepts only generated shortlisted candidates, rejects human participants, checks market and career freshness, and invokes that same private builder with a sealed private autonomous authorization. It makes two independent v2/revision-2 `diagnoseV2` calls against the same pre-trade career and prepared result. Both must accept. `executeAccepted` binds the exact candidate, proposal, career object, digest, state fingerprint, versions, and decision; it rebuilds and reevaluates before returning the updated immutable career. No public caller-supplied origin, quote, or bypass flag authorizes AI-to-AI execution.

The new result uses a `TradeRecord` with autonomous origin, initiating franchise, and market context. `GmCareer._validateTradeHistory` requires autonomous participants to exclude the human franchise and validates receipt chronology and logical asset ownership. Public human quote and execution APIs retain human participation requirements.

## Controlled positive-control attempts

A first fixture construction using seed `81001` and contender setup failed before market construction. `clearOffseason` raised `financialTeamInvalid`: one franchise needed one minimum standard contract, but cap room `-720` plus authorized relief `700` was short by `20`. This was a fixture setup failure; no production finance code changed.

Subsequent valid regular-season fixtures used seed `20261028`, completed Round 10 through the existing career fixture helpers, and altered only test-career roster positions/ratings before scheduling. The bounded shortlist produced structurally valid player-for-player packages, but no package received approval from both sides. Representative actual v2 outcomes:

| Candidate | Initiator result | Counterparty result | Outcome |
|---|---|---|---|
| Team-18 / Team-11, `player-18-2` for `player-11-2` | `eliteReplacement`, score `-11`, threshold `5`, basketball `-20`, control `3`, finance `0`, draft `0` | accepted, score `57`, threshold `5`, basketball `66`, control `3`, finance `0`, draft `0` | rejected |
| Team-20 / Team-11, `player-20-2` for `player-11-2` | `eliteReplacement`, score `-8`, threshold `5`, basketball `-20`, control `3`, finance `3`, draft `0` | accepted, score `54`, threshold `5`, basketball `66`, control `3`, finance `-3`, draft `0` | rejected |
| Team-18 / Team-11, revised controlled roster | `eliteReplacement`, score `-6`, threshold `5`, basketball `-20`, control `2`, finance `7`, draft `0` | accepted, score `51`, threshold `5`, basketball `66`, control `4`, finance `-7`, draft `0` | rejected |
| Team-20 / Team-11, revised controlled roster | `eliteReplacement`, score `-12`, threshold `5`, basketball `-20`, control `0`, finance `4`, draft `0` | accepted, score `57`, threshold `5`, basketball `66`, control `6`, finance `-4`, draft `0` | rejected |

The controlled packages were rejected by the actual elite-replacement safeguard. No thresholds or safeguards were weakened. The test-only fixture code was removed; no failing diagnostic test remains. No authorization, receipt, or transaction result was forged.

The earlier naturally generated diagnostic remains unchanged: 60 candidates were evaluated; 12 had both sides reject, 41 had only the counterparty accept, four had only the initiator accept, three failed structural `capPayroll` validation, and zero were bilaterally accepted. Those results remain evidence of candidate-quality limits, not execution success.

## Security, migration, and human compatibility

The T03 focused suite passed 5/5 after removing the unsuccessful positive-control fixture. It covers independent v2 evaluation, processed/closed/stale market contexts, v31 migration checkpoint skips, duplicate append-only checkpoint markers, and receipt provenance validation. Real v2 diagnostics also demonstrated one-sided acceptance and structural rejection; rejected decisions refused execution.

The broader T03 candidate documentation records schema-v32 migration behavior: legacy receipts decode as `legacyUnknown`; migration skips only already-passed checkpoints and does not claim those markets executed; autonomous receipt provenance is participant-validated; archive histories are not rewritten. The accepted T03 baseline had 23 focused migration tests. R1's sequential full simulation_core suite passed 1,215 tests. Sequential `flutter test --concurrency=1 --exclude-tags endurance` passed 401 tests in 51:16. `dart analyze`, `flutter analyze`, and targeted formatting passed.

No independent persistent player-stint model was found in the inspected trade boundary. `tradeHistory` receipts are the authoritative persisted record of transfers; career profiles contain age, potential, and trajectory rather than team stints.

## Fairweather–Thackeray and candidate quality

The exact Team-22 Fairweather–Thackeray proposal remains documented in `t03-acceptance-report.md`, including Team-22 score `-55` versus threshold `8` and Team-24 score `45` versus threshold `5`. Its original career fingerprint and full participant state were not preserved. Exact reconstruction remains unproven; do not substitute another career and label it the original.

The evidence supports a compensation-construction concern: the initiator gave a player plus a future R1 and scored `-55`, while the counterparty accepted. That observation does not isolate whether target selection, compensation selection, template choice, or ranking caused the outcome. T03R2 should first preserve reproducible career/proposal identity and inspect a bounded candidate sample; it must not tune valuation thresholds to force acceptance.

## Performance and remaining gates

No accepted transaction existed for execution revalidation or transaction-application timing. Stage-separated timing measurements were not collected. Existing generated-candidate runs recorded two individual v2 calls per structurally valid candidate and no valuations for structurally rejected candidates. No Android performance claim is made.

T03R1 remains blocked because no bounded controlled career yielded a genuinely accepted bilateral proposal under unchanged v2/revision-2. No transaction execution, receipt conservation, or execution timing was demonstrated. Sequential core and Flutter non-endurance regression suites passed, but they do not satisfy the positive-control requirement. Git diff/status checks were not run; the final worktree inventory is not certified. T04 remains unauthorized and must not begin.