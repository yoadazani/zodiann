// ZOD-L10-005: a number that reverses its digit order in a right-to-left
// paragraph (`3:45–4:10` shown as `4:10–3:45`). The same file lives in
// `packages/feature_wheel/test/support/`, `packages/feature_square/test/support/`
// and `apps/astro_mobile/test/support/` (a package cannot import another's
// `test/`); keep the three byte-identical.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// What [scanDigitOrder] found on screen.
class DigitOrderReport {
  const DigitOrderReport(this.tokens, this.reversed, this.shapes);

  /// How many numeric tokens were read.
  final int tokens;

  /// Each token whose characters do not run left to right, as
  /// `"<token>" in "<paragraph text>"`.
  final List<String> reversed;

  /// Every shape some token has: `degree` (contains `°`), `date` (`d.m.y`),
  /// `time` (`h:mm`), `formula` (`=` or `≈` between numbers), `range` (an en
  /// dash or hyphen between digits), `plain`
  /// (digits only). A token can have several.
  final Set<String> shapes;
}

// An optional sign, a digit, then digits, unit marks and joiners that sit
// between two digits (`.` `,` `:` `/`, one or two spaces, or a dash with at
// most one space either side, or `=` or `≈` of a formula such as `139² = 19321`).
// A letter ends a token, and so does a comma
// followed by a space: that is the list separator of `2 בדצמבר 2026, 20:00`,
// where the date and the time are two numbers. `×` is not a joiner: the size
// labels `17×17` repeat one number, so reversing them changes nothing the user
// sees.
final _token = RegExp(
  r'[+\u2212\u221A-]?\d(?:\d|[.,:/](?=\d)|\s{1,2}(?=\d)|\s?[\u2013\u2212+-]\s?(?=\d)|\s?[=\u2248]\s?(?=[\u221A\d])|[\u00B0\u2032\u2033%\u00B2\u00B3])*',
);

Set<String> _shapesOf(String token) => {
  if (token.contains('\u00B0')) 'degree',
  if (RegExp(r'[=\u2248]').hasMatch(token)) 'formula',
  if (RegExp(r'\d+\.\d+\.\d+').hasMatch(token)) 'date',
  if (RegExp(r'\d:\d\d').hasMatch(token)) 'time',
  if (RegExp(r'\d\s*[\u2013-]\s*\d').hasMatch(token)) 'range',
  if (RegExp(r'^\d+$').hasMatch(token)) 'plain',
};

/// Reads every laid-out paragraph under the first render view. A token is in
/// order when its characters' left edges never decrease along one line; a
/// line break (the top increases) starts again.
DigitOrderReport scanDigitOrder(WidgetTester tester) {
  var tokens = 0;
  final reversed = <String>[];
  final shapes = <String>{};
  void walk(RenderObject object) {
    if (object is RenderParagraph) {
      // The drawn text: a semantics label would replace it, and a widget span
      // is one character in the laid-out text, so offsets match the boxes.
      final text = object.text.toPlainText(includeSemanticsLabels: false);
      for (final match in _token.allMatches(text)) {
        tokens++;
        shapes.addAll(_shapesOf(match.group(0)!));
        double? left;
        double? top;
        var inOrder = true;
        for (var i = match.start; i < match.end; i++) {
          final boxes = object.getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          );
          if (boxes.isEmpty) continue;
          final box = boxes.first;
          if (left != null &&
              top != null &&
              box.top <= top + 0.5 &&
              box.left < left - 0.01) {
            inOrder = false;
          }
          left = box.left;
          top = box.top;
        }
        if (!inOrder) reversed.add('"${match.group(0)}" in "$text"');
      }
    }
    object.visitChildren(walk);
  }

  walk(tester.binding.renderViews.first);
  return DigitOrderReport(tokens, reversed, shapes);
}
