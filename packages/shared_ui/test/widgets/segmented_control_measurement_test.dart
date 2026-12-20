// ZOD-UI-016: the segmented control measures its labels once per set of inputs
// (labels, style, text scale, direction, locale, room), not once per build, and
// measures again whenever one of those changes.
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_segmented_control.dart'
    show SegmentLabelMeasurer, ZodiannSegmentedMode;

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const _labels = ['Numbers', 'Dates', 'Date and time'];

Widget _control(List<String> labels, {String? value}) =>
    ZodiannSegmentedControl<String>(
      segments: [for (final l in labels) ZodiannSegment(value: l, label: l)],
      value: value ?? labels.first,
      onChanged: (_) {},
      semanticLabel: 'group',
    );

Future<void> _pump(
  WidgetTester tester,
  List<String> labels, {
  double width = 390,
  double scale = 1.0,
  bool hebrew = false,
  Locale? locale,
  TextDirection? direction,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await pumpInApp(
    tester,
    Builder(
      builder: (context) {
        final control = MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          // Always wrapped, so a new direction keeps the same State.
          child: Directionality(
            textDirection: direction ?? Directionality.of(context),
            child: _control(labels),
          ),
        );
        // Always wrapped, so a new locale keeps the same State.
        return Localizations.override(
          context: context,
          locale: locale ?? const Locale('en'),
          child: control,
        );
      },
    ),
    hebrew: hebrew,
  );
}

SegmentLabelMeasurer _measurer(WidgetTester tester) =>
    (tester.state(
          find.byType(ZodiannSegmentedControl<String>),
        ) as dynamic).measurer
        as SegmentLabelMeasurer;

ZodiannSegmentedMode _mode(WidgetTester tester) => ZodiannSegmentedMode.values
    .singleWhere((m) => find.byKey(ValueKey(m)).evaluate().isNotEmpty);

void main() {
  setUpAll(loadBundledFonts);

  group('the measurer', () {
    const style = TextStyle(fontSize: 14);
    SegmentLabelMeasurer fresh() => SegmentLabelMeasurer()
      ..use(
        style: style,
        direction: TextDirection.ltr,
        scaler: TextScaler.noScaling,
        locale: null,
      );

    testWidgets('lays a question out once, however often it is asked', (
      tester,
    ) async {
      final m = fresh();
      final first = m.of('Date and time', room: 80, maxLines: 2);
      expect(m.layouts, 2, reason: 'the room, and the unbounded word probe');
      final again = m.of('Date and time', room: 80, maxLines: 2);
      expect(m.layouts, 2);
      expect(again.height, first.height);
      expect(again.minIntrinsicWidth, first.minIntrinsicWidth);
    });

    // On a Galaxy A51 a label laid out in a room narrower than its longest
    // word reports a minIntrinsicWidth of the broken pieces (22.9 dp for
    // "System", whose unbroken width is 88.2 dp), so the control believed the
    // word fitted and broke it mid-word. The longest word is therefore taken
    // from a layout without a width limit, which has no forced break. The host
    // engine reports the right value either way, so this pins the mechanism.
    testWidgets('the longest word is measured without a width limit', (
      tester,
    ) async {
      final m = fresh();
      final word = m.of('System').minIntrinsicWidth;
      final before = m.layouts;
      final narrow = m.of('System', room: 20, maxLines: 2);
      expect(narrow.minIntrinsicWidth, word, reason: 'not the broken pieces');
      expect(
        m.layouts,
        before + 1,
        reason:
            'one layout in the room; the word came from the cached '
            'unbounded one',
      );
    });

    testWidgets('a word is measured without a limit once, for any room', (
      tester,
    ) async {
      final m = fresh();
      m.of('Date and time', room: 80, maxLines: 2);
      expect(m.layouts, 2, reason: 'the room, and the unbounded word probe');
      m.of('Date and time', room: 60, maxLines: 2);
      m.of('Date and time', room: 80);
      expect(m.layouts, 4, reason: 'only the two new rooms');
    });

    testWidgets('a different label, room or line limit is a new question', (
      tester,
    ) async {
      final m = fresh();
      m.of('Dates', room: 80, maxLines: 2);
      m.of('Date and time', room: 80, maxLines: 2);
      m.of('Dates', room: 60, maxLines: 2);
      m.of('Dates', room: 80);
      m.of('Dates');
      // Dates: room 80 and its word probe (2), Date and time (2), Dates in
      // room 60 (1) and with no line limit (1); unbounded Dates is the probe.
      expect(m.layouts, 6);
    });

    testWidgets('a changed style, scale, direction or locale starts over', (
      tester,
    ) async {
      final m = fresh();
      final narrow = m.of('Date and time').width;
      expect(m.layouts, 1);
      m.use(
        style: style,
        direction: TextDirection.ltr,
        scaler: TextScaler.noScaling,
        locale: null,
      );
      m.of('Date and time');
      expect(m.layouts, 1, reason: 'the same inputs keep the answers');
      m.use(
        style: style,
        direction: TextDirection.ltr,
        scaler: const TextScaler.linear(2),
        locale: null,
      );
      final wide = m.of('Date and time').width;
      expect(m.layouts, 2, reason: 'a new scale is measured');
      expect(wide, greaterThan(narrow * 1.9));
      m.use(
        style: style,
        direction: TextDirection.rtl,
        scaler: const TextScaler.linear(2),
        locale: null,
      );
      m.of('Date and time');
      expect(m.layouts, 3, reason: 'a new direction is measured');
      m.use(
        style: style,
        direction: TextDirection.rtl,
        scaler: const TextScaler.linear(2),
        locale: const Locale('he'),
      );
      m.of('Date and time');
      expect(m.layouts, 4, reason: 'a new locale is measured');
      m.use(
        style: style.copyWith(fontSize: 20),
        direction: TextDirection.rtl,
        scaler: const TextScaler.linear(2),
        locale: const Locale('he'),
      );
      m.of('Date and time');
      expect(m.layouts, 5, reason: 'a new style is measured');
    });

    testWidgets('keeps a bounded number of answers', (tester) async {
      final m = fresh();
      for (var i = 0; i < SegmentLabelMeasurer.maxEntries * 3; i++) {
        m.of('Date and time', room: 40.0 + i, maxLines: 2);
      }
      expect(m.entries, lessThanOrEqualTo(SegmentLabelMeasurer.maxEntries));
      // Still correct after the cache was emptied.
      final before = m.layouts;
      final h = m.of('Dates', room: 500, maxLines: 2).height;
      expect(m.layouts, before + 2, reason: 'the room and the word probe');
      expect(h, greaterThan(0));
    });
  });

  group('in the control', () {
    testWidgets('an identical rebuild and focus changes measure nothing', (
      tester,
    ) async {
      await _pump(tester, _labels, width: 320, scale: 2.0);
      expect(_mode(tester), ZodiannSegmentedMode.stacked);
      final m = _measurer(tester);
      final cold = m.layouts;
      expect(cold, greaterThan(0));

      await _pump(tester, _labels, width: 320, scale: 2.0);
      expect(m.layouts, cold, reason: 'the same widget again');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(m.layouts, cold, reason: 'focus moves rebuild the control');
    });

    testWidgets('a new width reuses the label widths', (tester) async {
      await _pump(tester, _labels);
      expect(_mode(tester), ZodiannSegmentedMode.oneLine);
      final m = _measurer(tester);
      final cold = m.layouts;
      await _pump(tester, _labels, width: 380);
      expect(_mode(tester), ZodiannSegmentedMode.oneLine);
      expect(m.layouts, cold, reason: 'one line needs only the label widths');
    });

    testWidgets('a new text scale is measured and the mode follows', (
      tester,
    ) async {
      await _pump(tester, _labels, width: 390);
      expect(_mode(tester), ZodiannSegmentedMode.oneLine);
      final m = _measurer(tester);
      final before = m.layouts;
      await _pump(tester, _labels, width: 320, scale: 2.0);
      expect(m.layouts, greaterThan(before));
      expect(_mode(tester), ZodiannSegmentedMode.stacked);
      final stacked = m.layouts;
      await _pump(tester, _labels, width: 390);
      expect(_mode(tester), ZodiannSegmentedMode.oneLine);
      expect(m.layouts, greaterThan(stacked));
    });

    testWidgets('a new label is measured and decides the mode', (tester) async {
      await _pump(tester, _labels, width: 320, scale: 1.5);
      final m = _measurer(tester);
      final mode = _mode(tester);
      final before = m.layouts;
      await _pump(
        tester,
        const ['Numbers', 'Dates', 'Date and time and then some more'],
        width: 320,
        scale: 1.5,
      );
      expect(m.layouts, greaterThan(before));
      expect(
        _mode(tester).index,
        greaterThanOrEqualTo(mode.index),
        reason: 'a longer label never needs less room',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new script is measured', (tester) async {
      await _pump(tester, _labels, width: 320, scale: 2.0);
      final m = _measurer(tester);
      final before = m.layouts;
      await _pump(tester, _labels, width: 320, scale: 2.0, hebrew: true);
      expect(m.layouts, greaterThan(before));
    });

    testWidgets('a new text direction alone is measured', (tester) async {
      await _pump(tester, _labels, width: 320, scale: 2.0);
      final m = _measurer(tester);
      final before = m.layouts;
      await _pump(
        tester,
        _labels,
        width: 320,
        scale: 2.0,
        direction: TextDirection.rtl,
      );
      expect(m.layouts, greaterThan(before));
    });

    testWidgets('a new locale is measured', (tester) async {
      await _pump(tester, _labels, width: 320, scale: 2.0);
      final m = _measurer(tester);
      final before = m.layouts;
      await _pump(
        tester,
        _labels,
        width: 320,
        scale: 2.0,
        locale: const Locale('he'),
      );
      expect(m.layouts, greaterThan(before));
    });

    testWidgets('a system font change measures again', (tester) async {
      await _pump(tester, _labels, width: 320, scale: 2.0);
      final m = _measurer(tester);
      final before = m.layouts;
      // The engine reports a font change on the system channel as a JSON map.
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.system.name,
        SystemChannels.system.codec.encodeMessage(<String, dynamic>{
          'type': 'fontsChange',
        }),
        (_) {},
      );
      await tester.pump();
      expect(m.layouts, greaterThan(before));
    });
  });
}
