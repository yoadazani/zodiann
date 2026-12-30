/// The visible `Details` worksheet of the Excel export (ZOD-XLS-006): the
/// mode, the size, the anchor and the step as they are now in the file, the
/// cell of today and its position in the `Square` sheet, the spiral
/// direction, how the angle is measured, the creation date, a note on how to
/// read the colors and the fixed "Not advice" sentence (EX-3, EX-10, R-5).
///
/// The anchor, the step, today's cell and its position are live formulas, so
/// they follow the Anchor and the computer's clock (EX-10, EX-13); everything
/// else is a fact of the export. Today's cell uses the same blocks as the
/// Square's conditional format. Its position is looked up in the Cell list's
/// Number and Position columns, which are stable under a sort, so the lookup
/// does not depend on the order of the rows. The text a formula returns when
/// today is outside the square sits in a hidden label cell (the Cell list's
/// D10 pattern), so every formula is identical in every language.
library;

import 'package:gann_core/gann_core.dart';

import '../cell_list/cell_list_layout.dart';
import '../helper/helper_layout.dart';
import '../ooxml/cells.dart';
import '../ooxml/excel_dates.dart';
import '../ooxml/sheet.dart';
import '../ooxml/sheet_names.dart';
import '../ooxml/styles.dart';
import '../square/square_layout.dart';
import '../square/square_sheet_input.dart';
import 'details_layout.dart';
import 'details_sheet_text.dart';

const _labelWidth = 40.0;
const _valueWidth = 70.0;

/// Characters that fit on a line of the value column, a little under its
/// width so the estimated row height is never too small.
const _charsPerLine = 64;
const _lineHeight = 15.0;

/// Builds the `Details` sheet named [sheetName] (translated by ZOD-XLS-016)
/// for [input]. [exportedAt] is the moment of the export as wall-clock
/// fields (a UTC-flagged [DateTime], as `gann_core` returns them, in the
/// device's zone); it gives the creation date and the cached value of
/// today's cell. [squareSheetName] and [cellListSheetName] name the other
/// sheets; [text] gives the labels and the sentences; [rightToLeft] lays the
/// sheet out right to left (L-16).
///
/// Throws [ArgumentError] when [sheetName] is the Square's, the Cell list's
/// or the Helper's name (compared without case), or when [exportedAt] is
/// outside 1900-01-01 to 9999-12-31.
XlsxSheet buildDetailsSheet(
  SquareSheetInput input, {
  required DateTime exportedAt,
  DetailsSheetText text = const DetailsSheetText(),
  String sheetName = DetailsLayout.sheetName,
  String squareSheetName = 'Square',
  String cellListSheetName = CellListLayout.sheetName,
  bool rightToLeft = false,
}) {
  final taken = {
    squareSheetName.toLowerCase(),
    cellListSheetName.toLowerCase(),
    HelperLayout.sheetName.toLowerCase(),
  };
  if (taken.contains(sheetName.toLowerCase())) {
    throw ArgumentError.value(
      sheetName,
      'sheetName',
      'must differ from the Square, Cell list and Helper sheet names',
    );
  }
  final mode = input.mode;
  final size = input.size;
  final createdSerial = excelSerialOfDate(exportedAt);
  final now = excelSerialOfWallClock(exportedAt);

  final sheet = XlsxSheet(sheetName, rightToLeft: rightToLeft)
    ..setColumnWidth(DetailsLayout.labelColumn, _labelWidth)
    ..setColumnWidth(DetailsLayout.valueColumn, _valueWidth);

  int row(DetailsField f) => DetailsLayout.rowOf(mode, f);

  void put(DetailsField f, XlsxCell cell, {String? longText}) {
    sheet
      ..set(
        row(f),
        DetailsLayout.labelColumn,
        XlsxText(text.label(f), style: XlsxStyle.headerLabel),
      )
      ..set(row(f), DetailsLayout.valueColumn, cell);
    final lines = longText == null
        ? 1
        : (longText.length / _charsPerLine).ceil();
    if (lines > 1) sheet.setRowHeight(row(f), lines * _lineHeight);
  }

  final textStyle = rightToLeft
      ? XlsxStyle.detailTextRtl
      : XlsxStyle.detailText;
  XlsxText plain(String s) => XlsxText(s, style: textStyle);

  put(DetailsField.mode, plain(text.modeName(mode)));
  put(DetailsField.size, plain(text.sizeValue(size)));
  put(
    DetailsField.anchor,
    XlsxFormula(
      'Anchor',
      cached: input.anchor,
      style: switch (mode) {
        SquareMode.numbers => XlsxStyle.headerNumber,
        SquareMode.dates => XlsxStyle.headerDate,
        SquareMode.datetime => XlsxStyle.headerDateTime,
      },
    ),
  );
  // The date-and-time format puts "hh:mm" on a second line; a row of the
  // default height showed only the date in Excel.
  if (mode == SquareMode.datetime) {
    sheet.setRowHeight(row(DetailsField.anchor), 2 * _lineHeight);
  }
  if (mode == SquareMode.datetime) {
    put(
      DetailsField.step,
      XlsxFormula(
        'StepHours',
        cached: input.stepHours,
        style: XlsxStyle.headerNumber,
      ),
    );
  }

  if (mode == SquareMode.numbers) {
    put(DetailsField.todayCell, plain(text.todayNotApplicable));
    put(DetailsField.todayPosition, plain(text.todayNotApplicable));
  } else {
    _putToday(sheet, input, text, now, cellListSheetName, textStyle, put);
  }

  put(
    DetailsField.spiralDirection,
    plain(text.spiralDirection),
    longText: text.spiralDirection,
  );
  put(DetailsField.angleRule, plain(text.angleRule), longText: text.angleRule);
  put(DetailsField.created, XlsxNumber(createdSerial, style: XlsxStyle.date));
  put(
    DetailsField.readingNote,
    plain(text.readingNote),
    longText: text.readingNote,
  );
  put(
    DetailsField.limitReExport,
    plain(text.limitReExport),
    longText: text.limitReExport,
  );
  if (mode == SquareMode.datetime) {
    put(
      DetailsField.limitNoTimeZone,
      plain(text.limitNoTimeZone),
      longText: text.limitNoTimeZone,
    );
  }
  put(
    DetailsField.notAdvice,
    plain(text.disclaimer),
    longText: text.disclaimer,
  );
  return sheet;
}

/// The two today rows of a date mode, and the hidden label cell they read.
void _putToday(
  XlsxSheet sheet,
  SquareSheetInput input,
  DetailsSheetText text,
  double now,
  String cellListSheetName,
  int textStyle,
  void Function(DetailsField, XlsxCell) put,
) {
  final mode = input.mode;
  final size = input.size;
  final cellCount = size * size;
  final label = DetailsLayout.hiddenLabelRef;

  sheet
    ..set(1, DetailsLayout.hiddenLabelColumn, XlsxText(text.todayNotInSquare))
    ..setColumnHidden(DetailsLayout.hiddenLabelColumn);

  // d: the number of today's cell, the same blocks as the Square's today mark
  // (EX-13). The cached value follows the formula's own order of operations.
  final String d;
  final double cachedD;
  if (mode == SquareMode.dates) {
    d = 'INT(NOW())-INT(Anchor)+1';
    cachedD = (now.floor() - input.anchor.floor() + 1).toDouble();
  } else {
    d = 'INT((NOW()-Anchor)*24/StepHours)+1';
    cachedD = (((now - input.anchor) * 24 / input.stepHours).floor() + 1)
        .toDouble();
  }
  final inside = cachedD >= 1 && cachedD <= cellCount;

  final cellRow = DetailsLayout.rowOf(mode, DetailsField.todayCell);
  final cellFormula = 'IF(AND($d>=1,$d<=$cellCount),$d,$label)';
  put(
    DetailsField.todayCell,
    inside
        ? XlsxFormula(
            cellFormula,
            cached: cachedD,
            style: XlsxStyle.headerNumber,
          )
        : XlsxTextFormula(
            cellFormula,
            cached: text.todayNotInSquare,
            style: XlsxStyle.headerNumber,
          ),
  );

  final list = quoteSheetName(cellListSheetName);
  final first = CellListLayout.firstDataRow;
  final last = first + cellCount - 1;
  String column(CellListColumn c) {
    final letter = CellListLayout.columnLetter(mode, c);
    return '$list!\$$letter\$$first:\$$letter\$$last';
  }

  final today = '${DetailsLayout.valueLetter}$cellRow';
  put(
    DetailsField.todayPosition,
    XlsxTextFormula(
      'IF(ISNUMBER($today),'
      'INDEX(${column(CellListColumn.position)},'
      'MATCH($today,${column(CellListColumn.number)},0)),$label)',
      cached: inside
          ? SquareLayout.cellRef(size, cachedD.toInt() - 1)
          : text.todayNotInSquare,
      style: textStyle,
    ),
  );
}
