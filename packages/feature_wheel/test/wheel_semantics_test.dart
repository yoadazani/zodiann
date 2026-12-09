// ZOD-WHL-013: the wheel's spoken label and value, and its four turn actions
// for a screen reader (WH-10, NFR-X2).
import 'dart:ui' show Tristate;

import 'package:astro_core/astro_core.dart' show SupportedDateRange, ZodiacSign;
import 'package:feature_wheel/feature_wheel.dart';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/drag_harness.dart';

const _wheel = Key('wheel-focus');
final _start = DateTime.utc(2026, 6, 1, 12);
const _day = Duration(days: 1);

Future<void> _pump(
  WidgetTester tester, {
  WheelDragMode mode = WheelDragMode.rotateWheel,
  double longitude = 100.5,
  Locale locale = const Locale('en'),
}) async {
  await pumpDragWheel(tester, locale: locale);
  containerOf(tester).read(wheelStateProvider.notifier)
    ..setDragMode(mode)
    ..setPointerLongitude(longitude)
    ..setMoment(_start);
  await tester.pump();
}

SemanticsNode _node(WidgetTester tester) =>
    tester.getSemantics(find.byKey(_wheel));

ZodiannLocalizations _l(Locale locale) => lookupZodiannLocalizations(locale);

/// The action ids by their label.
Map<String, int> _actions(WidgetTester tester) {
  final ids = _node(tester).getSemanticsData().customSemanticsActionIds ?? [];
  return {
    for (final id in ids) CustomSemanticsAction.getAction(id)!.label!: id,
  };
}

Future<void> _perform(WidgetTester tester, String label) async {
  final id = _actions(tester)[label];
  expect(id, isNotNull, reason: 'no action "$label"');
  final node = _node(tester);
  node.owner!.performAction(node.id, SemanticsAction.customAction, id);
  await tester.pump();
}

void main() {
  final en = _l(const Locale('en'));

  group('what is spoken', () {
    testWidgets('label, value and hint in rotate mode', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final data = _node(tester).getSemanticsData();
      expect(data.label, en.wheelSemanticsLabel);
      expect(data.value, en.wheelSemanticsValue('Cancer', 10, 30));
      expect(data.hint, en.wheelDragRotateHint);
      expect(data.hasAction(SemanticsAction.customAction), isTrue);
      expect(data.flagsCollection.isFocused, isNot(Tristate.none));
      handle.dispose();
    });

    testWidgets('the value follows the pointer', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .setPointerLongitude(359.25);
      await tester.pump();
      expect(
        _node(tester).getSemanticsData().value,
        en.wheelSemanticsValue('Pisces', 29, 15),
      );
      handle.dispose();
    });

    testWidgets('the hint follows the drag mode', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, mode: WheelDragMode.changeDate);
      final data = _node(tester).getSemanticsData();
      expect(data.hint, en.wheelDragChangeDateHint);
      expect(data.value, en.wheelSemanticsValue('Cancer', 10, 30));
      handle.dispose();
    });

    testWidgets('in Hebrew', (tester) async {
      final handle = tester.ensureSemantics();
      const locale = Locale('he');
      await _pump(tester, locale: locale);
      final he = _l(locale);
      final data = _node(tester).getSemanticsData();
      expect(data.label, he.wheelSemanticsLabel);
      expect(
        data.value,
        he.wheelSemanticsValue(he.signName(ZodiacSign.cancer), 10, 30),
      );
      expect(data.hint, he.wheelDragRotateHint);
      expect(_actions(tester).keys.toSet(), {
        he.wheelActionCcw1,
        he.wheelActionCcw10,
        he.wheelActionCw1,
        he.wheelActionCw10,
      }, reason: 'four distinct Hebrew actions');
      handle.dispose();
    });

    testWidgets('one node carries it all', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      _fireFocusRing(tester);
      await tester.pump();
      final matches = <SemanticsNode>[];
      void visit(SemanticsNode n) {
        if (n.label == en.wheelSemanticsLabel) matches.add(n);
        n.visitChildren((c) {
          visit(c);
          return true;
        });
      }

      var root = _node(tester);
      while (root.parent != null) {
        root = root.parent!;
      }
      visit(root);
      expect(matches, hasLength(1), reason: 'no second node from the canvas');
      expect(matches.single.childrenCount, 0, reason: 'nothing under it');
      handle.dispose();
    });
  });

  group('the four actions', () {
    testWidgets('four distinct English actions', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      expect(_actions(tester).keys.toSet(), {
        en.wheelActionCcw1,
        en.wheelActionCcw10,
        en.wheelActionCw1,
        en.wheelActionCw10,
      });
      handle.dispose();
    });

    for (final c in <(String, double)>[
      ('ccw1', 99.5),
      ('ccw10', 90.5),
      ('cw1', 101.5),
      ('cw10', 110.5),
    ]) {
      testWidgets('rotate mode, ${c.$1}', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester);
        final label = switch (c.$1) {
          'ccw1' => en.wheelActionCcw1,
          'ccw10' => en.wheelActionCcw10,
          'cw1' => en.wheelActionCw1,
          _ => en.wheelActionCw10,
        };
        await _perform(tester, label);
        expect(pointerLongitude(tester), c.$2);
        expect(wheelState(tester).moment, _start);
        final degreeMinute = _node(tester).getSemanticsData().value;
        expect(degreeMinute, contains('minute 30'));
        handle.dispose();
      });
    }

    testWidgets('change-date mode: ccw1 advances a day, cw10 goes back ten', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, mode: WheelDragMode.changeDate);
      await _perform(tester, en.wheelActionCcw1);
      expect(wheelState(tester).moment, _start.add(_day));
      await _perform(tester, en.wheelActionCw10);
      expect(wheelState(tester).moment, _start.add(_day).subtract(_day * 10));
      expect(pointerLongitude(tester), 100.5);
      handle.dispose();
    });

    testWidgets('change-date mode pauses playback', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, mode: WheelDragMode.changeDate);
      containerOf(tester).read(wheelStateProvider.notifier).play();
      await _perform(tester, en.wheelActionCcw1);
      expect(wheelState(tester).playing, isFalse);
      handle.dispose();
    });

    testWidgets('change-date mode clamps at the end of 2100', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, mode: WheelDragMode.changeDate);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .setMoment(SupportedDateRange.end);
      await tester.pump();
      await _perform(tester, en.wheelActionCcw10);
      expect(wheelState(tester).moment, SupportedDateRange.end);
      handle.dispose();
    });

    testWidgets('an action cancels a running snap', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, longitude: 0);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .snapTo(180, animate: true);
      await tester.pump(const Duration(milliseconds: 100));
      await _perform(tester, en.wheelActionCcw1);
      final after = pointerLongitude(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(pointerLongitude(tester), after);
      handle.dispose();
    });
  });
}

void _fireFocusRing(WidgetTester tester) {
  tester.widget<Focus>(find.byKey(_wheel)).focusNode!.requestFocus();
}
