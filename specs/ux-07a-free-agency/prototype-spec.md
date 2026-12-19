# UX-07A Prototype Specification

Status: test-only interaction design. Not production acceptance or owner approval.

## UX-07A-R1 visual reconciliation

- Compared all five owner images directly with original Flutter renders. Comparison sheets and refined screenshots live in `E:\ballgorithm-releases\UX-07A-R1\`; originals remain untouched in `UX-07A`.
- Card View now gives the existing Hardwood headshot and semantic OVR role more visual weight. List View adds aligned player/OVR/annual-ask headers while keeping the same market state.
- Negotiation actions stay visible in a safe-area footer; target asks/interests remain simulated. Current-engine route retains valuation-guidance semantics.
- My Offers names valid staged first-year reserves and labels the over-cap sample hypothetical. Results adds round outcome, confirmed commitment, remaining-capacity and roster summaries.
- E remains proposed; no owner approval inferred. See `reference-analysis.md`, `visual-review.md`, `screenshot-inventory.md` and `owner-decision-summary.md`.

## Modes and architecture

- `test/ux_07a_free_agency_prototypes_test.dart` is the runnable widget-test entrypoint and screenshot generator.
- `Ux07aModeChooser` separates actual production routes from the visual target. Current Engine opens `GmFreeAgentsScreen`; production offer navigation opens `GmFreeAgentOfferScreen`; resolved activity uses `GmLeagueMarketSummaryScreen`.
- Proposed Target uses `Ux07aPrototypeScreen` and one shared `Ux07aPrototypeSession`. Market search, position, sort, Card/List mode, shortlist, offer terms, offers, results and progression share that session. Back navigation preserves route state. View mode and shortlist are memory-only.
- All target fixtures live under `test/ux_07a/fixtures.dart`. No fixture reaches `GmCareer`, `GmCareerController`, simulation services or production source.
- Target salary bounds, standard/two-way eligibility and annual schedule calculations reuse `FinancialRules`; these controls demonstrate existing rules, not new rules. The scenario's franchise financial values, roster, fictional signings and outcome set are illustrative.

## Truth boundary

Current Engine captures use an isolated `InMemoryGmCareerStorage` career, actual generated free agents, actual controller commands and actual production routes. Market, negotiation, staged offers and resolved market summary are captured separately. The widget-test scenario never touches a user save.

Proposed Target includes fixture-only player names and identities, public-attribute values, qualitative POT grades, archetypes, strengths, asking salaries, requested years, interest, prior-franchise examples, fictional statistics, sample pending offers, destinations, result statuses, financial examples and readiness outcomes. These values are not production capabilities or saved state. The capture inventory marks these fields per file. Target-mode editing, withdrawal, simulated result filtering and round completion change only the test session.

The sample `12,500 + 9,200 + 7,800 = 29,500 CU` warning is target-only. Against `18,500 CU`, unadjusted capacity is `−11,000 CU`. It is not a legal current-engine offer set: standard salary is capped at 8,000 CU/year. Normal target pending offers reserve their stated first-year amounts and display the remaining capacity separately.

## Interaction map

1. Career Home prototype enters or resumes the market.
2. Market supports name search, all/PG/SG/SF/PF/C filters, overall/age/name/asking-salary sort, an affordability filter, Card/List toggle, shortlist star and player-profile navigation.
3. Card and List share one state. Their ScrollController retains offset across mode changes. Returning from Profile preserves query, filter, sorting, shortlist and current route.
4. Shortlist retains unavailable players and shows destination where known. The player may remove a name or reopen its profile.
5. Profile shows fixture-only public presentation, twelve attributes, available example historical stats, contract outlook and availability. Unavailable players cannot be offered. An existing target offer exposes Edit Offer.
6. Negotiation compares player request, franchise capacity and proposed terms. Typed salary and 100-CU step buttons, duration controls, standard/two-way eligibility, live cap/cash/roster feedback, invalid states and a confirmation dialog are interactive. Submission remains pending; confirmation explicitly says no contract or payroll commits until resolution.
7. My Offers shows confirmed payroll, pending reservations, cap room after offers, projected cash, individual terms and total value. Edit, withdrawal confirmation and empty state are target-only.
8. Round confirmation names the stage, active offers, reservation exposure and roster need. Cancel leaves state unchanged. Confirm advances exactly one stage; final resolution opens a separate completion view.
9. Results filter by result class, round and destination franchise. A result filter never advances the current market. Career Home displays not-started, in-progress, final, completed, shortage and ready states.
10. Completion and readiness outcomes are visual fixture states. No target interaction executes recovery, starts a season, saves state or changes the real controller.

## Responsive and accessibility decisions

- Preserve `HardwoodCommandTheme`, theme extensions, component tokens, canonical team identity/logo, neutral player headshot, `HardwoodRatingValue`, `HardwoodPrimaryCta`, `HardwoodSectionHeading`, `AppPressable`, Barlow typography and existing Material icons.
- Use safe-area-aware scaffold/body/bottom navigation, scrollable market/offer/result content, a 960-dp desktop split and compact aligned List columns.
- Salary fields accept direct numeric entry for speed; increment controls remain available. Salary and shortlist actions have accessible labels; status uses text and icons, not color alone.
- Responsive acceptance covers 320×640, 360×800 through existing production tests, 393×852, 412×915 and 1280×800. Target captures add 1.5× scale; focused tests cover 1.25×.
- Owner references A–E were opened and visually compared with original and R1 Flutter captures. Comparison remains composition-based: the owner images use generated photo and orange hardwood treatments that do not replace Ballgorithm's approved Hardwood identity. See `reference-analysis.md` and `visual-review.md`.
