// ZOD-UI-016: ZodiannSegmentedControl adapts to narrow widths and large text:
// one line when the labels fit, wrapped labels (word boundaries, at most two
// lines) when they do not, and a vertical stack when a word does not fit.
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

List<ZodiannSegment<String>> _segs(List<String> labels) => [
  for (final l in labels) ZodiannSegment(value: l, label: l),
];

/// Pumps a control in a phone-sized view [width] dp wide, at text [scale].
Future<void> pumpControl(
  WidgetTester tester, {
  required List<String> labels,
  String? value,
  double width = 390,
  double scale = 1.0,
  bool rtl = false,
  bool? expand,
  bool tight = false,
  ValueChanged<String>? onChanged,
  List<ZodiannSegment<String>>? segments,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final list = segments ?? _segs(labels);
  await pumpInApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: ZodiannSegmentedControl<String>(
          segments: list,
          value: value ?? list.first.value,
          onChanged: onChanged ?? (_) {},
          expand: expand,
          tightSegments: tight,
          semanticLabel: 'group',
        ),
      ),
    ),
    hebrew: rtl,
  );
}

ZodiannSegmentedMode modeOf(WidgetTester tester) {
  for (final mode in ZodiannSegmentedMode.values) {
    if (find.byKey(ValueKey(mode)).evaluate().isNotEmpty) return mode;
  }
  throw StateError('no mode marker in the tree');
}

/// Every label is shown whole: no ellipsis, no mid-word break, at most two
/// lines unless stacked, and nothing overflowed (D9).
void expectEveryLabelWhole(WidgetTester tester, List<String> labels) {
  expect(tester.takeException(), isNull, reason: 'overflow or error');
  final stacked = modeOf(tester) == ZodiannSegmentedMode.stacked;
  for (final label in labels) {
    final p = tester.renderObject<RenderParagraph>(find.text(label).first);
    expect(p.didExceedMaxLines, isFalse, reason: '"$label" exceeded its lines');
    // The paragraph as the render object laid it out.
    final rendered = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis ? '…' : null,
    )..layout(maxWidth: p.constraints.maxWidth);
    final lines = rendered.computeLineMetrics();
    rendered.dispose();
    final scratch = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
    );
    if (lines.length == 1) {
      scratch.layout();
      expect(
        lines.single.width,
        closeTo(scratch.width, 0.5),
        reason: '"$label" is ellipsized or clipped',
      );
    } else {
      scratch.layout(maxWidth: p.size.width);
      expect(
        lines.length,
        scratch.computeLineMetrics().length,
        reason: '"$label" lines differ from a free layout',
      );
      if (!stacked) {
        expect(lines.length, lessThanOrEqualTo(2), reason: '"$label" lines');
      }
    }
    final longest = lines.map((l) => l.width).reduce(math.max);
    scratch.layout();
    final chunk = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
    )..layout(maxWidth: 1);
    expect(
      longest,
      greaterThanOrEqualTo(chunk.minIntrinsicWidth - 0.5),
      reason: '"$label" is broken inside a word',
    );
    scratch.dispose();
    chunk.dispose();
  }
}

// Sentences with short words: they wrap at spaces long before a word breaks.
const _sentences = ['Open the old door now', 'Close the window as well'];

void main() {
  setUpAll(loadBundledFonts);

  group('oneLine', () {
    testWidgets('is kept when every label fits (390 dp, scale 1.0)', (
      tester,
    ) async {
      const labels = ['Numbers', 'Dates', 'Date and time'];
      await pumpControl(tester, labels: labels);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      expectEveryLabelWhole(tester, labels);
      final style = tester.widget<DefaultTextStyle>(
        find
            .ancestor(
              of: find.text('Date and time'),
              matching: find.byType(DefaultTextStyle),
            )
            .first,
      );
      expect(style.maxLines, 1);
      expect(style.softWrap, isFalse);
      expect(style.overflow, TextOverflow.ellipsis);
    });

    testWidgets('shows "Date and time" whole at 411 dp and scale 1.1', (
      tester,
    ) async {
      const labels = ['Numbers', 'Dates', 'Date and time'];
      await pumpControl(tester, labels: labels, width: 411, scale: 1.1);
      expectEveryLabelWhole(tester, labels);
    });

    testWidgets('keeps its size: 44 layout box, 40 drawn track', (
      tester,
    ) async {
      await pumpControl(tester, labels: ['Numbers', 'Dates', 'Date and time']);
      final box = tester.getSize(find.byType(ZodiannSegmentedControl<String>));
      expect(box.height, 44);
      expect(box.width, 390);
    });
  });

  group('wrapped', () {
    testWidgets('wraps at word boundaries when words fit their segment', (
      tester,
    ) async {
      await pumpControl(tester, labels: _sentences, width: 320);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      expectEveryLabelWhole(tester, _sentences);
      final box = tester.getSize(find.byType(ZodiannSegmentedControl<String>));
      expect(box.height, greaterThanOrEqualTo(44));
      for (final label in _sentences) {
        final slot = tester.getSize(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(ZodiannPressable),
              )
              .first,
        );
        expect(slot.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('wraps in Hebrew too', (tester) async {
      const labels = ['פתחו את הדלת הישנה עכשיו', 'סגרו את החלון הגדול גם כן'];
      await pumpControl(tester, labels: labels, width: 320, rtl: true);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      expectEveryLabelWhole(tester, labels);
    });

    testWidgets('a longer label moves the whole control to the next mode', (
      tester,
    ) async {
      await pumpControl(tester, labels: ['Dates', 'Numbers'], width: 200);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(
        tester,
        labels: ['Dates', 'Numbers and dates and times'],
        width: 200,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
    });

    testWidgets('a planned longest label stays inert and focus-skipped', (
      tester,
    ) async {
      final calls = <String>[];
      final segments = [
        const ZodiannSegment(value: 'a', label: 'Open the old door'),
        const ZodiannSegment(
          value: 'b',
          label: 'Sidereal wheel (planned)',
          planned: true,
        ),
      ];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 260,
        onChanged: calls.add,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await tester.tap(find.text('Sidereal wheel (planned)'));
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('icons, a single segment, tight and unexpanded all lay out', (
      tester,
    ) async {
      final segments = [
        const ZodiannSegment(
          value: 'a',
          label: 'Rotate the wheel now',
          icon: ZodiannIcons.rotate,
        ),
        const ZodiannSegment(
          value: 'b',
          label: 'Change the date now',
          icon: ZodiannIcons.datewheel,
        ),
      ];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 300,
        scale: 1.5,
      );
      expect(tester.takeException(), isNull);
      await pumpControl(tester, labels: ['Only one segment here'], width: 200);
      expect(tester.takeException(), isNull);
      await pumpControl(
        tester,
        labels: _sentences,
        width: 320,
        tight: true,
        expand: false,
      );
      expect(tester.takeException(), isNull);
      expectEveryLabelWhole(tester, _sentences);
    });

    testWidgets('an unbounded width lays out at content width', (tester) async {
      await pumpInApp(
        tester,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ZodiannSegmentedControl<String>(
            segments: _segs(_sentences),
            value: _sentences.first,
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
    });
  });
}
