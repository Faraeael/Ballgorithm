# UX-05 (T07) — Deferred Draft Night & Free Agency Requirements

Status: **DEFERRED (Documented Only — Not Implemented in UX-05)**

These owner playtest requirements are captured for dedicated post-UX-05 milestones. No draft-clock rules, draft-day trade policies, or free-agency progression mechanics are modified in UX-05.

---

## 1. Draft Night Redesign (Deferred)
- **Reference Research:** Study authentic basketball management and sports draft-room UIs (e.g., NBA Draft broadcast boards, Basketball-GM, Out of the Park / Football Manager draft rooms) to establish a high-tension "Draft Night" presentation.
- **Franchise Branding:** Apply canonical `HardwoodFranchiseLogo` and franchise color accents across the draft ticker, pick order, on-the-clock banner, and completed pick log.
- **Optional Draft Clock:** Introduce an optional, toggleable pick timer (visual pacing only unless a separate timeout rule is approved).
- **Simulation Controls:** Provide explicit **Simulate Next Pick** and **Simulate to My Pick** controls so the human GM can skip AI picks cleanly without repetitive tapping.
- **Draft-Day Trading:** Support trading up, trading down, and exchanging current/future draft picks during Draft Night (requires dedicated core domain contract and validation).
- **Scouting Visibility:** Preserve qualitative `Est. POT` grade and ceiling range while keeping exact numerical potential hidden.

## 2. Free Agency Usability Redesign (Deferred)
- **Layout & Navigation:** Streamline browsing, filtering, and offer submission for mobile screens.
- **Clear GM Goals:** Explain upfront what the GM needs to accomplish during Free Agency (filling roster spots, managing cap room/exceptions, and targeting positional needs).
- **Phase Completion Clarity:** Clearly communicate how Free Agency rounds progress, when the phase ends, and how the GM completes or advances out of Free Agency.
- **Roster & Cap Visibility:** Surface a persistent compact summary of current roster count (standard / two-way), positional gaps, and remaining cap room / exceptions while preserving all authoritative financial and roster rules.
