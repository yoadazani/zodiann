import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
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

/// Where [text] puts its words, physically: its alignment resolved against its
/// own text direction.
String _side(Text text) {
  final dir = text.textDirection ?? TextDirection.ltr;
  return switch (text.textAlign) {
    TextAlign.left => 'left',
    TextAlign.right => 'right',
    TextAlign.start => dir == TextDirection.ltr ? 'left' : 'right',
    TextAlign.end => dir == TextDirection.ltr ? 'right' : 'left',
    _ => 'other',
  };
}

void main() {
  setUpAll(loadCellFonts);

  // L-5 with L-7: the cell number and the ltr values keep their physical side
  // (the left for the number; away from the label for a row value) in both
  // languages, whichever way they are written.
  testWidgets('the cell number sits at the left of its column in both '
      'languages', (tester) async {
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        layout: _strip,
        view: 834,
        width: 786,
        locale: locale,
      );
      final box = tester.getRect(
        find.ancestor(of: find.text('139'), matching: find.byType(FittedBox)),
      );
      final number = tester.getRect(find.text('139'));
      expect(number.left, closeTo(box.left, 0.5), reason: '$locale');
      expect(box.width, greaterThan(number.width), reason: 'room to differ');
    }
  });

  testWidgets('an ltr row value is pushed away from its label in both '
      'languages', (tester) async {
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        layout: _strip,
        view: 834,
        width: 786,
        locale: locale,
      );
      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(SquareCellDetails),
              matching: find.byType(Text),
            ),
          )
          .where(
            (t) => t.textDirection == TextDirection.ltr && t.textAlign != null,
          )
          .toList();
      expect(texts, isNotEmpty, reason: '$locale');
      for (final t in texts) {
        expect(
          _side(t),
          locale == _en ? 'right' : 'left',
          reason: '$locale ${t.data}',
        );
      }
    }
  });
}
