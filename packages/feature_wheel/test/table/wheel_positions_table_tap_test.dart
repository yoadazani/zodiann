// ZOD-WHL-019: tapping a row of the positions table turns the wheel to that
// body. Targets are the literals of `kitResults()`.
import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/table_harness.dart';
import '../support/test_moment.dart';

const _half = Duration(milliseconds: 225);
const _full = Duration(milliseconds: 450);

const _kitLongitudes = <Body, double>{
  Body.sun: 227.05,
  Body.moon: 228.69,
  Body.mercury: 216.2,
  Body.venus: 202.8,
  Body.mars: 138.45,
  Body.jupiter: 143.6,
  Body.saturn: 3.75,
  Body.uranus: 61.97,
  Body.neptune: 359.7,
  Body.pluto: 302.87,
  Body.node: 326.32,
};

Finder _row(Body body) => find.byKey(ValueKey(body));

/// The row's own semantics node: the first `Semantics` inside it.
SemanticsNode _node(WidgetTester tester, Body body) => tester.getSemantics(
  find.descendant(of: _row(body), matching: find.byType(Semantics)).first,
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelPositionsTable)));

WheelState _state(WidgetTester tester) =>
    _container(tester).read(wheelStateProvider);

WheelController _controller(WidgetTester tester) =>
    _container(tester).read(wheelStateProvider.notifier);

double _pointer(WidgetTester tester) => _state(tester).pointerLongitude;

/// The frame that reads the target, then the snap's first frame.
Future<void> _afterTap(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// A tap with the system asking for reduced motion: one jump, no frames.
Future<void> _expectOneJump(WidgetTester tester) async {
  final seen = <double>[];
  _container(tester)
      .listen(wheelStateProvider, (_, next) => seen.add(next.pointerLongitude));
  await tester.tap(_row(Body.pluto));
  await tester.pump();
  expect(seen, [302.87]);
  expect(tester.binding.transientCallbackCount, 0);
}

void main() {
  testWidgets('a tap turns the wheel to the body in 450 ms', (tester) async {
    await pumpPositionsTable(tester, results: kitResults());
    await tester.tap(_row(Body.moon));
    await _afterTap(tester);
    await tester.pump(_half);
    expect(_pointer(tester), inExclusiveRange(228.69, 360));
    await tester.pump(_half);
    expect(_pointer(tester), 228.69);
    await tester.pump();
    expect(
      _node(tester, Body.moon),
      isSemantics(hasSelectedState: true, isSelected: true),
    );
    // The Sun is 1.64° away: it is not the selected one.
    expect(
      _node(tester, Body.sun),
      isNot(isSemantics(hasSelectedState: true, isSelected: true)),
    );
  });

  testWidgets('every row with a position turns to its body', (tester) async {
    await pumpPositionsTable(tester, results: kitResults());
    for (final body in Body.values) {
      await setTablePointer(tester, 0);
      await tester.tap(_row(body));
      await _afterTap(tester);
      await tester.pump(_full);
      expect(_pointer(tester), _kitLongitudes[body], reason: '$body');
    }
  });

  testWidgets('reduced motion jumps in one change', (tester) async {
    await pumpPositionsTable(
      tester,
      results: kitResults(),
      reducedMotion: true,
    );
    await _expectOneJump(tester);
  });

  testWidgets('iOS Reduce Motion jumps too', (tester) async {
    await pumpPositionsTable(
      tester,
      results: kitResults(),
      iosReduceMotion: true,
    );
    await _expectOneJump(tester);
  });

  testWidgets('a tap pauses playback', (tester) async {
    await pumpPositionsTable(tester, results: kitResults());
    _controller(tester).play();
    try {
      await tester.tap(_row(Body.mars));
      final moment = _state(tester).moment;
      await _afterTap(tester);
      expect(_state(tester).playing, isFalse);
      await tester.pump(_full);
      expect(_pointer(tester), 138.45);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_state(tester).moment, moment);
    } finally {
      _controller(tester).pause();
    }
  });

  testWidgets('aims at the paused moment, not the last drawn one', (
    tester,
  ) async {
    Map<Body, EphemerisResult> resultsAt(DateTime moment) => {
      Body.sun: at(moment == testMoment ? 100 : 113),
    };
    await pumpPositionsTable(tester, results: const {}, resultsAt: resultsAt);
    _controller(tester).play();
    try {
      // A playback step the table has not been rebuilt for.
      _controller(tester).stepBy(1);
      await tester.tap(_row(Body.sun));
      await _afterTap(tester);
      await tester.pump(_full);
      expect(_pointer(tester), 113);
    } finally {
      _controller(tester).pause();
    }
  });

  testWidgets('Enter and Space activate a row', (tester) async {
    await pumpPositionsTable(tester, results: kitResults());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab); // the Sun's row
    await tester.pump();
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await setTablePointer(tester, 0);
      await tester.sendKeyEvent(key);
      await _afterTap(tester);
      await tester.pump(_full);
      expect(_pointer(tester), 227.05, reason: key.keyLabel);
    }
  });

  testWidgets('a row is a button named for the turn', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPositionsTable(tester, results: kitResults());
    expect(
      _node(tester, Body.moon),
      isSemantics(
        label: 'Rotate wheel to Moon',
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('the Hebrew name', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPositionsTable(
      tester,
      results: kitResults(),
      locale: const Locale('he'),
    );
    expect(_node(tester, Body.moon), isSemantics(label: 'סיבוב הגלגל אל ירח'));
    handle.dispose();
  });

  testWidgets('a body with no position is not a button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPositionsTable(tester, results: kitResults()..remove(Body.moon));
    expect(
      _node(tester, Body.moon),
      isSemantics(isButton: false, hasTapAction: false),
    );
    await tester.tap(_row(Body.moon));
    await _afterTap(tester);
    await tester.pump(_full);
    expect(_pointer(tester), 0);
    handle.dispose();
  });
}
