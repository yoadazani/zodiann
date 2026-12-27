# ZOD-XLS-004 Conditional formatting for highlights, center and today: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Colour the `Square` grid live: blue, yellow and gray fills from the Helper's position-based flags (never from the anchor's value), the amber border always on the Anchor cell, and the turquoise "today" border that recomputes from `NOW()` (by day in dates mode, by the `StepHours` block in date-and-time mode), using only allow-listed functions.

**Architecture:** In `packages/shared_export_xlsx`. `buildSquareSheet` gains (a) a **hidden mirror block** on the `Square` sheet, one cell per grid cell holding the highlight code (`0` none, `1` blue, `2` yellow, `3` gray) as an ordinary formula over the Helper's flags, and (b) a small fixed set of conditional-format rules over the whole grid range whose formulas read only the mirror, the grid cell itself and `$C$4`, all on the same sheet, with no sheet prefix and no defined name. The style sheet gains the differential formats. Tests evaluate the written rules cell by cell with the strict test evaluator and compare with `gann_core`.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (already a dependency); no new package.

**Spec:** `assets/zodiann-specification.md`: EX-1, EX-10, EX-11, EX-13, EX-14, EX-15, EX-16, "The formulas" table, T-EX-4 (and the colour and today halves of T-EX-2 and T-EX-3); SQ-7 (a centre that is also today shows one turquoise ring). Task file: `docs/development/excel-export/ZOD-XLS-004-implement-conditional-formatting-for-highlights-center-and-today.md`. Layout contracts: `docs/spikes/ZOD-XLS-002-helper-sheet.md`, `docs/spikes/ZOD-XLS-003-square-sheet.md`; finding F7 in `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`. Design reference: `design-reference/zodiann/MASTER.md` section 2.2 (light theme: `axis-fill #DCE8FF`, `diag-fill #FBEFC2`, `eighth-fill #ECEDF0`, `center #D97706`, `today #0E9F8E`; these literals already live in `styles.dart`).

## Global Constraints

- **EX-14 / EX-11:** colours come from the Helper's position-based flags; no rule or cell reads `Anchor`'s value to decide a colour. A test proves the highlight codes do not change when `Anchor` changes.
- **EX-16 and the ZOD-XLS-012 allow-list** `{IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW}`: the rules use only `AND`, `INT`, `NOW`; the mirror cells use only `IF`. Operators `+ - * / = < >=` only (no `^`).
- **EX-15:** every mirror cell carries a formula and an exact cached value (LibreOffice does not recalculate on open, F1), taken from `gann_core`'s `classifyHighlight`. Conditional formats have no cache; their correctness on open in an app that does not recalculate rests on the cached mirror and cell values.
- Build only through the package writer; `lib/` stays pure Dart; no URL literal outside `namespaces.dart`. Colours are literals from `MASTER.md` 2.2; the package never imports `shared_ui`. No new dependency; `dart test test/architecture` stays green.
- Run the pinned SDK by path (`.fvm/flutter_sdk/bin/...`; the `fvm` launcher swallows exit codes), one test process at a time (low memory). Public repo: no device identifiers in any document. No approval history in the plan or PROGRESS. Stage files explicitly (two untracked preview files in `apps/astro_mobile/tool` stay out of every commit).
- Acceptance criteria in the task file are not changed. The Excel and Google Sheets checks stay pending the owner and do not block the merge (as for ZOD-XLS-001 to 003).

## Decisions made in this plan (flag to the owner)

1. **D1: a same-sheet mirror of the highlight code instead of per-cell cross-sheet rules (the task text says "referencing the Helper sheet").** The Helper holds one row per step; the Square is a 2-D grid with a non-linear cell-to-row map, so a rule that reads the Helper directly must be written per cell: up to 3,721 cells times three colours, with the sheet prefix inside every rule. Spike finding F7: Google Sheets may drop a conditional-format rule that reads another sheet or a defined name, and the owner's Google Sheets check is still pending. Chosen: a **mirror block** of ordinary formulas `IF(Helper!$E$r,1,IF(Helper!$F$r,2,IF(Helper!$G$r,3,0)))` (a normal cell formula may read another sheet in all three apps), placed in columns to the right of the grid, same rows, same shape, **hidden**; the rules read the mirror with a relative reference, so the **whole grid needs seven rules, whatever the size**, none with a sheet prefix or a name. The Helper's flags remain the single source (EX-14), and the mirror is live. Cost: `size*size` extra formula cells (3,721 at 61x61) and hidden columns on a visible sheet. Alternative, rejected: per-cell cross-sheet rules (what the task text literally says): very large, depends on the unverified F7 behaviour, and cannot be fixed later without rewriting. If the owner prefers the letter of the task text, only Task 4 changes.
2. **D2: today uses a same-sheet reference to the step cell, `$C$4`, not the name `StepHours`.** EX-13 and the task text say `StepHours`; `$C$4` is the same cell (`SquareLayout.stepHoursRef`) and avoids a defined name inside a conditional-format rule (F7). The cell is still the `StepHours` input; the name stays defined for the cell formulas.
3. **D3: the rules combine fill and today border, seven rules in priority order**, instead of two layers (fill rules plus a border rule). Excel merges the non-conflicting formats of several true rules, but LibreOffice applies the first true condition of a range only; a combined list behaves the same in every app. Priority 1 to 3: today plus blue / yellow / gray (fill and turquoise border); 4: today on an unfilled cell (border only); 5 to 7: blue, yellow, gray (fill only). Dates mode formula for today: `AND(<mirror>=n,INT(A6)=INT(NOW()))`; date-and-time: `AND(<mirror>=n,NOW()>=A6,NOW()<A6+$C$4/24)` (EX-13's formula plus the colour test); rule 4 omits the mirror test but sits after rules 1 to 3. Numbers mode has no today mark (the app shows none there): rules 5 to 7 only.
4. **D4: the amber centre border stays a static cell style (decided in ZOD-XLS-003: the three input formats carry a medium amber border), not a conditional format.** "Always on the Anchor cell regardless of its value" is what a static style gives, and Excel conditional formats cannot draw a medium border. SQ-7 (a centre that is today shows one turquoise ring, no amber): the today rules draw a turquoise border on all four sides of the centre too, which replaces the static amber on those sides, in LibreOffice (checked in Task 6; Excel is on the owner's checklist). Conditional-format borders are thin only; the on-screen 2 px ring is approximated, as the task's design note allows.
5. **D5: ticking T-EX-2 and T-EX-3.** Per ZOD-XLS-003's D3 this task is the one that completes the colour half of T-EX-2 and the today-mark half of T-EX-3. When the host and LibreOffice checks here pass, tick both in the ZOD-XLS-003 task file and record the evidence; Excel and Google Sheets stay pending the owner.
6. **D6: the live "change the system date" criterion** ("changing the system date makes the today mark move on next recalculation") is verified on the host by evaluating the rules with two injected `NOW` values, and in LibreOffice by moving the anchor so that another cell is today. Changing the machine's clock in Excel is on the owner's checklist; it is not done here.

## Review Focus

- **Relative-reference conditional formulas:** in the plain `conditionalFormatting` element a formula is written relative to the top-left cell of `sqref`; a wrong anchor cell colours the wrong cells and a single-cell test would not show it. The test evaluates every cell of 9x9 and 61x61 against `classifyHighlight`.
- **The mirror's shape:** the mirror cell of step `k` sits at the same row as the grid cell and `size + 1` columns to its right (one empty separator column); the rule's relative offset must equal that for every cell.
- **dxf XML:** fill uses `bgColor` for a solid conditional fill; a border dxf must list `left`, `right`, `top`, `bottom`; count and order match `xlsxDxfCount`.
- **Hidden columns still evaluate and still cache** in Excel, LibreOffice and Google Sheets; hidden does not mean excluded.
- **EX-5 budget (3 s at 61x61):** 3,721 more formula cells; the build time is measured and recorded, the cap is ZOD-XLS-009's.
- **Boundaries:** the legend swatches stay static (ZOD-XLS-003); the Helper is unchanged; Cell list and Details (ZOD-XLS-005, 006) read `cellRef(k)` and the Helper and ignore the mirror; ZOD-XLS-007 audits the cached values; ZOD-XLS-012 will take over the allow-list check (here a local assertion).

## Layout contract (what Task 2 and Task 4 build; ZOD-XLS-005, 006, 007 consume)

`SquareLayout` gains:

| Item | Value |
|---|---|
| `mirrorFirstColumn(size)` | `size + 2` (grid in columns 1 to `size`, column `size + 1` empty) |
| `mirrorRef(size, k)` | the A1 reference of step `k`'s mirror cell: same row as `cellRef(size, k)`, column `columnOf(size, k) + size + 1` |
| `mirrorRange(size)` | `<col size+2>6:<col 2*size+1><5+size>` |
| rule top-left | the grid's top-left, `A6`; its mirror counterpart is `<col size+2>6` |

Mirror cell of step `k >= 1`: `XlsxFormula('IF(Helper!$E$<r>,1,IF(Helper!$F$<r>,2,IF(Helper!$G$<r>,3,0)))', cached: code)` with `r = k + 2` taken from `HelperLayout.ref(HelperColumn.blue/yellow/gray, k, absolute: true)`; the centre (`k = 0`) is the same formula (its flags are all `FALSE`, so `0`). Mirror columns are hidden. Rules (sqref `gridRange`, `m` = the mirror counterpart of the rule's top-left cell, e.g. `K6` for 9x9):

| Priority | dxf | Formula (dates mode) |
|---|---|---|
| 1 | todayBlue | `AND(m=1,INT(A6)=INT(NOW()))` |
| 2 | todayYellow | `AND(m=2,INT(A6)=INT(NOW()))` |
| 3 | todayGray | `AND(m=3,INT(A6)=INT(NOW()))` |
| 4 | today | `INT(A6)=INT(NOW())` |
| 5 | blue | `m=1` |
| 6 | yellow | `m=2` |
| 7 | gray | `m=3` |

Date-and-time mode replaces `INT(A6)=INT(NOW())` with `AND(NOW()>=A6,NOW()<A6+$C$4/24)` (inside the outer `AND` for 1 to 3). Numbers mode writes rules 5 to 7 only.

## File structure

| File | Responsibility |
|---|---|
| `lib/src/ooxml/sheet.dart` | add `setColumnHidden`; the `<col>` element carries `hidden="1"` (width kept) |
| `lib/src/ooxml/styles.dart` | `xlsxDxfCount` 2 to 7; `XlsxDxf` gains `gray`, `today`, `todayBlue`, `todayYellow`, `todayGray`; indexes 0 and 1 unchanged; border dxf with all four sides in `_today` |
| `lib/src/square/square_layout.dart` | `mirrorFirstColumn`, `mirrorRef`, `mirrorRange` |
| `lib/src/square/square_highlight.dart` | the code of a `HighlightCategory?` (`axis` = 1, `diagonal` = 2, `eighth` = 3, `null` = 0; the centre is `null`), the mirror formula text, the rule list for a mode and size (one owner of the contract above) |
| `lib/src/square/square_sheet.dart` | write the mirror cells, hide the mirror columns, add the rules |
| `test/support/formula_eval.dart` | `NOW()` and `INT()` (the clock injected), `<`, `>=` if missing; helper to evaluate a conditional-format formula for one cell with relative references shifted from the sqref's top-left |
| `test/ooxml/*`, `test/square/*` | writer, styles, layout, rules, behaviour (T-EX-4, today, centre, allow-list) |
| `docs/spikes/ZOD-XLS-004-conditional-formatting.md` | layout, decisions, findings, verification record, the owner's Excel and Google Sheets checklist |

## Procedure for every task

1. Write the test file(s) first. **Run:** `cd packages/shared_export_xlsx; ../../.fvm/flutter_sdk/bin/flutter test test/<path>`. **Expected (red):** a compile error such as `isn't defined` or `Target of URI doesn't exist` for a new symbol or file (stated per task); never a pass (Task 5 excepted: see its mutation-based red).
2. Implement the minimum; run the same command (green), then the whole package suite (`flutter test`), `flutter analyze`, `dart format --set-exit-if-changed .`.
2b. At the end of the last task also run, from the repo root, `.fvm/flutter_sdk/bin/dart test test/architecture`.
3. Stage only that task's files by name (never `git add -A`) and commit `feat(ZOD-XLS-004): <what>` (or `test(...)`/`docs(...)`) with the project trailer.

## Tasks

### Task 1: Writer and styles: hidden columns, differential formats

Red reason: `The method 'setColumnHidden' isn't defined`; `XlsxDxf.todayBlue isn't defined`.

- [x] `test/ooxml/sheet_test.dart`: `setColumnHidden(12)` writes `<col min="12" max="12" width=... hidden="1" customWidth="1"/>` and keeps a width set before or after; a column below 1 or above 16384 throws; a hidden column with no width is written with the default width.
- [x] `test/ooxml/styles_test.dart`: `xlsxDxfCount == 7` and equals the written `dxfs count`; indexes 0 (blue) and 1 (yellow) keep their fills; `gray` is `ECEDF0`; each of the four `today*` dxfs has `left`, `right`, `top`, `bottom` thin borders `FF0E9F8E`, and the three combined ones also carry the matching fill; `today` has no fill; the document parses as XML.
- [x] Adjust the existing tests this task breaks: the out-of-range dxf case in `test/ooxml/sheet_test.dart` (about line 336, `dxf: 2`) becomes `dxf: xlsxDxfCount`, and `test/ooxml/styles_test.dart` (about line 100, `hasLength(2)`) becomes `xlsxDxfCount`. Inside each combined dxf the `fill` element precedes `border` (schema order) and each border side has `style="thin"` and a `<color rgb>`.
- [x] Implement in `sheet.dart` and `styles.dart`.

### Task 2: Layout: the mirror positions

Red reason: `The method 'mirrorRef' isn't defined`.

- [x] `test/square/square_layout_test.dart`: for sizes 3, 9, 61: `mirrorFirstColumn == size + 2`; `mirrorRef(size, k)` has the row of `cellRef(size, k)` and the column `size + 1` to its right for every `k`; the mirror and grid ranges do not overlap and are separated by one empty column; the last mirror column is `2*size + 1` (123 at size 61, within Excel's limit). Hand-written expectations: size 3: the centre is `B7`, its mirror is `F7`, the cell to its right is `G7`, the mirror of grid cell `A6` is `E6`, `mirrorRange(3)` is `E6:G8`; size 9: `mirrorRange(9)` is `K6:S14`, the centre's mirror is `O10`.
- [x] Implement in `square_layout.dart`.

### Task 3: Test evaluator: clock and rule evaluation

Red reason: `FormatException`/`StateError` on `NOW()` and `INT(...)` in the new cases.

- [x] `test/support/formula_eval_test.dart`: `INT(46383.7)` is 46383, `INT` of a negative value rounds down (spreadsheet rule); `NOW()` returns the injected value and throws if none is injected; `NOW()>=A1` and `A1+4/24` evaluate; an unknown function still throws; `evaluateRule(formula, sqrefTopLeft, cell, lookup, now)` shifts the relative references in a rule written for the sqref's top-left (`K6=1` for the cell `C8` is `M8=1`; `$C$4` does not shift, and mixed `$A6` / `A$6` keep their fixed part); `NOW` and `INT` join `supportedFunctions` and `functionNames` still reports them (the allow-list test depends on it).
- [x] Extend `formula_eval.dart` (it already supports `IF`, `AND`, `NOT`, `SQRT`, `MOD`, `ROUNDUP`; `INT` and `NOW` are added to its allowed set and nothing else).

### Task 4: The Square sheet: mirror, hidden columns and rules

Red reason: `Target of URI doesn't exist: .../square_highlight.dart`; the sheet has no conditional formats.

- [x] `test/square/square_sheet_test.dart` (written XML read back as in ZOD-XLS-003's tests), per mode, size 9: every grid cell has a mirror cell at `mirrorRef` with exactly the planned formula text built from `HelperLayout.ref` and the exact cached code; the mirror columns are hidden and the grid columns are not; the sheet has one `conditionalFormatting` element over `gridRange` with its rules (seven in dates and date-and-time modes, three in numbers mode), with the priorities, `dxfId`s and formula texts of the contract table; the formulas contain no `!`, no `Anchor`, no `StepHours`; every function name is in `{AND, INT, NOW}`; every mirror formula's functions are `{IF}`; the centre cell's style is still the amber input style (D4).
- [x] Adjust the existing `square_sheet_test.dart` tests this task breaks: replace the "this builder adds no conditional formatting" group with the rule tests above; the `Anchor+Helper!$A$n` shape check and the count of 81 formulas apply to the grid columns (1 to `size`) only, and the mirror cells are asserted separately.
- [x] Implement `square_highlight.dart` and extend `square_sheet.dart`.

### Task 5: Behaviour tests (T-EX-4, today, centre, allow-list)

Task 5 verifies Task 4's implementation, so its tests are green on the first run. Red is demonstrated by three mutations, each applied once and reverted, each naming the test that must fail: (1) swap the yellow and gray codes in `square_highlight.dart` (T-EX-4 test); (2) shift the rules' mirror reference by one column (T-EX-4 test); (3) drop the `+ size + 1` in `mirrorRef` (the layout test and the T-EX-4 test).

- [x] **T-EX-4:** sizes 9 and 61, every cell: the mirror value of every cell is obtained by evaluating the written mirror formula with the strict evaluator over the Helper cells, themselves evaluated from their written formulas, and is asserted equal to both the cached `<v>` and the code of `classifyHighlight`; then evaluate the rules in priority order with the evaluator; the first true rule's fill (blue/yellow/gray) equals `classifyHighlight` for that cell's position, and no rule is true for a `none` cell and for the centre (with `NOW` far from today). The 9x9 square has 16 blue, 16 yellow, 16 gray cells. A mutation check (swap the yellow and gray `m` values, or shift the rule's top-left by one) fails the suite.
- [x] **Anchor independence (EX-11):** with `Anchor` set to 1, 100, 0, -5, 2.5 (numbers) and two dates (dates mode), the rule outcomes (with a fixed `NOW`, evaluating the grid cell formulas `Anchor+Helper!$A$n` for each anchor too) are identical across anchors.
- [x] **Today, dates mode (size 9 and 61):** with `NOW` at noon of day `D` and the anchor `D - 3`, exactly the cell whose value is `D` is today (rule 1 to 4, the border dxf); with `NOW` moved a day later, the mark moves to the next cell without any cell edit; with `NOW` at the first and last second of the day the same cell is marked; no cell is marked when `NOW` is outside the grid; the marked cell keeps its fill (a blue today cell gets `todayBlue`).
- [x] **Today, date-and-time mode:** `StepHours` 4: the cell with value `V` is marked for `NOW` in `[V, V + 4/24)`, not for `V + 4/24` by the block of `V` (a single-rule assertion; the next cell's value may differ from `V + 4/24` by one ulp), not for just below `V`; with `StepHours` 6 the same cell is marked for `V + 5/24` (the today half of T-EX-3); exactly one cell is marked for a `NOW` strictly inside a block (for example `V + 1/24`).
- [x] **Numbers mode:** no today rule exists; the colour rules still match `classifyHighlight`.
- [x] **Centre (D4):** for every mode and size the centre cell's style index is the amber input style and has no highlight fill rule true; when the centre is today, the evaluated first true rule is `today` (border only).
- [x] **Allow-list:** every function named in any formula of the Square sheet (cells, mirror, rules) is in `{IF, AND, NOT, SQRT, MOD, ROUNDUP, INT, NOW}`; none contains `^`.
- [x] Run the whole package suite, analyzer and formatter; record the 61x61 build time.

### Task 6: Probe file, LibreOffice check, records

- [x] `test/square/write_square_file_test.dart` needed no change: it already builds twice and compares the bytes, and takes the anchor and step from the environment.
- [x] LibreOffice (the unpacked build from ZOD-XLS-001 if still present, otherwise re-unpack the official MSI into the scratchpad; nothing installed; a private profile): (a) render the 9x9 dates file to an image and look at it: 16 blue, 16 yellow, 16 gray cells in the app's pattern, the centre white with the amber border, the hidden mirror not visible, no `###`; (b) build the probe with the anchor `today - 3` (`ZODIANN_XLSX_SQUARE_ANCHOR`) and render: the turquoise border is on the fourth cell of the spiral; build a second probe with another anchor to show the mark move (conditional formats are evaluated live from the cached values and the system clock); (c) date-and-time file with `StepHours` 4 and 6, the same; (d) numbers file: no border anywhere, fills as in dates; (e) a today cell that is blue, and the centre as today (D4: one turquoise ring, no amber left on its sides, or record what LibreOffice shows); (f) 61x61 renders without a missing or doubled colour (the headless render is paged, so spot-check named rows and columns per page); (g) read the flat-ODF export and confirm one conditional format over the grid with seven conditions. If LibreOffice applies only the first true rule in some case the combined rules do not cover, record it and decide with the owner.
- [x] `docs/spikes/ZOD-XLS-004-conditional-formatting.md`: the layout and rule table, D1 to D6 (the deviations from the letter of the task text: the mirror, `$C$4`, combined rules, static centre border), findings, the Excel and Google Sheets checklist for the owner (opens without a repair prompt; the colours and the turquoise border appear; the mirror columns are hidden and unhide to numbers 0 to 3; the rules keep working in Google Sheets; change the anchor and see the mark move; change the computer's date and recalculate, the mark moves; `StepHours` 4 to 6; the centre when it is today shows a turquoise ring and no amber; record whether each app keeps the seven rules), and the verification record.
- [x] Documentation after verification only: the task file status and criteria (tick what the host and LibreOffice prove; the "changing the system date" criterion is worded as verified by an injected `NOW` on the host and by moving the anchor in LibreOffice, with changing the machine clock in Excel and Google Sheets pending the owner), the ZOD-XLS-003 task file (tick T-EX-2 and T-EX-3 per D5), `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification with commands and head commit, Next Recommended Task: ZOD-XLS-005 and 006 build on the layout; ZOD-XLS-007 audits the cache).

## Risks

- **LibreOffice rendering of the combined rules** (Task 6): mitigated by the single-rule-per-state design (D3).
- **Excel may repair a dxf that lacks a border side or uses `fgColor` for a fill:** the XML follows the spike's working dxfs (`bgColor`); the owner's check confirms.
- **File size and build time** at 61x61 (3,721 mirror formulas); measured in Task 5, bounded by ZOD-XLS-009.
- **Spreadsheet apps that do not recalculate** show the cached values and the conditional formats evaluated over them; correct as long as the caches are exact (Tasks 4 and 5 compare them with `gann_core`).

## Execution method

Sequential, native (`executing-plans`) in this session. No subagent split: the tasks share the layout contract and the sheet builder, so none is independent.

## Plan review

**Round 1 (plan-reviewer, comprehensive): no Critical findings, six Important, six Minor; no open user decision.** D1 (mirror instead of per-cell cross-sheet rules, as ZOD-XLS-002's spike delegated to this task), the rule and mirror geometry and the combined-rule design (D3) were confirmed sound.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Task 2's hand-written 3x3 expectation was wrong (`E7`/`F7`) | Applied: centre `B7`, mirror `F7`, `mirrorRange(3)` `E6:G8`, 9x9 `K6:S14` and `O10` |
| I2 | Important | Existing tests broken by Tasks 1 and 4 were not listed | Applied: listed in Tasks 1 and 4 |
| I3 | Important | Task 5 had no real red phase | Applied: stated as verification, red shown by three named mutations |
| I4 | Important | T-EX-4 and anchor independence could pass vacuously | Applied: the mirror is evaluated from the written formulas and compared with the cache and `gann_core`; anchor independence evaluates the grid formulas too |
| I5 | Important | Wrong owner for the EX-5 cap (ZOD-XLS-009, not 014); wrong type name | Applied: `HighlightCategory?` and ZOD-XLS-009 |
| I6 | Important | "Checked in Excel" overclaimed | Applied: LibreOffice in Task 6, Excel on the owner's checklist |
| M1 to M6 | Minor | Wording of the system-date tick; ulp at block boundaries; dxf child order; evaluator shifting rules; architecture test in the final verification; probe-anchor render steps | Applied |

**Round 2 (focused on the revision): no Critical or Important findings; two Minor wording points, both applied (M7: verdict wording kept out of this record; M8: Procedure step 1 notes that Task 5's red is mutation-based).**

Open items: none.
