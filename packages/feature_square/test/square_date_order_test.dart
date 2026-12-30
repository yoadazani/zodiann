// ZOD-L10-010: the square's dates follow the one date-format rule (L-12): cell
// text, the long date, the screen-reader labels, the anchor field, and the
// label cache that must not carry cells across an order change.
import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart' show DebugSemanticsDumpOrder;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode, formatCellNumber;
import 'package:shared_ui/shared_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

final _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final _zone = FixedOffsetTimeZone(0);

void main() {
  setUpAll(loadCellFonts);

  group('cell text', () {
    SquareCellLabel label(SquareMode mode, int n, {required bool monthFirst}) =>
        squareCellLabel(
          mode: mode,
          anchor: _anchor,
          n: n,
          stepHours: 4,
          zone: _zone,
          monthFirst: monthFirst,
        );

    test(
      'dates: 4 January 2022 is 4.1.22 day-first and 1.4.22 month-first',
      () {
        expect(label(SquareMode.dates, 1, monthFirst: false).primary, '4.1.22');
        expect(label(SquareMode.dates, 1, monthFirst: true).primary, '1.4.22');
        expect(label(SquareMode.dates, 2, monthFirst: true).primary, '1.5.22');
      },
    );
    test('date and time: only the date line swaps', () {
      final l = label(SquareMode.datetime, 2, monthFirst: true);
      expect(l.primary, '1.4.22');
      expect(l.secondary, '04:00');
    });
    test('numbers are untouched', () {
      expect(
        label(SquareMode.numbers, 1771, monthFirst: true).primary,
        '1,771',
      );
    });
  });

  group('the label cache across an order change', () {
    SquareLabelCache cache({
      required bool monthFirst,
      SquareMode mode = SquareMode.dates,
    }) {
      final theme = ZodiannTheme.graphite;
      final colors = theme.extension<SquareColors>()!;
      return SquareLabelCache(
        geometry: SquareGridGeometry(side: 9, cellSize: 52),
        mode: mode,
        anchor: _anchor,
        stepHours: 4,
        zone: _zone,
        monthFirst: monthFirst,
        style: theme.extension<ZodiannTextStyles>()!.cell.copyWith(
          color: colors.cellInk,
        ),
        colors: colors,
        centerInk: theme.extension<ZodiannSurfaces>()!.text,
      );
    }

    test('the keys differ, and a month-first cache adopts nothing from a '
        'day-first one', () {
      final dayFirst = cache(monthFirst: false);
      final monthFirst = cache(monthFirst: true);
      addTearDown(dayFirst.dispose);
      addTearDown(monthFirst.dispose);
      expect(dayFirst.key, isNot(monthFirst.key));
      expect(dayFirst.entryAt(1).label.primary, '4.1.22');
      expect(monthFirst.adoptFrom(dayFirst), isFalse);
      expect(monthFirst.entryAt(1).label.primary, '1.4.22');
    });

    test('numbers mode does not depend on the order: same key, adopted', () {
      final a = cache(monthFirst: false, mode: SquareMode.numbers);
      final b = cache(monthFirst: true, mode: SquareMode.numbers);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      expect(a.key, b.key);
      expect(a.key.hashCode, b.key.hashCode);
      a.entryAt(1);
      expect(b.adoptFrom(a), isTrue);
    });

    test('two caches with the same order still adopt', () {
      final a = cache(monthFirst: true);
      final b = cache(monthFirst: true);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      a.entryAt(1);
      expect(b.adoptFrom(a), isTrue);
    });
  });

  group('screen-reader labels and the long date', () {
    final tuesday = DateTime.utc(2026, 11, 10);

    testWidgets('SquareCellLabels is not reused across an order change', (
      tester,
    ) async {
      late ZodiannLocalizations l;
      await pumpSquare(
        tester,
        Builder(
          builder: (context) {
            l = ZodiannLocalizations.of(context);
            return const SizedBox();
          },
        ),
      );
      SquareCellLabels build(DateFormatRule rule) => SquareCellLabels(
        l,
        mode: SquareMode.dates,
        side: 9,
        anchor: OffsetDateTime(DateTime.utc(2026, 11, 9), 0),
        stepHours: 4,
        zone: _zone,
        zoneRevision: 0,
        rule: rule,
      );
      final dmy = build(const DateFormatRule(hebrew: false));
      bool fits({required bool monthFirst}) => dmy.isFor(
        mode: SquareMode.dates,
        side: 9,
        anchor: OffsetDateTime(DateTime.utc(2026, 11, 9), 0),
        stepHours: 4,
        zone: _zone,
        zoneRevision: 0,
        localeName: 'en',
        monthFirst: monthFirst,
      );
      expect(fits(monthFirst: false), isTrue);
      expect(fits(monthFirst: true), isFalse);
      expect(dmy[2], contains('Tuesday, 10 November 2026'));
      final mdy = build(
        const DateFormatRule(hebrew: false, order: DateOrder.monthDayYear),
      );
      expect(mdy[2], contains('Tuesday, November 10, 2026'));
      expect(tuesday.weekday, DateTime.tuesday);
    });

    testWidgets('the board\'s labels follow a live flip', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      final handle = tester.ensureSemantics();
      await pumpSquare(
        tester,
        const SquareTodayHost(child: SquareBoard(cellSize: 52)),
        order: order,
        overrides: squareOverrides(
          FakeClock(DateTime.utc(2026, 11, 9, 12)),
          zone: _zone,
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SquareBoard)),
      );
      container.read(squareStateProvider.notifier)
        ..setMode(SquareMode.dates)
        ..setSize(9);
      await tester.pumpAndSettle();
      String cell2() {
        final paint = find.descendant(
          of: find.byType(SquareCanvas),
          matching: find.byType(CustomPaint),
        );
        return tester
            .getSemantics(paint)
            .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
            .singleWhere(
              (n) =>
                  n.label.split(', ').first.endsWith(' ${formatCellNumber(2)}'),
            )
            .label;
      }

      expect(cell2(), contains('Tuesday, 10 November 2026'));
      order.value = DateOrder.monthDayYear;
      await tester.pumpAndSettle();
      expect(cell2(), contains('Tuesday, November 10, 2026'));
      handle.dispose();
    });

    testWidgets('Hebrew keeps its long date under month/day/year', (
      tester,
    ) async {
      late ZodiannLocalizations l;
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      late DateFormatRule rule;
      await pumpSquare(
        tester,
        Builder(
          builder: (context) {
            l = ZodiannLocalizations.of(context);
            rule = DateFormatRule.of(context);
            return const SizedBox();
          },
        ),
        locale: const Locale('he'),
        order: order,
      );
      expect(rule.monthFirst, isFalse);
      expect(rule.longDate(l, tuesday), 'יום שלישי, 10 בנובמבר 2026');
    });
  });

  group('the anchor field', () {
    Future<ProviderContainer> pumpField(
      WidgetTester tester,
      ValueNotifier<DateOrder> order, {
      Locale locale = const Locale('en'),
    }) async {
      await pumpSquare(
        tester,
        const SquareAnchorField(),
        locale: locale,
        order: order,
        overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 1, 10))),
      );
      return ProviderScope.containerOf(
        tester.element(find.byType(SquareAnchorField)),
      );
    }

    String text(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).controller.text;

    testWidgets('shows today in the order and follows a flip', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      await pumpField(tester, order);
      expect(text(tester), '01/11/2026');
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      expect(text(tester), '11/01/2026');
    });

    testWidgets('typed text is dropped on a flip; Enter commits nothing old', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      addTearDown(order.dispose);
      final c = await pumpField(tester, order);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '13/01/2024');
      order.value = DateOrder.monthDayYear;
      await tester.pump();
      expect(text(tester), '11/01/2026');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(
        c.read(squareStateProvider).anchor.wallClock.year,
        2026,
        reason: 'the typed 2024 date was not committed',
      );
    });

    testWidgets('month-first reads 01/04/2024 as 4 January', (tester) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      final c = await pumpField(tester, order);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '01/04/2024');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      final wall = c.read(squareStateProvider).anchor.wallClock;
      expect((wall.year, wall.month, wall.day), (2024, 1, 4));
    });

    testWidgets('the error example follows the order', (tester) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      await pumpField(tester, order);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), 'nonsense');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.textContaining('11/09/2026'), findsOneWidget);
    });

    testWidgets('a text-scale change keeps typed text', (tester) async {
      final order = ValueNotifier(DateOrder.dayMonthYear);
      final scale = ValueNotifier<double>(1);
      addTearDown(order.dispose);
      addTearDown(scale.dispose);
      await pumpSquare(
        tester,
        ValueListenableBuilder<double>(
          valueListenable: scale,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(value)),
            child: const SquareAnchorField(),
          ),
        ),
        order: order,
        overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 1, 10))),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '10/12/20');
      scale.value = 1.3;
      await tester.pump();
      expect(text(tester), '10/12/20');
    });

    testWidgets('Hebrew is day.month.year under month/day/year', (
      tester,
    ) async {
      final order = ValueNotifier(DateOrder.monthDayYear);
      addTearDown(order.dispose);
      await pumpField(tester, order, locale: const Locale('he'));
      expect(text(tester), '1.11.2026');
    });
  });
}
