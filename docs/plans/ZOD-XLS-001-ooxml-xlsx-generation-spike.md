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
- Run the pinned SDK by path or `fvm`, one test process at a time (low memory; PROGRESS conventions). Public repo: no device identifiers in any document.
- Acceptance criteria in the task file are not changed. Criteria 1 and 2 need real Excel, LibreOffice and Google Sheets; the host has none installed, so they stay open until the owner reports the check (Task 5).

## Review Focus

- A sheet or text value containing `&`, `<`, `>`, quotes or a control character: the file must stay well-formed (escaping test, Task 1).
- A column index above 26 (`AA`) and the formula text with a leading `=`: reference and formula writing must not produce a broken ref or a double `=` (Task 1, Task 2).
- A formula cell with a cached value that is not what the app computes: the spike's cached values are asserted against an independent calculation of the spec formulas, not copied from the writer (Task 4).
- A cross-sheet reference inside a conditional-formatting formula: legal in newer Excel, restricted in older readers; this is the one probe whose outcome decides how ZOD-XLS-004 is built (Task 4, Task 5).
- Sheet order and hidden state: the hidden helper sheet must not become the active tab, or Excel opens on a hidden sheet and reports a repair (Task 3).

## Decisions made in this plan (flag to the owner)

1. **No `xml` package at runtime.** Parts are written as strings through `xmlEscape`; the `xml` package stays dev-only at the root, per its pubspec comment. Tests check well-formedness with `dart:convert` plus a small tag-balance check, not the `xml` package.
2. **Spike probes beyond the task text.** The task names one defined name, one formula, one conditional-formatting rule. The spike also carries a hidden helper sheet, a cross-sheet formula, a data validation and a second (cross-sheet) conditional-formatting rule, because ZOD-XLS-002, 003 and 004 each depend on exactly those. No other feature is added.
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
| `tool/write_spike.dart` | write the probe file to a path given as an argument |
| `test/ooxml/*_test.dart` | one test file per source file |
| `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md` | the documented XML skeleton, probe results, rules for ZOD-XLS-002+ |
| `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, `THIRD_PARTY_NOTICES.md` | `archive` row/scope updated |

## Interfaces (used across tasks)

```dart
// xml_text.dart
String xmlEscape(String s);              // & < > " ' escaped; code points illegal in XML 1.0 removed
String columnLetters(int column);        // 1-based: 1 -> A, 26 -> Z, 27 -> AA
String cellRef(int row, int column, {bool absolute = false}); // 1-based: (2,2) -> B2 ; absolute -> $B$2

// cells.dart
sealed class XlsxCell { const XlsxCell({this.style = XlsxStyle.normal}); final int style; }
final class XlsxNumber  extends XlsxCell { const XlsxNumber(this.value, {super.style}); final num value; }
final class XlsxText    extends XlsxCell { const XlsxText(this.text, {super.style}); final String text; } // inline string
final class XlsxFormula extends XlsxCell { const XlsxFormula(this.formula, {required this.cached, super.style}); final String formula; final num cached; } // formula without leading '='

// styles.dart
abstract final class XlsxStyle { static const normal = 0; static const input = 1; }  // cellXfs index
abstract final class XlsxDxf   { static const blue = 0; static const yellow = 1; }   // dxfs index
String stylesXml();

// sheet.dart
final class XlsxSheet {
  XlsxSheet(this.name, {this.hidden = false});
  final String name; final bool hidden;
  void set(int row, int column, XlsxCell cell);
  void addConditionalFormat({required String range, required String formula, required int dxf, required int priority});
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
- Expected on open, Anchor = 1: row 3 shows 1 to 10; cells 6 to 9 blue, cell 10 yellow. After setting Anchor = 100: row 3 shows 100 to 109; 105 to 108 blue, 109 yellow. A text entry in `B1` is rejected with the message.

---

### Task 1: Dependency and text helpers

**Files:**
- Modify: `packages/shared_export_xlsx/pubspec.yaml`, `docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, `THIRD_PARTY_NOTICES.md`, `pubspec.lock` (must not change)
- Create: `lib/src/ooxml/xml_text.dart`, `test/ooxml/xml_text_test.dart`

**Interfaces:** Produces `xmlEscape`, `columnLetters`, `cellRef` (above).

- [ ] **Step 1:** Add `archive: 4.7.1` under `dependencies:` in `packages/shared_export_xlsx/pubspec.yaml` (exact, equal to the lock). Run `fvm flutter pub get --enforce-lockfile`; expect exit 0 and `git diff -- pubspec.lock` empty.
- [ ] **Step 2:** Write `xml_text_test.dart`: `xmlEscape('a&b<c>"d\'')` equals `a&amp;b&lt;c&gt;&quot;d&apos;`; `xmlEscape('x\u0001y')` equals `xy`; `columnLetters` 1 to `A`, 26 to `Z`, 27 to `AA`, 52 to `AZ`, 703 to `AAA`; `columnLetters(0)` throws `RangeError`; `cellRef(2, 2)` is `B2`, `cellRef(2, 2, absolute: true)` is `$B$2`.
- [ ] **Step 3:** Run it from `packages/shared_export_xlsx` (`fvm flutter test test/ooxml/xml_text_test.dart`); expect FAIL (undefined functions).
- [ ] **Step 4:** Implement `xml_text.dart`. Illegal code points: everything below U+0020 except tab, LF, CR, plus U+FFFE and U+FFFF.
- [ ] **Step 5:** Run again; expect PASS.
- [ ] **Step 6:** Add the `archive` row to `docs/privacy/dependency-audit.md` following that file's checklist (offline pure Dart, MIT, no network or platform code, read from the pub cache package, not from memory); change its scope in `third-party-inventory.md` from "dev/test/tool only" to "declared runtime dependency of `shared_export_xlsx` (not yet in the app's closure)" and adjust the matching `THIRD_PARTY_NOTICES.md` line. Run `dart test test/architecture` from the repo root (the pinned `dart`); expect exit 0. If a test requires a different edit than the above (for example the notices wording), follow the test, not this plan, and record it in PROGRESS Technical Decisions.
- [ ] **Step 7:** Commit `feat(ZOD-XLS-001): add archive dependency and OOXML text helpers`.

### Task 2: Cells and styles

**Files:** Create `lib/src/ooxml/cells.dart`, `lib/src/ooxml/styles.dart`, `test/ooxml/styles_test.dart`.

**Interfaces:** Consumes `xmlEscape`. Produces `XlsxCell` family, `XlsxStyle`, `XlsxDxf`, `stylesXml()`.

- [ ] **Step 1:** Write `styles_test.dart`: `stylesXml()` is well-formed (balanced tags, one XML declaration, root `styleSheet` with the main namespace `http://schemas.openxmlformats.org/spreadsheetml/2006/main`); it has exactly 2 `<xf` entries under `cellXfs`, 2 `<dxf>` entries under `dxfs`, and `cellXfs count="2"` / `dxfs count="2"` match; the input style references an amber border (`FFFFB300`) and a bold font; dxf 0 fill is blue and dxf 1 fill is yellow (use the kit colours from `design-reference/zodiann/` when it names them; otherwise the values the on-screen square uses, read from the shared theme tokens, not invented).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement `cells.dart` (plain value types, signatures above) and `styles.dart`. `styles.xml` must contain, in this schema order: `fonts`, `fills` (the two mandatory defaults `none` and `gray125` first), `borders`, `cellStyleXfs`, `cellXfs`, `cellStyles`, `dxfs`. The order matters to Excel.
- [ ] **Step 4:** Run; expect PASS.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-001): OOXML cell types and minimal style sheet`.

### Task 3: Sheet and workbook writers

**Files:** Create `lib/src/ooxml/sheet.dart`, `lib/src/ooxml/workbook.dart`, `test/ooxml/sheet_test.dart`, `test/ooxml/workbook_test.dart`; modify `lib/shared_export_xlsx.dart` to export the public types.

**Interfaces:** Consumes Tasks 1 and 2. Produces `XlsxSheet`, `XlsxWorkbook` (above).

- [ ] **Step 1:** Write `sheet_test.dart`: a sheet with a number, a text and a formula cell serialises rows in ascending order and cells in ascending column order regardless of `set` order; a number is `<c r="B1" s="1"><v>1</v></c>`; text is `t="inlineStr"` with `<is><t>` escaped; a formula is `<c r="B3"><f>Anchor+Helper!B$2</f><v>1</v></c>` (the formula given with a leading `=` is written without it); `<dimension>` matches the used range; element order is `dimension`, `sheetViews`, `sheetFormatPr`, `sheetData`, `dataValidations`... exact schema order is `sheetData`, `conditionalFormatting`, `dataValidations` (conditional formatting before data validations; Excel repairs files that swap them); `<conditionalFormatting sqref="B3:K3">` holds `<cfRule type="expression" dxfId=".." priority="..">` with `<formula>` escaped; a decimal validation has `type="decimal"`, `showErrorMessage="1"`, `errorTitle`, `error`; a number cell that is `NaN` or infinite throws `ArgumentError`. Also assert a formula cell is never written without a `<v>`.
- [ ] **Step 2:** Write `workbook_test.dart`: `build()` returns a ZIP (read it back with `ZipDecoder`) whose entries are exactly `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml`, `xl/worksheets/sheet1.xml`, `sheet2.xml`; `[Content_Types].xml` has an `Override` for each of those with the right content types (workbook main, worksheet, styles); `.rels` points `officeDocument` at `xl/workbook.xml`; workbook rels give every sheet and the styles an Id that `workbook.xml` `r:id` uses; `workbook.xml` lists sheets in order with `state="hidden"` only for hidden ones, has `<definedNames>` entries, `<calcPr calcId="191029" fullCalcOnLoad="1"/>`, and `<bookViews><workbookView activeTab="0"/></bookViews>`; building a workbook whose first sheet is hidden throws `StateError`; a sheet name over 31 characters, or containing any of `\ / ? * [ ] :`, throws `ArgumentError`; two builds of the same workbook give identical bytes (fixed ZIP timestamps).
- [ ] **Step 3:** Run both; expect FAIL.
- [ ] **Step 4:** Implement. ZIP entries are added in the order listed in Step 2 with `[Content_Types].xml` first; fix every entry's modified time to a constant so output is reproducible; XML parts start with `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>`. `definedNames` and `sheets` output order is insertion order.
- [ ] **Step 5:** Run; expect PASS. Run `fvm flutter analyze` in the package; expect no issues.
- [ ] **Step 6:** Commit `feat(ZOD-XLS-001): sheet and workbook OOXML writers`.

### Task 4: The spike workbook

**Files:** Create `lib/src/ooxml/spike_workbook.dart`, `test/ooxml/spike_workbook_test.dart`.

**Interfaces:** Consumes Tasks 1 to 3. Produces `buildSpikeWorkbook()`.

- [ ] **Step 1:** Write `spike_workbook_test.dart` against "Spike workbook contract" above: unzip `build()`; assert `workbook.xml` has `<definedName name="Anchor">Square!$B$1</definedName>`; `sheet1.xml` has the validation, both `cfRule`s with priorities 1 and 2 and the exact formulas, and ten formula cells `B3:K3` whose `<f>` is `Anchor+Helper!<col>$2`; `sheet2.xml` is hidden in `workbook.xml` and carries the ten k constants and ten ring formulas. Independent check of cached values: compute `ring(k)` in the test with integer arithmetic (the smallest `r` with `(2r+1)^2 > k+1`... use the spec formula via `dart:math` `sqrt` and `ceil`, written separately from the workbook code) and assert every cached `<v>` equals `1 + k` for the square and that ring for the helper; assert the cached rings are `0,1,1,1,1,1,1,1,1,2`. Scan every `<f>` and `<formula>` text: every function name (identifier followed by `(`) is in `{SQRT, ROUNDUP, IF, MOD, AND, NOT, INT, NOW}`; no `{`, `@`, `_xlfn.`, `LET`, `LAMBDA`, `FILTER`, `SEQUENCE` (EX-16).
- [ ] **Step 2:** Run; expect FAIL.
- [ ] **Step 3:** Implement `buildSpikeWorkbook()`. Add `Square` first, `Helper` second (hidden), `definedNames['Anchor'] = 'Square!\$B\$1'`.
- [ ] **Step 4:** Run the package tests (`fvm flutter test`), then `fvm flutter analyze` and `dart format --set-exit-if-changed lib test tool` using the pinned SDK; expect exit 0.
- [ ] **Step 5:** Commit `feat(ZOD-XLS-001): spike workbook with defined name, formulas, validation and conditional formatting`.

### Task 5: Tool, manual check, skeleton document, records

**Files:** Create `tool/write_spike.dart`, `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`; modify the task file's Status/Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

- [ ] **Step 1:** Implement `tool/write_spike.dart`: `dart run tool/write_spike.dart <output path>` writes `buildSpikeWorkbook().build()`; it exits 64 with a usage line when the argument is missing. Confirm it runs under `dart run` from the package (it imports no Flutter library); if resolution fails in this workspace, run it through `fvm flutter test` instead via a test that writes only when an environment variable names the path, and record that in the document.
- [ ] **Step 2:** Run it to write the file into the session scratchpad; run `ZipDecoder` read-back and a tag-balance check over every part as a sanity gate before handing it to the owner. Expect all parts well-formed.
- [ ] **Step 3:** Hand the owner the file and this checklist (also in the skeleton document): open in Excel, LibreOffice Calc and Google Sheets (upload to Drive); for each, record (a) opened with no repair or warning prompt, (b) values and colours as in the contract, (c) set `B1` to 100 and re-check, (d) type text in `B1` and confirm rejection with the message, (e) the `Helper` sheet is hidden and unhide shows its values, (f) whether the yellow cross-sheet rule showed. Also record each app's name and version.
- [ ] **Step 4:** Write `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`: the minimal XML for each part (content types, rels, workbook, styles, sheet) copied from the generated file, the element-order rules found (Task 2 and 3 notes), the rules for ZOD-XLS-002 onward (use the `shared_export_xlsx` writer; formula cells always carry cached values; `fullCalcOnLoad`; EX-16 allow-list), and the result table filled with the owner's reported outcomes. Where the cross-sheet conditional-formatting probe fails in any app, the document names the fallback candidates to test next (mirror the helper row onto the `Square` sheet; or a defined name) and the task is **not** marked Done; the follow-up goes to the owner.
- [ ] **Step 5:** Verification (`verification-before-completion`): `fvm flutter test` in `packages/shared_export_xlsx` (expect all pass), `fvm flutter analyze` (no issues), `dart format --set-exit-if-changed`, `dart test test/architecture` at the repo root (expect exit 0, run alone), `fvm flutter pub get --enforce-lockfile` (exit 0, lock unchanged). Record commands, results and the code head in PROGRESS Verification.
- [ ] **Step 6:** Update records only after verification: task file Status (In Progress until the three-app check is reported; Done only when criteria 1 to 3 are verified), `TASKS.md` row, PROGRESS (Current Task, Completed Tasks when done, Technical Decisions: the `archive` runtime dependency and the no-`xml` writer, Git State, Next Recommended Task). No approval history in PROGRESS (project rule).
- [ ] **Step 7:** Independent whole-branch review by a fresh reviewer (`requesting-code-review`); fix important findings test-first; commit; push `task/ZOD-XLS-001-spike-ooxml-xlsx-generation`; open the PR; add the PR link to Git State as a follow-up commit.

## Execution method

Default: sequential and native (`executing-plans`). The five tasks share files and interfaces in order (each consumes the previous), so subagent-driven development is not justified.

## Risks and open items

- **No Excel, LibreOffice or Google Sheets verification is possible from this session.** Acceptance criteria 1 and 2 depend on the owner's check; the task stays In Progress until then. Optional: with the owner's approval, install LibreOffice via `winget` to run a headless convert-to-CSV recalculation (formula correctness only; it cannot show an Excel repair prompt).
- The cross-sheet conditional-formatting rule is the main R-8 risk and may fail in some app. The spike records it either way; a failure changes ZOD-XLS-004's design (decision for the owner).
- Excel is strict about element order and counts; Task 2 and 3 tests pin them, but only a real Excel open proves them.
- `docs/privacy/dependency-audit.md` and notices tests may demand wording beyond Task 1 Step 6; follow the tests.
- Dates (d.m.yy), the Hebrew right-to-left sheet view and cell notes are out of this spike and belong to ZOD-XLS-003, 005 and 016.
