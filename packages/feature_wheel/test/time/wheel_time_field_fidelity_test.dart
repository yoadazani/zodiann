// ZOD-WHL-014: the date-and-time field and the Now button against the design
// kit (wheel.html `.time-body`, kit.css `.row`, `.input`, `.hint`) and the
// reference screenshot 01-zodiac-wheel_desktop_en_dark.png "Time" panel.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/repo_root.dart';
import '../support/time_harness.dart';

void main() {
  final kit = '${repoRoot().path}/design-reference/zodiann/_source';

  test('the kit lays the field and Now in a row of gap --s3, aligned to the '
      'end', () {
    final html = File('$kit/wheel.html').readAsStringSync();
    final css = File('$kit/kit.css').readAsStringSync();
    expect(css, contains('.row { display: flex; gap: var(--s3);'));
    expect(
      RegExp(
        r'<div class="row" style="align-items:end">\s*<div class="field grow">',
      ).hasMatch(html),
      isTrue,
    );
    expect(css, contains('--s3: 12px'));
  });

  test('the kit sets the zone label as a text-2 hint, 12 px', () {
    final css = File('$kit/kit.css').readAsStringSync();
    expect(
      css,
      contains('.hint { font-size: var(--fs-xs); color: var(--text-2); }'),
    );
  });

  Rect box(WidgetTester t) =>
      t.getRect(find.byKey(ZodiannTextField.inputBoxKey));
  Rect button(WidgetTester t) => t.getRect(find.byType(ZodiannButton));

  testWidgets('desktop: a 40 px input, the Now button 12 px after it at the '
      'end edge', (tester) async {
    await pumpTimePanel(tester);
    expect(box(tester).height, ZodiannSize.control);
    expect(button(tester).left - box(tester).right, closeTo(12, 0.5));
    // The panel is 560 wide at x = 24: the button ends at the row's end edge.
    expect(button(tester).right, closeTo(24 + 560, 0.5));
  });

  testWidgets('the button is level with the input, within its 44 px slot', (
    tester,
  ) async {
    await pumpTimePanel(tester);
    expect(button(tester).bottom, closeTo(box(tester).bottom, 2.5));
  });

  testWidgets('the calendar icon sits 12 px inside the input, 16 px, text-3', (
    tester,
  ) async {
    await pumpTimePanel(tester);
    final icon = tester.getRect(find.byType(ZodiannIcon));
    expect(icon.left - box(tester).left, closeTo(12 + 1, 1.5));
    expect(icon.width, ZodiannSize.iconSmall);
  });

  testWidgets('the value reads as one unit: date, one space, time', (
    tester,
  ) async {
    await pumpTimePanel(tester);
    expect(inputText(tester), '09/11/2026 12:00');
  });

  testWidgets('Hebrew: the button is at the start edge (left), the field '
      'after it, and the value starts at the left of the input', (
    tester,
  ) async {
    await pumpTimePanel(tester, locale: const Locale('he'));
    expect(button(tester).left, lessThan(box(tester).left));
    // L-7: the date value is left to right and starts at the physical left.
    final text = tester.getTopLeft(find.byType(EditableText));
    expect(text.dx - box(tester).left, lessThan(60));
  });

  testWidgets('both themes draw the field on bg-raised and the button in '
      'accent outline', (tester) async {
    for (final brightness in Brightness.values) {
      await pumpTimePanel(tester, brightness: brightness);
      final s = Theme.of(tester.element(find.byType(ZodiannTextField)))
          .extension<ZodiannSurfaces>()!;
      final deco =
          tester
                  .widget<DecoratedBox>(
                    find.byKey(ZodiannTextField.inputBoxKey),
                  )
                  .decoration
              as BoxDecoration;
      expect(deco.color, s.bgRaised);
      expect(
        tester.widget<ZodiannButton>(find.byType(ZodiannButton)).variant,
        ZodiannButtonVariant.accentOutline,
      );
    }
  });
}
