// ZOD-WHL-012: the wheel's arrow keys (WH-10): focus, one degree per press,
// ten with Shift, by the selected drag mode.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/drag_harness.dart';

const _wheelFocus = Key('wheel-focus');
final _start = DateTime.utc(2026, 6, 1, 12);
const _day = Duration(days: 1);

FocusNode _node(WidgetTester tester) =>
    tester.widget<Focus>(find.byKey(_wheelFocus)).focusNode!;

Future<void> _focusWheel(WidgetTester tester) async {
  _node(tester).requestFocus();
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester, {
  WheelDragMode mode = WheelDragMode.rotateWheel,
  double longitude = 100.5,
  Locale locale = const Locale('en'),
  bool withField = false,
  bool withBar = false,
  void Function(KeyEvent event)? onUnhandled,
}) async {
  await pumpDragWheel(
    tester,
    locale: locale,
    wrap: (screen) => Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) {
        onUnhandled?.call(event);
        return KeyEventResult.ignored;
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 700, height: 720, child: screen),
          if (withBar) const SizedBox(width: 700, child: WheelDragModeBar()),
          if (withField) const SizedBox(width: 700, child: WheelTimeField()),
        ],
      ),
    ),
  );
  containerOf(tester).read(wheelStateProvider.notifier)
    ..setDragMode(mode)
    ..setPointerLongitude(longitude)
    ..setMoment(_start);
  await tester.pump();
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
  String platform = 'linux',
}) async {
  if (shift) {
    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: platform,
    );
  }
  await tester.sendKeyEvent(key, platform: platform);
  if (shift) {
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.shiftLeft,
      platform: platform,
    );
  }
  await tester.pump();
}

void main() {
  group('focus', () {
    testWidgets('Tab puts keyboard focus on the wheel', (tester) async {
      await _pump(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_node(tester).hasPrimaryFocus, isTrue);
    });

    testWidgets('a mouse press inside the wheel focuses it', (tester) async {
      await _pump(tester);
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(
        pointAt(g, 45, 0.6),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.up();
      await tester.pump();
      expect(_node(tester).hasPrimaryFocus, isTrue);
    });

    testWidgets('a mouse press outside the wheel does not', (tester) async {
      await _pump(tester);
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(
        g.center + Offset(g.radius * 2, 0),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.up();
      await tester.pump();
      expect(_node(tester).hasPrimaryFocus, isFalse);
    });

    testWidgets('a touch does not focus the wheel', (tester) async {
      await _pump(tester, withField: true);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 45, 0.6));
      await gesture.up();
      await tester.pump();
      expect(_node(tester).hasPrimaryFocus, isFalse);
    });

    testWidgets('in change-date mode a mouse press applies typed text, then '
        'focuses the wheel', (tester) async {
      await _pump(tester, mode: WheelDragMode.changeDate, withField: true);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '10/06/2026 12:00');
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(
        pointAt(g, 45, 0.6),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.up();
      await tester.pump();
      expect(wheelState(tester).moment, DateTime.utc(2026, 6, 10, 12));
      expect(_node(tester).hasPrimaryFocus, isTrue);
    });
  });

  group('rotate mode', () {
    testWidgets('Left lowers the longitude by exactly 1, Right raises it', (
      tester,
    ) async {
      await _pump(tester);
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(pointerLongitude(tester), 99.5);
      await _press(tester, LogicalKeyboardKey.arrowRight);
      await _press(tester, LogicalKeyboardKey.arrowRight);
      expect(pointerLongitude(tester), 101.5);
    });

    testWidgets('Shift moves ten', (tester) async {
      await _pump(tester);
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft, shift: true);
      expect(pointerLongitude(tester), 90.5);
      await _press(tester, LogicalKeyboardKey.arrowRight, shift: true);
      expect(pointerLongitude(tester), 100.5);
    });

    testWidgets('holding the key repeats the step', (tester) async {
      await _pump(tester);
      await _focusWheel(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(pointerLongitude(tester), 97.5);
    });

    testWidgets('Hebrew does not mirror the keys', (tester) async {
      await _pump(tester, locale: const Locale('he'));
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(pointerLongitude(tester), 99.5);
    });

    for (final platform in ['android', 'windows', 'linux', 'macos']) {
      testWidgets('the same on $platform', (tester) async {
        await _pump(tester);
        await _focusWheel(tester);
        await _press(
          tester,
          LogicalKeyboardKey.arrowLeft,
          shift: true,
          platform: platform,
        );
        expect(pointerLongitude(tester), 90.5);
      });
    }
  });

  group('change-date mode', () {
    testWidgets('Left advances one day, Shift+Right goes back ten', (
      tester,
    ) async {
      await _pump(tester, mode: WheelDragMode.changeDate);
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(wheelState(tester).moment, _start.add(_day));
      await _press(tester, LogicalKeyboardKey.arrowRight, shift: true);
      expect(wheelState(tester).moment, _start.add(_day).subtract(_day * 10));
      expect(pointerLongitude(tester), 100.5);
    });

    testWidgets('pauses a playing wheel', (tester) async {
      await _pump(tester, mode: WheelDragMode.changeDate);
      containerOf(tester).read(wheelStateProvider.notifier).play();
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(wheelState(tester).playing, isFalse);
    });

    testWidgets('a mode switch applies once the wheel is focused again', (
      tester,
    ) async {
      await _pump(tester);
      await _focusWheel(tester);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .setDragMode(WheelDragMode.changeDate);
      await tester.pump();
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(wheelState(tester).moment, _start.add(_day));
      expect(pointerLongitude(tester), 100.5);
    });
  });

  group('keys the wheel does not take', () {
    testWidgets('Up, Down and modified arrows change nothing and bubble', (
      tester,
    ) async {
      final seen = <LogicalKeyboardKey>[];
      await _pump(
        tester,
        onUnhandled: (e) {
          if (e is KeyDownEvent) seen.add(e.logicalKey);
        },
      );
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      for (final modifier in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.metaLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
      }
      expect(pointerLongitude(tester), 100.5);
      expect(seen.where((k) => k == LogicalKeyboardKey.arrowLeft).length, 3);
      expect(seen, contains(LogicalKeyboardKey.arrowUp));
    });

    testWidgets('a handled arrow does not bubble', (tester) async {
      final seen = <LogicalKeyboardKey>[];
      await _pump(
        tester,
        onUnhandled: (e) {
          if (e is KeyDownEvent) seen.add(e.logicalKey);
        },
      );
      await _focusWheel(tester);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(seen.where((k) => k == LogicalKeyboardKey.arrowLeft), isEmpty);
    });

    testWidgets('a focused date field keeps its arrows', (tester) async {
      await _pump(tester, withField: true);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(pointerLongitude(tester), 100.5);
    });

    testWidgets('a focused mode bar keeps its arrows', (tester) async {
      await _pump(tester, withBar: true);
      await _focusWheel(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_node(tester).hasPrimaryFocus, isFalse);
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(pointerLongitude(tester), 100.5);
      expect(wheelState(tester).moment, _start);
    });
  });
}
