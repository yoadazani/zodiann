// ZOD-WHL-010: the drag-mode bar against the design kit (wheel.html
// `.drag-hint`, kit.css `.seg`). The kit's mock-up shows Rotate wheel active
// with the rotate hint, which the first test also covers.
import 'dart:io';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSegmentedControl;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
}
