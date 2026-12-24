// ZOD-ABT-004 (D7): the three conditions the About "Gann method" panel prints
// (`i mod 2k = 0`, `i mod k = 0`, `2i mod k = 0`) are the specification's
// highlight rules. The test states the specification's meaning through the
// ring angle (axes at multiples of 90°, diagonals at 45°, eighths at 22.5°)
// and does not restate the classifier.
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';

void main() {
  test('the printed conditions describe the angle-based highlight classes', () {
    var cells = 0;
    for (var k = 1; k <= 12; k++) {
      // The whole ring k: 8k cells, (2k-1)^2 + 1 through (2k+1)^2.
      for (var n = (2 * k - 1) * (2 * k - 1) + 1;
          n <= (2 * k + 1) * (2 * k + 1);
          n++) {
        final cell = spiralCell(n);
        final i = cell.stepsFromAxis!;
        final angle = cell.angle!;
        final axis = angle % 90 == 0;
        final diagonal = angle % 45 == 0 && !axis;
        final eighth = angle % 22.5 == 0 && angle % 45 != 0;
        final reason = 'n=$n k=$k i=$i angle=$angle';

        // The panel's printed conditions.
        expect(i % (2 * k) == 0, axis, reason: reason);
        expect(i % k == 0 && i % (2 * k) != 0, diagonal, reason: reason);
        expect(
          (2 * i) % k == 0 && i % k != 0,
          eighth,
          reason: reason,
        );

        // The classifier agrees with the specification's meaning.
        final category = classifyHighlight(cell);
        expect(
          category,
          axis
              ? HighlightCategory.axis
              : diagonal
              ? HighlightCategory.diagonal
              : eighth
              ? HighlightCategory.eighth
              : isNull,
          reason: reason,
        );
        cells++;
      }
    }
    expect(cells, 8 * (12 * 13 ~/ 2));
  });
}
