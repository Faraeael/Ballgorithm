# UX-07A Current Free Agency Audit

Status: audit evidence only. No production file changed.

## Baseline and scope

- Branch `feat/alpha-05-contract-lifecycle`; HEAD `d5dd662bcf5841c91b8bdd9ffb035343889e9cb8`; tree `4db94469355628046ad28e4f7b56c9f81a23729f`; upstream ahead 4 / behind 0.
- Save schema v35; Flutter 3.44.2; Dart 3.12.2.
- `GmCareerCodec.currentSchemaVersion` is 35. Free agency market, offers, round history, acquisitions, clearance and hardship are already in `GmCareer` serialization.
- The only starting worktree changes are three Windows Flutter-generated CRLF files. Preserve and exclude them.

## Lifecycle and source-of-truth

| Stage | Authoritative behavior | Evidence |
|---|---|---|
| Market population | Initial pool has 90 deterministic players, 18 per position. Public view contains name, position, age, 12 public attributes and OVR; hidden potential/trajectory stay in `FreeAgentEntry`. | `packages/simulation_core/lib/src/models/free_agent.dart` — `FreeAgentPool`, `PublicFreeAgentView`; `FreeAgentGenerator`; `specs/008-30-team-league/t08a-free-agent-pool-spec.md` |
| New market players | Released players retain player/profile identity in the pool; release ledger stores former team and restriction. At rollover, expiring contracted players and unsigned pool players carry forward, age/develop, and deterministic generation tops up to 90 and 12 per position. Maximum-age free agents retire. | `player_release_service.dart` — `submitRelease`; `season_rollover_planner.dart` — `eligibleExpiringFreeAgents`, `carriedForwardFreeAgents`; `next_season_population_service.dart` — `addExistingFreeAgent`, top-up; `season_rollover_service.dart` |
| Entry | Free Agency follows completed rookie draft and completed AI rookie decisions. Board view does not start the market. GM explicitly starts Round 1. | `OffseasonProgressionResolver.evaluate`; `FreeAgentMarketService.startRound`; `GmCareerController.startFreeAgencyRound` |
| Rounds | Exactly two explicit rounds. GM may lock with zero human offers. Round 2 starts only after Round 1 completes. No calendar days or individual decision clock. | `free_agent_market_service.dart` — `startRound`, `prepareResolution`; `t08g-competitive-free-agency-spec.md` |
| Offer submission | Human submits one offer per player/team/round while collecting. Standard or two-way, with category-specific duration and salary rules. Submission is pending, not signing. It reserves first-year cap/cash/roster capacity. Before lock, GM may cancel and restage; after lock, terms cannot change. | `FreeAgentMarketService.stageHumanOffer`, `cancelHumanOffer`, `_validateReservation`; `GmCareerController.stageFreeAgentOffer`, `cancelFreeAgentOffer`; `free_agent_offer_screen.dart` |
| Competition | Lock generates deterministic, sealed AI offers for 29 franchises. Player-side evaluation checks public valuation, term, role/situation fit and legal finances. Accepted offers rank by annual salary, preferred-duration distance, public team fit, then deterministic tie-break. No random draw or hidden potential input. | `AiFreeAgentOfferPolicy.generateOffers`; `FreeAgentOfferEvaluator`; `CompetitiveOfferRanker.rank`; T08E/T08G specs |
| Resolution | Offer set and sorted player IDs persist before resolution. Controller resolves one player at a time and saves each result before publishing/continuing. A save failure retains prior visible career, sets recovery-required, blocks further commands until reload. | `FreeAgentMarketService.prepareResolution`, `resolveNext`; `GmCareerController.resolveFreeAgencyRound`, `_saveCareerState`, `_runCareerCommand`; `test/free_agent_market_controller_test.dart` |
| Completion | Round 2 completion ends the ordinary market. It does not start the season. Unsigned players remain in the pool until later rollover/retirement. Released players cannot be re-signed by their former team during that season. | `FreeAgentMarketService`; `PlayerReleaseService`; `OffseasonProgressionResolver` |
| Roster readiness | Season start needs at least 14 standard players, every position covered, no training-camp players, valid roster limits, and valid manual rotation. League readiness checks all 30 franchises. | `RosterRules.validateRegularSeasonReadiness`; `OffseasonProgressionResolver.evaluate`; `OffseasonReadinessGate.evaluate`; `GmCareerController.startRegularSeason` |
| Recovery | Post-market recovery is not another ordinary market round. It uses bounded offseason clearance, then eligible hardship/emergency steps, with explicit human confirmation and financial/legal revalidation. Recovery is not guaranteed if finances, position coverage, or player willingness block. | `offseason_clearance_service.dart`; `HardshipSettlementService`; `EmergencyRosterService`; `GmOffseasonClearanceScreen`; `OffseasonReadinessGate` |
| History | Current market stores both completed round records and all outcomes. Rollover archives market, offer, acquisition, clearance, hardship and draft records in `SeasonMarketHistoryRecord`. | `FreeAgentMarketState.roundHistory`; `SeasonMarketHistoryRecord.fromCareer`; `season_rollover_service.dart` |

## Production routes and exposure

- Career Home uses `OffseasonProgressionResolver` to sequence Draft → AI Rookie Signing → two Free Agency rounds → Team Needs/Rotation → Start Season. `career_home_screen.dart` owns entry/resume routing. `career_market_tab.dart` provides a second Free Agency Pool route.
- `GmFreeAgentsScreen` shows round/status, pool count, pending human offers, human/AI acquisitions, league-ready count, position filters and sort by OVR/age/name. It lists compact cards with OVR, role, six attributes, estimated annual market value, preferred duration and remaining player-side attempts. No search, Card/List toggle, shortlist or affordability filter.
- Offer screen supports standard/two-way, integer CU salary and duration; displays estimated market guidance, schedule, current cap room, proposed payroll, projected year-end cash, roster capacity and remaining attempts. Confirmation states AI teams compete. Submission stages an offer; it does not sign immediately.
- Current profile uses `FreeAgentPlayerDossier(PublicFreeAgentView, MarketValuation, developmentHistory)`. It omits true potential/trajectory. It shows past recorded OVR/attribute development history, not future trajectory. The dossier has no free-agent season-stat field, so the profile's season-stat card reports no games rather than historical free-agent stats. Former franchise and player preferences are not in this dossier.
- Market results on the board show only the latest round, capped to eight outcomes. League summary lists acquisitions and franchise obligations, not a readable player-by-player round feed. Durable complete history exists behind that limited UI.
- Visual evidence from the real league-summary route shows its `→` acquisition separator as unsupported glyph boxes in the Flutter test renderer (`league_market_summary_screen.dart`, `GmLeagueMarketSummaryScreen`). The existing pending-offer label also has poor dark-surface contrast. Both are production UI findings; this audit made no production edits.
- Career Home's round 1 complete CTA says `Complete Free Agency` while opening the market where `Start Round 2` is the next action. Recommend clearer target copy: `Enter Round 2 Market`; no production change authorized here.

## Contracts and finance

- Currency is integer Credit Units (CU), not dollars. Standard salary is 400–8,000 CU/year, two-way is fixed at 250 CU, standard terms are 1–4 years, two-way 1–2 years. Annual raises are 5% rounded down and later years must remain within salary ceiling.
- Salary cap is 41,000 CU. Cap payroll includes active standard salary and guaranteed liabilities; two-way salary is excluded. Cash payroll includes standard, two-way and guaranteed cash liabilities. Projected year-end cash also subtracts operating commitments and adds revenue.
- A submitted standard offer reserves first-year cap/cash and roster capacity during the offer portfolio. It is not an executed contract. The production UI computes individual projected impacts but lacks aggregate offer-exposure summary.
- Offers are fully guaranteed under current acquisition construction; GM cannot select guarantee years, options or contract structures.

## Player and AI information boundary

- Public view supports exact current OVR and attributes, position and age. No POT grade, ask, preference, interest, archetype, previous franchise, or player-facing market competition data exists on that view.
- The valuation service produces an estimated annual salary, expected role and preferred duration from public information. It is guidance, not a player request or acceptance guarantee.
- The offer evaluator and AI use public roster/position depth, financials, franchise situation, age, OVR and attributes. No individual loyalty, contender preference, play-time promise, personality or decision timing exists.
- Player acceptance is deterministic. Rejected human offers consume a bounded attempt; outbid and financially unavailable results do not. A player can remain unsigned.

## Existing tests reviewed

- `test/free_agents_ui_test.dart`: 5 widget tests for board entry, pending offer submission, pre-lock cancellation, resolution/results/summary and 360×640/393×852 layouts.
- `test/free_agent_market_controller_test.dart`: 4 controller tests for persistence/reload, failed staging write, duplicate resolution and failed resolution recovery.
- Core coverage includes `free_agent_pool_test.dart`, `free_agent_offer_test.dart`, `free_agent_acquisition_test.dart`, `free_agent_market_round_test.dart`, `ai_free_agent_position_coverage_test.dart`.
- Progression/recovery coverage includes `offseason_clearance_ui_test.dart`, `league_offseason_workflow_test.dart`, `ux_03_automatic_offseason_test.dart`, and `alpha_02b_t06_integrated_lifecycle_test.dart`.

Audit only. No production behavior changed; no gameplay conclusion implies owner approval.