# UX-07A-R1 Owner Decision Summary

Status: prototype review only. No production behavior or gameplay policy changed.

## Visual direction

| Decision | Recommendation | Consequence |
|---|---|---|
| Market default | Card View | Stronger player identity and recruiting feel; List View remains available for comparison. |
| List View | Retain as a shared mode | Reuses market query, filters, sort and shortlist state; more efficient player comparison. |
| Reference E results direction | Approve or revise separately | E remains proposed; no owner approval is inferred. |
| Player portraits | Keep current neutral Hardwood portraits for now | Reference photos are not production assets; replacing them needs an approved, licensed asset plan. |

## Gameplay decisions still open

| Priority | Decision | Recommended next step |
|---|---|---|
| 1 | Market structure and resolution cadence | Keep current two-round model for the first production UX slice; evaluate expanded day/round cadence as a separate gameplay proposal. |
| 2 | Offer funding | Preserve current first-year cap, cash and roster reservations. Do not permit normal overcommitment without explicit priority and resolution rules. |
| 3 | Negotiation depth | Show existing valuation guidance accurately. Treat asks, interest, counteroffers and individual decision timing as new gameplay, not display-only production facts. |
| 4 | Shortlist persistence | Keep shortlist session-local in the prototype. Decide whether it should persist before adding save data. |
| 5 | Completion and roster recovery | Preserve current progression/recovery rules. Approve any player-facing recovery workflow only after confirming its exact engine behavior. |
| 6 | League results | Decide whether league-wide signing history belongs in the initial production scope; keep filters compact on mobile. |

The interactive target fixtures simulate selected future asks, interest, archetypes, outcomes and financial warning states. They do not establish those mechanics as available or approved. See `gameplay-capability-matrix.md`, `gameplay-recommendations.md` and `production-integration-plan.md` before authorizing production work.

## UX-07A-R2 additions

| Decision | Recommendation |
|---|---|
| Card/List switch form | Two icons with tooltips on 360dp and wider, one flip button below that; or add labels. |
| Advanced filters | Keep behind one Filters button; only filters backed by public data. Affordability is a first-year-ask check, not a guarantee. |
| Results | Show only engine outcomes (signed, declined, signed elsewhere); cross-round pending was removed. |
| Player identity | Keep neutral silhouettes with franchise tint; decide separately on generated appearance data or licensed portraits (`r2-player-identity-findings.md`). |
| Production market | R2 is test-only. The production market still has the R1 layout problems until UX-07B. |
