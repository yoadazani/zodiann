/// The visible `Cell list` worksheet of the Excel export (ZOD-XLS-005): one
/// row per grid cell, in spiral order, with the number, the square and the
/// square root (numbers mode), the date, the weekday and the time (date
/// modes), the ring, the angle, the direction, the highlight and the cell's
/// position in the `Square` sheet. All of them are live formulas over the
/// Square cell and the hidden Helper, each with its exact cached value
/// (EX-2, EX-14, EX-15).
///
/// The geometry is a property of the position, not of the anchor (EX-11):
/// nothing here computes it, the Helper holds it and this sheet points at it.
/// Every reference to another row or sheet is absolute, so a sort keeps every
/// formula correct. The texts the formulas select from (weekday and compass
/// names, the highlight names) sit in a hidden label column, so the formulas
/// are identical in every language (D10, ZOD-XLS-016). The labels are safe
/// only because the sort and filter range is the table: a select-all sort
/// would move them.
library;

import 'dart:math' as math;

import 'package:gann_core/gann_core.dart';

import '../helper/helper_layout.dart';
import '../ooxml/cells.dart';
import '../ooxml/sheet.dart';
import '../ooxml/sheet_names.dart';
import '../ooxml/styles.dart';
import '../square/square_layout.dart';
import '../square/square_sheet_input.dart';
import 'cell_list_layout.dart';
import 'cell_list_text.dart';

const _widths = {
  CellListColumn.number: 12.0,
  CellListColumn.square: 16.0,
  CellListColumn.squareRoot: 14.0,
  CellListColumn.date: 12.0,
  CellListColumn.weekday: 12.0,
  CellListColumn.time: 8.0,
  CellListColumn.ring: 8.0,
  CellListColumn.angle: 8.0,
  CellListColumn.direction: 36.0,
  CellListColumn.highlight: 12.0,
  CellListColumn.position: 10.0,
};

/// Builds the `Cell list` sheet named [sheetName] (translated by ZOD-XLS-016)
/// for [input], reading the Square sheet named [squareSheetName]; [text]
/// gives the headers and the labels, [rightToLeft] lays the sheet out right to
/// left (L-16).
///
/// Throws [ArgumentError] when [sheetName] is the Square sheet's or the
/// Helper's name (compared without case).
XlsxSheet buildCellListSheet(
  SquareSheetInput input, {
  CellListText? text,
  String sheetName = CellListLayout.sheetName,
  String squareSheetName = 'Square',
  bool rightToLeft = false,
}) {
  final t = text ?? CellListText();
  final lower = sheetName.toLowerCase();
  if (lower == squareSheetName.toLowerCase() ||
      lower == HelperLayout.sheetName.toLowerCase()) {
    throw ArgumentError.value(
      sheetName,
      'sheetName',
      'must differ from the Square and Helper sheet names',
    );
  }
  final mode = input.mode;
  final size = input.size;
  final sheet = XlsxSheet(sheetName, rightToLeft: rightToLeft);
  final columns = CellListLayout.columns(mode);
  final square = quoteSheetName(squareSheetName);
  int col(CellListColumn c) => CellListLayout.columnNumber(mode, c);
  String letter(CellListColumn c) => CellListLayout.columnLetter(mode, c);
  String label(CellListLabel l, [int index = 0]) =>
      CellListLayout.labelRef(mode, l, index: index);

  // Header, widths, frozen row, filter. A right-to-left sheet aligns its
  // headers right: its filter arrows sit at the left edge (D4).
  final headerStyle = rightToLeft
      ? XlsxStyle.headerLabelRtl
      : XlsxStyle.headerLabel;
  for (final c in columns) {
    sheet
      ..set(
        CellListLayout.headerRow,
        col(c),
        XlsxText(t.header(c), style: headerStyle),
      )
      ..setColumnWidth(col(c), _widths[c]!);
  }
  sheet
    ..freezeHeaderRow()
    ..setAutoFilter(CellListLayout.dataRange(mode, size));

  // The label block: one hidden column, fixed rows (D10).
  final labelColumn = CellListLayout.labelColumn(mode);
  for (final (kind, count) in CellListLayout.labelGroups) {
    for (var i = 0; i < count; i++) {
      sheet.set(
        CellListLayout.labelRow(kind, i),
        labelColumn,
        XlsxText(t.labelText(kind, i)),
      );
    }
  }
  sheet.setColumnHidden(labelColumn);

  final weekdayRefs = [
    for (var i = 0; i < 7; i++) label(CellListLabel.weekday, i),
  ].join(',');
  final directionRefs = [
    for (var i = 0; i < 8; i++) label(CellListLabel.direction, i),
  ].join(',');

  for (var k = 0; k < size * size; k++) {
    final row = CellListLayout.rowOf(k);
    final cell = spiralCell(k + 1);
    final ring = cell.ring;
    final ringIndex = cell.stepsFromAxis ?? 0;
    final category = classifyHighlight(cell);

    String h(HelperColumn c) => HelperLayout.ref(c, k, absolute: true);
    final s = '$square!${SquareLayout.cellRef(size, k, absolute: true)}';
    // The cell's value, exactly as the Square sheet's formula gives it.
    final num value = switch (mode) {
      SquareMode.numbers || SquareMode.dates => input.anchor + k,
      SquareMode.datetime => input.anchor + (k * input.stepHours) / 24,
    };
    final n = '${letter(CellListColumn.number)}$row';

    void put(CellListColumn c, XlsxCell cell) => sheet.set(row, col(c), cell);

    // Number, and the square and the root (numbers mode).
    if (mode == SquareMode.numbers) {
      put(CellListColumn.number, XlsxFormula(s, cached: value));
      put(CellListColumn.square, XlsxFormula('$n*$n', cached: value * value));
      final guarded = 'IF($n<0,"",SQRT($n))';
      put(
        CellListColumn.squareRoot,
        value < 0
            ? XlsxTextFormula(guarded, cached: '', style: XlsxStyle.rootNumber)
            : XlsxFormula(
                guarded,
                cached: math.sqrt(value),
                style: XlsxStyle.rootNumber,
              ),
      );
    } else {
      put(
        CellListColumn.number,
        XlsxFormula('${h(HelperColumn.k)}+1', cached: k + 1),
      );
    }

    // Date, weekday and time (date modes). In date-and-time mode all three
    // come from one moment: the value to the nearest second, cut to whole
    // minutes, so a sub-minute anchor cannot show 00:00 on the previous day
    // (and LibreOffice cannot show 09:59 for 10:00).
    if (mode != SquareMode.numbers) {
      final dateTime = mode == SquareMode.datetime;
      final minute = 'INT(INT($s*86400+0.5)/60)';
      final minutes = ((value * 86400 + 0.5).floor() / 60).floor();
      final day = dateTime ? (minutes / 1440).floor() : value.floor();
      put(
        CellListColumn.date,
        dateTime
            ? XlsxFormula(
                'INT($minute/1440)',
                cached: day,
                style: XlsxStyle.date,
              )
            : XlsxFormula(s, cached: value, style: XlsxStyle.date),
      );
      put(
        CellListColumn.weekday,
        XlsxTextFormula(
          dateTime
              ? 'CHOOSE(WEEKDAY(INT($minute/1440)),$weekdayRefs)'
              : 'CHOOSE(WEEKDAY($s),$weekdayRefs)',
          cached: t.weekdays[(day - 1) % 7],
        ),
      );
      if (dateTime) {
        put(
          CellListColumn.time,
          XlsxFormula(
            'MOD($minute,1440)/1440',
            cached: (minutes % 1440) / 1440,
            style: XlsxStyle.time,
          ),
        );
      }
    }

    // The geometry, straight from the Helper (EX-14).
    put(CellListColumn.ring, XlsxFormula(h(HelperColumn.ring), cached: ring));
    put(
      CellListColumn.angle,
      XlsxFormula(h(HelperColumn.angle), cached: cell.angle ?? 0),
    );
    final r = h(HelperColumn.ring);
    final i = h(HelperColumn.ringIndex);
    final String direction;
    if (ring == 0) {
      direction = t.directionCenter;
    } else if (ringIndex % ring == 0) {
      direction = t.directions[ringIndex ~/ ring];
    } else {
      direction = t.directionBetween;
    }
    put(
      CellListColumn.direction,
      XlsxTextFormula(
        'IF($r=0,${label(CellListLabel.center)},'
        'IF(MOD($i,$r)=0,CHOOSE($i/$r+1,$directionRefs),'
        '${label(CellListLabel.between)}))',
        cached: direction,
      ),
    );
    put(
      CellListColumn.highlight,
      XlsxTextFormula(
        'IF(${h(HelperColumn.blue)},${label(CellListLabel.axis)},'
        'IF(${h(HelperColumn.yellow)},${label(CellListLabel.diagonal)},'
        'IF(${h(HelperColumn.gray)},${label(CellListLabel.eighth)},"")))',
        cached: switch (category) {
          HighlightCategory.axis => t.highlightAxis,
          HighlightCategory.diagonal => t.highlightDiagonal,
          HighlightCategory.eighth => t.highlightEighth,
          _ => '',
        },
      ),
    );
    put(
      CellListColumn.position,
      XlsxTextFormula(
        'ADDRESS(ROW($s),COLUMN($s),4)',
        cached: SquareLayout.cellRef(size, k),
      ),
    );
  }
  return sheet;
}
