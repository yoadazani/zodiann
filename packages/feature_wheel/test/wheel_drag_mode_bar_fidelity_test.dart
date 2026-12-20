// ZOD-WHL-010: the drag-mode bar against the design kit (wheel.html
// `.drag-hint`, kit.css `.seg`). The kit's mock-up shows Rotate wheel active
// with the rotate hint, which the first test also covers.
import 'dart:io';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSegmentedControl;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale, Rect, Size, Text;

import 'support/repo_root.dart';
import 'support/whole_labels.dart';
import 'wheel_drag_mode_bar_test.dart' show pumpBar, rotateHint;

void main() {
  final kit = '${repoRoot().path}/design-reference/zodiann/_source';

  test('the kit sets the hint at --fs-xs (12) in text-2', () {
    final html = File('$kit/wheel.html').readAsStringSync();
    final css = File('$kit/kit.css').readAsStringSync();
    expect(
      html,
      contains('.drag-hint { font-size: var(--fs-xs); color: var(--text-2); }'),
    );
    expect(css, contains('--fs-xs: 12px'));
  });

  testWidgets('the control is one 44 px slot high and the hint sits beside it '
      'on desktop', (tester) async {
    await pumpBar(tester);
    final control = tester.getRect(
      find.byType(ZodiannSegmentedControl<WheelDragMode>),
    );
    expect(control.height, 44);
    final hint = tester.getRect(find.text(rotateHint));
    expect(hint.left, greaterThan(control.right));
    expect(hint.center.dy, closeTo(control.center.dy, 1));
  });

  // The kit puts the hint at the panel head's end edge (`.panel-head .end`,
  // margin-inline-start: auto); on a phone it drops below the control.
  Rect hintRect(WidgetTester tester) => tester.getRect(
    find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data == rotateHint ||
              w.data == 'גוררים כדי לסובב את הגלגל. הזמן לא משתנה.'),
    ),
  );
  Rect controlRect(WidgetTester tester) =>
      tester.getRect(find.byType(ZodiannSegmentedControl<WheelDragMode>));

  testWidgets('desktop LTR: the control at the start edge, the hint at the '
      'end edge', (tester) async {
    await pumpBar(tester);
    expect(controlRect(tester).left, lessThan(40));
    expect(hintRect(tester).right, greaterThan(1200 - 40));
  });

  testWidgets('desktop RTL: the sides swap', (tester) async {
    await pumpBar(tester, locale: const Locale('he'));
    expect(controlRect(tester).right, greaterThan(1200 - 40));
    expect(hintRect(tester).left, lessThan(40));
  });

  testWidgets('phone: the hint drops below the control, at the start edge', (
    tester,
  ) async {
    await pumpBar(tester, size: const Size(390, 800));
    expect(
      hintRect(tester).top,
      greaterThanOrEqualTo(controlRect(tester).bottom),
    );
    expect(hintRect(tester).left, lessThan(40));
  });

  // ZOD-UI-016: at 320 dp and text scale 2.0 no label of the mode bar is cut
  // or broken inside a word (a regression pin; the behavior is tested in
  // shared_ui).
  for (final (locale, labels) in const [
    (Locale('en'), ['Rotate wheel', 'Change date']),
    (Locale('he'), ['סיבוב הגלגל', 'שינוי תאריך']),
  ]) {
    testWidgets('mode bar shows every label whole at 320 dp and text scale 2.0 '
        '(${locale.languageCode})', (tester) async {
      await pumpBar(
        tester,
        size: const Size(320, 800),
        locale: locale,
        textScale: 2,
      );
      expectWholeLabels(tester, labels);
    });
  }

  // ZOD-UI-016: a wrapped control in the panel head settles: it must not keep
  // an animation running while its parent lays it out.
  for (final (size, scale) in const [
    (Size(800, 600), 1.0),
    (Size(320, 800), 2.0),
    (Size(390, 800), 1.5),
  ]) {
    testWidgets('the mode bar settles at ${size.width} dp, text scale $scale', (
      tester,
    ) async {
      await pumpBar(tester, size: size, textScale: scale);
      await tester.pumpAndSettle();
    });
  }
}
