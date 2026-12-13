import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');

final _zone = FixedOffsetTimeZone(120);

/// The panel in [layout], [width] wide in a view [view] wide (the layout's
/// paddings follow the view), with the reference anchor, today and [cell].
Future<SquareController> _pump(
  WidgetTester tester, {
  required SquareCellDetailsLayout layout,
  required double view,
  required double width,
  Locale locale = _en,
  int cell = 139,
  int? side,
  SquareMode? mode,
  double textScale = 1,
}) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: SingleChildScrollView(
        child: SizedBox(
          width: width,
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: SquareCellDetails(layout: layout),
            ),
          ),
        ),
      ),
    ),
    size: Size(view, 900),
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(SquareTodayHost)),
  ).read(squareStateProvider.notifier);
  controller.setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone));
  if (mode != null) controller.setMode(mode);
  if (side != null) controller.setSize(side);
  controller.select(cell);
  await tester.pumpAndSettle();
  return controller;
}

const _strip = SquareCellDetailsLayout.strip;
const _compact = SquareCellDetailsLayout.compact;

const _enLabels = [
  'Ring',
  'Angle',
  'Direction',
  'Offset from center',
  'Multiple of 45°',
  'Multiple of 22.5°',
];

void main() {
  setUpAll(loadCellFonts);

  testWidgets('strip: head in a 240 column at the start, rows beside it', (
    tester,
  ) async {
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        layout: _strip,
        view: 834,
        width: 786,
        locale: locale,
      );
      final head = tester.getRect(find.byType(SquareCellHead));
      final rows = tester.getRect(find.byType(SquareCellRows));
      final date = tester.getRect(find.byType(SquareCellDate));
      final line = tester.getRect(find.byType(SquareCellLine));
      // The 240 column includes the 1 px rule at its end.
      expect(head.width, 239, reason: '$locale');
      if (locale == _en) {
        expect(head.right, lessThanOrEqualTo(rows.left));
      } else {
        expect(head.left, greaterThanOrEqualTo(rows.right));
      }
      for (final part in [date, line]) {
        expect(part.left, rows.left, reason: '$locale');
        expect(part.width, rows.width, reason: '$locale');
      }
    }
  });

  testWidgets('strip: rows sit in pairs', (tester) async {
    final controller = await _pump(
      tester,
      layout: _strip,
      view: 834,
      width: 786,
    );
    Offset at(String label) => tester.getTopLeft(find.text(label));
    void expectPairs(List<String> labels) {
      for (final label in labels) {
        expect(find.text(label), findsOneWidget);
      }
      for (var i = 0; i < labels.length; i += 2) {
        final first = at(labels[i]);
        final second = at(labels[i + 1]);
        expect(second.dy, first.dy, reason: labels[i]);
        expect(second.dx, greaterThan(first.dx), reason: labels[i]);
        if (i > 0) {
          expect(first.dy, greaterThan(at(labels[i - 2]).dy));
        }
      }
    }

    void expectRingFirst(String ring, List<String> others) {
      for (final label in others) {
        expect(at(ring).dy, lessThanOrEqualTo(at(label).dy), reason: label);
      }
    }

    for (final mode in [SquareMode.datetime, SquareMode.dates]) {
      controller.setMode(mode);
      await tester.pumpAndSettle();
      expect(find.text('Squared'), findsNothing, reason: '$mode');
      expect(find.text('Square root'), findsNothing, reason: '$mode');
      expectPairs(_enLabels);
      expectRingFirst('Ring', _enLabels);
    }
    controller.setMode(SquareMode.numbers);
    await tester.pumpAndSettle();
    expectPairs(['Squared', 'Square root', ..._enLabels]);
  });

  testWidgets('strip: in Hebrew the second of a pair is at the left', (
    tester,
  ) async {
    await _pump(tester, layout: _strip, view: 834, width: 786, locale: _he);
    final first = tester.getTopLeft(find.text('טבעת'));
    final second = tester.getTopLeft(find.text('זווית'));
    expect(second.dy, first.dy);
    expect(second.dx, lessThan(first.dx));
    expect(find.text('בריבוע'), findsNothing);
    expect(first.dy, lessThan(tester.getTopLeft(find.text('היסט מהמרכז')).dy));
  });

  testWidgets('strip: the vertical rule spans the panel', (tester) async {
    await _pump(tester, layout: _strip, view: 834, width: 786);
    final rule = tester.getSize(
      find.byKey(const ValueKey('square-details-strip-rule')),
    );
    expect(rule.width, 1);
    expect(
      rule.height,
      tester.getSize(find.byType(SquareCellDetails)).height - 2,
    );
  });

  testWidgets('compact: the number and tags share a line under the label', (
    tester,
  ) async {
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        layout: _compact,
        view: 390,
        width: 358,
        locale: locale,
      );
      final number = tester.getRect(find.text('139'));
      final tag = tester.getRect(
        find.descendant(
          of: find.byType(SquareCellHead),
          matching: find.byType(Wrap),
        ),
      );
      final label = tester.getRect(find.text(locale == _en ? 'Cell' : 'תא'));
      expect(number.center.dy, closeTo(tag.center.dy, 1), reason: '$locale');
      expect(label.bottom, lessThanOrEqualTo(number.top), reason: '$locale');
      expect(tester.widget<Text>(find.text('139')).style!.fontSize, 38);
      expect(
        number.center.dx > tag.center.dx,
        locale == _he,
        reason: '$locale',
      );
    }
  });

  testWidgets('every layout fits at double text size', (tester) async {
    for (final (layout, view, width) in [
      (_strip, 700.0, 652.0),
      (_compact, 390.0, 358.0),
      (_compact, 320.0, 288.0),
    ]) {
      for (final locale in [_en, _he]) {
        for (final mode in [SquareMode.dates, SquareMode.numbers]) {
          await _pump(
            tester,
            layout: layout,
            view: view,
            width: width,
            locale: locale,
            side: 61,
            cell: 3721,
            mode: mode,
            textScale: 2,
          );
          final reason = '$view $locale $mode';
          expect(tester.takeException(), isNull, reason: reason);
          expect(find.text('3,721'), findsOneWidget);
          for (final value in ['3,721² = 13,845,841', '√3,721 = 61.0000']) {
            expect(
              find.text(value),
              mode == SquareMode.numbers ? findsOneWidget : findsNothing,
              reason: reason,
            );
          }
        }
      }
    }
  });

  testWidgets('column stays one row per line', (tester) async {
    await _pump(
      tester,
      layout: SquareCellDetailsLayout.column,
      view: 1200,
      width: 360,
    );
    expect(
      tester.getTopLeft(find.text('Angle')).dy,
      greaterThan(tester.getBottomLeft(find.text('Ring')).dy),
    );
  });
}
