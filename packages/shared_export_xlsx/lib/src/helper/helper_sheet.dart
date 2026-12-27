/// The hidden `Helper` sheet (ZOD-XLS-002): for every step `k` of the spiral
/// the constant `k` and live formulas for the ring, the index in the ring,
/// the angle and the Blue, Yellow and Gray highlight flags (the "formulas"
/// table of the Excel export, EX-9, EX-14).
library;

import 'package:gann_core/gann_core.dart';

import '../ooxml/cells.dart';
import '../ooxml/sheet.dart';
import 'helper_layout.dart';

/// Builds the Helper sheet for a [size] by [size] square: one row per step
/// `k` = 0 to `size * size - 1` (the cell number minus 1, the centre being 0).
///
/// The geometry is a property of the position, not of the anchor or the mode
/// (EX-11), so the sheet is the same for numbers, dates and date and time
/// squares of one size and never refers to `Anchor`.
///
/// `k` is a stored constant. Everything else is a live formula with its
/// cached result, computed by `gann_core` (EX-15). The formulas use only
/// `IF`, `AND`, `NOT`, `SQRT`, `MOD` and `ROUNDUP` (EX-16). Blue, Yellow and
/// Gray are guarded with `IF(ring=0, FALSE, ...)`: `AND` evaluates all its
/// arguments, so the spec's bare `MOD(i, 2*r)` is `#DIV/0!` on the centre.
///
/// Throws [ArgumentError] unless [size] is odd and in
/// [SquareConfig.minSize]..[SquareConfig.maxSize].
XlsxSheet buildHelperSheet({required int size}) {
  if (size < SquareConfig.minSize ||
      size > SquareConfig.maxSize ||
      size.isEven) {
    throw ArgumentError.value(
      size,
      'size',
      'must be odd and between ${SquareConfig.minSize} and '
          '${SquareConfig.maxSize}',
    );
  }

  final sheet = XlsxSheet(HelperLayout.sheetName, hidden: true);
  for (final c in HelperColumn.values) {
    sheet.set(HelperLayout.headerRow, c.number, XlsxText(c.header));
  }

  for (var k = 0; k < size * size; k++) {
    final row = HelperLayout.rowOf(k);
    String at(HelperColumn c) => '${c.letter}$row';
    final kRef = at(HelperColumn.k);
    final r = at(HelperColumn.ring);
    final i = at(HelperColumn.ringIndex);
    final blue = at(HelperColumn.blue);
    final yellow = at(HelperColumn.yellow);

    // gann_core numbers cells from 1 and calls the ring `k`; here `k` is the
    // spec's step count, the cell number minus 1.
    final cell = spiralCell(k + 1);
    final ring = cell.ring;
    final ringIndex = cell.stepsFromAxis ?? 0;
    final category = classifyHighlight(cell);

    sheet
      ..set(row, HelperColumn.k.number, XlsxNumber(k))
      ..set(
        row,
        HelperColumn.ring.number,
        XlsxFormula(
          'IF($kRef=0,0,ROUNDUP((SQRT($kRef+1)-1)/2,0))',
          cached: ring,
        ),
      )
      ..set(
        row,
        HelperColumn.ringIndex.number,
        XlsxFormula(
          'IF($r=0,0,MOD($kRef-(2*$r-1)*(2*$r-1)-($r-1),8*$r))',
          cached: ringIndex,
        ),
      )
      ..set(
        row,
        HelperColumn.angle.number,
        XlsxFormula(
          'IF($r=0,0,45*$i/$r)',
          cached: ring == 0 ? 0 : (45 * ringIndex) / ring,
        ),
      )
      ..set(
        row,
        HelperColumn.blue.number,
        XlsxBoolFormula(
          'IF($r=0,FALSE,AND($r>0,MOD($i,2*$r)=0))',
          cached: category == HighlightCategory.axis,
        ),
      )
      ..set(
        row,
        HelperColumn.yellow.number,
        XlsxBoolFormula(
          'IF($r=0,FALSE,AND(NOT($blue),MOD($i,$r)=0))',
          cached: category == HighlightCategory.diagonal,
        ),
      )
      ..set(
        row,
        HelperColumn.gray.number,
        XlsxBoolFormula(
          'IF($r=0,FALSE,AND(NOT($blue),NOT($yellow),MOD(2*$i,$r)=0))',
          cached: category == HighlightCategory.eighth,
        ),
      );
  }
  return sheet;
}
