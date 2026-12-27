# ZOD-XLS-002: the hidden Helper sheet

The geometry sheet every other sheet of the Excel export points at. Code: `packages/shared_export_xlsx/lib/src/helper/` (`helper_layout.dart`, `helper_sheet.dart`); plan: `docs/plans/ZOD-XLS-002-gann-spiral-helper-sheet.md`.

## Layout (the contract for ZOD-XLS-003, 004 and 005)

Sheet `Helper` (hidden, always English, L-15). Row 1 holds the headers; step `k` is on row `k + 2`. `k` is the spec's step count: the centre is 0 and the last cell of a size `n` square is `n*n - 1` (the cell number minus 1; `gann_core` calls the ring `k` and the number `n`, so the build uses `spiralCell(k + 1)`).

| Column | `HelperColumn` | Header | Content |
|---|---|---|---|
| A | `k` | `k` | the step, a stored constant |
| B | `ring` | `Ring` | `IF(A2=0,0,ROUNDUP((SQRT(A2+1)-1)/2,0))` |
| C | `ringIndex` | `Index` | `IF(B2=0,0,MOD(A2-(2*B2-1)*(2*B2-1)-(B2-1),8*B2))` |
| D | `angle` | `Angle` | `IF(B2=0,0,45*C2/B2)` |
| E | `blue` | `Blue` | `IF(B2=0,FALSE,AND(B2>0,MOD(C2,2*B2)=0))` (Boolean) |
| F | `yellow` | `Yellow` | `IF(B2=0,FALSE,AND(NOT(E2),MOD(C2,B2)=0))` (Boolean) |
| G | `gray` | `Gray` | `IF(B2=0,FALSE,AND(NOT(E2),NOT(F2),MOD(2*C2,B2)=0))` (Boolean) |

(Row 2 shown; every row uses its own row number.) `HelperLayout.ref(HelperColumn.blue, k, absolute: true)` gives `Helper!$E$<k+2>`. The enum constant is `ringIndex`, not `index`, because `Enum.index` is taken. The Helper never refers to `Anchor` and is identical for every mode of the same size (EX-11). Cached values come from `gann_core`; Boolean cells are written `t="b"` with `1` or `0` (`XlsxBoolFormula`).

## Two deliberate differences from the letter of the formula table

1. **The Blue, Yellow and Gray formulas are wrapped in `IF(ring=0, FALSE, ...)`.** `AND` evaluates all its arguments in Excel, LibreOffice and Google Sheets, so the table's `AND(r>0, MOD(i, 2*r)=0)` is `#DIV/0!` on the centre row (`MOD(0,0)`), and the error flows into `NOT(Blue)` in Yellow and Gray. The guard gives identical values for every other row and `FALSE` for the centre, which is never classified. A test shows the unguarded text failing in the strict evaluator.
2. **`(2*r-1)^2` is written `(2*r-1)*(2*r-1)`.** Same value. The `^` operator is not on the ZOD-XLS-012 allow-list or the spike rules, while ZOD-XLS-005 specifies `=n^2`; and ZOD-XLS-012's list names only "addition, multiplication" as operators although `-`, `/` and comparisons are in EX-16's operator set and are used here. **For ZOD-XLS-005 and ZOD-XLS-012 to resolve:** one formula policy covering `^` and an explicit operator list. Not decided in ZOD-XLS-002.

## For ZOD-XLS-004

The Helper is one row per step, while the Square is a 2-D grid whose cell-to-row mapping is not linear, so a rule can reference the flags only one cell at a time. ZOD-XLS-004 chooses between per-cell rules (up to 3,721) and a mirror of the flags on the Square sheet. Spike finding F7 (`docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`) says Google Sheets may reject cross-sheet conditional-format rules, so the choice depends on the owner's Google Sheets check. The Helper holds the flags either way.

## Verification record (code head `aa27d33d`)

Host (the pinned SDK called by path, one process at a time):

| Command | Result |
|---|---|
| `flutter test` in `packages/shared_export_xlsx` | exit 0, 127 passed, 2 skipped (the two probe-file tests, which need an output path) |
| `flutter analyze` there | no issues |
| `dart format --set-exit-if-changed .` there | 27 files, 0 changed |
| `dart test test/architecture` at the root | exit 0, 449 passed |
| `dart test` in `packages/gann_core` (unchanged) | exit 0, 210 passed |
| `flutter pub get --enforce-lockfile` | root `pubspec.lock` unchanged (the new edge is a workspace path) |

What the tests prove: every row of Helpers of size 3, 9, 43 and 61 is evaluated from the written formula text (column A is the only input; each reference resolves to the value just evaluated) and equals `gann_core`'s ring, index, angle and `classifyHighlight`; each written cached value equals the evaluated value; a 9x9 Helper has 16 blue, 16 yellow and 16 gray (T-EX-4); every function used is in `{IF, AND, NOT, SQRT, MOD, ROUNDUP}`. Three deliberate mutations (a wrong yellow modulus, a wrong gray cache, a removed blue guard) each fail the suite.

**LibreOffice 26.8 (headless, the unpacked build from ZOD-XLS-001, nothing installed).** LibreOffice does not recalculate on open by default (finding F1), so the check used a copy of each probe file (sizes 9 and 61) with every cached value of columns B to G overwritten by 99, and a private profile with "always recalculate" for OOXML. With recalculation the CSV of the hidden `Helper` sheet equals the CSV of the uncorrupted file (the `gann_core` cache) on all 82 and 3,722 rows, with no error value; without recalculation the corrupted copy shows the 99s, so the comparison does test the formulas. The 9x9 recalculated file counts 16 `TRUE` in each of Blue, Yellow and Gray. The comparison is of the values as displayed in the CSV. The hidden sheet was exported, as noted in F4.

## Still pending, owner (Microsoft Excel and Google Sheets)

Acceptance criterion 1 ("evaluate correctly in Excel, LibreOffice and Google Sheets") is verified in LibreOffice only. Write the probe with
`ZODIANN_XLSX_HELPER_OUT=<absolute path>/helper.xlsx .fvm/flutter_sdk/bin/flutter test test/helper/write_helper_file_test.dart` (from `packages/shared_export_xlsx`; add `ZODIANN_XLSX_HELPER_SIZE=9` for the 9x9 file) and in each app:

1. The file opens with no repair prompt or warning.
2. Unhide `Helper`. No cell shows `#DIV/0!`, `#NAME?`, `#VALUE!` or `Err:`.
3. Row 2 is `0, 0, 0, 0, FALSE, FALSE, FALSE`; row 3 is `1, 1, 0, 0, TRUE, FALSE, FALSE`; row 4 is `2, 1, 1, 45, FALSE, TRUE, FALSE`; the last row of the size 61 file is `3720`.
4. In the size 9 file, `=COUNTIF(E2:E82,TRUE)`, `F` and `G` in a spare cell give 16, 16 and 16 (the formula is for the check only; do not save it back).
5. Record whether the app recalculates on open (finding F1's open point).
