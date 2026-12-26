# ZOD-XLS-001: OOXML (xlsx) generation spike

**Task:** ZOD-XLS-001, the R-8 spike. **Plan:** `docs/plans/ZOD-XLS-001-ooxml-xlsx-generation-spike.md`. **Code:** `packages/shared_export_xlsx/lib/src/ooxml/`.

This document is the starting point for ZOD-XLS-002 onward: the minimal working XML skeleton, the rules the writer enforces, what the probe file proves, and what was and was not verified.

## Status of the three-app check (acceptance criteria 1 and 2)

| App | Status | Evidence |
|---|---|---|
| LibreOffice Calc 26.8.4.1 (Windows x64, headless) | **Verified** | "Verification record" below |
| Microsoft Excel | **Pending: the owner checks it manually** (not installed on the build host) | checklist below |
| Google Sheets (upload to Drive) | **Pending: the owner checks it manually** (needs the owner's account) | checklist below |

The Open XML SDK validator (the schema validator Microsoft ships; Office 2007 to 2019 schema sets) reports **0 errors** on the spike file, and reports errors on each of three deliberately broken copies. That is strong evidence for "no repair prompt" in Excel, but it is not Excel itself; the owner's check stays the proof.

## How to regenerate the probe file

```
ZODIANN_XLSX_SPIKE_OUT=<absolute path>/zodiann-xls-001-spike.xlsx \
  .fvm/flutter_sdk/bin/flutter test test/ooxml/write_spike_file_test.dart   # from packages/shared_export_xlsx
```

The package depends on the Flutter SDK, so `dart run` is not used; the test writes the file only when the variable is set. Two builds of the same workbook are byte-identical (fixed ZIP timestamps).

## What the probe contains

`Square` (visible, first, active tab):

| Cells | Content |
|---|---|
| `B1` | the anchor: number 1, bold with an amber border (`input` style), defined name `Anchor` = `Square!$B$1`, decimal validation "Enter a number" |
| `B3:K3` | ten formulas `Anchor+Helper!B$2` (k = 0 to 9), cached `1 + k` |
| conditional formatting on `B3:K3` | priority 1: `Helper!B$3=2` yellow (a rule that reads another sheet); priority 2: `B3>Anchor+4` blue (formula plus defined name) |
| `B5:G5` | the 1900 probe: constants 1, 31, 32, 59, 60, 61 in `d.m.yyyy` |
| `B6:K6` | the same ten formulas as row 3 in `d.m.yyyy` |

`Helper` (hidden): row 2 the constants k = 0 to 9, row 3 `IF(B2=0,0,ROUNDUP((SQRT(B2+1)-1)/2,0))` (the spec's ring), cached 0,1,1,1,1,1,1,1,1,2.

Expected with `Anchor` = 1: row 3 shows 1 to 10, cells 6 to 9 blue and cell 10 yellow. With `Anchor` = 100: 100 to 109, cells 105 to 108 blue and 109 yellow. A text entry in `B1` is rejected with "Enter a number".

## The minimal XML skeleton

The ZIP holds seven parts in this order (`[Content_Types].xml` first):
`[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml`, `xl/worksheets/sheet1.xml`, `xl/worksheets/sheet2.xml`.

`_rels/.rels`

```xml
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>
```

`xl/workbook.xml` (child order is `bookViews`, `sheets`, `definedNames`, `calcPr`)

```xml
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><bookViews><workbookView activeTab="0"/></bookViews><sheets><sheet name="Square" sheetId="1" r:id="rId1"/><sheet name="Helper" sheetId="2" state="hidden" r:id="rId2"/></sheets><definedNames><definedName name="Anchor">Square!$B$1</definedName></definedNames><calcPr calcId="191029" fullCalcOnLoad="1"/></workbook>
```

`xl/worksheets/sheet1.xml` (child order is `dimension`, `sheetViews`, `sheetFormatPr`, `cols`, `sheetData`, `conditionalFormatting`, `dataValidations`)

```xml
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><dimension ref="A1:K6"/><sheetViews><sheetView tabSelected="1" workbookViewId="0"/></sheetViews><sheetFormatPr defaultRowHeight="15"/><cols><col min="1" max="1" width="22" customWidth="1"/>…</cols><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>Anchor</t></is></c><c r="B1" s="1"><v>1</v></c></row><row r="3">…<c r="B3"><f>Anchor+Helper!B$2</f><v>1</v></c>…</row>…</sheetData><conditionalFormatting sqref="B3:K3"><cfRule type="expression" dxfId="1" priority="1"><formula>Helper!B$3=2</formula></cfRule><cfRule type="expression" dxfId="0" priority="2"><formula>B3&gt;Anchor+4</formula></cfRule></conditionalFormatting><dataValidations count="1"><dataValidation type="decimal" operator="between" allowBlank="1" showErrorMessage="1" errorTitle="Not a number" error="Enter a number" sqref="B1"><formula1>-1E+15</formula1><formula2>1E+15</formula2></dataValidation></dataValidations></worksheet>
```

`xl/styles.xml` (child order is `numFmts`, `fonts`, `fills`, `borders`, `cellStyleXfs`, `cellXfs`, `cellStyles`, `dxfs`): see `styles.dart`. `cellXfs` index 0 is the default, 1 the input cell, 2 the `d.m.yyyy` date. `dxfs` 0 is blue and 1 is yellow.

## Rules for ZOD-XLS-002 onward

- **Build with the package writer** (`XlsxWorkbook`, `XlsxSheet`, `XlsxCell`); do not write XML by hand elsewhere. Add what is missing to the writer, with a test, and keep it pure Dart: `lib/` imports only `package:archive/archive.dart` (never `archive_io.dart`, `posix`, `dart:ffi` or `dart:io`; `test/ooxml/archive_import_test.dart` enforces it).
- **Every formula cell carries both `<f>` and `<v>`** (EX-15); the writer refuses a formula without a cached value. Formulas are written without the leading `=`.
- **Cached values must be exactly right.** LibreOffice does not recalculate on open at its default setting and ignores `fullCalcOnLoad` (finding F1); only a spreadsheet that recalculates (Excel, Google Sheets, expected) corrects a wrong cache. ZOD-XLS-007 must compute them with the same engine as the app.
- **Element order is part of the format.** Excel repairs a file whose children are out of schema order. The writer's tests pin the order for `workbook`, `worksheet` and `styleSheet`.
- **Conditional-format fills** (`dxf`) use `<bgColor>` inside `<patternFill>`; cell fills use `patternType="solid"` with `<fgColor>`. The schema accepts the wrong one, and the colour shows wrong (the unit test and the render check it).
- **Sheet names** are at most 31 characters, none of `\ / ? * [ ] :`, no leading or trailing apostrophe, and unique ignoring case. A reference to a name with a space or non-Latin text must be quoted: `'Sheet name'!A1` (ZOD-XLS-016).
- **The first sheet is the active tab and must be visible**; the hidden helper sheet comes after it.
- **Defined names** may not look like a cell (`A1`, `XFD1048576`) or an R1C1 reference; `Anchor` and `StepHours` are fine.
- **Functions** stay within the EX-16 allow-list (`SQRT`, `ROUNDUP`, `IF`, `MOD`, `AND`, `NOT`, `INT`, `NOW`); `spike_workbook_test.dart` shows how to scan for it (ZOD-XLS-012 owns the full check).
- **Column widths** are needed: without them a `d.m.yyyy` date shows as `###` and labels are cut off (`setColumnWidth`).
- **URLs:** the four OOXML namespace identifiers live only in `namespaces.dart`; `test/architecture/no_runtime_loading_test.dart` exempts exactly those strings in that file (they name a vocabulary and are never fetched). Any other URL in production code still fails the guard.

## Findings

- **F1: LibreOffice does not recalculate on open, and ignores `fullCalcOnLoad`.** At its default setting ("Excel 2007 and newer: never recalculate") a file whose cached values are wrong is shown with the wrong values, with or without the flag. Changing the anchor in the UI recalculates the dependent cells normally, and with recalculation forced on every formula evaluates correctly (below). Consequence: the cache must be correct (EX-15). Excel and Google Sheets are expected to honour the flag; the owner confirms.
- **F2: the cross-sheet conditional-formatting rule works in LibreOffice**, written in the plain `conditionalFormatting` element. LibreOffice also re-exports it in the plain element (no `x14` extension), so the fallback candidates (the `x14:conditionalFormatting` form, mirroring the helper row onto `Square`, a defined name) are not needed unless Excel or Google Sheets fails to show the yellow cell. The owner reports that.
- **F3: January and February 1900 (owner decision Q4).** Excel's date system counts a non-existent 29.2.1900. In LibreOffice the same stored serials display one day earlier for 1 to 59 and agree from 61: serial 1 is 31.12.1899, 31 is 30.1.1900, 32 is 31.1.1900, 59 is 27.2.1900, **60 is 28.2.1900** (Excel: 29.2.1900), 61 is 1.3.1900. `Anchor + k` over the boundary: typing the anchor as the serial 57 (25.2.1900 in LibreOffice) gives 25.2, 26.2, 27.2, 28.2, 1.3, 2.3, 3.3, 4.3, 5.3, 6.3 (no 29.2). In Excel the expected series for the serial 56 (25.2.1900) is 25.2, 26.2, 27.2, 28.2, 29.2, 1.3, 2.3, 3.3, 4.3, 5.3. This is recorded, not judged: whether the export floor (1900-01-01) moves is decided under ZOD-XLS-017 with the owner, after Excel and Google Sheets are checked.
- **F4: the hidden helper sheet is imported as hidden** and stays hidden on a LibreOffice round trip. LibreOffice's PDF export with `SinglePageSheets` still prints it (an export quirk, not an import problem).
- **F5: the data validation, the defined name and the formulas that use the name across sheets survive import and round trip.**
- **F6: the schema validator cannot see a `fgColor`-for-`bgColor` mistake** in a `dxf`; the unit test and the render do.

## Checklist for the owner (Excel and Google Sheets)

Open `zodiann-xls-001-spike.xlsx` (regenerate it as above) in each app and record the app name and version. For Google Sheets, upload it to Drive and open it with Sheets.

1. Opens with no repair, recovery or warning prompt. (If Excel offers to repair, record the message.)
2. `Square` is the active sheet; `Helper` is not visible, and shows its values when unhidden.
3. Row 3 shows 1 to 10; cells 6 to 9 are blue and cell 10 is yellow (the yellow one comes from the rule that reads the `Helper` sheet; record whether it shows).
4. Set `B1` to 100: row 3 shows 100 to 109, cells 105 to 108 blue, 109 yellow.
5. Type text into `B1`: it is rejected with "Enter a number".
6. 1900 probe, row 5 (expected in Excel: 1.1.1900, 31.1.1900, 1.2.1900, 28.2.1900, 29.2.1900, 1.3.1900; in LibreOffice and expected in Google Sheets: 31.12.1899, 30.1.1900, 31.1.1900, 27.2.1900, 28.2.1900, 1.3.1900): record what each app shows.
7. Row 6: type `25.2.1900` into `B1` (if the app does not accept it as a date because of its locale, type the serial instead: 56 in Excel, 57 in Google Sheets and LibreOffice, and record which was used) and record the ten dates, in particular whether `29.2.1900` appears.
8. A cell that shows `#####` is too narrow: widen the column and record the real value.
9. Whether the file recalculates on open: edit nothing, open it, and compare with a copy whose cached values were corrupted (optional; LibreOffice does not).
