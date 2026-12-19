# UX-07A-R2 Financial Fixture Review

## Investigated discrepancy

Reported: pending first-year reservations 8,600 CU while offers A 5,400 and B 4,200 sum to 9,600.

Findings:
- The committed R1 source never rendered 8,600. Its offers screen showed `PENDING FIRST-YEAR RESERVES 9,600`, which equals 5,400 + 4,200. The nearest figure is offer B's **total value 8,610** (4,200 + 4,410 over two years), likely read as a reservation.
- Real inconsistencies did exist and are fixed: results used hard-coded `4200` and `count * 4200` instead of the offers; results rows came from `players[1..4]` while offers were for players 2 and 3; confirmed payroll `22,500` and the completion screen's `7,800 / 10,700 / 14,300` were typed independently; an "illustrative" 29,500 CU exposure scenario contradicted the engine's reservation rule.

## R2 model (single source)

Starting position: cap room 18,500, cash 24,000, roster 12, payroll = `FinancialRules.salaryCap` - cap room = 22,500. Every other number is derived:

| Quantity | Derivation |
|---|---|
| Offer total | `FinancialRules.standardSchedule(firstYear, years)` summed (5% raises) |
| Reserved this round | sum of pending first-year salaries |
| Cap room after offers | cap room - reserved |
| Cash after offers | cash - reserved |
| Resolution | live offers resolved by a deterministic fixture map; signed offers move into confirmed contracts; offers clear |
| After resolution | cap room, cash and roster follow confirmed signings |

Scenario (pre-resolution): Devon Hale 5,400 x 3 (total 17,023), Marcus Rowan 4,200 x 2 (8,610), Isaiah Mercer 3,000 x 1 (3,000). Reserved 12,600; cap room after offers 5,900; cash 11,400. Round 1 outcome: Devon signs (annual added 5,400; cap room 13,100; roster 13), Marcus declines, Isaiah signs elsewhere. Round 2 (ready path) adds Theo Caldwell 3,300 x 2: roster 14, added 8,700, cap room 9,800. Withdrawing Marcus frees exactly 4,200 (reserved 8,400; cap room 10,100).

The engine resolves every offer at lock; there is no pending-next-round state and no conditional overcommitment. The R1 over-cap exposure scenario was removed.

## Tests

`finances derive from one source`: initial offers and totals, withdrawal, resolution, ready and shortage completion, displayed sums equal the reserve. Widget tests assert the offers panel text (22,500 / 12,600 / 5,900, then 8,400 / 10,100), results panel (13,100, 13/14), negotiation `TOTAL 17,023 CU` and `CAP ROOM 5,900` (equal to the offers page cap room).

## Limits

Outcomes, interest, asks and archetypes are fixture-only. Negotiation first-year salary is labelled first-year; totals include the engine's 5% raises and are not first-year x years.
