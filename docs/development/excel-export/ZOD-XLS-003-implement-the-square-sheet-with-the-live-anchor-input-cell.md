# ZOD-XLS-003 - Implement the "Square" sheet with the live Anchor input cell

## Metadata

- **ID:** ZOD-XLS-003
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done, closed by owner decision 2026-12-30: implemented and verified on the host, LibreOffice and Excel desktop; T-EX-2 and T-EX-3 completed by ZOD-XLS-004. Not run: the T-EX-6 popup typed by hand (rule and messages present, rule check passes); Google Sheets web
- **Scope:** MVP

## Description

Build the visible Square sheet: the center cell as a validated, named `Anchor` input, every other cell as a formula derived from it and the Helper sheet's `k`.

## Implementation Details

- Center cell: defined name `Anchor`, visually distinguished formatting, a "Change here" cell note, and input validation matching the mode (number in numbers mode; date in dates mode; date+time in date-and-time mode) — a wrong-type entry is rejected with a message (EX-8, feeds T-EX-6).
- Every other cell's formula, per mode: Numbers `=Anchor + k`; Dates `=Anchor + k` (Excel's date-as-day-count makes this work directly); Date and time `=Anchor + k * StepHours / 24`.
- `StepHours` is a separate named parameter cell (default 4) in date-and-time mode; changing it recalculates every cell (EX-12).
- Moving the anchor updates every cell, color, and the today mark at once, with no macro (EX-10).
- Header above the square: mode, size, anchor. Legend below it (mirrors [ZOD-SQR-018](../gann-square/ZOD-SQR-018-build-the-squares-legend.md)'s on-screen legend).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_*` for the visual layout this sheet reproduces (EX-1: "identical to the screen"); `design-reference/zodiann/MASTER.md` §2.2 for the exact highlight/center/today colors to replicate via conditional formatting ([ZOD-XLS-004](../excel-export/ZOD-XLS-004-implement-conditional-formatting-for-highlights-center-and-today.md)).

## Acceptance Criteria

- [x] T-EX-1 passes: changing the anchor in dates mode updates every cell to match what the app shows for that anchor. (Host tests, and a LibreOffice recalculation of an edited anchor equal to a freshly built file; Excel desktop checked 2026-12-30 (automation), Google Sheets not tested.)
- [x] T-EX-2 passes: changing a numbers-mode anchor from 1 to 100 makes every cell `100 + k`, with colors/angles unchanged (per EX-11's "geometry is a property of position, not value" rule). (Values: host tests and LibreOffice, ZOD-XLS-003. Colours: ZOD-XLS-004 host tests show the fills are the same for anchors 1, 100, 0, -5, 2.5 and 1e6, and LibreOffice renders the numbers file with the app's pattern. Excel desktop checked 2026-12-30 (automation), Google Sheets not tested.)
- [x] T-EX-3 passes: changing `StepHours` from 4 to 6 updates every cell and the today mark. (Values: ZOD-XLS-003. Today mark: ZOD-XLS-004 host tests show the marked block follows `StepHours` 4 to 6, and LibreOffice marks another cell at step 6. Excel desktop checked 2026-12-30 (automation), Google Sheets not tested.)
- [x] T-EX-6 passes: entering text in a date-mode anchor cell is rejected with a message, square stays intact. (Host tests and a LibreOffice read-back of the validation (whole-number, decimal and date conditions, messages); typing into the cell in Excel and Google Sheets is pending, owner.)

## Dependencies

- [ZOD-XLS-002](../excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md) — Implement the Gann spiral "Helper" sheet (hidden)

## Specification References

- EX-8
- EX-9
- EX-10
- EX-11
- EX-12
- T-EX-1
- T-EX-2
- T-EX-3
- T-EX-6

## Notes

- **Decision, numeric-anchor interpretation (2026-12-27, product owner): Option A, geometry belongs to the spiral position, not to the displayed number.** Changing a numbers-mode anchor (for example from 1 to 100) puts the new value in the center and gives every other cell `Anchor + k`; the ring, the index in the ring, the angle and the Blue, Yellow and Gray classification of each cell do **not** change, because they are properties of the cell's position `k` (EX-11). They are never recomputed from the displayed value or its square root.
  - **Rationale:** it is the spec's working assumption and EX-11's stated principle; it is what the app does (`classifyHighlight` classifies the spiral position, never the displayed number); it stays well defined for every anchor the validation allows (zero, negative, decimal, large) and keeps the colored axes and diagonals coherent on the grid; and it is what the Helper sheet of ZOD-XLS-002 already implements (position-only formulas that never refer to `Anchor`).
  - **Consequences for this task:** the Square's value formulas are as written above and need no geometry formulas of their own; T-EX-2 stands as written ("colors/angles unchanged"); no value-based geometry formula is added anywhere in the workbook. The ZOD-XLS-002 Helper is unchanged.
  - **Consequences for later tasks:** ZOD-XLS-004 colors from the Helper's position-based flags; ZOD-XLS-005 and ZOD-XLS-006 read position-based ring, angle and direction (EX-14); ZOD-XLS-007's cached values follow the same rule.
  - **Not done here:** a legend or Details note telling the user that the colors follow the position and not the number is left to the task that builds the legend or the Details sheet (ZOD-XLS-003's legend, ZOD-XLS-006), where the wording and its translation belong.
- **Decisions for this task (2026-12-27, product owner; plan `docs/plans/ZOD-XLS-003-square-sheet-live-anchor.md`):**
  - **The "Change here" note** is the data validation's input message plus one visible hint line in the header; no legacy cell comment is added.
  - **Excel's non-existent 29.2.1900:** a dates or date-and-time export whose generated grid reaches Excel serial 60 is rejected at export (`XlsxExportException`), and the Anchor validation's lower bound follows (1900-03-01) in those modes. The bounds are named constants in one place, so they can be relaxed together after the owner's Excel and Google Sheets checks. The spec's floor (an anchor before 1900 is not supported) is unchanged.
  - **Acceptance criteria T-EX-2 and T-EX-3 stay unticked until ZOD-XLS-004** completes the colour half (T-EX-2) and the today-mark half (T-EX-3). What the host has verified is recorded separately here at the end of the task, without marking those criteria complete.
- **Host-verified portions of T-EX-2 and T-EX-3 (recorded separately; both criteria stay unticked until ZOD-XLS-004).** *T-EX-2, value half:* with the numbers anchor changed from 1 to 100 (the centre constant edited in a file with stale caches, recalculated in LibreOffice) every cell is `100 + k` and equals a freshly built 100-anchored file; geometry is not in the Square's formulas (tests assert every non-centre formula is `Anchor+Helper!$A$<k+2>` with no function and no `^`, and the Helper never mentions `Anchor`). *Not yet verified, ZOD-XLS-004:* that the colours and angles stay unchanged in an app (the conditional formats do not exist yet). *T-EX-3, value half:* changing `StepHours` from 4 to 6 (with the anchor edited, caches stale, recalculated in LibreOffice) updates every cell and equals a freshly built step-6 file. *Not yet verified, ZOD-XLS-004:* the today mark. Excel and Google Sheets checks of both halves are pending (owner), see `docs/spikes/ZOD-XLS-003-square-sheet.md`.
- **Pending, owner (does not block the merge or the next task):** the Microsoft Excel and Google Sheets checks of this task: (a) the date-and-time layout (two lines per cell in Excel, one or two in Google Sheets; the 15-character column and the space before the line break are LibreOffice-driven, finding F9); (b) the actual input-validation behaviour when typing into the Anchor and `StepHours` cells (rejection of text, of dates before 1900-03-01, of a step outside 1 to 24; the input message); (c) a live change of the anchor and of `StepHours` moving every cell; (d) whether the app recalculates on open. Checklist: `docs/spikes/ZOD-XLS-003-square-sheet.md`. Verified so far on the host and in LibreOffice only.
- **From ZOD-XLS-005 (2026-12-27): `hh:mm` display checked, no change.** In LibreOffice 26.8.4 the date-and-time Square shows the exact minute in every cell (four 61x61 files, with and without recalculation, 0 wrong), although many cells hold a double a few tenths of a microsecond below the whole minute. LibreOffice truncates only a bare time fraction (`MOD(S,1)`), which the Square does not use. Record: `docs/spikes/ZOD-XLS-005-cell-list-sheet.md` (F2, F2a). Excel and Google Sheets stay with the owner's pass above.
- **From ZOD-SQR-018 (2026-12-14):** the sheet's legend can reuse the `squareLegend*` ARB keys and, for the Center, Today and Selected borders, `squareCellBorder` (`feature_square`).
- **From ZOD-SET-004 (2026-12-21):** the step in date and time mode is now `SquareState.stepHours` (default from Settings, 1 to 24, factory 4); a saved square carries its own `SquareConfig.stepHours`. The sheet's `StepHours` cell takes the square's step, and the default for a new sheet is the saved default (`squareDefaultsProvider`), not a literal 4.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
