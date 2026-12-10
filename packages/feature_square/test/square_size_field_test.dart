import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_ui/shared_ui.dart';

import 'support/square_harness.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareSizeField)));

SquareController _notifier(WidgetTester tester) =>
    _container(tester).read(squareStateProvider.notifier);

SquareState _state(WidgetTester tester) =>
    _container(tester).read(squareStateProvider);

final _control = find.byType(ZodiannSegmentedControl<SquareSizeChoice>);
final _cells = find.byType(EditableText);

SquareSizeChoice _shown(WidgetTester tester) =>
    tester.widget<ZodiannSegmentedControl<SquareSizeChoice>>(_control).value;

String _text(WidgetTester tester) =>
    tester.widget<EditableText>(_cells).controller.text;

bool _enabled(WidgetTester tester) =>
    tester.widget<ZodiannTextField>(find.byType(ZodiannTextField)).enabled;

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 800),
  Locale locale = const Locale('en'),
}) => pumpSquare(
  tester,
  Column(children: const [SquareSizeField(), SquareCellsSummary()]),
  size: size,
  locale: locale,
);

/// Types [text] into the Cells field and presses Enter.
Future<void> _enter(WidgetTester tester, String text) async {
  await tester.tap(_cells);
  await tester.enterText(_cells, text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

final _error = find.textContaining('Enter a whole number of cells');

void main() {
  group('layout', () {
    testWidgets(
      'shows the label, five segments in order, and the Cells field',
      (tester) async {
        await _pump(tester);
        expect(find.text('Size'), findsOneWidget);
        expect(find.text('Cells'), findsOneWidget);
        final xs = [
          for (final t in ['9×9', '13×13', '17×17', '21×21', 'Custom'])
            tester.getTopLeft(find.text(t)).dx,
        ];
        expect(xs, [...xs]..sort());
        expect(_shown(tester), SquareSizeChoice.s17);
        expect(_text(tester), '289');
        expect(_enabled(tester), isFalse);
      },
    );

    testWidgets('the control is labelled "Size" for screen readers', (
      tester,
    ) async {
      await _pump(tester);
      expect(
        tester
            .widget<ZodiannSegmentedControl<SquareSizeChoice>>(_control)
            .semanticLabel,
        'Size',
      );
    });

    testWidgets('Hebrew: labels, mirrored order, numerals left to right', (
      tester,
    ) async {
      await _pump(tester, locale: const Locale('he'));
      expect(find.text('גודל'), findsOneWidget);
      expect(find.text('תאים'), findsWidgets);
      expect(find.text('9×9'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('9×9')).dx >
            tester.getTopLeft(find.text('מותאם')).dx,
        isTrue,
      );
      expect(find.text('289 תאים, 17 × 17'), findsOneWidget);
    });

    testWidgets('320 dp wide at text scale 2.0: no overflow, all on screen', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, size: const Size(320, 800));
      expect(tester.takeException(), isNull);
      expect(find.text('Size'), findsOneWidget);
      expect(find.text('Cells'), findsOneWidget);
      for (final f in [_control, find.byType(ZodiannTextField)]) {
        final r = tester.getRect(f);
        expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$r');
      }
    });
  });

  group('presets and Custom', () {
    testWidgets('a preset sets the size and the disabled field shows it', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('13×13'));
      await tester.pump();
      expect(_state(tester).size, 13);
      expect(_state(tester).customSize, isFalse);
      expect(_enabled(tester), isFalse);
      expect(_text(tester), '169');
      expect(find.text('169 cells, 13 × 13'), findsOneWidget);
    });

    testWidgets('Custom unlocks the field and keeps its value', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      expect(_state(tester).customSize, isTrue);
      expect(_state(tester).size, 17);
      expect(_shown(tester), SquareSizeChoice.custom);
      expect(_enabled(tester), isTrue);
      expect(_text(tester), '289');
    });

    testWidgets('a loaded non-preset size shows Custom with the field on', (
      tester,
    ) async {
      await _pump(tester);
      _notifier(tester).setSize(19);
      await tester.pump();
      expect(_state(tester).customSize, isFalse);
      expect(_shown(tester), SquareSizeChoice.custom);
      expect(_enabled(tester), isTrue);
      expect(_text(tester), '361');
      await tester.tap(find.text('21×21'));
      await tester.pump();
      expect(_enabled(tester), isFalse);
      expect(_text(tester), '441');
    });

    testWidgets('a mode switch keeps the size and the Custom choice', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '290');
      _notifier(tester).setMode(SquareMode.numbers);
      await tester.pump();
      expect(_state(tester).size, 19);
      expect(_shown(tester), SquareSizeChoice.custom);
    });
  });

  group('typing a custom count', () {
    testWidgets('290 becomes 19 x 19, shows 361 and "361 cells, 19 × 19"', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '290');
      expect(_state(tester).size, 19);
      expect(_text(tester), '361');
      expect(find.text('361 cells, 19 × 19'), findsOneWidget);
      expect(_error, findsNothing);
    });

    testWidgets('3721 gives 61 x 61 with a grouped summary', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '3721');
      expect(_state(tester).size, 61);
      expect(find.text('3,721 cells, 61 × 61'), findsOneWidget);
    });

    testWidgets('3722 is rejected with the message; 3721 then clears it', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '3722');
      expect(_error, findsOneWidget);
      expect(_state(tester).size, 17);
      expect(_text(tester), '3722');
      await _enter(tester, '3721');
      expect(_error, findsNothing);
      expect(_state(tester).size, 61);
    });

    testWidgets('every invalid entry shows the message and keeps the size', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      for (final text in [
        '',
        '-5',
        '12.5',
        '1,089',
        'abc',
        '8',
        '3722',
        '9' * 30,
      ]) {
        await _enter(tester, text);
        expect(_error, findsOneWidget, reason: '"$text"');
        expect(_state(tester).size, 17, reason: '"$text"');
        expect(tester.takeException(), isNull, reason: '"$text"');
      }
    });

    testWidgets('the error has room: wide, and at 320 dp with text scale 2.0', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final (size, scale) in [
        (const Size(1200, 800), 1.0),
        (const Size(320, 800), 2.0),
      ]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await _pump(tester, size: size);
        await tester.tap(find.text('Custom'));
        await tester.pump();
        await _enter(tester, '3722');
        final box = tester.getRect(_error);
        expect(
          box.width > 200 || box.width >= size.width - 64,
          isTrue,
          reason: '$size: the error is only ${box.width} dp wide',
        );
        expect(
          box.height <
              10 * 12 * 1.5 * scale, // ten lines: the test font is wide
          isTrue,
          reason: '$size: the error is ${box.height} dp tall',
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a rejected entry keeps its error through a blur', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '8');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(_error, findsOneWidget);
      expect(_text(tester), '8');
      expect(_state(tester).size, 17);
    });

    testWidgets('a preset count typed in Custom stays on Custom', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '81');
      expect(_state(tester).size, 9);
      expect(_shown(tester), SquareSizeChoice.custom);
    });

    testWidgets('typing one key at a time keeps the selection until Enter', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      _notifier(tester).select(280);
      await tester.tap(_cells);
      for (final prefix in ['2', '29', '290']) {
        await tester.enterText(_cells, prefix);
        await tester.pump();
        expect(_state(tester).size, 17, reason: prefix);
        expect(_state(tester).selectedCell, 280, reason: prefix);
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_state(tester).size, 19);
      expect(_state(tester).selectedCell, 280);
    });

    testWidgets('leaving the field applies a valid value', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await tester.tap(_cells);
      await tester.enterText(_cells, '290');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(_state(tester).size, 19);
      expect(_text(tester), '361');
    });

    testWidgets('a preset tapped while the field holds typed text wins', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await tester.tap(_cells);
      await tester.enterText(_cells, '290');
      await tester.tap(find.text('13×13'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_state(tester).size, 13);
      expect(_state(tester).customSize, isFalse);
      expect(_text(tester), '169');
      expect(_error, findsNothing);
    });

    testWidgets('choosing a preset after an error clears the message', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Custom'));
      await tester.pump();
      await _enter(tester, '8');
      await tester.tap(find.text('21×21'));
      await tester.pumpAndSettle();
      expect(_error, findsNothing);
      expect(_text(tester), '441');
    });

    testWidgets('a change made elsewhere updates the text when not editing', (
      tester,
    ) async {
      await _pump(tester);
      _notifier(tester).setCustomCells(100);
      await tester.pump();
      expect(_text(tester), '121');
    });
  });
}
