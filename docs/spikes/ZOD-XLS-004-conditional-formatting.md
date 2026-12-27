# ZOD-XLS-004: the colours of the Square sheet

Conditional formatting for the highlight fills, the centre and the "today" mark. Code: `packages/shared_export_xlsx/lib/src/square/square_highlight.dart` (the mirror formula and the rules), `square_sheet.dart`, `square_layout.dart` (mirror positions), `lib/src/ooxml/styles.dart` (the dxfs), `sheet.dart` (hidden columns); plan: `docs/plans/ZOD-XLS-004-conditional-formatting.md`.

## Layout (the contract for ZOD-XLS-005, 006 and 007)

The grid is columns 1 to `size`; column `size + 1` is empty; the **hidden mirror block** is columns `size + 2` to `2*size + 1`, same rows (`SquareLayout.mirrorRange`: `K6:S14` for 9x9, `E6:G8` for 3x3). The mirror cell of step `k` is on the grid cell's row, `size + 1` columns to its right (`SquareLayout.mirrorRef`), and holds

`IF(Helper!$E$r,1,IF(Helper!$F$r,2,IF(Helper!$G$r,3,0)))`, `r = k + 2`

(1 blue, 2 yellow, 3 gray, 0 none; the centre is 0) with the exact cached code from `gann_core`. One `conditionalFormatting` over the grid range (`A6:I14` for 9x9), rules written for `A6` (its mirror counterpart is `K6`):

| Priority | dxf | Dates | Date and time |
|---|---|---|---|
| 1 | todayBlue | `AND(K6=1,INT(A6)=INT(NOW()))` | `AND(K6=1,NOW()>=A6,NOW()<A6+$C$4/24)` |
| 2 | todayYellow | same with `K6=2` | same with `K6=2` |
| 3 | todayGray | same with `K6=3` | same with `K6=3` |
| 4 | today (border only) | `INT(A6)=INT(NOW())` | `AND(NOW()>=A6,NOW()<A6+$C$4/24)` |
| 5, 6, 7 | blue, yellow, gray | `K6=1`, `K6=2`, `K6=3` | same |

Numbers mode writes rules 5 to 7 only (no today mark). The dxfs: fills `DCE8FF`, `FBEFC2`, `ECEDF0` (`bgColor`), the today border thin turquoise `0E9F8E` on four sides, combined with the fill in dxfs 4 to 6 (fill before border). The amber centre border is the input cell's static style (ZOD-XLS-003), not a rule.

## Decisions applied (from the plan)

* **D1, the mirror block** instead of per-cell cross-sheet rules (the task text says "referencing the Helper sheet"): seven rules at every size, none with a sheet prefix or a defined name (F7).
* **D2, `$C$4`** (the `StepHours` input cell) read by reference, not the name.
* **D3, combined fill and border rules**, so LibreOffice (first true condition only) and Excel (merge) agree.
* **D4, static amber centre border;** a centre that is also today shows the turquoise border on all four sides instead (SQ-7).
* **D5, T-EX-2 and T-EX-3** ticked in the ZOD-XLS-003 task file with this evidence; Excel and Google Sheets pending the owner.
* **D6, the system-date criterion:** verified by an injected `NOW` on the host and by moving the anchor in LibreOffice; changing the machine's clock in Excel and Google Sheets is on the owner's checklist.

## Findings

* **F11.** A conditional-format border is thin only, so the on-screen 2 px turquoise ring is approximated by a thin line (visible in the render; the design note of the task allows an approximation).
* **F12.** In LibreOffice the today border of the neighbouring cells' thin grey grid lines shares an edge: the turquoise line sits on the cell's own edges and is visible next to the grey ones; no cell shows a doubled or missing colour.
* **F13.** Hidden columns still calculate: LibreOffice recomputed corrupted mirror caches (below).
* **F14 (expected, not verified).** Google Sheets' own conditional formatting changes fills and text style, not borders, so the turquoise today border may not show there (rule 4 is border-only) while the fills should. Nothing is wrong in the file; the owner's Google Sheets check (item 8) settles it. If the owner wants a mark that shows in Sheets, a fill or bold-text variant is a small follow-up (the dxfs and rules are in one place).

## Verification record

Code head: see the task file and PROGRESS (this document is not re-edited for the head). Host (the pinned SDK by path, one process at a time): the package suite, analyzer and formatter (numbers in the task file and PROGRESS).

What the host tests prove: for **every odd size 3 to 61 and all three modes**, every mirror cell's written formula text, evaluated by the strict test evaluator over the Helper's own written formulas, equals both its cached `<v>` and the `gann_core` classification (the mirror stays synchronised with the Helper); T-EX-4: for 9x9 and 61x61 in each mode, the first true rule of every cell gives the app's fill (9x9: 16 blue, 16 yellow, 16 gray); the fills are identical for other anchors (numbers 1, 100, 0, -5, 2.5, 1e6; two other dates; another date-and-time anchor and step), so geometry does not follow the anchor (Option A); the today cell is the cell of the injected day (and moves a day later without a cell edit, at the first and last moment of the day, none outside the grid), a blue, yellow or gray today cell keeps its fill, and a centre that is today gets the border-only rule while no fill rule is true for it; date and time: a cell is marked for `now` in `[V, V + step/24)` (and the next cell is marked just after), exactly one cell for a clock strictly inside a block, and `StepHours` 6 moves the blocks and the mark; numbers mode writes no today rule and never marks a cell; every function in every formula of the sheet is in `{IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW}`, no `^`, and no rule contains `!`, a name or `Helper`. Three deliberate mutations (yellow and gray codes swapped, the rule reading the mirror one column off, `mirrorColumnOf` without `+ size + 1`) each fail the suites.

**LibreOffice 26.8.4 (headless, the official MSI unpacked into the scratchpad, nothing installed), rendered to images and looked at:**

| Check | Result |
|---|---|
| dates 9x9, anchor today - 3 | blue, yellow, gray in the app's pattern (rows and columns identical to the numbers file); the hidden mirror is not shown; the today cell (27.12.26, a blue one) has the turquoise border and keeps its blue fill; the centre is white with the amber border |
| same, anchor 19.12.26 | the mark is on the 27.12.26 cell, now a yellow one: it moved with the anchor, nothing else edited |
| anchor = today (centre is today) | the centre shows one turquoise ring and no amber on its edges (SQ-7) |
| numbers 9x9 | same fills, no turquoise border anywhere |
| date and time 9x9, step 4, clock 13:18 | the 12:00 block's cell is marked (blue fill kept) |
| same, `StepHours` 6 | the mark is on another cell (the 12:00 block of the new grid), as expected |
| dates 61x61 (first page) | fills in the pattern; no missing or doubled colour in the pages checked |
| flat-ODF read-back | one conditional format over `Square.A6:Square.I14` with the seven conditions in priority order, base cell `A6` |
| cached mirror values corrupted (all 81 set to 9) | without recalculation the render differs; with "always recalculate" the render is **byte-identical** to the original (LibreOffice's engine recomputes the mirror and the colours) |

## Still pending, owner (Microsoft Excel and Google Sheets)

Do not block the merge. Write the probe from `packages/shared_export_xlsx`: `ZODIANN_XLSX_SQUARE_OUT=<absolute path>/square.xlsx [ZODIANN_XLSX_SQUARE_MODE=numbers|dates|datetime] [ZODIANN_XLSX_SQUARE_SIZE=9] [ZODIANN_XLSX_SQUARE_ANCHOR=<Excel value>] [ZODIANN_XLSX_SQUARE_STEP=4] .fvm/flutter_sdk/bin/flutter test test/square/write_square_file_test.dart`. Use anchor `today - 3` as an Excel serial (for example 46380 on 2026-12-27) for the dates and date-and-time files. In each app, record the name and version:

1. The file opens with no repair prompt.
2. The grid shows blue, yellow and gray cells in the pattern of the app (9x9: 16 of each); the centre is white with the amber border.
3. Columns to the right of the grid are hidden; unhide them: the cells hold 0 to 3 (the highlight codes). Do not save back.
4. Dates: the cell holding today's date has a turquoise border and keeps its fill. Change the anchor (centre cell): the mark moves, with no other edit. Make the centre today: it shows a turquoise ring and no amber.
5. Date and time: the cell whose block contains the current time is marked; change `StepHours` 4 to 6 and the mark follows the new blocks.
6. Numbers: no turquoise border anywhere; change the anchor 1 to 100: values change, colours do not.
7. Change the computer's date (or leave the file open past midnight) and recalculate: the mark moves (the criterion this task could not do on the host).
8. Google Sheets (upload to Drive): record whether the seven rules are kept (Conditional formatting side panel) and whether the colours and the border show.
9. Record whether each app recalculates the hidden mirror on open.
