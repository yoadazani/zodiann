/// The fixed, minimal `xl/styles.xml` of the export, and the indexes the
/// sheet writers use to refer to it.
library;

import 'namespaces.dart';

/// Indexes into `cellXfs`.
abstract final class XlsxStyle {
  /// The default cell.
  static const normal = 0;

  /// The anchor input cell: bold, with an amber border.
  static const input = 1;

  /// A date, shown as `d.m.yyyy`.
  static const date = 2;

  // The Square sheet (ZOD-XLS-003). Grid cells are centred with a thin
  // border; date-and-time cells break the line inside the number format.

  /// A grid cell holding a number.
  static const gridCell = 3;

  /// A grid cell holding a date, `d.m.yy` (EX-1).
  static const gridDate = 4;

  /// A grid cell holding a date and time on two lines.
  static const gridDateTime = 5;

  /// The anchor cell in numbers mode.
  static const inputNumber = 6;

  /// The anchor cell in dates mode.
  static const inputDate = 7;

  /// The anchor cell in date-and-time mode.
  static const inputDateTime = 8;

  /// The `StepHours` parameter cell: a bold whole number.
  static const stepInput = 9;

  /// A bold header label.
  static const headerLabel = 10;

  /// The header mirror of the anchor, in each mode's format.
  static const headerNumber = 11;
  static const headerDate = 12;
  static const headerDateTime = 13;

  /// The legend swatches: the axis, diagonal and eighth fills, the centre's
  /// amber border and today's turquoise border.
  static const swatchAxis = 14;
  static const swatchDiagonal = 15;
  static const swatchEighth = 16;
  static const swatchCenter = 17;
  static const swatchToday = 18;

  // The Cell list sheet (ZOD-XLS-005).

  /// A time of day, `hh:mm`.
  static const time = 19;

  /// A square root to four digits after the point (SQ-17).
  static const rootNumber = 20;

  // The Details sheet (ZOD-XLS-006).

  /// Left-aligned text at the top of the cell, wrapped over several lines.
  static const detailText = 21;

  // The Square sheet's free text.

  /// Plain text aligned left, on one line. Without an alignment of its own,
  /// Excel and LibreOffice right-align right-to-left text, which then runs out
  /// of column A of the left-to-right Square sheet and is cut.
  static const note = 22;

  /// [detailText] with an explicit right-to-left reading order, for the
  /// Details sheet of a right-to-left export. Without it a sentence that starts
  /// with a Latin word ("Zodiann ...") is read left to right and its closing
  /// period lands at the wrong end of the line.
  static const detailTextRtl = 23;

  /// [headerLabel] aligned right, for the header row of a right-to-left sheet
  /// that has a filter. Such a sheet puts each filter arrow at the left edge of
  /// the cell, so a left-aligned Hebrew header runs under the arrow and is cut
  /// ("מס" for "מספר"); aligned right it starts where the arrow is not.
  static const headerLabelRtl = 24;
}

/// The number of `cellXfs` entries in [stylesXml].
const xlsxCellXfCount = 25;

/// The number of `dxfs` entries in [stylesXml].
const xlsxDxfCount = 7;

/// Indexes into `dxfs`, the differential formats conditional formatting uses.
abstract final class XlsxDxf {
  /// The blue highlight (Excel approximation of the on-screen axis colour).
  static const blue = 0;

  /// The yellow highlight (the diagonal colour).
  static const yellow = 1;

  /// The gray highlight (the eighth colour).
  static const gray = 2;

  /// The "today" mark on a cell with no highlight: a turquoise border.
  static const today = 3;

  /// The "today" mark on a blue cell: the blue fill and the border.
  static const todayBlue = 4;

  /// The "today" mark on a yellow cell.
  static const todayYellow = 5;

  /// The "today" mark on a gray cell.
  static const todayGray = 6;
}

// Colours are literals, copied from design-reference/zodiann/MASTER.md section
// 2.2, light theme: Excel is a fixed light-theme approximation and this
// package never imports shared_ui.
const _amber = 'FFD97706'; // `center`
const _blueFill = 'FFDCE8FF'; // `axis-fill`
const _yellowFill = 'FFFBEFC2'; // `diag-fill`
const _grayFill = 'FFECEDF0'; // `eighth-fill`
const _today = 'FF0E9F8E'; // `today`
const _gridLine = 'FFC4C6CC'; // a thin neutral line, `eighth-ink` family

/// A dxf fill: a solid conditional fill is written with `bgColor`.
String _dxfFill(String rgb) =>
    '<fill><patternFill><bgColor rgb="$rgb"/></patternFill></fill>';

/// A dxf border: thin on all four sides (a conditional format cannot draw a
/// medium line), in the "today" colour.
final _dxfTodayBorder = '<border>${_dxfSides.map(_dxfSide).join()}</border>';
const _dxfSides = ['left', 'right', 'top', 'bottom'];
String _dxfSide(String side) =>
    '<$side style="thin"><color rgb="$_today"/></$side>';

/// The `dxfs` entries, in [XlsxDxf] index order.
final _dxfs = [
  '<dxf>${_dxfFill(_blueFill)}</dxf>',
  '<dxf>${_dxfFill(_yellowFill)}</dxf>',
  '<dxf>${_dxfFill(_grayFill)}</dxf>',
  '<dxf>$_dxfTodayBorder</dxf>',
  '<dxf>${_dxfFill(_blueFill)}$_dxfTodayBorder</dxf>',
  '<dxf>${_dxfFill(_yellowFill)}$_dxfTodayBorder</dxf>',
  '<dxf>${_dxfFill(_grayFill)}$_dxfTodayBorder</dxf>',
].join();

String _xf({
  int numFmt = 0,
  int font = 0,
  int fill = 0,
  int border = 0,
  String horizontal = 'center',
  String vertical = 'center',
  bool wrap = false,
  String? readingOrder,
}) =>
    '<xf numFmtId="$numFmt" fontId="$font" fillId="$fill" borderId="$border" '
    'xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" '
    'applyBorder="1" applyAlignment="1"><alignment horizontal="$horizontal" '
    'vertical="$vertical"${wrap ? ' wrapText="1"' : ''}'
    '${readingOrder == null ? '' : ' readingOrder="$readingOrder"'}/></xf>';

/// The xfs from index 3 (see [XlsxStyle]), in index order.
final _gridXfs = [
  _xf(border: 2), // gridCell
  _xf(numFmt: 165, border: 2), // gridDate
  _xf(numFmt: 166, border: 2, wrap: true), // gridDateTime
  _xf(font: 1, border: 1), // inputNumber
  _xf(numFmt: 165, font: 1, border: 1), // inputDate
  _xf(numFmt: 166, font: 1, border: 1, wrap: true), // inputDateTime
  _xf(numFmt: 1, font: 1, border: 2), // stepInput
  _xf(font: 1, horizontal: 'left'), // headerLabel
  _xf(horizontal: 'left'), // headerNumber
  _xf(numFmt: 165, horizontal: 'left'), // headerDate
  _xf(numFmt: 166, horizontal: 'left', wrap: true), // headerDateTime
  _xf(font: 1, fill: 2, border: 2), // swatchAxis
  _xf(font: 1, fill: 3, border: 2), // swatchDiagonal
  _xf(font: 1, fill: 4, border: 2), // swatchEighth
  _xf(border: 1), // swatchCenter
  _xf(border: 3), // swatchToday
  _xf(numFmt: 167), // time
  _xf(numFmt: 168), // rootNumber
  _xf(horizontal: 'left', vertical: 'top', wrap: true), // detailText
  _xf(horizontal: 'left'), // note
  _xf(
    horizontal: 'left',
    vertical: 'top',
    wrap: true,
    readingOrder: '2',
  ), // detailTextRtl
  _xf(font: 1, horizontal: 'right'), // headerLabelRtl
].join();

/// The `xl/styles.xml` part. Children are in the schema order Excel requires
/// (`numFmts`, `fonts`, `fills`, `borders`, `cellStyleXfs`, `cellXfs`,
/// `cellStyles`, `dxfs`).
String stylesXml() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="$spreadsheetMlNamespace">
<numFmts count="5"><numFmt numFmtId="164" formatCode="d.m.yyyy"/><numFmt numFmtId="165" formatCode="d.m.yy"/><numFmt numFmtId="166" formatCode="d.m.yy &#10;hh:mm"/><numFmt numFmtId="167" formatCode="hh:mm"/><numFmt numFmtId="168" formatCode="0.0000"/></numFmts>
<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>
<fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="$_blueFill"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="$_yellowFill"/><bgColor indexed="64"/></patternFill></fill><fill><patternFill patternType="solid"><fgColor rgb="$_grayFill"/><bgColor indexed="64"/></patternFill></fill></fills>
<borders count="4"><border><left/><right/><top/><bottom/><diagonal/></border><border><left style="medium"><color rgb="$_amber"/></left><right style="medium"><color rgb="$_amber"/></right><top style="medium"><color rgb="$_amber"/></top><bottom style="medium"><color rgb="$_amber"/></bottom><diagonal/></border><border><left style="thin"><color rgb="$_gridLine"/></left><right style="thin"><color rgb="$_gridLine"/></right><top style="thin"><color rgb="$_gridLine"/></top><bottom style="thin"><color rgb="$_gridLine"/></bottom><diagonal/></border><border><left style="medium"><color rgb="$_today"/></left><right style="medium"><color rgb="$_today"/></right><top style="medium"><color rgb="$_today"/></top><bottom style="medium"><color rgb="$_today"/></bottom><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="25"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>$_gridXfs</cellXfs>
<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
<dxfs count="$xlsxDxfCount">$_dxfs</dxfs>
</styleSheet>''';
