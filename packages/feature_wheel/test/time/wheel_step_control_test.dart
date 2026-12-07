// ZOD-WHL-015: the Time panel's step-size control: what it shows, what it
// sets, its semantics and keyboard use, and that its labels stay whole.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_port.dart';
import '../support/load_wheel_fonts.dart';
import '../support/step_harness.dart';
import '../support/test_moment.dart';

const _en = ['Hour', 'Day', 'Week', '30 days'];
const _he = ['שעה', 'יום', 'שבוע', '30 יום'];

double _x(WidgetTester tester, String label) =>
    tester.getCenter(find.text(label)).dx;

bool _cut(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(label), matching: find.byType(RichText)),
  );
  return paragraph.size.width + 0.01 <
      paragraph.getMaxIntrinsicWidth(double.infinity);
}

void _expectSelected(WidgetTester tester, String selected) {
  for (final label in _en) {
    expect(
      tester.getSemantics(find.bySemanticsLabel(label)),
      isSemantics(label: label, isButton: true, isSelected: label == selected),
      reason: label,
    );
  }
}

void main() {
  setUpAll(loadWheelMediumFonts);

  testWidgets('the label and four options in order, Day selected', (
    tester,
  ) async {
    await pumpStepControl(tester);
    expect(find.text('Step'), findsOneWidget);
    final xs = [for (final label in _en) _x(tester, label)];
    expect(xs, orderedEquals([...xs]..sort()));
    _expectSelected(tester, 'Day');
  });

  testWidgets('tapping Week selects it and moves nothing else', (tester) async {
    await pumpStepControl(tester);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(stepState(tester).step, WheelStep.week);
    expect(stepState(tester).moment, testMoment);
    expect(stepState(tester).pointerLongitude, 0);
    _expectSelected(tester, 'Week');
  });

  testWidgets('each option sets its own step', (tester) async {
    await pumpStepControl(tester);
    for (final (label, step) in const [
      ('Hour', WheelStep.hour),
      ('30 days', WheelStep.thirtyDays),
      ('Day', WheelStep.day),
      ('Week', WheelStep.week),
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
      expect(stepState(tester).step, step, reason: label);
    }
  });

  testWidgets('a step set on the controller moves the selection', (
    tester,
  ) async {
    await pumpStepControl(tester);
    ProviderScope.containerOf(tester.element(find.byType(WheelStepControl)))
        .read(wheelStateProvider.notifier)
        .setStep(WheelStep.thirtyDays);
    await tester.pumpAndSettle();
    _expectSelected(tester, '30 days');
  });

  testWidgets('choosing a step asks the ephemeris for nothing', (tester) async {
    final port = FakePort();
    await pumpStepControl(tester, port: port);
    final before = port.calls;
    expect(before, greaterThan(0));
    await tester.tap(find.text('Hour'));
    await tester.pumpAndSettle();
    expect(stepState(tester).step, WheelStep.hour);
    expect(port.calls, before);
  });

  testWidgets('the group is named once', (tester) async {
    await pumpStepControl(tester);
    expect(find.bySemanticsLabel('Step'), findsOneWidget);
  });

  testWidgets('the keyboard reaches a segment and Space selects it', (
    tester,
  ) async {
    await pumpStepControl(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(stepState(tester).step, WheelStep.hour);
  });

  testWidgets('Hebrew: its own copy, Hour at the right', (tester) async {
    await pumpStepControl(tester, locale: const Locale('he'));
    expect(find.text('צעד'), findsOneWidget);
    final xs = [for (final label in _he) _x(tester, label)];
    final rightToLeft = [...xs]..sort((a, b) => b.compareTo(a));
    expect(xs, orderedEquals(rightToLeft));
  });

  // 254 is the control's width on a 320 px phone; 286 is its width beside the
  // field on the narrowest tablet.
  for (final (screen, width) in const [(320.0, 254.0), (700.0, 286.0)]) {
    for (final (language, labels) in const [('en', _en), ('he', _he)]) {
      testWidgets('every label is whole at $screen / $width, $language', (
        tester,
      ) async {
        await pumpStepControl(
          tester,
          screen: screen,
          width: width,
          locale: Locale(language),
        );
        for (final label in labels) {
          expect(_cut(tester, label), isFalse, reason: label);
        }
      });
    }
  }

  testWidgets('large text on a 320 px phone: no overflow, full names', (
    tester,
  ) async {
    await pumpStepControl(tester, screen: 320, width: 254, textScale: 2);
    expect(tester.takeException(), isNull);
    for (final label in _en) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
  });
}
