import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

List<Override> _overrides() =>
    squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12)), zone: _zone);

const _names = ['mode', 'anchor', 'size', 'cells', 'show', 'banner'];

Finder _item(String name) => find.byKey(ValueKey('square-controls-$name'));

/// Mounts the panel as the screen will: a view [view] wide, the panel inside
/// the screen's gutters.
Future<void> _pumpPanel(
  WidgetTester tester, {
  required double view,
  Locale locale = const Locale('en'),
  SquareMode mode = SquareMode.dates,
  ValueChanged<int>? onReveal,
}) async {
  final gutter = view < ZodiannBreakpoints.tablet
      ? ZodiannSpace.s4
      : ZodiannSpace.s6;
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: SizedBox(
        width: view - 2 * gutter,
        child: SquareControlsPanel(onReveal: onReveal),
      ),
    ),
    size: Size(view, 4000),
    locale: locale,
    overrides: _overrides(),
  );
  _controller(tester)
    ..setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone))
    ..setMode(mode);
  await tester.pumpAndSettle();
}

SquareController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareControlsPanel)))
        .read(squareStateProvider.notifier);

/// The names of the items on each line, top to bottom.
List<List<String>> _lines(WidgetTester tester) {
  final lines = <double, List<String>>{};
  for (final name in _names) {
    if (_item(name).evaluate().isEmpty) continue;
    lines.putIfAbsent(tester.getRect(_item(name)).bottom, () => []).add(name);
  }
  return [for (final y in lines.keys.toList()..sort()) lines[y]!];
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('arrange gets Size and Cells as separate parts', (tester) async {
    await pumpSquare(
      tester,
      SquareSizeField(
        arrange: (size, cells) =>
            Column(mainAxisSize: MainAxisSize.min, children: [cells, size]),
      ),
      overrides: _overrides(),
    );
    final cells = tester.getTopLeft(find.byType(ZodiannTextField)).dy;
    final size = tester
        .getTopLeft(find.byType(ZodiannSegmentedControl<SquareSizeChoice>))
        .dy;
    expect(cells, lessThan(size));
  });

  testWidgets('arrange gets the button, and no button in numbers mode', (
    tester,
  ) async {
    Widget? got;
    await pumpSquare(
      tester,
      SquareShowTodayButton(
        arrange: (button, banner) {
          got = button;
          return button ?? const SizedBox.shrink();
        },
      ),
      overrides: _overrides(),
    );
    expect(got, isNotNull);
    ProviderScope.containerOf(
      tester.element(find.byType(SquareShowTodayButton)),
    ).read(squareStateProvider.notifier).setMode(SquareMode.numbers);
    await tester.pump();
    expect(got, isNull);
  });

  testWidgets('the rows break as the screenshots draw them', (tester) async {
    await _pumpPanel(tester, view: 1440);
    expect(_lines(tester), [
      ['mode', 'anchor', 'size', 'cells', 'show'],
    ]);
    await _pumpPanel(tester, view: 1194);
    expect(_lines(tester), [
      ['mode', 'anchor', 'size'],
      ['cells', 'show'],
    ]);
    await _pumpPanel(tester, view: 834, mode: SquareMode.numbers);
    expect(_lines(tester), [
      ['mode', 'size', 'cells'],
    ]);
    await _pumpPanel(tester, view: 390, mode: SquareMode.datetime);
    expect(_lines(tester), [
      ['mode'],
      ['anchor'],
      ['size'],
      ['cells'],
      ['show'],
    ]);
  });

  testWidgets('the labels and the drawn boxes line up', (tester) async {
    await _pumpPanel(tester, view: 1440);
    final labelTops = [
      for (final label in ['Mode', 'Anchor', 'Size', 'Cells'])
        tester.getTopLeft(find.text(label)).dy,
    ];
    for (final top in labelTops) {
      expect(top, moreOrLessEquals(labelTops.first, epsilon: 0.5));
    }
    final centres = [
      tester.getCenter(find.text('Dates')).dy,
      tester.getCenter(find.byType(EditableText).first).dy,
      tester.getCenter(find.text('Anchor to today')).dy,
      tester.getCenter(find.text('13×13')).dy,
      tester.getCenter(find.byType(EditableText).last).dy,
      tester.getCenter(find.text('Show up to today')).dy,
    ];
    for (final centre in centres) {
      expect(centre, moreOrLessEquals(centres.first, epsilon: 1));
    }
  });

  testWidgets('the row has the kit gaps and padding', (tester) async {
    await _pumpPanel(tester, view: 1440);
    final panel = tester.getRect(find.byType(ZodiannPanel));
    final mode = tester.getRect(_item('mode'));
    final anchor = tester.getRect(_item('anchor'));
    expect(anchor.left - mode.right, ZodiannSpace.s6);
    // Panel padding sits inside the 1 px border.
    expect(mode.left - panel.left, ZodiannSize.hairline + ZodiannSpace.s5);
    await _pumpPanel(tester, view: 1440, mode: SquareMode.numbers);
    expect(
      tester.getRect(_item('size')).left - tester.getRect(_item('mode')).right,
      ZodiannSpace.s6,
    );
  });

  testWidgets('anchor and Show up to are there in date modes only', (
    tester,
  ) async {
    for (final (mode, label) in [
      (SquareMode.numbers, null),
      (SquareMode.dates, 'Show up to today'),
      (SquareMode.datetime, 'Show up to now'),
    ]) {
      await _pumpPanel(tester, view: 1440, mode: mode);
      final shown = label == null ? findsNothing : findsOneWidget;
      expect(_item('anchor'), shown, reason: mode.name);
      expect(_item('show'), shown, reason: mode.name);
      if (label != null) expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('the summary row is under the controls and reads as one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpPanel(tester, view: 1440);
    final summary = find.byType(SquareCellsSummary);
    expect(find.text('289 cells, 17 × 17'), findsOneWidget);
    expect(
      tester.getTopLeft(summary).dy,
      greaterThan(tester.getRect(_item('mode')).bottom),
    );
    var node = tester.getSemantics(find.text('Cell 209'));
    while (node.isMergedIntoParent) {
      node = node.parent!;
    }
    expect(node.getSemanticsData().label, 'Today\nCell 209');
    handle.dispose();
  });

  testWidgets('a typed count is applied by a tap outside, not by one on Size', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).selectCustomSize();
    await tester.pump();
    final cells = find.byType(EditableText).last;
    await tester.enterText(cells, '290');
    await tester.tap(find.text('Custom'));
    await tester.pump();
    expect(tester.widget<EditableText>(cells).focusNode.hasFocus, isTrue);
    expect(find.text('289 cells, 17 × 17'), findsOneWidget);
    await tester.tap(find.text('Mode'));
    await tester.pump();
    expect(find.text('361 cells, 19 × 19'), findsOneWidget);
  });

  testWidgets('the row and the summary have the kit padding and rule', (
    tester,
  ) async {
    for (final (view, side) in [
      (1194.0, ZodiannSpace.s5),
      (390.0, ZodiannSpace.s4),
    ]) {
      await _pumpPanel(tester, view: view);
      final panel = tester.getRect(find.byType(ZodiannPanel));
      final rule = tester.getRect(
        find.byKey(const ValueKey('square-controls-rule')),
      );
      final mode = tester.getRect(_item('mode'));
      final show = tester.getRect(_item('show'));
      final count = tester.getRect(find.byType(SquareCellsSummary));
      final tag = tester.getRect(find.byType(ZodiannTag));
      expect(mode.top - panel.top, ZodiannSize.hairline + ZodiannSpace.s4);
      expect(mode.left - panel.left, ZodiannSize.hairline + side);
      final second = view < ZodiannBreakpoints.tablet ? 'anchor' : 'cells';
      expect(tester.getRect(_item(second)).top - mode.bottom, ZodiannSpace.s4);
      expect(rule.top - show.bottom, ZodiannSpace.s4);
      expect(rule.height, ZodiannSize.hairline);
      expect(rule.width, panel.width - 2 * ZodiannSize.hairline);
      expect(count.left - panel.left, ZodiannSize.hairline + side);
      expect(tag.left - count.right, ZodiannSpace.s5);
      expect(tag.top - rule.bottom, ZodiannSize.summaryRowPaddingBlock);
      expect(
        panel.bottom - ZodiannSize.hairline - tag.bottom,
        ZodiannSize.summaryRowPaddingBlock,
      );
    }
  });

  testWidgets('phone: full-width button, 92 wide Cells input at the start', (
    tester,
  ) async {
    for (final locale in const [Locale('en'), Locale('he')]) {
      await _pumpPanel(tester, view: 390, locale: locale);
      final line = tester.getRect(_item('mode'));
      final button = tester.getRect(
        find.descendant(
          of: _item('show'),
          matching: find.byType(ZodiannButton),
        ),
      );
      final box = tester.getRect(find.byKey(ZodiannTextField.inputBoxKey).last);
      expect(button.width, line.width);
      expect(box.width, 92);
      if (locale.languageCode == 'he') {
        expect(box.right, line.right);
      } else {
        expect(box.left, line.left);
      }
    }
  });

  testWidgets('a press on "Show up to today" reveals today\'s cell', (
    tester,
  ) async {
    int? revealed;
    await _pumpPanel(tester, view: 1440, onReveal: (c) => revealed = c);
    await tester.tap(find.text('Show up to today'));
    await tester.pump();
    expect(revealed, 209);
  });

  testWidgets('the message takes its own line and the button stays', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
    await tester.pump();
    final before = tester.getRect(_item('show'));
    await tester.tap(find.text('Show up to today'));
    await tester.pump();
    expect(tester.getRect(_item('show')), before);
    final banner = tester.getRect(_item('banner'));
    expect(banner.top, greaterThan(before.bottom));
    expect(banner.left, tester.getRect(_item('mode')).left);
  });

  /// Nothing overflows, no two items overlap, and each is inside the panel.
  void expectTidy(WidgetTester tester, String reason) {
    expect(tester.takeException(), isNull, reason: reason);
    final panel = tester.getRect(find.byType(ZodiannPanel));
    final rects = [
      for (final name in _names)
        if (_item(name).evaluate().isNotEmpty) tester.getRect(_item(name)),
    ];
    for (var i = 0; i < rects.length; i++) {
      expect(panel.expandToInclude(rects[i]), panel, reason: reason);
      for (var j = i + 1; j < rects.length; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse, reason: reason);
      }
    }
  }

  testWidgets('wraps without overlap at every width, mode, language and '
      'text size, with the error and the message showing', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final scale in [1.0, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      // Large text only at the phone widths, where room is short; every width
      // at both scales costs the suite time it does not have.
      for (final view in [
        320.0,
        390.0,
        if (scale == 1) ...[700.0, 834.0, 1100.0, 1194.0, 1440.0],
      ]) {
        for (final locale in const [Locale('en'), Locale('he')]) {
          for (final mode in SquareMode.values) {
            final reason = '$view $scale $locale ${mode.name}';
            await _pumpPanel(tester, view: view, locale: locale, mode: mode);
            expectTidy(tester, reason);
            final controller = _controller(tester);
            controller.selectCustomSize();
            await tester.pump();
            await tester.enterText(find.byType(EditableText).last, '2');
            await tester.testTextInput.receiveAction(TextInputAction.done);
            if (mode != SquareMode.numbers) {
              controller.setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
              await tester.pump();
              await tester.tap(
                find.descendant(
                  of: _item('show'),
                  matching: find.byType(ZodiannButton),
                ),
              );
              await tester.pumpAndSettle();
              expect(_item('banner'), findsOneWidget, reason: reason);
            }
            await tester.pumpAndSettle();
            expectTidy(tester, '$reason, error and message');
          }
        }
      }
    }
  });

  testWidgets('L-4: the row runs from the right in Hebrew', (tester) async {
    for (final (locale, rtl) in [
      (const Locale('en'), false),
      (const Locale('he'), true),
    ]) {
      await _pumpPanel(tester, view: 1440, locale: locale);
      final xs = [
        for (final name in ['mode', 'anchor', 'size', 'cells', 'show'])
          tester.getCenter(_item(name)).dx,
      ];
      final expected = [...xs]..sort();
      expect(
        xs,
        rtl ? expected.reversed.toList() : expected,
        reason: '$locale',
      );
    }
  });

  testWidgets('a mode round trip keeps the Cells field and its error', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).selectCustomSize();
    await tester.pump();
    await tester.enterText(find.byType(EditableText).last, '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final state = tester.state(find.byType(EditableText).last);
    for (final mode in [SquareMode.numbers, SquareMode.dates]) {
      _controller(tester).setMode(mode);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(EditableText).last), same(state));
      expect(
        find.textContaining('Enter a whole number of cells'),
        findsOneWidget,
      );
    }
  });

  testWidgets('an anchor error takes its own line and drags nothing down', (
    tester,
  ) async {
    for (final view in [1440.0, 834.0]) {
      await _pumpPanel(tester, view: view);
      final mode = tester.getRect(_item('mode'));
      final field = tester.state(find.byType(EditableText).first);
      await tester.enterText(find.byType(EditableText).first, '15/0');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(tester.getRect(_item('mode')), mode, reason: '$view');
      expect(_lines(tester).where((line) => line.contains('anchor')).single, [
        'anchor',
      ], reason: '$view');
      expect(tester.state(find.byType(EditableText).first), same(field));
      expect(find.text('15/0'), findsOneWidget);
    }
  });

  testWidgets('the anchor button stays level with its box, error or not', (
    tester,
  ) async {
    for (final view in [390.0, 834.0, 1440.0]) {
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        await _pumpPanel(tester, view: view, mode: mode);
        for (final invalid in [false, true]) {
          if (invalid) {
            await tester.enterText(find.byType(EditableText).first, '15/0');
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await tester.pumpAndSettle();
          }
          final box = tester.getRect(
            find.descendant(
              of: find.byType(SquareAnchorField),
              matching: find.byKey(ZodiannTextField.inputBoxKey),
            ),
          );
          final button = tester.getRect(
            find.descendant(
              of: find.byType(SquareAnchorField),
              matching: find.byType(ZodiannButton),
            ),
          );
          expect(
            button.center.dy,
            box.center.dy,
            reason: '$view ${mode.name} invalid $invalid',
          );
        }
      }
    }
  });
}
