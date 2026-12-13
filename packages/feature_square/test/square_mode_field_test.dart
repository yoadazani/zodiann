import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import 'support/square_harness.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareModeField)));

SquareController _notifier(WidgetTester tester) =>
    _container(tester).read(squareStateProvider.notifier);

SquareState _state(WidgetTester tester) =>
    _container(tester).read(squareStateProvider);

final _control = find.byType(ZodiannSegmentedControl<SquareMode>);

void main() {
  testWidgets('shows the label and the three modes in order (EN)', (
    tester,
  ) async {
    await pumpSquare(tester, const SquareModeField());
    expect(find.text('Mode'), findsOneWidget);
    final numbers = tester.getTopLeft(find.text('Numbers')).dx;
    final dates = tester.getTopLeft(find.text('Dates')).dx;
    final dateTime = tester.getTopLeft(find.text('Date and time')).dx;
    expect(numbers < dates && dates < dateTime, isTrue);
    expect(
      tester.widget<ZodiannSegmentedControl<SquareMode>>(_control).value,
      SquareMode.dates,
    );
  });

  testWidgets('shows the Hebrew strings, mirrored in RTL', (tester) async {
    await pumpSquare(
      tester,
      const SquareModeField(),
      locale: const Locale('he'),
    );
    expect(find.text('מצב'), findsOneWidget);
    final numbers = tester.getTopLeft(find.text('מספרים')).dx;
    final dates = tester.getTopLeft(find.text('תאריכים')).dx;
    final dateTime = tester.getTopLeft(find.text('תאריך ושעה')).dx;
    expect(numbers > dates && dates > dateTime, isTrue);
  });

  testWidgets('tapping another segment sets the mode; the selected one does '
      'nothing', (tester) async {
    await pumpSquare(tester, const SquareModeField());
    await tester.tap(find.text('Numbers'));
    await tester.pump();
    expect(_state(tester).mode, SquareMode.numbers);
    await tester.tap(find.text('Date and time'));
    await tester.pump();
    expect(_state(tester).mode, SquareMode.datetime);
    await tester.tap(find.text('Date and time'));
    await tester.pump();
    expect(_state(tester).mode, SquareMode.datetime);
  });

  testWidgets('a mode switch through the UI keeps the size and the cell', (
    tester,
  ) async {
    await pumpSquare(tester, const SquareModeField());
    _notifier(tester)
      ..setSize(21)
      ..select(300);
    await tester.pump();
    for (final label in ['Numbers', 'Date and time', 'Dates', 'Numbers']) {
      await tester.tap(find.text(label));
      await tester.pump();
      expect((_state(tester).size, _state(tester).selectedCell), (21, 300));
    }
  });

  testWidgets('larger to smaller and back does not crash; the selection is '
      'cleared, not restored', (tester) async {
    await pumpSquare(tester, const SquareModeField());
    _notifier(tester)
      ..setSize(21)
      ..select(300)
      ..setSize(9);
    await tester.pump();
    expect(_state(tester).selectedCell, isNull);
    _notifier(tester).setSize(21);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_state(tester).selectedCell, isNull);
    await tester.tap(find.text('Numbers'));
    await tester.pump();
    expect(_state(tester).mode, SquareMode.numbers);
  });

  testWidgets('a size or selection change does not rebuild the field', (
    tester,
  ) async {
    await pumpSquare(tester, const SquareModeField());
    final before = tester.widget(_control);
    _notifier(tester)
      ..setSize(21)
      ..select(5);
    await tester.pump();
    expect(identical(tester.widget(_control), before), isTrue);
    _notifier(tester).setMode(SquareMode.numbers);
    await tester.pump();
    expect(identical(tester.widget(_control), before), isFalse);
  });

  testWidgets('semantics: a named group of buttons, one selected', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpSquare(tester, const SquareModeField());
    expect(find.bySemanticsLabel('Mode'), findsWidgets);
    for (final (label, value) in [
      ('Numbers', SquareMode.numbers),
      ('Dates', SquareMode.dates),
      ('Date and time', SquareMode.datetime),
    ]) {
      final node = tester.getSemantics(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'ZodiannPressable',
          ),
        ),
      );
      expect(
        node,
        isSemantics(
          label: label,
          isButton: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      expect(
        node,
        value == SquareMode.dates
            ? isSemantics(isSelected: true)
            : isNot(isSemantics(hasSelectedState: true)),
      );
    }
    handle.dispose();
  });

  testWidgets('on a phone the control fills the field with tight segments; '
      'above it is content-wide', (tester) async {
    await pumpSquare(
      tester,
      const SizedBox(width: 358, child: SquareModeField()),
      size: const Size(390, 800),
    );
    expect(
      tester
          .widget<ZodiannSegmentedControl<SquareMode>>(_control)
          .tightSegments,
      isTrue,
    );
    expect(tester.getSize(_control).width, 358);

    await pumpSquare(
      tester,
      const SquareModeField(),
      size: const Size(1280, 800),
    );
    expect(
      tester
          .widget<ZodiannSegmentedControl<SquareMode>>(_control)
          .tightSegments,
      isFalse,
    );
    expect(tester.getSize(_control).width, lessThan(600));
  });

  testWidgets(
    "the label sits above the control's slot, the step label gap away",
    (tester) async {
      await pumpSquare(tester, const SquareModeField());
      final label = find.text('Mode');
      expect(
        tester.getTopLeft(_control).dy - tester.getBottomLeft(label).dy,
        ZodiannSize.stepLabelGap,
      );
      final theme = Theme.of(tester.element(label));
      final style = tester.widget<Text>(label).style!;
      final base = theme.extension<ZodiannTextStyles>()!.label;
      expect(style.fontSize, base.fontSize);
      expect(style.fontWeight, base.fontWeight);
      expect(style.color, theme.extension<ZodiannSurfaces>()!.text2);
      expect(tester.getSize(_control).height, 44);
    },
  );
}
