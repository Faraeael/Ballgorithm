# UX-07A Production Integration Plan

Analysis only. No production source, save model, rules or dependencies changed.

## Recommended sequence

1. If the product requires player-specific asks, interest, qualitative POT, archetypes, counteroffers or individual decision timing, specify and approve those gameplay rules first in a separately authorized Free Agency foundation milestone. Current valuation is guidance, not a player request; adding these labels without rules would fabricate gameplay.
2. Otherwise proceed directly to a separately authorized production UI milestone using existing engine facts and the two-round market. Preserve explicit offer staging, reservations, locked-round resolution and existing recovery gates. Do not silently add unsupported player fields.
3. Resolve owner decisions before production work: Card or List default; shortlist lifetime; whether to display only existing valuation fields; current offer edit UX via cancel/restage; and how much persisted market history belongs in the mobile UI.

## Reuse existing authoritative state

- Entry and progression: `OffseasonProgressionResolver`, Career Home, `GmCareerController.startFreeAgencyRound`, and the existing two-round market state.
- Market: `FreeAgentPool`, `PublicFreeAgentView`, `FreeAgentMarketValueService`, and current `GmFreeAgentsScreen` filters/sort.
- Offer: `GmFreeAgentOfferScreen`, `FinancialRules`, `FreeAgentMarketService.stageHumanOffer`, controller cancellation, and the current `GmCareer` finance/reservation views.
- Competition and results: `AiFreeAgentOfferPolicy`, `FreeAgentOfferEvaluator`, `CompetitiveOfferRanker`, persisted outcomes/history and `GmLeagueMarketSummaryScreen`.
- Readiness/recovery: `OffseasonReadinessGate`, `OffseasonClearanceService`, `HardshipSettlementService`, `EmergencyRosterService`, and `GmOffseasonClearanceScreen`. Use the actual readiness result and existing bounded recovery steps. Do not invent a guaranteed recovery signing.

## UI data contract

- Expose exact public age, position, OVR and attributes, with qualitative POT only if an approved source exists. Current `PublicFreeAgentScoutingView` equivalent for this market has no POT grade.
- Label `MarketValuation.estimatedAnnualSalary` as an estimate, not asking salary. Label preferred duration as valuation guidance, not player request. Do not show team-specific player interest, loyalty, contender preference, hidden thresholds or true potential; none exists in current public market state.
- The free-agent dossier currently carries no previous-season stat line or former franchise. Use an archived statistic only after a player/season identity join is proven; otherwise state unavailable.
- Financial summary must distinguish current cap room, projected cash, confirmed commitments, pending first-year reservations, proposed annual salary and full multi-year contract value. Derive from authoritative `Finances`, `FinancialRules`, staged offers and controller validation; do not duplicate accounting or call a non-cap value cap space.
- Current submissions reserve cap/cash/roster resources. Offers resolve together after lock, with sealed deterministic AI offers and player-ID resolution order. Keep confirmation copy explicit; do not add conditional overcommitment, signing priority or edit-after-lock.
- Existing current UI supports pre-lock cancellation and restaging, not an edit command. A future UI may present this as an edit affordance only if it preserves cancel/restage semantics and failure recovery.
- Current result/history state persists in schema v35, but UI is limited. A results feed can be derived from existing records if chronology and destination identities remain authoritative.
- Shortlist is absent from `GmCareer`. Start session-local unless owner explicitly requires cross-route persistence. Career persistence would require a schema decision and migration review; no schema change is authorized here.

## UI and verification work for a future authorized milestone

- Reuse Hardwood theme, canonical franchise catalog/logo, neutral headshots, rating components, money formatter, section headings, primary CTA, AppPressable and bundled fonts.
- Build one market state with Card/List modes, search, supported sort/filter controls, a contextual profile, visible pending offer state and explicit two-round progression.
- Route actual current routes and return to authoritative refreshed state. Prevent duplicate submission through controller commands; do not rely on widget visibility for legality.
- Keep all data in user-controlled offline career state. Preserve existing recovery-required and save-failure behavior. Add no schema fields unless a reviewed specification requires them.
- Add widget tests for navigation/state retention, invalid/stale actions, offer confirmation, cancellation, financial projections, save/reload and readiness. Keep statistical/gameplay behavior out of a UI-only acceptance claim.
- Verify production routes at supported small phones, 1.25×/1.5× text and 1280×800 before any visual acceptance.

## Migration and rollback

The audited v35 model already persists market rounds, pending offers, outcomes, acquisitions, history and clearance/hardship state. This prototype needs no migration. Any persistent shortlist, player-request model, interest system, counteroffer state or day-based progression is a separate data-contract change: identify canonical fields, validate old v35 loads, define rollback/recovery and obtain approval before implementation.
