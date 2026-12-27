/// The visible `Square` worksheet of the Excel export (ZOD-XLS-003): the
/// grid in the app's layout, the centre cell as the named `Anchor` input,
/// every other cell a live formula over the Anchor and the Helper's `k`, a
/// header and a legend, each formula with its exact cached value (EX-1,
/// EX-8 to EX-12, EX-15).
///
/// The geometry (ring, angle, highlight) belongs to the position, not to the
/// displayed value (EX-11): nothing here computes it; the Helper holds it.
/// The fills and the "today" mark are conditional formats over a hidden
/// mirror of the Helper's flags (ZOD-XLS-004, `square_highlight.dart`); the
/// centre's amber border is the input cell's static style.
library;

import 'package:gann_core/gann_core.dart';

import '../helper/helper_layout.dart';
import '../ooxml/cells.dart';
import '../ooxml/excel_dates.dart';
import '../ooxml/sheet.dart';
import '../ooxml/styles.dart';
import 'square_highlight.dart';
import 'square_layout.dart';
import 'square_sheet_input.dart';
import 'square_sheet_text.dart';

/// The sheet and the defined names it needs in the workbook: `Anchor`, and
/// `StepHours` in date-and-time mode.
final class SquareSheet {
  SquareSheet(this.sheet, this.definedNames);

  final XlsxSheet sheet;

  /// Name to reference, ready for `XlsxWorkbook.definedNames`.
  final Map<String, String> definedNames;
}

const _gridColumnWidth = 10.0;

/// Date-and-time cells are two lines in Excel, but LibreOffice ignores the
/// line break in the number format and would show `###` in a narrower column
/// (spike F9): this fits `31.12.26 23:00` on one line.
const _dateTimeColumnWidth = 15.0;
const _twoLineRowHeight = 30.0;

/// Builds the `Square` sheet named [sheetName] (translated by ZOD-XLS-016;
/// quoted in the defined names when it needs it) for [input], with [text].
SquareSheet buildSquareSheet(
  SquareSheetInput input, {
  SquareSheetText text = const SquareSheetText(),
  String sheetName = 'Square',
}) {
  final sheet = XlsxSheet(sheetName);
  final size = input.size;
  final mode = input.mode;
  final dateTime = mode == SquareMode.datetime;

  final (gridStyle, inputStyle, headerStyle) = switch (mode) {
    SquareMode.numbers => (
      XlsxStyle.gridCell,
      XlsxStyle.inputNumber,
      XlsxStyle.headerNumber,
    ),
    SquareMode.dates => (
      XlsxStyle.gridDate,
      XlsxStyle.inputDate,
      XlsxStyle.headerDate,
    ),
    SquareMode.datetime => (
      XlsxStyle.gridDateTime,
      XlsxStyle.inputDateTime,
      XlsxStyle.headerDateTime,
    ),
  };

  for (var c = 1; c <= size; c++) {
    sheet.setColumnWidth(c, dateTime ? _dateTimeColumnWidth : _gridColumnWidth);
  }

  // Header (rows 1 to 5).
  final modeName = switch (mode) {
    SquareMode.numbers => text.modeNumbers,
    SquareMode.dates => text.modeDates,
    SquareMode.datetime => text.modeDateTime,
  };
  sheet
    ..set(
      1,
      1,
      XlsxText('${text.modeLabel}: $modeName', style: XlsxStyle.headerLabel),
    )
    ..set(
      2,
      1,
      XlsxText(
        '${text.sizeLabel}: $size × $size',
        style: XlsxStyle.headerLabel,
      ),
    )
    ..set(3, 1, XlsxText(text.anchorLabel, style: XlsxStyle.headerLabel))
    ..set(3, 3, XlsxFormula('Anchor', cached: input.anchor, style: headerStyle))
    ..set(5, 1, XlsxText(text.hint));
  if (dateTime) {
    sheet
      ..set(4, 1, XlsxText(text.stepHoursLabel, style: XlsxStyle.headerLabel))
      ..set(4, 3, XlsxNumber(input.stepHours, style: XlsxStyle.stepInput))
      ..addValidation(
        type: XlsxValidationType.whole,
        range: 'C4',
        formula1: '1',
        formula2: '24',
        errorTitle: text.errorTitle,
        error: text.stepHoursError,
      )
      ..setRowHeight(3, _twoLineRowHeight);
  }

  // The grid: the centre is the input, every other cell a formula.
  for (var k = 0; k < size * size; k++) {
    final row = SquareLayout.rowOf(size, k);
    final column = SquareLayout.columnOf(size, k);
    if (k == 0) {
      sheet.set(row, column, XlsxNumber(input.anchor, style: inputStyle));
      continue;
    }
    final helper = HelperLayout.ref(HelperColumn.k, k, absolute: true);
    sheet.set(row, column, switch (mode) {
      SquareMode.numbers || SquareMode.dates => XlsxFormula(
        'Anchor+$helper',
        cached: input.anchor + k,
        style: gridStyle,
      ),
      SquareMode.datetime => XlsxFormula(
        'Anchor+$helper*StepHours/24',
        cached: input.anchor + (k * input.stepHours) / 24,
        style: gridStyle,
      ),
    });
  }
  if (dateTime) {
    for (var r = 0; r < size; r++) {
      sheet.setRowHeight(SquareLayout.gridFirstRow + r, _twoLineRowHeight);
    }
  }

  // The hidden mirror of the Helper's highlight flags, one cell per grid cell
  // (the colours read it, see square_highlight.dart), and the colour rules.
  for (var k = 0; k < size * size; k++) {
    sheet.set(
      SquareLayout.rowOf(size, k),
      SquareLayout.mirrorColumnOf(size, k),
      XlsxFormula(
        mirrorFormula(k),
        cached: codeOfCategory(classifyHighlight(spiralCell(k + 1))),
      ),
    );
  }
  for (var c = SquareLayout.mirrorFirstColumn(size); c <= 2 * size + 1; c++) {
    sheet.setColumnHidden(c);
  }
  for (final rule in highlightRules(mode: mode, size: size)) {
    sheet.addConditionalFormat(
      range: SquareLayout.gridRange(size),
      formula: rule.formula,
      dxf: rule.dxf,
      priority: rule.priority,
    );
  }

  // The anchor's validation and its "Change here" input message (EX-8).
  final anchorRange = SquareLayout.cellRef(size, 0);
  switch (mode) {
    case SquareMode.numbers:
      sheet.addValidation(
        type: XlsxValidationType.decimal,
        range: anchorRange,
        formula1: '-1E+15',
        formula2: '1E+15',
        errorTitle: text.errorTitle,
        error: text.numberError,
        promptTitle: text.anchorPromptTitle,
        prompt: text.anchorPrompt,
      );
    case SquareMode.dates:
      sheet.addValidation(
        type: XlsxValidationType.date,
        range: anchorRange,
        formula1: '${ExcelDateLimits.anchorFloorSerial}',
        formula2: '${ExcelDateLimits.lastSerial}',
        errorTitle: text.errorTitle,
        error: text.dateError,
        promptTitle: text.anchorPromptTitle,
        prompt: text.anchorPrompt,
      );
    case SquareMode.datetime:
      sheet.addValidation(
        type: XlsxValidationType.decimal,
        range: anchorRange,
        formula1: '${ExcelDateLimits.anchorFloorSerial}',
        formula2: '${ExcelDateLimits.lastMoment}',
        errorTitle: text.errorTitle,
        error: text.dateTimeError,
        promptTitle: text.anchorPromptTitle,
        prompt: text.anchorPrompt,
      );
  }

  // The legend (five entries; a file has no selection) and the angle rule.
  final legend = SquareLayout.legendFirstRow(size);
  final entries = [
    (XlsxStyle.swatchAxis, '+', '${text.legendAxis}: ${text.legendAxisAngles}'),
    (
      XlsxStyle.swatchDiagonal,
      '×',
      '${text.legendDiagonal}: ${text.legendDiagonalAngles}',
    ),
    (
      XlsxStyle.swatchEighth,
      '',
      '${text.legendEighth}: ${text.legendEighthAngles}',
    ),
    (XlsxStyle.swatchCenter, '', text.legendCenter),
    (XlsxStyle.swatchToday, '', text.legendToday),
  ];
  for (final (i, e) in entries.indexed) {
    sheet
      ..set(legend + i, 1, XlsxText(e.$2, style: e.$1))
      ..set(legend + i, 2, XlsxText(e.$3));
  }
  sheet.set(legend + entries.length, 1, XlsxText(text.legendAngleRule));

  final qualified = _quoteSheetName(sheetName);
  return SquareSheet(sheet, {
    'Anchor': '$qualified!${SquareLayout.anchorRef(size)}',
    if (dateTime) 'StepHours': '$qualified!${SquareLayout.stepHoursRef}',
  });
}

final _plainSheetName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

/// A name Excel reads as a cell reference (`A1`, `XFD1`, `R1C1`, `RC`) needs
/// quotes even though it is made of plain characters.
final _looksLikeReference = RegExp(
  r'^(?:[A-Za-z]{1,3}\d+|[Rr]\d*[Cc]\d*|[Rr]|[Cc])$',
);

String _quoteSheetName(String name) =>
    _plainSheetName.hasMatch(name) && !_looksLikeReference.hasMatch(name)
    ? name
    : "'${name.replaceAll("'", "''")}'";
