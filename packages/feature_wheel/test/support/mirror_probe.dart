// ZOD-L10-004 (L-5): the geometry check that a Hebrew layout mirrors the
// English one. A screen is pumped in `en` then in `he` at the same size, and
// each probe, a finder for one direction-sensitive widget, is compared:
// the Hebrew rectangle is the English one reflected in the screen's centre
// line (x' = W - x - w).
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// How a probe's two rectangles must relate.
enum Mirror {
  /// Same size, reflected: for widgets whose size does not depend on the text.
  exact,

  /// The leading edge is reflected (English left is Hebrew right): for a
  /// widget sized by its translated text.
  start,

  /// The trailing edge is reflected.
  end,

  /// The same rectangle in both languages (the canvases and L-7 values).
  unchanged,
}

class Probe {
  const Probe(this.finder, this.mirror);
  final Finder finder;
  final Mirror mirror;
}

const _tolerance = 0.5;

/// Pumps with [pump] in `en`, records each probe, pumps in `he` at the same
/// [width], and expects each probe to relate as its [Mirror] says.
Future<void> expectMirrored(
  WidgetTester tester, {
  required double width,
  required Future<void> Function(Locale locale) pump,
  required Map<String, Probe> probes,
}) async {
  await pump(const Locale('en'));
  final en = {
    for (final e in probes.entries) e.key: tester.getRect(e.value.finder.first),
  };
  await pump(const Locale('he'));
  for (final e in probes.entries) {
    final a = en[e.key]!;
    final b = tester.getRect(e.value.finder.first);
    final reason = '${e.key}: en $a, he $b, width $width';
    switch (e.value.mirror) {
      case Mirror.exact:
        expect(b.left, closeTo(width - a.right, _tolerance), reason: reason);
        expect(b.width, closeTo(a.width, _tolerance), reason: reason);
      case Mirror.start:
        expect(b.right, closeTo(width - a.left, _tolerance), reason: reason);
      case Mirror.end:
        expect(b.left, closeTo(width - a.right, _tolerance), reason: reason);
      case Mirror.unchanged:
        expect(b.left, closeTo(a.left, _tolerance), reason: reason);
        expect(b.width, closeTo(a.width, _tolerance), reason: reason);
    }
    // Only the horizontal axis is compared: heights follow the translated
    // text, which wraps differently in the two languages.
  }
}
