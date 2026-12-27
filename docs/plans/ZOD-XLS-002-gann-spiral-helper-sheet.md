# ZOD-XLS-002 Gann spiral "Helper" sheet (hidden): Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the hidden `Helper` worksheet: one row per spiral cell with the step count `k` as a stored constant and live formulas for ring, index, angle and the Blue, Yellow and Gray flags, written through the ZOD-XLS-001 OOXML writer with correct cached values, plus the layout contract that ZOD-XLS-003, 004 and 005 use to point at it.

**Architecture:** In `packages/shared_export_xlsx`: a `HelperLayout` (sheet name, columns, row of step `k`, reference builders: the single place the other sheets learn where Helper data lives) and `buildHelperSheet(size)` returning a hidden `XlsxSheet`. The cached values come from `gann_core` (`spiralCell`, `classifyHighlight`), the app's own engine (spike finding: cached values must be exactly right). The writer gains a Boolean formula cell, because Blue, Yellow and Gray cache `TRUE`/`FALSE`. Tests evaluate the written formula strings with a small test-only evaluator that follows Excel semantics and compare every row with `gann_core`.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM). New dependency edge: `shared_export_xlsx` -> `gann_core` (workspace path, pure Dart, already in the app's closure; no new third-party package).

**Spec:** `assets/zodiann-specification.md`: EX-9, EX-11, EX-14, EX-15, EX-16, "The formulas" table, Appendix E, L-15, T-EX-4. Task file: `docs/development/excel-export/ZOD-XLS-002-implement-the-gann-spiral-helper-sheet-hidden.md`. Skeleton and findings: `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`.

## Global Constraints

- EX-16: formulas use only `IF`, `AND`, `NOT`, `SQRT`, `MOD`, `ROUNDUP` and the operators `+ - * /` and comparisons. No `^` (see Decision 3), no dynamic arrays, no custom functions, no macros.
- EX-15: every formula cell carries `<f>` and a correct cached `<v>`. LibreOffice does not recalculate on open (spike F1), so a wrong cache would be shown as is: the cache is asserted for all 3,721 rows against `gann_core`.
- EX-11: geometry is a property of position, not of the anchor or the mode. The Helper sheet is therefore identical for numbers, dates and date-and-time squares of the same size and does not reference `Anchor`.
- Build only through the package writer (`XlsxWorkbook`, `XlsxSheet`, `XlsxCell`); no hand-written XML elsewhere (skeleton document). `lib/` stays pure Dart (`archive_import_test` stays green).
- Dependencies: the only new edge is the workspace path `gann_core`; `dart test test/architecture` must stay green (`dependency_closure_test`, `pinned_versions_test`, `dependency_audit_test`, `no_runtime_loading_test`, the Gate 1 checks). `apps/astro_mobile` is not wired to this package (ZOD-XLS-011), so the app closure and the About licence list do not change.
- Run the pinned SDK by path (`.fvm/flutter_sdk/bin/...`; the `fvm` launcher swallows exit codes), one test process at a time (low memory). Public repo: no device identifiers in any document. No approval history in the plan or PROGRESS beyond the decisions below.
- Acceptance criteria in the task file are not changed. Criterion 1 needs real Excel and Google Sheets; the host has neither, so that part stays pending the owner (Task 5), exactly as for ZOD-XLS-001.

## Review Focus

- **`AND` does not short-circuit.** The spec's `Blue = AND(r>0, MOD(i, 2*r)=0)` evaluates `MOD(0,0)` on the centre row (`r = 0`) and returns `#DIV/0!` in Excel, LibreOffice and Google Sheets. See Decision 2; the evaluator is strict so a regression is caught.
- The `k` naming collision: in the spec's formula table `k` is the number of steps from the centre (cell number `n` minus 1); in `gann_core` the ring is called `k` and the number `n`. The Helper's `k` column is `n - 1` (Decision 1); a test pins it.
- The row contract (`HelperLayout`) is consumed by three later tasks: any change after this task breaks them. Review its shape, not only its values.
- The cached Boolean cell: `t="b"` with `1`/`0`, and the sealed `XlsxCell` switches (`sheet.set`, `_cellXml`) stay exhaustive.
- A formula whose cached double differs from what a spreadsheet computes (`45*i/r`): same operation order as the formula, compared bit for bit in the test.

## Decisions made in this plan (flag to the owner)

1. **`k` = steps from the centre = cell number minus 1** (the spec's `k`: centre 0, then 1 ... N²-1), stored as a constant per row. Row of step `k` is `k + 2` (row 1 is the header). The Helper holds all `size²` steps for the exported size (3 to 61, odd, per `SquareConfig`); for 61 that is 3,721 rows. Cost if wrong: the layout contract changes; nothing is built on it yet.
2. **The Blue, Yellow and Gray formulas are wrapped in `IF(r=0, FALSE, ...)`** because the spec's literal `AND(r>0, MOD(i,2*r)=0)` is `#DIV/0!` on the centre row (no spreadsheet short-circuits `AND`). Values are identical to the spec's for `r > 0`, and `FALSE` for the centre (the centre is never classified, `classifyHighlight`). This is a deviation from the letter of the formula table and does not change its meaning; ZOD-XLS-004 reads the flags, so they must not be errors. Cost if wrong: none for the values; a reviewer may prefer an `IFERROR` guard (not on the EX-16 list).
3. **`(2*r-1)^2` is written `(2*r-1)*(2*r-1)`**: EX-16 only gives examples, but `^` is not on the allow-list in ZOD-XLS-012 or the spike rules (and ZOD-XLS-005 specifies `=n^2`, which conflicts with that list). Same value. ZOD-XLS-012's list names only "addition, multiplication" as operators; `-`, `/` and comparisons are in EX-16's operator set and are used here, so the flag to ZOD-XLS-012 includes making its operator list explicit. The wider `^` question is flagged for ZOD-XLS-012 and 005, not decided here.
4. **Header texts are English constants** (`k`, `Ring`, `Index`, `Angle`, `Blue`, `Yellow`, `Gray`). L-15 localizes sheet names, headers and notes at export; the Helper is hidden and its name stays `Helper`. Whether its headers are localized is left to ZOD-XLS-016 (it takes a header list later without changing the layout). Cost if wrong: one list becomes a parameter.
5. **Cached values come from `gann_core`**, not from the formula text: `ring`, `stepsFromAxis` (`0` for the centre), `angle` as `45 * i / r` computed as `(45 * i) / r` (the same operation order as the formula), and the category of `classifyHighlight`.
6. **Test-only formula evaluator** (`test/support/formula_eval.dart`, Excel semantics: strict `AND`, lazy `IF`, `MOD` result takes the divisor's sign, `MOD(x,0)` is an error, `ROUNDUP` away from zero) is how the formulas are proven on the host. It is not production code and does not replace ZOD-XLS-012's allow-list check; this task adds only a local assertion that its formulas use the six allowed names. The three-app check is manual (Task 5).

## Layout contract (what Task 1 builds; ZOD-XLS-003/004/005 consume)

Sheet `Helper`, hidden. Row 1 headers. Row `k + 2` holds step `k`:

| Column | Header | Content | Cell |
|---|---|---|---|
| A | `k` | the step, constant | `XlsxNumber` |
| B | `Ring` | `IF(A{n}=0,0,ROUNDUP((SQRT(A{n}+1)-1)/2,0))` | `XlsxFormula` |
| C | `Index` | `IF(B{n}=0,0,MOD(A{n}-(2*B{n}-1)*(2*B{n}-1)-(B{n}-1),8*B{n}))` | `XlsxFormula` |
| D | `Angle` | `IF(B{n}=0,0,45*C{n}/B{n})` | `XlsxFormula` |
| E | `Blue` | `IF(B{n}=0,FALSE,AND(B{n}>0,MOD(C{n},2*B{n})=0))` | Boolean formula |
| F | `Yellow` | `IF(B{n}=0,FALSE,AND(NOT(E{n}),MOD(C{n},B{n})=0))` | Boolean formula |
| G | `Gray` | `IF(B{n}=0,FALSE,AND(NOT(E{n}),NOT(F{n}),MOD(2*C{n},B{n})=0))` | Boolean formula |

`B{n}>0` is redundant after the `IF(r=0, ...)` guard but is kept in `Blue` so the formula reads like the spec's; `Yellow` and `Gray` drop it for the same reason (`r>0` is the guard). `HelperLayout` exposes: `sheetName = 'Helper'`, `firstDataRow = 2`, `rowOf(k)` (throws `RangeError` for negative `k`), `rowCount(size)`, `enum HelperColumn { k, ring, index, angle, blue, yellow, gray }` with `int get number` (1 to 7) and `String get letter` (`'A'` to `'G'`), and `String ref(HelperColumn c, int k, {bool absolute = false})` returning `Helper!B9` or `Helper!$B$9`. No range helpers (YAGNI: ZOD-XLS-003/004/005 add what they need). The formula strings in `buildHelperSheet` are built from these letters and row numbers, never typed a second time, so layout and sheet cannot drift apart.

**Fit with ZOD-XLS-004:** the Helper is one row per step, while the Square is a 2-D grid whose cell-to-row mapping is not linear, so a rule references the flags one cell at a time (`ref(HelperColumn.blue, k, absolute: true)`). ZOD-XLS-004 decides between per-cell rules (up to 3,721) and a mirror of the flags on the Square sheet; that depends on the owner's Google Sheets check (spike finding F7). The Helper holds the flags either way, so the layout is valid for both.

## File structure

| File | Responsibility |
|---|---|
| `packages/shared_export_xlsx/pubspec.yaml` | add `gann_core` (workspace path) |
| `lib/src/ooxml/cells.dart` | add `XlsxBoolFormula` (formula with a Boolean cached value) |
| `lib/src/ooxml/sheet.dart` | write `t="b"` cells; keep switches exhaustive |
| `lib/src/helper/helper_layout.dart` | sheet name, columns, rows, reference builders |
| `lib/src/helper/helper_sheet.dart` | `buildHelperSheet({required int size})` |
| `lib/shared_export_xlsx.dart` | export the two helper files and the new cell |
| `test/support/formula_eval.dart` | the strict Excel-semantics evaluator |
| `test/support/formula_eval_test.dart`, `test/ooxml/bool_cell_test.dart`, `test/helper/*_test.dart` | tests |
| `test/helper/write_helper_file_test.dart` | writes a probe workbook only when `ZODIANN_XLSX_HELPER_OUT` is set (Task 5) |
| `docs/spikes/ZOD-XLS-002-helper-sheet.md` | layout, findings, verification record |
| `docs/privacy/dependency-audit.md`, `THIRD_PARTY_NOTICES.md` | only if a guard demands a row for the new path edge |

## Tasks

### Task 1: Boolean formula cell (test first)

- [ ] `test/ooxml/bool_cell_test.dart`: an `XlsxBoolFormula('A1>0', cached: true)` is written `<c r="B2" t="b"><f>A1&gt;0</f><v>1</v></c>` (and `0` for false); style index kept; leading `=` stripped; `set` accepts it, the dimension counts it.
- [ ] Run, confirm it fails (type missing); implement in `cells.dart` and `sheet.dart`; run again; run the whole package suite.

### Task 2: The layout contract (test first)

- [ ] `test/helper/helper_layout_test.dart`: `rowOf(0) == 2`, `rowOf(3720) == 3722`, `rowCount(61) == 3722` (header plus 3,721); `ref(HelperColumn.ring, 7)` is `Helper!B9`, absolute `Helper!$B$9`; negative `k` throws.
- [ ] Implement `helper_layout.dart`; green.

### Task 3: The evaluator (test first, test-only)

- [ ] `test/support/formula_eval_test.dart` pins the semantics the Helper relies on: strict `AND` returns an error when an argument is an error; lazy `IF`; `MOD(-1,3) == 2`; the `TRUE`/`FALSE` literals; `MOD(5,0)` is an error; `ROUNDUP(0.2,0) == 1`, `ROUNDUP(2,0) == 2`; `SQRT` of a perfect square is exact; `A1>0` and `=` comparisons; Boolean `NOT`; an unknown function name or `^` throws (so a test fails if the sheet starts using something outside the list).
- [ ] Implement a small recursive-descent parser and evaluator (cell references within a given row map, numbers, `+ - * /`, parentheses, comparisons, the six names). Green.

### Task 4: The Helper sheet (test first)

- [ ] `test/helper/helper_sheet_test.dart`:
  1. size 3 gives 9 data rows; sheet is hidden, named `Helper`; column A cells are `XlsxNumber` with `0..8`, not formulas; B..G are formulas; the header row text.
  2. **Every row, every size in {3, 9, 43, 61}**: evaluate B..G with the evaluator, which reads **only column A** (the constant) from the sheet: B to G are evaluated in column order and each reference resolves to the value just evaluated, never to the cached one. Compare with `gann_core` through `spiralCell(k + 1)` (the Helper's `k` is the cell number minus 1; `gann_core`'s own `k` means ring): ring, `stepsFromAxis ?? 0`, angle, and the flags from `classifyHighlight` (`axis` = Blue, `diagonal` = Yellow, `eighth` = Gray, centre none). Separately assert that each written cached value equals the evaluated value (bit for bit for the angle).
  3. **T-EX-4:** size 9 gives exactly 16 Blue, 16 Yellow, 16 Gray rows after evaluation.
  4. **Centre row:** Blue, Yellow, Gray evaluate to `FALSE` (not an error) with the guard; a variant of the formula without the guard, defined inside the test (no production code carries it), evaluates to an error in the strict evaluator (documents Decision 2).
  5. **Allow-list:** the set of function names across all Helper formulas is a subset of `{IF, AND, NOT, SQRT, MOD, ROUNDUP}` and no formula contains `^`, `Anchor` or another sheet's name.
  6. `size` even, below 3 or above 61 throws `ArgumentError` (same range as `SquareConfig`).
  7. The serialized Helper XML has `t="b"` with `<v>0</v>` or `<v>1</v>` for columns E to G and no `t="b"` in A to D.
  8. A workbook with a visible placeholder sheet first and the Helper second serializes, and the XML parses (`xml` dev dependency, existing support).
- [ ] Implement `buildHelperSheet`; green. Run the whole package suite and the formatter and analyzer.

### Task 5: Probe file, manual check, records

- [ ] `write_helper_file_test.dart` writes `zodiann-xls-002-helper.xlsx` (a visible `Square` placeholder, the Helper at size 61) only when `ZODIANN_XLSX_HELPER_OUT` is set; a second build is byte-identical.
- [ ] LibreOffice (taken from the official MSI into the scratchpad as in ZOD-XLS-001, nothing installed): convert the probe with recalculation forced (the spike's method) and compare the recalculated B..G with the cached ones for all rows; record the result. If LibreOffice is not available, record that and leave criterion 1 pending.
- [ ] `docs/spikes/ZOD-XLS-002-helper-sheet.md`: layout, the two deviations from the letter of the spec (Decisions 2 and 3), the ZOD-XLS-004 fit (per-cell rules or a mirror, F7), the Excel and Google Sheets checklist for the owner (open the file, unhide `Helper`, look for any `#DIV/0!`, `#NAME?`, `#VALUE!`; change nothing; row 3722 shows `k = 3720`; counts via `COUNTIF(E:E,TRUE)` for the 9x9 variant if the owner wants it), and the verification record.
- [ ] Documentation after verification only: task file status, `docs/development/TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification with the commands and the head commit).

## Execution method

Sequential and native (`executing-plans`), one session. No subagent split: Tasks 1 to 4 share the writer and the layout. After implementation: one independent whole-branch code review by a fresh reviewer (separate from the plan review), then verification.

## Verification (Task 5 and before completion)

From `packages/shared_export_xlsx`: `.fvm/flutter_sdk/bin/flutter test`, `.fvm/flutter_sdk/bin/flutter analyze`, `.fvm/flutter_sdk/bin/dart format --set-exit-if-changed .`. From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture`. From `packages/gann_core` (must stay unchanged): `.fvm/flutter_sdk/bin/dart test`. The full suite once at the end, one package at a time.

## Risks and open items

- **Excel and Google Sheets cannot be run here.** Criterion 1 stays "verified on host evaluator and LibreOffice; Excel and Google Sheets pending the owner", as in ZOD-XLS-001. The evaluator proves the arithmetic, not the apps' handling of the file.
- **Excel's `ROUNDUP` on a floating `(SQRT(k+1)-1)/2`:** for `k + 1` a perfect odd square the value is an exact integer, and for others it is not near an integer within double error (`(2r+1)^2 > k+1 > (2r-1)^2`, `k+1` at least 1 above the square). The evaluator uses IEEE doubles like the apps; covered by the full-row test.
- **Google Sheets and cross-sheet conditional formatting (spike F7)** decides ZOD-XLS-004's shape, not this task's; recorded in the spike document.
- **Row count and file size at 61x61:** 3,721 rows x 7 cells; negligible, but ZOD-XLS-015/EX-5 timing is not measured here.
- **Open for the owner (no blocker):** Decisions 2 to 4 above.

## Plan review

### Round 1 (comprehensive): needs user decision; 0 Critical, 3 Important, 4 Minor, 2 needs user decision

- I1 (layout API stated two ways): applied; `HelperColumn` enum, `ref`, formulas built from the layout, `RangeError`.
- I2 (cache could mask a wrong formula): applied; evaluator reads only column A, `spiralCell(k + 1)` named, cache asserted separately.
- I3 (fit with ZOD-XLS-004, F7): applied as wording in the contract and Risks.
- M1 (Decision 3 justification), M2 (verification commands and directories), M3 (wording, `TRUE`/`FALSE` literals, `t="b"` assertion), M4 (guard variant lives in the test): applied.
- D1 (Decision 2, the `IF(r=0, FALSE, ...)` guard) and D2 (Decision 3, no `^`): decided, both kept; recorded in PROGRESS Technical Decisions.

### Round 2 (focused on the revision): needs user decision; 0 Critical, 0 Important, 1 Minor, 2 needs user decision

- Round-1 findings I1 to I3 and M1 to M4: confirmed resolved.
- M5 (Decision 3 wording singled out `^`; `-` and `/` are not named on ZOD-XLS-012's list either): applied; the flag to ZOD-XLS-012 now includes an explicit operator list.
- D1 and D2: decided, both kept.

## Implementation notes

Executed inline in one session, test first. Where the code differs from the plan above:

- **The enum constant for column C is `ringIndex`, not `index`** (`Enum.index` is taken). The header text stays `Index`.
- **The cached angle is `cell.angle ?? 0`** from `gann_core` (one source), not recomputed.
- **The probe-file test also takes `ZODIANN_XLSX_HELPER_SIZE`** (default 61) so the 9x9 file can be written for the manual check.
- **Independent whole-branch review:** no Critical or Important code findings. Applied: mixed `bool`/`num` comparison in the evaluator (`=` is FALSE, `<>` is TRUE), a comment on `ROUNDUP`'s exactness, the cached angle from `gann_core`. Not applied: range helpers on `HelperLayout` (the plan leaves them to ZOD-XLS-003, 004 and 005).
- **Verification and the LibreOffice check:** `docs/spikes/ZOD-XLS-002-helper-sheet.md`.
