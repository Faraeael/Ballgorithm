# UX-07A-R1 Reference Analysis

Status: references opened and compared with rendered Flutter prototypes. Direction input only; no gameplay, production or owner-approval claim.

## References actually inspected

Directory: `E:\ballgorithm-releases\UX-07A-References\` (unmodified). All five files opened as images.

| Ref | File | Approval | Content observed |
|---|---|---|---|
| A | `A-Card.webp` | Approved direction | Photoreal portrait cards, large gold OVR, star, salary pill with colored Interest word, Market/Shortlist/Offers/News tabs, position chips, orange "Advance to Round 2" CTA. |
| B | `B-List.webp` | Approved direction | Dense list rows, small portraits, aligned OVR and salary columns, same header/filters as A. |
| C | `C-Negotiation.png` | Approved direction | Portrait + OVR block, Player Request / Interest, team cap/roster strip, salary and years steppers, total contract, projected cap, Cancel / Send Offer. |
| D | `D-Offers.png` | Approved direction | Active-offer cards with status, terms, edit/withdraw, exposure summary. |
| E | `E-Results-proposed.png` | Proposed, pending owner approval | Round results (signed/pending/lost), destination logos, league signings, financial summary, "Advance to Round 2". |

## Classified differences (original UX-07A vs reference, and R1 response)

Classes: 1 Hardwood adaptation, 2 mobile accessibility, 3 engine limitation, 4 visual defect, 5 interaction defect, 6 fixture-only mechanic, 7 owner decision.

| Screen | Difference | Class | R1 action |
|---|---|---|---|
| A Card | Portrait, OVR and name were small; card read as a database row. | 4 | Larger portrait (82 to 112), larger OVR tile, name on its own line, salary + interest emphasized. |
| A Card | Photoreal portraits, wood texture, orange gradients. | 1 / 7 | Kept neutral Hardwood headshot and flat dark surfaces; no new assets or dependencies. Portrait art needs owner/licensing decision. |
| A Card | Interest, archetype, ask, POT per player. | 6 | Target mode only; absent in current-engine captures. |
| A/B Tabs | "News" tab. | 7 | Replaced by "Signed" (results history); News has no engine source. |
| B List | Rows lacked column alignment/header. | 4 | Added aligned PLAYER / OVR / ask columns with header; long names wrap. |
| C Negotiation | Primary actions scrolled off-screen. | 5 | Cancel / Send Offer pinned to the bottom; test asserts visibility at 393x852. |
| C Negotiation | Request/Interest/Team strips rendered as plain text. | 4 | Kept three-way separation (request, franchise, offer); no gradients. |
| C Negotiation | Reference shows projected cap `$6.0M` after `$12.5M x 3`. | 3 | Reference arithmetic not reproduced; engine reserves first-year amount only. |
| D Offers | Reference exposure arithmetic inconsistent (`29.5M` vs `$18.5M`). | 3 / 6 | Illustrative exposure labelled hypothetical: `12,500 + 9,200 + 7,800 = 29,500 CU`; `18,500 - 29,500 = -11,000 CU`. Not presented as normal engine behavior. |
| E Results | Result hierarchy: team header, three status counts. | 4 | Added franchise results header and SIGNED / PENDING / UNSUCCESSFUL metrics. |
| E Results | "Pending / decision next round" outcome. | 3 / 6 | Engine has no cross-round pending; shown only in target fixture, never in current-engine capture. |
| E Results | Reference financial summary `$6.0M` after `$7.8M` signing from `$18.5M`. | 3 | Corrected: `18,500 - 7,800 = 10,700`; R1 fixture shows confirmed annual and cap room after signing separately. |
| E Results | "Advance to Round 2 >>" resolves a round. | 5 | Label is `VIEW ROUND 2 MARKET`; it navigates only. |
| All | Ballgorithm wordmark on every screen. | 1 | Not used; managed franchise logo/name shown. |

## Guardrails retained

- Hardwood tokens, Barlow typography, canonical franchise logos, neutral headshots, `HardwoodRatingValue`, `HardwoodPrimaryCta`, `AppPressable`.
- Fixture-only fields (POT, archetype, ask, interest, former franchise, counteroffers, cross-round pending) appear in target mode only and are listed in `screenshot-inventory.md`.
- No player-asks, interest, counteroffer, persistent shortlist, round, schema or financial change implemented.
