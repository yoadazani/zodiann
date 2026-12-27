# ZOD-XLS-006: the Details sheet

The visible `Details` worksheet. Code: `packages/shared_export_xlsx/lib/src/details/` (`details_sheet.dart`, `details_layout.dart`, `details_sheet_text.dart`). Plan: `docs/plans/ZOD-XLS-006-details-sheet.md` (two plan-review rounds).

## Layout (the contract for ZOD-XLS-007, 012 and 016)

Column A holds the label, column B the value, one row per field (`DetailsLayout.fields(mode)`), widths 40 and 70. Rows by mode: Mode, Size, Anchor, Step (date-and-time only), Today's cell, Today's position in the Square sheet, Spiral direction, How the angle is measured, Created, Reading note, Not advice. In the date modes `D1` (hidden column D) holds the text the today formulas return when today is outside the square ("Not in this square"), so no language is inside a formula.

| Field | Content |
|---|---|
| Mode, Size, Spiral direction, Angle rule, Reading note, Not advice | static text (`DetailsSheetText`); the Not advice sentence equals `aboutNotAdviceText` of `app_en.arb` (a test reads the ARB), the angle rule is the Square legend's (`defaultAngleRule`) |
| Anchor | `=Anchor` (live), styled like the Square header |
| Step | `=StepHours` (live, date-and-time only) |
| Today's cell | numbers mode: static text "Numbers mode has no today". Dates: `IF(AND(d>=1,d<=N),d,$D$1)` with `d = INT(NOW())-INT(Anchor)+1`. Date and time: `d = INT((NOW()-Anchor)*24/StepHours)+1`. `N = size*size` |
| Today's position | `IF(ISNUMBER(B<row>),INDEX('Cell list'!<Position col>,MATCH(B<row>,'Cell list'!<Number col>,0)),$D$1)` over rows 2 to N+1; the Number column is the cell number in the date modes, so the lookup does not depend on the row order |
| Created | the export day as a date serial (`d.m.yyyy`), static |

The function set added to the EX-16 allow-list: `INDEX`, `MATCH`, `ISNUMBER` (with `IF`, `AND`, `INT`, `NOW`).

## Findings

* **F1. The task note said "static".** EX-10 and Appendix E say the details recalculate with the Anchor; the owner chose live formulas for the anchor, the step, today's cell and its position (2026-12-27).
* **F2. `INT(Anchor)` in the dates formula.** The Square marks today with `INT(cell)=INT(NOW())`; a fractional Anchor typed into a dates file counts as its day on both sheets.
* **F3. Block edges.** The date-and-time number and the Square's `NOW()>=cell AND NOW()<cell+Step/24` are the same blocks; within about 1e-11 day of a block edge the spreadsheet's own float rounding can differ by one block (the Square's rule has the same limit). Tests use binary-exact anchors at the edges and stay a minute away from them when compared with the app's integer-microsecond rule.
* **F4. LibreOffice and volatile cells.** With the never-recalculate profile LibreOffice still recalculates `NOW()` formulas, so today's cell follows the Anchor cell even in the control; the Anchor row (`=Anchor`) stays at its cache there.
* **F5. Reading note.** The first wording said the Anchor changes "the values only"; the independent review found that today's mark and today's rows move too. It now reads: fill colors, rings and angles belong to a cell's position; the Anchor changes the values, the dates and today's mark, not the geometry.

## Verification

**Host:** see the PROGRESS entry for the commands and counts.

**LibreOffice 26.8.4 (headless, the unpacked build, nothing installed), CSV read-back of the `Details` sheet:**

| Check | Result |
|---|---|
| dates 9x9, date and time 9x9 (step 6), numbers 9x9, dates 61x61: always-recalculate against never-recalculate profile | the Details CSVs are identical (the caches equal what LibreOffice computes); numbers shows the static "Numbers mode has no today" |
| dates 9x9 with the anchor three days back | today's cell 4, position E9 (the Square cell holding today's date) |
| dates 61x61 | today's cell 4, position AE35 (north of the centre AE36) |
| date and time 9x9, anchor yesterday noon, step 6 | today's cell 6, position F10 |
| dates file with the Anchor edited in the sheet XML (46380 to 46383), recalculated | Anchor row 27.12.2026, today's cell 1, position E10 |
| same edit, never-recalculate control | the Anchor row keeps the stale 24.12.2026; today's cell and position already follow (F4) |

## Pending, owner (does not block the merge or the next task)

In Excel and Google Sheets: the sheet opens with no repair prompt; the wrapped rows read well (the row heights are an estimate); `INDEX`, `MATCH` and `ISNUMBER` give today's position; changing the Anchor moves today's cell and position; after sorting the Cell list through its filter arrows the position stays right; the wording of the reading note.
