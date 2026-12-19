# UX-07A-R2 Layout Review

Status: test-only prototype iteration. No production, simulation, schema or dependency change. No owner approval is claimed.

## Root causes of the owner-reported defects (R1 source)

| Defect | Root cause |
|---|---|
| Position row hid `C`; sort covered it | The six `ChoiceChip`s sat in a horizontal `SingleChildScrollView` inside a `Row` shared with an `Expanded` and a `DropdownButton` sort. Chips have Material intrinsic widths, so the scroller received about 210dp; `C` was scrolled or clipped under the dropdown. |
| Search too narrow | A text-labelled `SegmentedButton` ("Cards" / "List") took about 170dp of a 296dp row. |
| Permanent affordability row | A `FilterChip` was built as its own row on every market build. |
| Duplicate navigation | `_marketTabs` (top) and a `bottomNavigationBar` with Market/Shortlist/My Offers/Signed both drove the same tabs; the CTA lived in that bar. |
| Tests stayed green | They asserted `takeException()` and tapped by key after `scrollUntilVisible`, so clipped or scrolled-away controls passed. No geometry or hit-test checks existed. |
| Wrong geometry in captures | `setSurfaceSize` changes layout constraints but not `MediaQuery.size`, so width decisions based on `MediaQuery.sizeOf` mis-sized the 320dp captures. R2 uses `LayoutBuilder` constraints. |

## R2 correction

Hierarchy (single column, shared by Card and List): header, compact franchise/cap strip, one tab row (Market / Shortlist / My Offers / Signed), search + view switch + Filters, `ALL | PG | SG | SF | PF | C`, results count + sort, scrollable results, one bottom progression action.

- **Position selector:** one bordered segmented control; six `Expanded` cells (equal share of the real parent width), shared dividers, 48dp tall, no scrolling, no sort or filter control in the row. Selected cell is solid cyan with dark text. At scale above 1.6x, or a cell under 48dp, it wraps to two balanced rows of three (not triggered at 1.5x on 320dp: cells are 49.3dp).
- **Search row:** search field, a two-icon Card/List switch (tooltips and semantics), and a Filters button with an active-count badge. Under 360dp the switch is one button flipping to the other view. Search has a clear button, `onTapOutside` dismissal and survives view switching.
- **Filters:** bottom sheet with provisional state (Close discards, Reset restores defaults inside the sheet, Apply commits and shows the live result count). Controls: ask fits cap room, shortlisted only, two-way eligible, overall, age, asking-salary ranges. Position and search are untouched. Badge counts filter groups.
- **Sort:** results row `90 players   SORT: OVR ↓` opens a compact sheet (Overall, Age, Asking salary, Name, Position; high-to-low or low-to-high). Ties: overall (desc), name, id.
- **Bottom:** only `Resolve Round N` / `Resolve Final Round`; hidden while the keyboard is open. The list sits above the bar in the Scaffold, so the last row is fully reachable.
- **Large text:** at 1.25x or more the four tabs become two balanced rows; app-bar title and round label are clamped to 1.2x; list header says `ASK`; stat panels use two columns.

## Measured geometry (widget tests, native layout)

Fully visible players between the sort row and the bottom action (`layout-metrics.json`):

| Viewport | List | Cards | Chrome above list | Bottom bar |
|---|---|---|---|---|
| 320x640 | 3 | 2 | 294dp | 67dp |
| 360x800 | 6 | 3 | 296dp | 67dp |
| 393x852 | 6 | 3 | 314dp | 67dp |
| 412x915 | 7 | 4 | 314dp | 67dp |

Targets met: at least 5 list rows and 3 cards at 393x852 and 360x800. 320x640 keeps 3 rows / 2 cards by using a one-line summary (under 700dp tall) and a smaller compact card without the archetype line; accessibility sizes were not reduced.

Position selector checks, run at 320x640, 360x800, 393x852 and 412x915 at 100, 125 and 150% in both views: six cells inside the viewport and selector, each at least 47.9 by 47.9dp, no pairwise overlap, one row, equal widths (spread under 1dp), no scrollable inside the selector, no overlap with search, view switch, filters or sort, every cell reachable by tap (state changes), search at least 100dp wide.

## Remaining limitations

- Test-only code; production market screens are untouched and still have the R1 issues.
- 320dp at 1.5x text: two-row tabs and a taller summary leave about one card above the action.
- The two-icon view switch relies on icons plus tooltips/semantics; owner may prefer labels on wide phones.
- No physical-device or keyboard-on-device verification (keyboard simulated with view insets).
