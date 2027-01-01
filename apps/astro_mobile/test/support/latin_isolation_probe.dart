// ZOD-L10-006 (L-7, MASTER §13): a Latin run, a date or a time inside Hebrew
// text that is not isolated, or that is drawn out of order. The same file lives
// in `packages/feature_wheel/test/support/`, `packages/feature_square/test/support/`
// and `apps/astro_mobile/test/support/` (a package cannot import another's
// `test/`); keep the three byte-identical.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

/// What [scanLatinIsolation] found on screen.
class LatinIsolationReport {
  const LatinIsolationReport(
    this.runs,
    this.unisolated,
    this.scrambled,
    this.kinds,
  );

  /// How many Latin runs, dates and times were read in Hebrew paragraphs.
  final int runs;

  /// Each run, date or time that sits outside an isolate, as
  /// `"<run>" in "<paragraph text>"`.
  final List<String> unisolated;

  /// Each run whose glyphs do not run left to right, or that has another
  /// character drawn inside it, in the same form.
  final List<String> scrambled;

  /// What was read: `word` (a Latin run), `zone` (a run with a slash) and
  /// `unit` (a date or a time).
  final Set<String> kinds;
}

final _hebrew = RegExp(r'[\u0590-\u05FF]');
// A date with its time is one unit; a date and a time alone are units too.
final _unitShape = RegExp(
  r'\d+\.\d+\.\d+(?:[ \u00A0]{1,2}\d{1,2}:\d\d)?|\d{1,2}:\d\d',
);

int _depthChange(int unit) {
  if (unit >= 0x2066 && unit <= 0x2068) return 1;
  if (unit == 0x2069) return -1;
  return 0;
}

/// Reads every laid-out paragraph under the first render view that holds a
/// Hebrew letter (an English paragraph has nothing to isolate). A run is
/// isolated when it sits inside an isolate; it is in order when its
/// characters' left edges never decrease along one line and no other visible
/// character is drawn between its first and last glyph. The drawn text is read,
/// not a semantics label.
LatinIsolationReport scanLatinIsolation(WidgetTester tester) {
  var runs = 0;
  final unisolated = <String>[];
  final scrambled = <String>[];
  final kinds = <String>{};

  void check(
    RenderParagraph object,
    String text,
    int start,
    int end,
    String kind,
  ) {
    runs++;
    kinds.add(kind);
    var depth = 0;
    for (var i = 0; i < start; i++) {
      depth += _depthChange(text.codeUnitAt(i));
    }
    final label = '"${text.substring(start, end)}" in "$text"';
    if (depth <= 0) unisolated.add(label);

    final boxes = <int, TextBox>{};
    for (var i = 0; i < text.length; i++) {
      final b = object.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      );
      if (b.isNotEmpty && b.first.right - b.first.left > 0.01) {
        boxes[i] = b.first;
      }
    }
    // Per line: a run that wraps is in order on each line, and another
    // visible character may not be drawn between its first and last glyph on
    // the same line.
    double? left;
    double? top;
    var inOrder = true;
    final lines = <double, List<TextBox>>{};
    for (var i = start; i < end; i++) {
      final box = boxes[i];
      if (box == null) continue;
      if (left != null &&
          top != null &&
          box.top <= top + 0.5 &&
          box.left < left - 0.01) {
        inOrder = false;
      }
      left = box.left;
      top = box.top;
      lines.putIfAbsent(box.top, () => []).add(box);
    }
    var foreign = false;
    for (final line in lines.entries) {
      final minLeft = line.value.map((b) => b.left).reduce(math.min);
      final maxRight = line.value.map((b) => b.right).reduce(math.max);
      for (final entry in boxes.entries) {
        if (entry.key >= start && entry.key < end) continue;
        final b = entry.value;
        final centre = (b.left + b.right) / 2;
        if ((b.top - line.key).abs() < 0.5 &&
            centre > minLeft &&
            centre < maxRight) {
          foreign = true;
        }
      }
    }
    if (!inOrder || foreign) scrambled.add(label);
  }

  void walk(RenderObject object) {
    if (object is RenderParagraph) {
      // The drawn text: a semantics label would replace it, and a widget span
      // is one character in the laid-out text, so offsets match the boxes.
      final text = object.text.toPlainText(includeSemanticsLabels: false);
      if (_hebrew.hasMatch(text)) {
        var from = 0;
        for (final run in BidiIsolate.findRuns(text)) {
          final start = text.indexOf(run, from);
          if (start < 0) continue;
          from = start + run.length;
          check(object, text, start, from, run.contains('/') ? 'zone' : 'word');
        }
        for (final m in _unitShape.allMatches(text)) {
          check(object, text, m.start, m.end, 'unit');
        }
      }
    }
    object.visitChildren(walk);
  }

  walk(tester.binding.renderViews.first);
  return LatinIsolationReport(runs, unisolated, scrambled, kinds);
}
