// ZOD-WHL-022: a tapped crossing sets the time, turns the wheel and scrolls
// the page up to it.
import 'package:astro_core/astro_core.dart'
    show Body, Crossing, CrossingQuerySuccess;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/crossing_run_fakes.dart';
import '../support/crossings_harness.dart';

/// Row [i]: day [i] of 2026 at 05:36Z (07:36 shown), at degree 3 × [i].
Crossing _row(int i) => Crossing(
  timeUtc: DateTime.utc(2026, 1, 1, 5, 36).add(Duration(days: i)),
  body: i.isEven ? Body.sun : Body.mercury,
  degree: i * 3,
  retrograde: false,
);

String _date(int i) {
  final at = _row(i).timeUtc;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(at.day)}/${two(at.month)}/${at.year}';
}

WheelCrossingSearch _answering(List<Crossing> rows) =>
    searchOf((_) async => CrossingQuerySuccess(rows: rows, total: rows.length));

final _search = _answering([for (var i = 0; i < 100; i++) _row(i)]);

const _half = Duration(milliseconds: 225);
const _whole = Duration(milliseconds: 450);

Finder _rowText(int i) => find.descendant(
  of: find.byType(WheelCrossingResults),
  matching: find.textContaining(_date(i), findRichText: true),
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)));

WheelState _state(WidgetTester tester) =>
    _container(tester).read(wheelStateProvider);

/// The page is the outermost scroll view.
ScrollPosition _page(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

ScrollPosition _list(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(WheelCrossingResults),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

Future<void> _scrollPageTo(WidgetTester tester, double offset) async {
  _page(tester).jumpTo(offset);
  await tester.pumpAndSettle();
}

/// Scrolls the page so the panel's top sits just below the top bar.
Future<void> _showPanel(WidgetTester tester) => _scrollPageTo(
  tester,
  _page(tester).pixels +
      tester.getTopLeft(find.byType(WheelCrossingsPanel)).dy -
      64,
);

/// Taps row [i] and runs the two frames after which both animations started.
Future<void> _tapRow(WidgetTester tester, int i) async {
  await tester.tap(_rowText(i));
  await tester.pump();
  await tester.pump();
}

/// Row [i] as a screen reader has it: the merged node, not its parts.
FinderBase<SemanticsNode> _rowNode(int i) => find.semantics.byPredicate(
  (node) =>
      !node.isMergedIntoParent &&
      node.getSemanticsData().label.contains(_date(i)),
);

Finder get _timeInput => find.descendant(
  of: find.byType(WheelTimeField),
  matching: find.byType(EditableText),
);

String _timeText(WidgetTester tester) =>
    tester.widget<EditableText>(_timeInput).controller.text;

Future<void> _type(WidgetTester tester, Finder input, String text) async {
  await tester.ensureVisible(input);
  await tester.pumpAndSettle();
  await tester.tap(input);
  await tester.pump();
  await tester.enterText(input, text);
  await tester.pump();
}

void main() {
  for (final window in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('a row deep in the list sets the time, turns the wheel and '
        'brings it under the top bar at ${window.width}', (tester) async {
      final wheel = await pumpCrossingsPage(tester, _search, window: window);
      await _scrollPageTo(tester, 1500);
      final height =
          tester.getTopLeft(_rowText(1)).dy - tester.getTopLeft(_rowText(0)).dy;
      _list(tester).jumpTo(50 * height);
      await tester.pumpAndSettle();
      final listAt = _list(tester).pixels;

      await _tapRow(tester, 51);
      await tester.pump(_whole);

      expect(_state(tester).moment, _row(51).timeUtc);
      expect(_state(tester).pointerLongitude, 153);
      expect(tester.getTopLeft(find.byKey(wheel)).dy, closeTo(64, 0.5));
      expect(_page(tester).pixels, closeTo(300, 0.5));
      expect(_list(tester).pixels, listAt);
    });
  }

  testWidgets('the page scrolls over the time of the snap', (tester) async {
    await pumpCrossingsPage(tester, _search);
    await _scrollPageTo(tester, 1800);

    await _tapRow(tester, 5);
    await tester.pump(_half);

    expect(_page(tester).pixels, greaterThan(300));
    expect(_page(tester).pixels, lessThan(1800));
    await tester.pumpAndSettle();
  });

  testWidgets('a tap pauses playback and the time stays', (tester) async {
    await pumpCrossingsPage(tester, _search);
    await _scrollPageTo(tester, 1800);
    _container(tester).read(wheelStateProvider.notifier).play();
    await tester.pump(const Duration(milliseconds: 300));

    await _tapRow(tester, 5);
    await tester.pump(const Duration(milliseconds: 500));

    expect(_state(tester).playing, isFalse);
    expect(_state(tester).moment, _row(5).timeUtc);
  });

  for (final (name, android, ios) in [
    ('Remove animations', true, false),
    ('Reduce Motion', false, true),
  ]) {
    testWidgets('with $name the wheel and the page jump', (tester) async {
      await pumpCrossingsPage(
        tester,
        _search,
        reducedMotion: android,
        iosReduceMotion: ios,
      );
      await _scrollPageTo(tester, 1800);

      await _tapRow(tester, 5);

      expect(_state(tester).pointerLongitude, 15);
      expect(_page(tester).pixels, closeTo(300, 0.5));
      expect(tester.binding.transientCallbackCount, 0);
    });
  }

  testWidgets('a second row while the wheel turns wins', (tester) async {
    await pumpCrossingsPanel(tester, _search);

    await _tapRow(tester, 1);
    await tester.pump(_half);
    await _tapRow(tester, 3);
    await tester.pump(_whole);

    expect(_state(tester).moment, _row(3).timeUtc);
    expect(_state(tester).pointerLongitude, 9);
  });

  testWidgets('a touch while the page scrolls stops it and selects nothing', (
    tester,
  ) async {
    await pumpCrossingsPage(tester, _search);
    await _scrollPageTo(tester, 1800);
    await _tapRow(tester, 5);
    await tester.pump(_half);

    await tester.tapAt(tester.getCenter(_rowText(0)));
    await tester.pump();
    final stopped = _page(tester).pixels;
    await tester.pumpAndSettle();

    expect(_state(tester).moment, _row(5).timeUtc);
    expect(_state(tester).pointerLongitude, 15);
    expect(stopped, greaterThan(300));
    expect(stopped, lessThan(1800));
    expect(_page(tester).pixels, stopped);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejected text in the date field gives way to the row', (
    tester,
  ) async {
    await pumpCrossingsPage(tester, _search, withField: true);
    await _type(tester, _timeInput, '31/02/2026 12:00');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await _showPanel(tester);

    await _tapRow(tester, 0);
    await tester.pumpAndSettle();

    expect(_timeText(tester), '01/01/2026 07:36');
    expect(find.textContaining('Enter the date'), findsNothing);
  });

  testWidgets('a screen-reader tap leaves a focused time field first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpCrossingsPage(tester, _search, withField: true);
    await _type(tester, _timeInput, '15/03/2027 08:00');
    await _showPanel(tester);

    tester.semantics.tap(_rowNode(0));
    await tester.pumpAndSettle();

    expect(_state(tester).moment, _row(0).timeUtc);
    expect(_timeText(tester), '01/01/2026 07:36');
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>(),
      isNull,
    );
    semantics.dispose();
  });

  testWidgets('a screen-reader tap applies a typed From date first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpCrossingsPage(tester, _search);
    final from = find
        .descendant(
          of: find.byType(WheelCrossingFilters),
          matching: find.byType(EditableText),
        )
        .first;
    await _type(tester, from, '01/01/2026');
    await _showPanel(tester);

    tester.semantics.tap(_rowNode(0));
    await tester.pumpAndSettle();

    expect(_state(tester).crossingFilter.from, DateTime.utc(2026));
    expect(_state(tester).moment, _row(0).timeUtc);
    semantics.dispose();
  });

  testWidgets('with no wheel on the page the time and wheel are still set', (
    tester,
  ) async {
    await pumpCrossingsPanel(tester, _search);

    await _tapRow(tester, 2);
    await tester.pumpAndSettle();

    expect(_state(tester).moment, _row(2).timeUtc);
    expect(_state(tester).pointerLongitude, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the time set is the one the row shows', (tester) async {
    await pumpCrossingsPanel(
      tester,
      _answering([
        Crossing(
          timeUtc: DateTime.utc(2026, 11, 22, 5, 36, 59, 700),
          body: Body.sun,
          degree: 240,
          retrograde: false,
        ),
      ]),
    );

    await tester.tap(
      find.textContaining('22/11/2026', findRichText: true).last,
    );
    await tester.pumpAndSettle();

    expect(_state(tester).moment, DateTime.utc(2026, 11, 22, 5, 37));
  });
}
