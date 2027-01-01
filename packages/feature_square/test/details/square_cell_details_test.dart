import 'dart:math' as math;

import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

/// The panel under a host on 9 Nov 2026, with the anchor on 15 Apr 2026 (the
/// reference screenshot's: today is cell 209).
Future<(SquareController, FakeClock)> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  Widget child = const SizedBox(width: 360, child: SquareCellDetails()),
  FixedOffsetTimeZone? zone,
}) async {
  final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
  await pumpSquare(
    tester,
    SquareTodayHost(child: child),
    locale: locale,
    overrides: squareOverrides(clock, zone: zone ?? _zone),
  );
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(SquareTodayHost)),
  ).read(squareStateProvider.notifier);
  controller.setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone));
  await tester.pumpAndSettle();
  return (controller, clock);
}

Future<void> _select(
  WidgetTester tester,
  SquareController controller,
  int cell,
) async {
  controller.select(cell);
  await tester.pump();
}

List<ZodiannTagVariant> _tags(WidgetTester tester) => [
  for (final tag in tester.widgetList<ZodiannTag>(find.byType(ZodiannTag)))
    tag.variant,
];

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );

/// The boxes of [text]'s characters from [start] to [end], on screen.
List<Rect> _glyphs(
  WidgetTester tester,
  String text, [
  int start = 0,
  int? end,
]) {
  final paragraph = _paragraph(tester, text);
  return [
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end ?? text.length),
    ))
      Rect.fromPoints(
        paragraph.localToGlobal(Offset(box.left, box.top)),
        paragraph.localToGlobal(Offset(box.right, box.bottom)),
      ),
  ];
}

void _expectOneLine(WidgetTester tester, String text) {
  final tops = _glyphs(tester, text).map((r) => r.top.round()).toSet();
  expect(tops, hasLength(1), reason: '$text is on more than one line');
}

void _expectPair(String label, String value) {
  expect(
    find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(MergeSemantics),
      ),
      matching: find.text(value),
    ),
    findsOneWidget,
    reason: '$label should read $value',
  );
}

/// The number in the head, which says which cell is shown.
Finder _head(String number) => find.descendant(
  of: find.byType(SquareCellHead),
  matching: find.text(number),
);

const _labels = [
  'Squared',
  'Square root',
  'Ring',
  'Angle',
  'Direction',
  'Offset from center',
  'Multiple of 45°',
  'Multiple of 22.5°',
];

void main() {
  setUpAll(loadCellFonts);

  testWidgets('shows everything the reference shows for cell 139', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    await _select(tester, controller, 139);
    for (final text in [
      'Cell',
      '139',
      'Axis',
      ..._labels,
      '139² = 19,321',
      '√139 = 11.7898',
      '6 (48 cells)',
      '90°',
      'Axis, north',
      '6 up',
      'Blue: on the 90° axis, north of the center',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Yes'), findsNWidgets(2));
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('shows the numbers reference, cell 49', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    controller.setSize(13);
    await _select(tester, controller, 49);
    for (final text in [
      '49² = 2,401',
      '√49 = 7.0000',
      'Diagonal, south-west',
      '3 left, 3 down',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Today'), findsNothing);
    expect(find.textContaining('after the anchor'), findsNothing);
  });

  testWidgets('lists the rows in order', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    await _select(tester, controller, 139);
    final tops = [
      for (final label in _labels) tester.getTopLeft(find.text(label)).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]), reason: _labels[i]);
    }
  });

  testWidgets('puts each value in its own row', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    await _select(tester, controller, 139);
    _expectPair('Squared', '139² = 19,321');
    _expectPair('Square root', '√139 = 11.7898');
    _expectPair('Ring', '6 (48 cells)');
    _expectPair('Angle', '90°');
    _expectPair('Direction', 'Axis, north');
    _expectPair('Offset from center', '6 up');
    _expectPair('Multiple of 45°', 'Yes');
    _expectPair('Multiple of 22.5°', 'Yes');

    await _select(tester, controller, 10);
    _expectPair('Angle', '337.5°');
    _expectPair('Direction', 'Between the axes and the diagonals');
    _expectPair('Offset from center', '2 left, 1 down');
    _expectPair('Multiple of 45°', 'No');
    _expectPair('Multiple of 22.5°', 'Yes');
  });

  testWidgets('shows the square and root for a number only', (tester) async {
    final (controller, _) = await _pump(tester);
    await _select(tester, controller, 139);
    for (final mode in [
      SquareMode.numbers,
      SquareMode.dates,
      SquareMode.datetime,
      SquareMode.numbers,
    ]) {
      controller.setMode(mode);
      await tester.pumpAndSettle();
      final number = mode == SquareMode.numbers;
      for (final text in [
        'Squared',
        'Square root',
        '139² = 19,321',
        '√139 = 11.7898',
      ]) {
        expect(
          find.text(text),
          number ? findsOneWidget : findsNothing,
          reason: '$text in $mode',
        );
      }
      expect(_head('139'), findsOneWidget, reason: '$mode');
      _expectPair('Ring', '6 (48 cells)');
      _expectPair('Angle', '90°');
      _expectPair('Direction', 'Axis, north');
      _expectPair('Offset from center', '6 up');
      _expectPair('Multiple of 45°', 'Yes');
      _expectPair('Multiple of 22.5°', 'Yes');
    }
  });

  testWidgets('tags the highlight of the selected cell', (tester) async {
    final (controller, _) = await _pump(tester);
    await _select(tester, controller, 139);
    expect(_tags(tester), [ZodiannTagVariant.axis]);
    await _select(tester, controller, 49);
    expect(_tags(tester), [ZodiannTagVariant.diagonal]);
  });

  testWidgets('adds the Today tag on today\'s cell only', (tester) async {
    final (controller, _) = await _pump(tester);
    await _select(tester, controller, 209);
    expect(_tags(tester), hasLength(2));
    expect(_tags(tester).last, ZodiannTagVariant.today);
    expect(find.text('Today'), findsOneWidget);
    await _select(tester, controller, 139);
    expect(_tags(tester), [ZodiannTagVariant.axis]);
  });

  testWidgets('the Today tag follows the day', (tester) async {
    final (controller, clock) = await _pump(tester);
    await _select(tester, controller, 210);
    expect(find.text('Today'), findsNothing);
    clock.now = DateTime.utc(2026, 11, 10, 12);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('a centre that is today has both tags', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 9, _zone));
    await _select(tester, controller, 1);
    expect(_tags(tester), [ZodiannTagVariant.center, ZodiannTagVariant.today]);
  });

  testWidgets('with nothing picked it shows today, never nothing', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester);
    // 15.4.2026 to 9.11.2026 is cell 209.
    expect(_head('209'), findsOneWidget);
    controller.setMode(SquareMode.numbers);
    await tester.pumpAndSettle();
    expect(_head('1'), findsOneWidget);
  });

  testWidgets('returns to today when a resize drops the picked cell', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester);
    controller.setSize(21);
    await _select(tester, controller, 300);
    expect(_head('300'), findsOneWidget);
    controller.setSize(17);
    await tester.pump();
    expect(_head('209'), findsOneWidget);
    // Too small for today: the centre, and the old pick does not come back.
    controller.setSize(9);
    await tester.pump();
    expect(_head('1'), findsOneWidget);
    controller.setSize(21);
    await tester.pump();
    expect(_head('209'), findsOneWidget);
  });

  testWidgets('keeps the math left to right in Hebrew', (tester) async {
    final (controller, _) = await _pump(tester, locale: const Locale('he'));
    controller.setMode(SquareMode.numbers);
    await _select(tester, controller, 139);
    for (final text in ['139² = 19,321', '√139 = 11.7898']) {
      _expectOneLine(tester, text);
      expect(
        _glyphs(tester, text, 0, 1).single.left,
        lessThan(_glyphs(tester, text, text.length - 1).single.left),
        reason: '$text is reordered',
      );
    }
    final rowsStart = tester.getTopLeft(find.byType(SquareCellRows)).dx + 20;
    for (final text in ['139² = 19,321', '90°']) {
      expect(
        _glyphs(tester, text, 0, 1).single.left,
        moreOrLessEquals(rowsStart, epsilon: 1),
        reason: '$text is not at the end of its row',
      );
    }
    expect(
      _glyphs(tester, '139', 0, 1).single.left,
      moreOrLessEquals(
        tester.getTopLeft(find.byType(SquareCellHead)).dx + 20,
        epsilon: 1,
      ),
    );
    expect(
      tester.getCenter(find.text('90°')).dx,
      lessThan(tester.getCenter(find.text('זווית')).dx),
    );
  });

  testWidgets('puts values at the right in English', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    await _select(tester, controller, 139);
    const text = '139² = 19,321';
    expect(
      _glyphs(tester, text, text.length - 1).single.right,
      moreOrLessEquals(
        tester.getTopRight(find.byType(SquareCellRows)).dx - 20,
        epsilon: 1,
      ),
    );
  });

  testWidgets('is Hebrew in Hebrew', (tester) async {
    final (controller, _) = await _pump(tester, locale: const Locale('he'));
    await _select(tester, controller, 139);
    for (final text in [
      'תא',
      'ציר',
      '6 למעלה',
      'כחול: על ציר 90°, צפונית למרכז',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('fits a narrow panel at double text size', (tester) async {
    final (controller, _) = await _pump(
      tester,
      child: SingleChildScrollView(
        child: SizedBox(
          width: 240,
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: const SquareCellDetails(),
            ),
          ),
        ),
      ),
    );

    void expectFits(String number, List<String> values) {
      expect(tester.takeException(), isNull);
      _expectOneLine(tester, number);
      for (final value in values) {
        final paragraph = _paragraph(tester, value);
        expect(
          paragraph.getMinIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(paragraph.size.width + 0.5),
          reason: '$value breaks inside a word',
        );
      }
    }

    await _select(tester, controller, 10);
    expectFits('10', ['Friday, 24 April 2026', '9 days after the anchor']);
    controller.setSize(61);
    await _select(tester, controller, 3721);
    expect(find.text('3,721'), findsOneWidget);
    expectFits('3,721', [
      'Saturday, 21 June 2036',
      '3,720 days after the anchor',
    ]);

    controller.setMode(SquareMode.numbers);
    await tester.pumpAndSettle();
    expectFits('3,721', ['3,721² = 13,845,841', '√3,721 = 61.0000']);
    await _select(tester, controller, 10);
    expectFits('10', ['10² = 100', '√10 = 3.1623']);
  });

  testWidgets('shows the date block between the head and the rows', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester);
    await _select(tester, controller, 139);
    expect(find.text('Monday, 31 August 2026'), findsOneWidget);
    expect(find.text('138 days after the anchor'), findsOneWidget);
    final date = tester.getTopLeft(find.byType(SquareCellDate)).dy;
    expect(
      date,
      greaterThan(tester.getTopLeft(find.byType(SquareCellHead)).dy),
    );
    expect(date, lessThan(tester.getTopLeft(find.byType(SquareCellRows)).dy));
  });

  testWidgets('has no date block in numbers mode, and brings it back', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester);
    await _select(tester, controller, 139);
    controller.setMode(SquareMode.numbers);
    await tester.pump();
    expect(find.text('Monday, 31 August 2026'), findsNothing);
    expect(find.textContaining('after the anchor'), findsNothing);
    expect(tester.getSize(find.byType(SquareCellDate)).height, 0);
    controller.setMode(SquareMode.dates);
    await tester.pump();
    expect(find.text('Monday, 31 August 2026'), findsOneWidget);
    expect(find.text('138 days after the anchor'), findsOneWidget);
  });

  testWidgets('the date block follows the mode and the anchor', (tester) async {
    final (controller, _) = await _pump(tester);
    controller.setMode(SquareMode.datetime);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 1, _zone));
    controller.setSize(13);
    await _select(tester, controller, 52);
    expect(find.text('Monday, 9 November 2026, 12:00'), findsOneWidget);
    expect(find.text('204 hours after the anchor'), findsOneWidget);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 2, _zone));
    await tester.pump();
    expect(find.text('Tuesday, 10 November 2026, 12:00'), findsOneWidget);
  });

  testWidgets('the date block is Hebrew, with the time at the end', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester, locale: const Locale('he'));
    controller.setMode(SquareMode.datetime);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 1, _zone));
    controller.setSize(13);
    await _select(tester, controller, 52);
    const date = 'יום שני, 9 בנובמבר 2026, \u206612:00\u2069';
    expect(find.text(date), findsOneWidget);
    expect(find.text('204 שעות אחרי העוגן'), findsOneWidget);
    _expectOneLine(tester, date);
    // The time is left of everything else, not merely of the first letter.
    final time = _glyphs(tester, date, date.length - 6, date.length - 1);
    final rest = _glyphs(tester, date, 0, date.length - 8);
    expect(
      time.map((r) => r.right).reduce(math.max),
      lessThanOrEqualTo(rest.map((r) => r.left).reduce(math.min) + 0.5),
    );
  });

  testWidgets("shows the time in the screen's zone", (tester) async {
    final (controller, _) = await _pump(tester, zone: FixedOffsetTimeZone(330));
    controller.setMode(SquareMode.datetime);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 1, _zone));
    controller.setSize(13);
    await _select(tester, controller, 52);
    expect(find.text('Monday, 9 November 2026, 15:30'), findsOneWidget);
  });

  testWidgets('colours the bar by the highlight', (tester) async {
    final (controller, _) = await _pump(tester);
    final colors = ZodiannTheme.graphite.extension<SquareColors>()!;
    Color bar() => tester
        .widget<ColoredBox>(find.byKey(const ValueKey('square-cell-accent')))
        .color;
    await _select(tester, controller, 139);
    expect(bar(), colors.axis);
    await _select(tester, controller, 49);
    expect(bar(), colors.diag);
  });
}
