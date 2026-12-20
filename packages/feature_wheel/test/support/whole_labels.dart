// ZOD-UI-016: asserts that each label of a segmented control is shown whole,
// as the shared_ui test helper does (a package cannot import another's test/).
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every label of [labels] is whole: no ellipsis, no break inside a word, at
/// most two lines, and nothing overflowed.
void expectWholeLabels(WidgetTester tester, List<String> labels) {
  expect(tester.takeException(), isNull, reason: 'overflow or error');
  for (final label in labels) {
    final p = tester.renderObject<RenderParagraph>(find.text(label).first);
    expect(p.didExceedMaxLines, isFalse, reason: '"$label" exceeded its lines');
    TextPainter painter({int? maxLines, bool ellipsis = false}) => TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
      maxLines: maxLines,
      ellipsis: ellipsis ? '…' : null,
    );
    final rendered = painter(
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis,
    )..layout(maxWidth: p.constraints.maxWidth);
    final lines = rendered.computeLineMetrics();
    final free = painter()..layout();
    if (lines.length == 1) {
      expect(
        lines.single.width,
        closeTo(free.width, 0.5),
        reason: '"$label" is ellipsized or clipped',
      );
    } else {
      expect(lines.length, lessThanOrEqualTo(2), reason: '"$label" lines');
    }
    // The longest word comes from the layout without a width limit: in a room
    // narrower than a word the engine reports the width of the pieces it broke
    // the word into.
    final longest = lines.map((l) => l.width).reduce(math.max);
    expect(
      longest,
      greaterThanOrEqualTo(free.minIntrinsicWidth - 0.5),
      reason: '"$label" is broken inside a word',
    );
    rendered.dispose();
    free.dispose();
  }
}
