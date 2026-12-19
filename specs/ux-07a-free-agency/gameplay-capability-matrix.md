# UX-07A Free Agency Capability Matrix

Evidence is production code/spec/tests, not prototype fixtures. Schema remains v35 unless a future approved persistence decision changes it.

| Feature | Classification | Present behavior and source | Existing coverage | Gameplay implication / required change | Schema / next milestone |
|---|---|---|---|---|---|
| Card/List switching | MISSING — UI ONLY | `GmFreeAgentsScreen` renders one compact list. | `free_agents_ui_test.dart` | Add two presentations over one state; preserve anchor and filters. | None; UX-07B. |
| Search | MISSING — UI ONLY | No search field on market. | None | Filter public player name without losing state. | None; UX-07B. |
| Position filters | EXISTING — FUNCTIONAL | All/PG/SG/SF/PF/C chips. | `free_agents_ui_test.dart` | Keep current behavior; add to shared prototype state. | None; UX-07B. |
| Sorting | EXISTING — INCOMPLETE | OVR, age, name; no ask/market estimate sort. | `free_agents_ui_test.dart` | Expand only to supported visible values; deterministic tie-break. | None; UX-07B. |
| Affordable filter | MISSING — UI ONLY | Offer legality checks cap, cash, roster and pending reservations; no filter. | Offer/market service tests | Explain affordability as offer-term-specific, not a binary player property. | None; UX-07B. |
| Shortlisting | FIXTURE ONLY | No production shortlist state/action. | None | Prototype in-memory shortlist and empty/removal states. | None for session-only; persistence choice deferred. |
| Persistent shortlist | MISSING — PERSISTENCE | No shortlist field in `GmCareer`. | None | Decide local/session/career persistence only if product needs it. | Schema change only if saved; owner decision before production. |
| Player archetypes/strengths | MISSING — GAMEPLAY ENGINE | Public attributes exist; no canonical archetype or strength labels. | Attribute tests only | Create a documented public classification before showing as engine fact. | No schema if derived; ALPHA foundation first. |
| Player interest | MISSING — GAMEPLAY ENGINE | No per-player/team interest signal. | Offer evaluator tests | Do not imply team-specific likelihood before rule and disclosure design. | New engine state if persisted; ALPHA foundation. |
| Asking salary | MISSING — GAMEPLAY ENGINE | `FreeAgentMarketValueService` supplies estimated annual guidance, not a request. | `free_agent_offer_test.dart` | Label estimate honestly; real ask needs a player expectation model. | None for current; new model likely for true asks. |
| Estimated annual market value | EXISTING — FUNCTIONAL | Public OVR/age/position-based CU estimate, expected role and preferred duration. | `free_agent_offer_test.dart` | Present as estimate, never as ask/guarantee. | None; UX-07B. |
| Requested duration | MISSING — GAMEPLAY ENGINE | Valuation gives age-based preferred term; player has no request. | Offer tests | Distinguish preferred-term heuristic from player request. | New engine rule if added. |
| Adjustable salary/duration | EXISTING — FUNCTIONAL | Integer CU salary; category-specific duration selectors. | `free_agents_ui_test.dart` | Prototype input with existing bounds/increments; show invalid states. | None; UX-07B. |
| Contract type | EXISTING — FUNCTIONAL | Standard/two-way; two-way eligibility and fixed salary validated. | Acquisition/offer tests | Keep authoritative category bounds and eligibility. | None; UX-07B. |
| Multiple offers | EXISTING — FUNCTIONAL | Several players per human portfolio; one team/player/round; cap/cash/roster reservations. | `free_agent_market_round_test.dart` | Show aggregate reservation exposure accurately. | None. |
| Offer editing | EXISTING — INCOMPLETE | No edit command. While collecting, cancel and restage; locked offers immutable. | UI/controller tests | Target-mode Edit must call cancel/resubmit only if accurately labeled; no post-lock edits. | None for UX; future engine command only if needed. |
| Offer withdrawal | EXISTING — FUNCTIONAL | Cancel staged offer before lock; none after lock. | `free_agents_ui_test.dart`, controller test | Confirmation may be prototype; production currently cancels directly. | None. |
| Counteroffers | MISSING — GAMEPLAY ENGINE | No player response or counteroffer state. | None | Needs explicit negotiation rules, acceptance authority and deterministic resolution. | Persistence/schema likely; ALPHA foundation. |
| Pending offers | EXISTING — FUNCTIONAL | Staged, persisted, reserved, unresolved until round resolution. | Controller/UI tests | Label as pending, not signed; explain reservations. | v35 already stores it. |
| Financial exposure | EXISTING — INCOMPLETE | Reservation enforcement and individual projection exist; no portfolio summary. | Controller and offer tests | Separate confirmed payroll, pending first-year reservations, multi-year TCV and hypothetical all-accept exposure. | None if derived; UX-07B. |
| Competing teams | EXISTING — FUNCTIONAL | Deterministic AI offers sealed at lock and compete with human offers. | Market-round/core tests | Current UI says AI competition but hides bids before resolution. | v35 stores AI offers/outcomes. |
| League signing history | EXISTING — INCOMPLETE | Per-round records and acquisitions persist; board shows current outcomes (maximum 8), summary lists acquisitions. | Market/history tests | Add filters/feed only if mobile comparison remains readable. | v35 already persists source data; UX-07B. |
| Player comparison | MISSING — UI ONLY | No comparison route. | None | Compare only public fields; maintain clear mobile density. | None; UX-07B. |
| Previous-season statistics | EXISTING — INCOMPLETE | Career archive/statistics data exist for played roster seasons; free-agent dossier carries no stats and profile does not attach former team. | Profile/archive tests; no FA-specific coverage | Surface only verified player-season archive data; show unavailable when none. | Likely no schema; UX-07B. |
| Round results | EXISTING — INCOMPLETE | Durable exact results per round; production board displays latest round with limited rows. | `free_agent_market_round_test.dart`, UI test | Show persisted round results and outcome reason without implying hidden preferences. | v35 supports. |
| Final market recap | MISSING — UI ONLY | Market status and history exist; no dedicated final completion screen. | Progression tests | Summarize current confirmed acquisitions and readiness; distinct from browsing. | None; UX-07B. |
| Roster-shortage recovery | EXISTING — FUNCTIONAL | Clearance, hardship and emergency services; constrained by legal vacancy, position, cap/cash and player acceptance; human confirms exceptional actions. | Clearance/lifecycle tests | Explain actual next recovery step; never invent guaranteed signing. | v35 state exists. |
| Shortlist signed-elsewhere retention | FIXTURE ONLY | No production shortlist. | None | Target fixture retains signed players and records destination for owner review. | No production persistence yet. |
| Player decision timing | EXISTING — FUNCTIONAL | Deterministic simultaneous offer portfolio, then serial player-ID resolution; no calendar/day timing. | Market round tests | Round confirmation must say all unresolved offers lock and resolve now. | v35. |
| Offer-priority policy | EXISTING — FUNCTIONAL | Offers reserve resources; resolver processes players in sorted ID order, not GM priority. | Market/persistence tests | Do not imply GM priority or conditional overcommitment. | No change in UX milestone. |

Prototype-only POT grades, interest, asks, archetypes, competition cards, edit/withdraw, status feeds and player preferences remain FIXTURE ONLY. No prototype fixture establishes an engine capability.

## Source map

| Source path | Symbols / authoritative responsibility |
|---|---|
| `packages/simulation_core/lib/src/models/free_agent.dart` | `FreeAgentPool`, `PublicFreeAgentView`, `FreeAgentEntry` |
| `packages/simulation_core/lib/src/models/free_agent_market.dart` | `FreeAgentMarketState`, round history, outcomes, acquisition/history records |
| `packages/simulation_core/lib/src/models/free_agent_offer.dart` | `FreeAgentOffer`, offer status and terms |
| `packages/simulation_core/lib/src/career/free_agent_market_service.dart` | `FreeAgentMarketService.startRound`, `stageHumanOffer`, `cancelHumanOffer`, `prepareResolution`, `resolveNext` |
| `packages/simulation_core/lib/src/career/free_agent_market_value_service.dart` | `FreeAgentMarketValueService` and salary/role guidance |
| `packages/simulation_core/lib/src/career/free_agent_offer_evaluator.dart` | `FreeAgentOfferEvaluator`, `CompetitiveOfferRanker` |
| `packages/simulation_core/lib/src/career/ai_free_agent_offer_policy.dart` | `AiFreeAgentOfferPolicy.generateOffers` |
| `packages/simulation_core/lib/src/finance/financial_rules.dart` | `FinancialRules`, contract schedule and legal bounds |
| `packages/simulation_core/lib/src/career/offseason_progression_resolver.dart` | `OffseasonProgressionResolver.evaluate` |
| `packages/simulation_core/lib/src/career/offseason_clearance_service.dart` | bounded roster-clearance choices |
| `packages/simulation_core/lib/src/career/offseason_readiness_gate.dart` | `OffseasonReadinessGate.evaluate` |
| `packages/simulation_core/lib/src/career/gm_career.dart` and `gm_career_codec.dart` | persisted career/market state and schema-35 codec |
| `lib/features/career/career_controller.dart` | `GmCareerController` market commands and save/recovery transaction behavior |
| `lib/features/career/career_home_screen.dart` | Career Home/offseason roadmap and Free Agency progression routes |
| `lib/features/career/free_agents_screen.dart` | `GmFreeAgentsScreen` market list, filters and sorting |
| `lib/features/career/free_agent_offer_screen.dart` | `GmFreeAgentOfferScreen` terms, projection and confirmation |
| `lib/features/career/league_market_summary_screen.dart` | `GmLeagueMarketSummaryScreen` league acquisitions/results |
| `lib/features/career/offseason_clearance_screen.dart` | human-facing recovery route |
| `test/free_agents_ui_test.dart` and `test/free_agent_market_controller_test.dart` | production route/controller regression coverage |