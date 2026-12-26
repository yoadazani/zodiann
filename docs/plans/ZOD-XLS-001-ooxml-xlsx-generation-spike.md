# ZOD-XLS-001 OOXML (xlsx) generation spike: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove that a hand-built OOXML workbook (ZIP of hand-written XML parts) with a defined name, live formulas, a data validation and conditional formatting opens cleanly and recalculates correctly in Excel, LibreOffice Calc and Google Sheets, and leave a reusable XML-building utility plus a documented skeleton for ZOD-XLS-002 onward.

**Architecture:** A small pure-Dart OOXML writer inside `packages/shared_export_xlsx` (`lib/src/ooxml/`): cell/sheet/workbook value types that serialise to XML strings, a fixed minimal style sheet, and a ZIP step using `archive`. A spike workbook function builds the probe file; a tool script writes it to disk for the manual three-app check. No Flutter imports, no `xml` package in the runtime closure (strings plus one escaping function).

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM), `archive` 4.7.1 (already in the lock, transitive today; becomes a direct runtime dependency of `shared_export_xlsx`, exact-pinned).

**Spec:** `assets/zodiann-specification.md` (Excel export: EX-8 to EX-16, "The formulas" table, R-8); task file `docs/development/excel-export/ZOD-XLS-001-spike-ooxml-xlsx-generation-via-raw-archive-xml.md`.

## Global Constraints

- R-8: build the OOXML directly with archive (ZIP) + XML; do not use the `excel` package.
- EX-16: only basic functions that work in Excel, LibreOffice and Google Sheets (addition, multiplication, SQRT, MOD, ROUNDUP, IF, AND, NOT, INT, NOW); no dynamic arrays, no custom functions, no macros.
- EX-8: the anchor is a defined name `Anchor` on one input cell, with validation that rejects another type and shows a message.
- EX-15: every formula cell carries both `<f>` and a cached `<v>`; the workbook is flagged `fullCalcOnLoad="1"`.
- Dependencies (PROGRESS Architecture Conventions): every dependency an exact version equal to `pubspec.lock`; a reviewed row in `docs/privacy/dependency-audit.md`; `dart test test/architecture` green (`pinned_versions_test`, `dependency_audit_test`, `dependency_closure_test`, `no_network_test`); no network API.
- `shared_export_xlsx` is not yet a dependency of `apps/astro_mobile`; this task does not wire it (ZOD-XLS-011 does), so the app's runtime closure and the About licences list do not change.
- Run the pinned SDK by path (`.fvm/flutter_sdk/bin/...`; the `fvm` launcher swallows exit codes), one test process at a time (low memory; PROGRESS conventions). Public repo: no device identifiers in any document.
- Acceptance criteria in the task file are not changed. Criteria 1 and 2 need real Excel, LibreOffice and Google Sheets; the host has none installed, so they stay open until the owner reports the check (Task 5).

## Review Focus

- A sheet or text value containing `&`, `<`, `>`, quotes or a control character: the file must stay well-formed (escaping test, Task 1).
- A column index above 26 (`AA`) and the formula text with a leading `=`: reference and formula writing must not produce a broken ref or a double `=` (Task 1, Task 2).
- A formula cell with a cached value that is not what the app computes: the spike's cached values are asserted against an independent calculation of the spec formulas, not copied from the writer (Task 4).
- A cross-sheet reference inside a conditional-formatting formula: legal in newer Excel, restricted in older readers; this is the one probe whose outcome decides how ZOD-XLS-004 is built (Task 4, Task 5).
- Sheet order and hidden state: the hidden helper sheet must not become the active tab, or Excel opens on a hidden sheet and reports a repair (Task 3).

## Decisions made in this plan (flag to the owner)

1. **No `xml` package at runtime.** Parts are written as strings through `xmlEscape`; the `xml` package stays dev-only at the root, per its pubspec comment. Tests check well-formedness with `dart:convert` plus a small tag-balance check, not the `xml` package.
2. **Spike probes beyond the task text.** (a) The 1900 date probe is not an extra: owner decision Q4 (FND-011) assigns it to this task, see the contract. (b) The task names one defined name, one formula, one conditional-formatting rule. The spike also carries a hidden helper sheet, a cross-sheet formula, a data validation and a second (cross-sheet) conditional-formatting rule, because ZOD-XLS-002, 003 and 004 each depend on exactly those. No other feature is added.
3. **Tool-assisted, not owner-only, evidence where possible.** The three-app check is manual (owner). See Open items for the optional LibreOffice install.

## File structure

| File | Responsibility |
|---|---|
| `packages/shared_export_xlsx/pubspec.yaml` | add `archive: 4.7.1` runtime dependency |
| `lib/src/ooxml/xml_text.dart` | `xmlEscape`, `columnLetters`, `cellRef` |
| `lib/src/ooxml/cells.dart` | `XlsxCell` and its three kinds |
| `lib/src/ooxml/styles.dart` | the fixed minimal `styles.xml` and its style/dxf constants |
| `lib/src/ooxml/sheet.dart` | `XlsxSheet` to `sheetN.xml` |
| `lib/src/ooxml/workbook.dart` | `XlsxWorkbook` to the ZIP bytes (content types, rels, workbook, styles) |
| `lib/src/ooxml/spike_workbook.dart` | `buildSpikeWorkbook()` (the probe file) |
| `lib/shared_export_xlsx.dart` | export the public types |
| `test/ooxml/write_spike_file_test.dart` | writes the probe file to the path in `ZODIANN_XLSX_SPIKE_OUT` (skipped otherwise) |
| `test/ooxml/*_test.dart` | one test file per source file |
| `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md` | the documented XML skeleton, probe results, rules for ZOD-XLS-002+ |
| `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, `THIRD_PARTY_NOTICES.md` | `archive` row/scope updated |

## Interfaces (used across tasks)

```dart
// xml_text.dart
String xmlEscape(String s);              // & < > " ' escaped; code points illegal in XML 1.0 removed
String xmlEscapeAttribute(String s);     // xmlEscape plus tab, LF, CR as &#9; &#10; &#13;
String columnLetters(int column);        // 1-based: 1 -> A, 26 -> Z, 27 -> AA
String cellRef(int row, int column, {bool absolute = false}); // 1-based: (2,2) -> B2 ; absolute -> $B$2

// cells.dart
sealed class XlsxCell { const XlsxCell({this.style = XlsxStyle.normal}); final int style; }
final class XlsxNumber  extends XlsxCell { const XlsxNumber(this.value, {super.style}); final num value; }
final class XlsxText    extends XlsxCell { const XlsxText(this.text, {super.style}); final String text; } // inline string
final class XlsxFormula extends XlsxCell { const XlsxFormula(this.formula, {required this.cached, super.style}); final String formula; final num cached; } // formula without leading '='

// styles.dart
abstract final class XlsxStyle { static const normal = 0; static const input = 1; static const date = 2; }  // cellXfs index
abstract final class XlsxDxf   { static const blue = 0; static const yellow = 1; }   // dxfs index
String stylesXml();

// sheet.dart
final class XlsxSheet {
  XlsxSheet(this.name, {this.hidden = false});
  final String name; final bool hidden;
  void set(int row, int column, XlsxCell cell);
  void addConditionalFormat({required String range, required String formula, required int dxf, required int priority});
  /// Probe only: ZOD-XLS-003 owns the real per-mode validation (number, date, date and time).
  /// Writes <dataValidations count="1"><dataValidation type="decimal" operator="between" allowBlank="1"
  /// showErrorMessage="1" errorTitle=".." error=".." sqref=".."><formula1>-1E+15</formula1><formula2>1E+15</formula2>
  /// </dataValidation></dataValidations>.
  void addDecimalValidation({required String range, required String errorTitle, required String error});
  String toXml();
}

// workbook.dart
final class XlsxWorkbook {
  XlsxWorkbook({this.fullCalcOnLoad = true});
  final List<XlsxSheet> sheets = [];
  final Map<String, String> definedNames = {};   // name -> reference, e.g. Anchor -> Square!$B$2
  Uint8List build();                             // the .xlsx bytes
}

// spike_workbook.dart
XlsxWorkbook buildSpikeWorkbook();
```

## Spike workbook contract (what Task 4 builds, what Task 5 checks by hand)

- Sheet 1 `Square` (visible, active): `A1` text "Anchor"; `B1` = number 1, style `input`, defined name `Anchor` = `Square!$B$1`, decimal validation (rejects text, message "Enter a number"). Row 3, `B3:K3` (ten cells, k = 0..9): formula `Anchor+Helper!B$2` per column (column-relative k), cached `1 + k`.
- Sheet 2 `Helper` (hidden): row 2 `B2:K2` constants k = 0..9; row 3 `B3:K3` ring formula `IF(B2=0,0,ROUNDUP((SQRT(B2+1)-1)/2,0))`, cached 0,1,1,1,1,1,1,1,1,2.
- Conditional formatting on `Square!B3:K3`: priority 1 `Helper!B$3=2` with dxf yellow (probe: cross-sheet reference); priority 2 `B3>Anchor+4` with dxf blue (the task's baseline rule: formula + defined name, same sheet).
- `calcPr fullCalcOnLoad="1"`.
- **1900 date probe (owner decision Q4 in `docs/decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md` (Q4, line 109), which names ZOD-XLS-001; the task file does not repeat it):** `Square` row 5, `B5:G5`: number constants (style `date`) 1, 31, 32, 59, 60, 61 (cached as given; 60 is the serial that tells the apps apart). `Square` row 6, `B6:K6`: formulas `Anchor+Helper!B$2` (style `date`, cached `1 + k`). The probe records, per app, what each serial displays as (Excel counts a non-existent 29.2.1900; LibreOffice and Google Sheets do not, so serials 1 to 59 are expected to differ by one day) and what row 6 shows after the owner types `25.2.1900` into `B1`. The result is recorded, not judged here: whether the export floor moves is decided under ZOD-XLS-017 with the owner (the floor stays 1900-01-01 until then).
- **Expected 1900 displays:** row 5 in Excel: 1.1.1900, 31.1.1900, 1.2.1900, 28.2.1900, 29.2.1900, 1.3.1900. In LibreOffice and Google Sheets (epoch 1899-12-30): 31.12.1899, 30.1.1900, 31.1.1900, 27.2.1900, 28.2.1900, 1.3.1900. Row 6 after the anchor 25.2.1900 (serial 56 in Excel, 57 in the other two): Excel shows 25.2, 26.2, 27.2, 28.2, 29.2, 1.3, 2.3, 3.3, 4.3, 5.3.1900 (it passes the non-existent 29.2); LibreOffice and Google Sheets show 25.2, 26.2, 27.2, 28.2, 1.3, 2.3, 3.3, 4.3, 5.3, 6.3.1900 (no 29.2). These are expectations to compare, not assertions of the test.
- Expected on open, Anchor = 1: row 3 shows 1 to 10; cells 6 to 9 blue, cell 10 yellow. After setting Anchor = 100: row 3 shows 100 to 109; 105 to 108 blue, 109 yellow. A text entry in `B1` is rejected with the message.

---

### Task 1: Dependency and text helpers

**Files:**
- Modify: `packages/shared_export_xlsx/pubspec.yaml`, `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, `THIRD_PARTY_NOTICES.md`, `pubspec.lock` (must not change)
- Create: `lib/src/ooxml/xml_text.dart`, `test/ooxml/xml_text_test.dart`

**Interfaces:** Produces `xmlEscape`, `columnLetters`, `cellRef` (above).

- [ ] **Step 1:** Add `archive: 4.7.1` under `dependencies:` in `packages/shared_export_xlsx/pubspec.yaml` (exact, equal to the lock). Run `.fvm/flutter_sdk/bin/flutter pub get --enforce-lockfile` (the SDK by path: the `fvm` launcher swallows exit codes); expect exit 0 and `git diff -- pubspec.lock` showing no version or hash change (if only the `dependency:` label of `archive` changes from `transitive` to `direct main`, keep it and record it).
- [ ] **Step 2:** Write `xml_text_test.dart`: `xmlEscape('a&b<c>"d\'')` equals `a&amp;b&lt;c&gt;&quot;d&apos;`; `xmlEscape('x\u0001y')` equals `xy`; a lone surrogate is removed and a valid surrogate pair (an emoji) is kept; `xmlEscapeAttribute('a\tb\nc')` equals `a&#9;b&#10;c` (a second function, for attribute values); `columnLetters` 1 to `A`, 26 to `Z`, 27 to `AA`, 52 to `AZ`, 703 to `AAA`; `columnLetters(0)` throws `RangeError`; `cellRef(2, 2)` is `B2`, `cellRef(2, 2, absolute: true)` is `$B$2`.
- [ ] **Step 3:** Run it from `packages/shared_export_xlsx` (`.fvm/flutter_sdk/bin/flutter test test/ooxml/xml_text_test.dart`); expect FAIL (undefined functions).
- [ ] **Step 4:** Implement `xml_text.dart`. Illegal code points: everything below U+0020 except tab, LF, CR, plus U+FFFE and U+FFFF.
- [ ] **Step 5:** Run again; expect PASS.
- [ ] **Step 6:** Pre-audit `archive` 4.7.1 and its dependency `posix` 6.5.4 (read both from the pub cache source, not from memory: `archive` imports `package:posix` in its io code, and `posix` uses `dart:ffi`; confirm neither touches the network). Add a labelled "pre-audit, not yet in the app's runtime closure" note/row for them to `docs/privacy/dependency-audit.md` so its "Runtime closure" heading stays true, stating the closure audit repeats when ZOD-XLS-011 wires the package into the app. Change both packages' scope in `third-party-inventory.md` from "dev/test/tool only" to "declared runtime dependency of `shared_export_xlsx` (not yet in the app's closure)" and adjust the matching `THIRD_PARTY_NOTICES.md` lines. Whether the Android build then ships `posix` native code is not checked here; ZOD-XLS-011 must check it. Run `.fvm/flutter_sdk/bin/dart test test/architecture` from the repo root; expect exit 0. If a test requires a different edit than the above (for example the notices wording), follow the test, not this plan, and record it in PROGRESS Technical Decisions.
- [ ] **Step 7:** Commit `feat(ZOD-XLS-001): add archive dependency and OOXML text helpers`.

### Task 2: Cells and styles

**Files:** Create `lib/src/ooxml/cells.dart`, `lib/src/ooxml/styles.dart`, `test/ooxml/styles_test.dart`.

**Interfaces:** Consumes `xmlEscape`. Produces `XlsxCell` family, `XlsxStyle`, `XlsxDxf`, `stylesXml()`.

- [ ] **Step 1:** Write `styles_test.dart`: `stylesXml()` is well-formed (balanced tags, one XML declaration, root `styleSheet` with the main namespace `http://schemas.openxmlformats.org/spreadsheetml/2006/main`); it has exactly 3 `<xf` entries (normal, input, date) under `cellXfs`, 2 `<dxf>` entries under `dxfs`, and `cellXfs count="3"` / `dxfs count="2"` match; the input style has an amber border `FFD97706` (MASTER `center`, light) and a bold font; dxf 0 fill is blue `FFDCE8FF` (MASTER `axis-fill`, light) and dxf 1 fill is yellow `FFFBEFC2` (MASTER `diag-fill`, light); each `<dxf>` fill carries its colour in `<bgColor rgb="FF…"/>` inside `<patternFill>`, and the cellXfs fills (if any) use `patternType="solid"` with `fgColor`. The constants are literals in `styles.dart`, each with a comment naming its MASTER §2.2 token; `shared_export_xlsx` never imports `shared_ui` (Excel is a fixed light-theme approximation). The date xf (index 2) carries `numFmtId="164"` and `applyNumberFormat="1"`, and `<numFmts count="1">` holds `formatCode="d.m.yyyy"` before `fonts`.
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement `cells.dart` (plain value types, signatures above) and `styles.dart`. `styles.xml` must contain, in this schema order: `numFmts` (one entry, id 164, `formatCode="d.m.yyyy"`, `count="1"`), `fonts`, `fills` (the two mandatory defaults `none` and `gray125` first), `borders`, `cellStyleXfs`, `cellXfs`, `cellStyles`, `dxfs`. The order matters to Excel.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-001): OOXML cell types and minimal style sheet`.

### Task 3: Sheet and workbook writers

**Files:** Create `lib/src/ooxml/sheet.dart`, `lib/src/ooxml/workbook.dart`, `test/ooxml/sheet_test.dart`, `test/ooxml/workbook_test.dart`; modify `lib/shared_export_xlsx.dart` to export the public types.

**Interfaces:** Consumes Tasks 1 and 2. Produces `XlsxSheet`, `XlsxWorkbook` (above).

- [ ] **Step 1:** Write `sheet_test.dart`: a sheet with a number, a text and a formula cell serialises rows in ascending order and cells in ascending column order regardless of `set` order; a number is `<c r="B1" s="1"><v>1</v></c>`; text is `t="inlineStr"` with `<is><t>` escaped; a formula is `<c r="B3"><f>Anchor+Helper!B$2</f><v>1</v></c>` (the formula given with a leading `=` is written without it); `<dimension>` matches the used range; element order is `dimension`, `sheetViews`, `sheetFormatPr`, `sheetData`, `conditionalFormatting`, `dataValidations` (the schema order; Excel repairs files that swap the last two); `<conditionalFormatting sqref="B3:K3">` holds `<cfRule type="expression" dxfId=".." priority="..">` with `<formula>` escaped; a decimal validation has `count="1"` on `<dataValidations>` and `type="decimal"`, `operator="between"`, `allowBlank="1"`, `showErrorMessage="1"`, `errorTitle`, `error` (escaped, with tab and newline written as `&#9;` and `&#10;` in attributes), `sqref`, `<formula1>-1E+15</formula1>`, `<formula2>1E+15</formula2>`; text with leading or trailing spaces is written with `xml:space="preserve"`; the sheet's `sheetView` has `tabSelected="1"` when it is the first sheet; a number cell that is `NaN` or infinite throws `ArgumentError`. Also assert a formula cell is never written without a `<v>`.
- [ ] **Step 2:** Write `workbook_test.dart`: `build()` returns a ZIP (read it back with `ZipDecoder`) whose entries are exactly `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml`, `xl/worksheets/sheet1.xml`, `sheet2.xml`; `[Content_Types].xml` has an `Override` for each of those with the right content types (workbook main, worksheet, styles); `.rels` points `officeDocument` at `xl/workbook.xml`; workbook rels give every sheet and the styles an Id that `workbook.xml` `r:id` uses; `workbook.xml` lists sheets in order with `state="hidden"` only for hidden ones, has `<definedNames>` entries, `<calcPr calcId="191029" fullCalcOnLoad="1"/>`, and `<bookViews><workbookView activeTab="0"/></bookViews>`; the child order of `workbook` is `bookViews`, `sheets`, `definedNames`, `calcPr` (asserted); building a workbook whose first sheet is hidden throws `StateError`; a sheet name that is empty, over 31 characters, containing any of `\ / ? * [ ] :`, starting or ending with `'`, or a case-insensitive duplicate, throws `ArgumentError`; two builds of the same workbook give identical bytes, and the test asserts the local-header time fields equal the fixed constant (the host time zone cannot be varied in-process).
- [ ] **Step 3:** Run both; expect FAIL.
- [ ] **Step 4:** Implement. ZIP entries are added in the order listed in Step 2 with `[Content_Types].xml` first; set `lastModTime` and `creationTime` on every `ArchiveFile` (they default to `DateTime.now()`) and pass a fixed `modified` to `ZipEncoder().encodeBytes`, so output is reproducible whatever the host time zone (the DOS time fields are local time; pick a constant at 12:00 so a zone shift cannot change the date); XML parts start with `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>`. `definedNames` and `sheets` output order is insertion order.
- [ ] **Step 5:** Run; expect PASS. Run `.fvm/flutter_sdk/bin/flutter analyze` in the package; expect no issues.
- [ ] **Step 6:** Commit `feat(ZOD-XLS-001): sheet and workbook OOXML writers`.

### Task 4: The spike workbook

**Files:** Create `lib/src/ooxml/spike_workbook.dart`, `test/ooxml/spike_workbook_test.dart`.

**Interfaces:** Consumes Tasks 1 to 3. Produces `buildSpikeWorkbook()`.

- [ ] **Step 1:** Write `spike_workbook_test.dart` against "Spike workbook contract" above: unzip `build()`; assert `workbook.xml` has `<definedName name="Anchor">Square!$B$1</definedName>`; `sheet1.xml` has the validation, both `cfRule`s with priorities 1 and 2 and the exact formulas, and the date probe cells (row 5 constants 1, 31, 32, 59, 60, 61 with the date style; row 6 ten formulas `Anchor+Helper!<col>$2` with the date style and cached `1 + k`), and ten formula cells `B3:K3` whose `<f>` is `Anchor+Helper!<col>$2`; `sheet2.xml` is hidden in `workbook.xml` and carries the ten k constants and ten ring formulas. Independent check of cached values: compute `ring(k)` in the test with integer arithmetic only (the smallest `r` with `(2r+1)^2 > k`, the same ring as the spec's `ROUNDUP((SQRT(k+1)-1)/2, 0)`; the test also asserts the two agree for k 0 to 9) and assert every cached `<v>` equals `1 + k` for the square and that ring for the helper; assert the cached rings are `0,1,1,1,1,1,1,1,1,2`. Scan every `<f>` and `<formula>` text: every function name (identifier followed by `(`) is in `{SQRT, ROUNDUP, IF, MOD, AND, NOT, INT, NOW}`; no `{`, `@`, `_xlfn.`, `LET`, `LAMBDA`, `FILTER`, `SEQUENCE` (EX-16).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement `buildSpikeWorkbook()`. Add `Square` first, `Helper` second (hidden), `definedNames['Anchor'] = 'Square!\$B\$1'`.
- [ ] **Step 4:** Run the package tests (`.fvm/flutter_sdk/bin/flutter test`), then `.fvm/flutter_sdk/bin/flutter analyze` and `.fvm/flutter_sdk/bin/dart format --set-exit-if-changed lib test` using the pinned SDK; expect exit 0.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-001): spike workbook with defined name, formulas, validation and conditional formatting`.

### Task 5: Tool, manual check, skeleton document, records

**Files:** Create `test/ooxml/write_spike_file_test.dart`, `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`; modify the task file's Status/Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

- [ ] **Step 1:** The package declares `flutter: sdk: flutter`, so `dart run` is not used. Write the file through a test, `test/ooxml/write_spike_file_test.dart`, that writes `buildSpikeWorkbook().build()` to the path named by the environment variable `ZODIANN_XLSX_SPIKE_OUT` and is skipped when the variable is unset. Run it as `ZODIANN_XLSX_SPIKE_OUT=<scratchpad path> .fvm/flutter_sdk/bin/flutter test test/ooxml/write_spike_file_test.dart`. No `tool/` script. Document this in the skeleton document.
- [ ] **Step 2:** Run it to write the file into the session scratchpad; run `ZipDecoder` read-back and a tag-balance check over every part as a sanity gate before handing it to the owner. Expect all parts well-formed.
- [ ] **Step 3:** Hand the owner the file and this checklist (also in the skeleton document): open in Excel, LibreOffice Calc and Google Sheets (upload to Drive); for each, record (a) opened with no repair or warning prompt, (b) values and colours as in the contract, (c) set `B1` to 100 and re-check, (d) type text in `B1` and confirm rejection with the message, (e) the `Helper` sheet is hidden and unhide shows its values, (f) whether the yellow cross-sheet rule showed; (g) the 1900 probe: what row 5 shows for serials 1, 31, 32, 59, 60, 61, and what row 6 shows after typing `25.2.1900` into `B1` (does the series cross 28.2, 29.2 and 1.3, and which days appear). If the app does not accept `25.2.1900` as a date (locale), enter the serial instead (56 in Excel, 57 in LibreOffice and Google Sheets) and record which was used. A cell that shows `#####` is too narrow: widen the column and record the real value. Also record each app's name and version.
- [ ] **Step 4:** Write `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`: the minimal XML for each part (content types, rels, workbook, styles, sheet) copied from the generated file, the element-order rules found (Task 2 and 3 notes), the rules for ZOD-XLS-002 onward (use the `shared_export_xlsx` writer; formula cells always carry cached values; `fullCalcOnLoad`; EX-16 allow-list), and the result table filled with the owner's reported outcomes. Where the cross-sheet conditional-formatting probe fails in any app, the document names the fallback candidates to test next (first, the `x14:conditionalFormatting` form inside `extLst` that Excel 2010 and later writes for cross-sheet rules, which needs the `x14` namespace and an `mc:Ignorable` declaration; then mirroring the helper row onto the `Square` sheet; then a defined name) and the task is **not** marked Done; the follow-up goes to the owner.
- [ ] **Step 5:** Verification (`verification-before-completion`): `.fvm/flutter_sdk/bin/flutter test` in `packages/shared_export_xlsx` (expect all pass), `.fvm/flutter_sdk/bin/flutter analyze` (no issues), `.fvm/flutter_sdk/bin/dart format --set-exit-if-changed lib test`, `.fvm/flutter_sdk/bin/dart test test/architecture` at the repo root (expect exit 0, run alone), `.fvm/flutter_sdk/bin/flutter pub get --enforce-lockfile` (exit 0, lock unchanged). Record commands, results and the code head in PROGRESS Verification.
- [ ] **Step 6:** Update records only after verification: task file Status (In Progress until the three-app check is reported; Done only when criteria 1 to 3 are verified), `TASKS.md` row, PROGRESS (Current Task, Completed Tasks when done, Technical Decisions: the `archive` runtime dependency and the no-`xml` writer, Git State, Next Recommended Task). No approval history in PROGRESS (project rule).
- [ ] **Step 7:** Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; commit; push `task/ZOD-XLS-001-spike-ooxml-xlsx-generation`; open the PR; add the PR link to Git State as a follow-up commit.

## Execution method

Default: sequential and native (`executing-plans`). The five tasks share files and interfaces in order (each consumes the previous), so subagent-driven development is not justified.

## Risks and open items

- **No Excel, LibreOffice or Google Sheets verification is possible from this session.** Acceptance criteria 1 and 2 depend on the owner's check; the task stays In Progress until then. Optional: with the owner's approval, install LibreOffice via `winget` to run a headless convert-to-CSV recalculation (formula correctness only; it cannot show an Excel repair prompt).
- The cross-sheet conditional-formatting rule is the main R-8 risk and may fail in some app. The spike records it either way; a failure changes ZOD-XLS-004's design (decision for the owner).
- Excel is strict about element order and counts; Task 2 and 3 tests pin them, but only a real Excel open proves them.
- `docs/privacy/dependency-audit.md` and notices tests may demand wording beyond Task 1 Step 6; follow the tests.
- The final export date format (d.m.yy), the Hebrew right-to-left sheet view and cell notes are out of this spike and belong to ZOD-XLS-003, 005 and 016.

## Plan review

### Round 1 (comprehensive): approve after corrections; 0 Critical, 5 Important, 6 Minor, 0 needs user decision

| ID | Finding | Done |
|---|---|---|
| I1 | Decimal validation under-specified (operator, formulas, count) | Applied: interface comment, Task 3 assertions, probe-only note |
| I2 | dxf fills must use `bgColor` | Applied: Task 2 test and implementation note |
| I3 | Colours left open; `FFB300` not a token | Applied: literals from MASTER light tokens (`DCE8FF`, `FBEFC2`, `D97706`), no `shared_ui` import |
| I4 | `workbook` child order and `tabSelected` not pinned | Applied: Task 3 assertions |
| I5 | `archive` depends on `posix` (`dart:ffi`); audit scope misstated | Applied: Task 1 Step 6 pre-audits both, labelled so the "Runtime closure" heading stays true; ZOD-XLS-011 re-checks the closure and the Android build |
| M1 | ZIP reproducibility (timestamps, time zone) | Applied: Task 3 Step 4 |
| M2 | Text edge cases (spaces, surrogates, attribute whitespace) | Applied: `xmlEscapeAttribute`, Task 1 tests |
| M3 | Sheet-name validation and quoting rule | Applied: Task 3 test, skeleton document |
| M4 | x14 `extLst` fallback for cross-sheet conditional formatting | Applied: Task 5 Step 4 |
| M5 | `dart run` unlikely; SDK by path for exit codes | Applied: test-based writer, SDK called by path |
| M6 | Lock diff may show a label change only | Applied: Task 1 Step 1 |

### Round 2 (focused on the revision): approve; 0 Critical, 0 Important, 2 Minor, 0 needs user decision

All eleven round-1 findings verified applied and consistent (no stale `tool/write_spike.dart`, interface block matches the task steps, archive 4.7.1 ZIP API supports the reproducibility fix). M7 (bare `dart` in Task 5 Step 5 and the architecture-test commands) and M8 (launcher wording in Global Constraints): applied. No open items.

### Revision after round 2 (owner decision Q4 found in PROGRESS and the FND-011 decision record)

The 1900 date probe (Excel's non-existent 29.2.1900 against LibreOffice and Google Sheets) is assigned to ZOD-XLS-001 by the owner's FND-011 decision Q4, but the task file does not state it, and the plan omitted it. Added: a `date` cell style (cellXfs index 2, the third xf; number format `d.m.yyyy`), the row 5 and row 6 probe cells in the contract, their tests in Task 4, and the checklist item (g). The decision record remains the authority; the task file's acceptance criteria are unchanged. This is a material revision: it needs one more focused review pass.

### Revision review (focused on the 1900 probe): approve after corrections; 0 Critical, 2 Important, 2 Minor, 0 needs user decision

I1 (row 5 omitted serial 60, the serial that tells the apps apart): applied, `B5:G5` with 1, 31, 32, 59, 60, 61 and the expected displays. I2 (the typed date is locale-dependent, no fallback): applied, enter the serial instead (56 Excel, 57 the others) and record which. M1 (stale index wording, `numFmts` missing from the schema-order list, `numFmtId`/`applyNumberFormat` explicit): applied. M2 (narrow column shows `#####`): applied as a checklist note. No other owner decision names ZOD-XLS-001 (grep by the reviewer).

### Revision review, round 2: approve after corrections; 0 Critical, 2 Important, 1 Minor, 0 needs user decision

I1 (row 6 expected series wrong: Excel ends on 5.3, the other two on 6.3 and differ in the 29.2 cell): applied. I2 (the narrow-column note was recorded as applied in the previous round but absent, lost to a shell-quoting slip): applied, checklist (g). M1 (stray backtick): applied. These are text corrections to expectations and a checklist note; they change no scope, interface, test or command, so no further review round is run (a typo-class revision under the plan-review rule). No open items.

## Implementation notes

Executed inline in one session, test first, then one fresh whole-branch review and one fix pass (record: `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`, "Verification record"). Where the code differs from the plan above:

- **R1: `xml` 7.1.0 is a dev dependency of `shared_export_xlsx`** (the plan said tests would use `dart:convert` and a tag-balance check). The tests parse the generated XML properly, which also catches element-order and attribute mistakes a tag counter cannot. It is exact-pinned, equals the lock, and is not in any runtime closure. Cost if wrong: one extra dev-only dependency.
- **R2: `XlsxSheet.toXml({bool tabSelected = false})`** instead of `toXml()`, so only the first sheet carries `tabSelected`.
- **R3: `setColumnWidth` and `<cols>`**, added after the LibreOffice render showed `###` for dates and cut-off labels.
- **R4: a narrow exemption in `test/architecture/no_runtime_loading_test.dart`** for the four OOXML namespace identifiers, which every part must declare, in one file (`namespaces.dart`) and on a line of its own, by exact path and exact string. The guard otherwise forbids every URL literal in production code. Cost if wrong: a slightly weaker guard limited to those four strings in one file.
- **R5: extra validation** (duplicate conditional-format priority, defined-name shape, duplicate sheet and defined names) and, after the review, Excel's size limits and the escaping rules listed in the skeleton document.
- **Process:** LibreOffice was taken from the official MSI and unpacked into the scratchpad (nothing installed on the system); the Android and phone checks used a temporary, uncommitted wiring of the package into the app, reverted afterwards, and only the side-by-side test package on the phone.
- **Found only by the full-suite run:** the About licence-list guard (`about_licenses_data_test`) failed once `archive` became a declared dependency of a member the app does not reach; its scan now follows the app's path dependencies.
