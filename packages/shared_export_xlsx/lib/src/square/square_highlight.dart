/// The colours of the `Square` grid (ZOD-XLS-004): the hidden mirror of the
/// Helper's highlight flags and the conditional-format rules that read it.
///
/// Why a mirror: the Helper has one row per step while the grid is 2-D, so a
/// rule that read the Helper directly would be needed per cell, each with a
/// sheet prefix inside it, and Google Sheets may drop such a rule (spike F7).
/// The mirror cell of every grid cell is an ordinary formula over the
/// Helper's flags (a normal cell may read another sheet in every app), and
/// the whole grid then needs seven rules that read only the same sheet:
/// the cell itself, the mirror and the `StepHours` cell. No defined name,
/// no sheet prefix.
library;

import 'package:gann_core/gann_core.dart';

import '../helper/helper_layout.dart';
import '../ooxml/styles.dart';
import 'square_layout.dart';

/// The code a mirror cell holds: 1 blue (axis), 2 yellow (diagonal), 3 gray
/// (eighth), 0 for a cell with no highlight, the centre included.
int codeOfCategory(HighlightCategory? category) => switch (category) {
  HighlightCategory.axis => 1,
  HighlightCategory.diagonal => 2,
  HighlightCategory.eighth => 3,
  null => 0,
};

/// The mirror formula of step [k]: the code of the Helper's flags of its row.
String mirrorFormula(int k) {
  String flag(HelperColumn c) => HelperLayout.ref(c, k, absolute: true);
  return 'IF(${flag(HelperColumn.blue)},1,'
      'IF(${flag(HelperColumn.yellow)},2,'
      'IF(${flag(HelperColumn.gray)},3,0)))';
}

/// One conditional-format rule: a formula written for the top-left cell of
/// the grid, the dxf it applies and its priority (1 wins).
final class HighlightRule {
  const HighlightRule(this.formula, this.dxf, this.priority);

  final String formula;
  final int dxf;
  final int priority;
}

/// The rules of a [size] square in [mode], for the sqref
/// `SquareLayout.gridRange(size)`.
///
/// Today's border comes together with the fill in one dxf (priority 1 to 3),
/// so that LibreOffice, which applies only the first true condition of a
/// range, and Excel, which merges the true ones, agree. A cell that is today
/// and has no fill gets the border alone (4); the plain fills follow (5 to
/// 7). Numbers mode has no today mark (the app shows none), so it gets the
/// fills only.
List<HighlightRule> highlightRules({
  required SquareMode mode,
  required int size,
}) {
  final cell = 'A${SquareLayout.gridFirstRow}';
  final mirror =
      '${SquareLayout.columnLetter(SquareLayout.mirrorFirstColumn(size))}'
      '${SquareLayout.gridFirstRow}';

  final fills = [
    ('$mirror=1', XlsxDxf.blue, XlsxDxf.todayBlue),
    ('$mirror=2', XlsxDxf.yellow, XlsxDxf.todayYellow),
    ('$mirror=3', XlsxDxf.gray, XlsxDxf.todayGray),
  ];
  final today = switch (mode) {
    SquareMode.numbers => null,
    // The same day as the clock (EX-13).
    SquareMode.dates => ['INT($cell)=INT(NOW())'],
    // The block of `StepHours` hours that starts at the cell (EX-13). `$C$4`
    // is the StepHours input cell, read by reference, not by name.
    SquareMode.datetime => [
      'NOW()>=$cell',
      'NOW()<$cell+${SquareLayout.stepHoursRef}/24',
    ],
  };

  String all(List<String> conditions) => conditions.length == 1
      ? conditions.single
      : 'AND(${conditions.join(',')})';

  return [
    if (today != null) ...[
      for (final (i, f) in fills.indexed)
        HighlightRule(all([f.$1, ...today]), f.$3, i + 1),
      HighlightRule(all(today), XlsxDxf.today, 4),
    ],
    for (final (i, f) in fills.indexed) HighlightRule(f.$1, f.$2, 5 + i),
  ];
}
