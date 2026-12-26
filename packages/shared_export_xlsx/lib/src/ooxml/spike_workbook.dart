/// The probe file of ZOD-XLS-001: the smallest workbook that carries every
/// OOXML feature the Excel export (ZOD-XLS-002 onward) depends on. Open it in
/// Excel, LibreOffice Calc and Google Sheets and compare with
/// `docs/spikes/ZOD-XLS-001-ooxml-skeleton.md`.
library;

import 'cells.dart';
import 'sheet.dart';
import 'styles.dart';
import 'workbook.dart';
import 'xml_text.dart';

const _steps = 10; // k = 0 to 9, columns B to K

/// The ring of step [k] (`ROUNDUP((SQRT(k+1)-1)/2, 0)` for k above 0), by
/// integers only: the smallest `r` with `(2r+1)^2 > k`.
int _ring(int k) {
  var r = 0;
  while ((2 * r + 1) * (2 * r + 1) <= k) {
    r++;
  }
  return r;
}

/// Builds the spike workbook.
///
/// `Square`: the anchor in `B1` (defined name `Anchor`, decimal validation),
/// ten formulas `Anchor + k` in `B3:K3` coloured by two conditional-formatting
/// rules, and the 1900 date probe in rows 5 and 6. `Helper` (hidden): the
/// constants k in row 2 and the ring formulas in row 3.
XlsxWorkbook buildSpikeWorkbook() {
  final square = XlsxSheet('Square');
  final helper = XlsxSheet('Helper', hidden: true);

  square
    ..set(1, 1, const XlsxText('Anchor'))
    ..set(1, 2, const XlsxNumber(1, style: XlsxStyle.input))
    ..addDecimalValidation(
      range: 'B1',
      errorTitle: 'Not a number',
      error: 'Enter a number',
    )
    ..set(3, 1, const XlsxText('Anchor + k'))
    ..set(5, 1, const XlsxText('1900 serials'))
    ..set(6, 1, const XlsxText('Anchor + k (date)'));
  helper
    ..set(2, 1, const XlsxText('k'))
    ..set(3, 1, const XlsxText('ring'));

  // Wide enough for `29.2.1900` and the labels, so no cell shows `###`.
  square.setColumnWidth(1, 22);
  for (var col = 2; col < 2 + _steps; col++) {
    square.setColumnWidth(col, 12);
  }

  for (var k = 0; k < _steps; k++) {
    final col = k + 2;
    final letters = columnLetters(col);
    final anchorPlusK = 'Anchor+Helper!$letters\$2';
    square
      ..set(3, col, XlsxFormula(anchorPlusK, cached: 1 + k))
      ..set(
        6,
        col,
        XlsxFormula(anchorPlusK, cached: 1 + k, style: XlsxStyle.date),
      );
    helper
      ..set(2, col, XlsxNumber(k))
      ..set(
        3,
        col,
        XlsxFormula(
          'IF(${letters}2=0,0,ROUNDUP((SQRT(${letters}2+1)-1)/2,0))',
          cached: _ring(k),
        ),
      );
  }

  // Serials either side of Excel's non-existent 29.2.1900 (owner decision Q4,
  // docs/decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md).
  const probe = [1, 31, 32, 59, 60, 61];
  for (final (i, serial) in probe.indexed) {
    square.set(5, i + 2, XlsxNumber(serial, style: XlsxStyle.date));
  }

  square
    ..addConditionalFormat(
      range: 'B3:K3',
      formula: r'Helper!B$3=2',
      dxf: XlsxDxf.yellow,
      priority: 1,
    )
    ..addConditionalFormat(
      range: 'B3:K3',
      formula: 'B3>Anchor+4',
      dxf: XlsxDxf.blue,
      priority: 2,
    );

  return XlsxWorkbook()
    ..sheets.addAll([square, helper])
    ..definedNames['Anchor'] = r'Square!$B$1';
}
