// ZOD-WHL-010: the drag-mode bar against the design kit (wheel.html
// `.drag-hint`, kit.css `.seg`). The kit's mock-up shows Rotate wheel active
// with the rotate hint, which the first test also covers.
import 'dart:io';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSegmentedControl;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale, Rect, Size, Text;

import 'support/repo_root.dart';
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
}
