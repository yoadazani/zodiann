# ZOD-XLS-005: the Cell list sheet

The visible `Cell list` worksheet. Code: `packages/shared_export_xlsx/lib/src/cell_list/` (`cell_list_sheet.dart`, `cell_list_layout.dart`, `cell_list_text.dart`). Plan: `docs/plans/ZOD-XLS-005-cell-list-sheet.md`.

## Layout (the contract for ZOD-XLS-006, 007 and 016)

One row per step `k`, row `k + 2`, header on row 1 (frozen, AutoFilter over `A1:H<size²+1>`, `A1:I…` in date-and-time mode). Columns by mode (`CellListLayout.columns`): numbers: Number, Square, Square root, Ring, Angle, Direction, Highlight, Position; dates: Number, Date, Day, Ring, …; date and time: Number, Date, Day, Time, Ring, …. Square and square root exist in numbers mode only (SQ-17).

| Column | Formula (`S` = the absolute Square cell, `H(c)` = the absolute Helper cell) |
|---|---|
| Number (numbers) | `S`; (dates) `H(k)+1` |
| Square, Square root | `N*N`; `IF(N<0,"",SQRT(N))` (the guard stays even when the exported anchor is positive: the Anchor is a live input) |
| Date | dates `S`; date and time `INT(M/1440)` |
| Day | `CHOOSE(WEEKDAY(S or INT(M/1440)),<7 label cells>)` |
| Time | `MOD(M,1440)/1440`, with `M = INT(INT(S*86400+0.5)/60)` (the value to the nearest second, cut to whole minutes) |
| Ring, Angle | `H(ring)`, `H(angle)` |
| Direction | `IF(H(ring)=0,<Center>,IF(MOD(H(index),H(ring))=0,CHOOSE(H(index)/H(ring)+1,<8 compass cells>),<Between>))` |
| Highlight | `IF(H(blue),<Axis>,IF(H(yellow),<Diagonal>,IF(H(gray),<Eighth>,"")))` |
| Position | `ADDRESS(ROW(S),COLUMN(S),4)` (for example `E10`) |

Every reference to another row or sheet is absolute, so Excel's sort keeps every formula correct. The texts the formulas select from live in a hidden label column (`K`, or `L` in date-and-time mode; rows 2 to 8 weekdays, 9 to 16 compass names, 17 between, 18 center, 19 to 21 the highlight names), so the formulas are byte-identical in every language (ZOD-XLS-016). The label column is outside the filter range: sort through the filter arrows, not with a select-all sort.

The function set added to the EX-16 allow-list : `CHOOSE`, `WEEKDAY`, `ADDRESS`, `ROW`, `COLUMN`, and the operators `+`, `*`, `/`, `<`.

## Findings

* **F1. LibreOffice truncates `hh:mm`.** `MOD(S,1)` of `46383.25 + 4/24` is 09:59:59.9999998, which LibreOffice shows as `09:59` (Excel rounds). The Time column is therefore computed from the integer minute of the day; dividing the whole serial by 1440 reintroduces the noise of the large integer part, so the minute is taken first. Date and Day come from the same moment, so a sub-minute anchor cannot show `00:00` on the previous day.
* **F2. The Square sheet does not show the truncation (checked, not reproduced).** An earlier version of this note assumed it did; that was an inference, not an observation. Its cells are `Anchor+k*StepHours/24`, a whole serial plus a fraction, formatted `d.m.yy` and `hh:mm`. A probe: date-and-time Squares of 61x61 (3,721 cells) for the anchors 00:00, 10:00, 00:07 and a year-9998 date, each converted by LibreOffice 26.8.4 with and without recalculation (about 29,800 cells) showed every cell with the exact minute (0 wrong), although 1,240 to 2,480 of the 3,720 cells of each file hold a double a little below the whole minute (0.1 to 0.4 microseconds near today's dates, up to 13 microseconds near the year 9998). The shortfall is binary rounding of `k*StepHours/24` and of the sum, not the formula, and the cached value written by the export is the same double. As a control, the same file with the Time formula changed back to `MOD(Square!cell,1)` showed `09:59`, `12:59`, `15:59` and so on in 1,241 of 3,721 cells (exported time value `PT14H00M00.00000021S`). LibreOffice therefore truncates a bare time fraction, as in F1, but not a full date-time serial. The mechanism inside LibreOffice is not confirmed; the measurement is. No change to the Square sheet is needed. Excel and Google Sheets are not checked (the owner's pass, below).
* **F2a. Rule for later sheets (ZOD-XLS-006, 007, 016).** A formula that extracts a bare time fraction from a date-time value must round to the whole minute before it extracts the time, as the Time column does: `MOD(INT(INT(S*86400+0.5)/60),1440)/1440`. `MOD(S,1)` of a float-short value shows the previous minute in LibreOffice.
* **F3. LibreOffice's CSV export ignores the number formats** (it shows `12/27/2026`, `06:00:00 AM`); the flat-ODF export shows the applied formats (`27.12.2026`, `06:00`).
* **F4. LibreOffice does not recalculate on open** (ZOD-XLS-001 F1). The recalculation check below therefore uses a control.

## Verification record

**Host:** see the PROGRESS entry for the commands and counts.

**LibreOffice 26.8.4 (headless, the unpacked build, nothing installed), CSV and flat-ODF read-back of the `Cell list`:**

| Check | Result |
|---|---|
| numbers 9x9, dates 9x9, date and time 9x9 (right to left), numbers 61x61 (3,722 lines): always-recalculate profile against the never-recalculate profile | the CSVs are identical (the caches equal what LibreOffice computes) |
| numbers file with the Anchor edited from 1 to 100 in the sheet XML, **never recalculate (control)** | stale: Number 1, 2, 3, Square 1, 4, 9 |
| the same file, **always recalculate** | Number 100, 101, 102 …, Square 10000, 10201, 10404, root 10, 10.0499; Ring, Angle, Direction, Highlight, Position unchanged |
| dates file with the Anchor edited from 46383 to 50000, control and recalculated | the control keeps 27.12.2026; the recalculated file shows 21.11.2036 and the weekday Friday (Saturday on the next row) |
| date and time: the Time column | 06:00, 10:00, 14:00, 18:00, 22:00, 02:00 (a first version showed 09:59 for 10:00, F1); an anchor of 19:59:45 shows 19:59, 23:59, 03:59 on the right dates |
| right to left | the `Cell list` table style has `writing-mode="rl-tb"`, the `Square` has `lr-tb` |
| the hidden label column and the frozen header | present in the flat-ODF export |
| build time of the 61x61 date-and-time file | 465 ms on the host (the cap is ZOD-XLS-009's) |

## Pending, owner (does not block the merge or the next task)

In Excel and Google Sheets: the header stays in view while scrolling; the filter arrows work and sorting by Ring, then by Number descending, leaves every formula correct (sort only through the filter arrows); a Hebrew export flips to right to left once ZOD-XLS-016 passes the flag (this task proves the sheet-level flag and its LibreOffice rendering); no repair prompt on open; `ADDRESS`, `ROW`, `COLUMN`, `CHOOSE` and `WEEKDAY` give `E10`, the weekday names and the compass names; LibreOffice's import of the AutoFilter dropdowns was not inspected here.
