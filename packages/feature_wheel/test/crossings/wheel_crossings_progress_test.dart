// ZOD-NFR-001: the degree-crossings panel shows a progress toast with Stop for a
// long search, stops it for real, and never leaves a progress toast behind.
import 'package:astro_core/astro_core.dart'
    show CrossingQuerySuccess, CrossingQueryResult;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossing_run_fakes.dart';
import '../support/crossings_harness.dart';

const _delay = Duration(milliseconds: 600);
const _computing = 'Computing crossings…';
const _failed = 'The crossings could not be computed.';

CrossingQuerySuccess _answer() =>
    CrossingQuerySuccess(rows: const [], total: 0);

WheelController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(wheelStateProvider.notifier);

CrossingFilter _filter(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(wheelStateProvider)
        .crossingFilter;

Future<void> _changeFilter(WidgetTester tester, int degree) async {
  _controller(tester)
      .setCrossingFilter(_filter(tester).copyWith(degree: degree));
  await tester.pump();
}

List<ZodiannToastKind> _kinds(ZodiannToastController toasts) => [
  for (final entry in toasts.entries) entry.spec.kind,
];

void main() {
  late ZodiannToastController toasts;
  late FakeSearch fake;

  setUp(() {
    toasts = ZodiannToastController();
    fake = FakeSearch();
  });

  tearDown(() => toasts.dispose());

  Future<void> pump(WidgetTester tester, {Locale? locale, double scale = 1}) =>
      pumpCrossingsPanel(
        tester,
        fake.call,
        toasts: toasts,
        locale: locale ?? const Locale('en'),
        textScale: scale,
      );

  testWidgets('a search longer than 600 ms shows a toast with Stop', (
    tester,
  ) async {
    await pump(tester);

    await tester.pump(_delay - const Duration(milliseconds: 1));
    expect(toasts.entries, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    expect(_kinds(toasts), [ZodiannToastKind.progress]);
    expect(find.text('Computing crossings… 0%'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);

    fake.runs.single.progress(0.4);
    await tester.pump();
    expect(find.text('Computing crossings… 40%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a quick search shows no toast, and the result ends one', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(const Duration(milliseconds: 200));
    fake.runs.single.complete(_answer());
    await tester.pump();
    await tester.pump(_delay);
    expect(toasts.entries, isEmpty);

    await _changeFilter(tester, 5);
    await tester.pump(_delay);
    expect(_kinds(toasts), [ZodiannToastKind.progress]);

    fake.runs.last.complete(_answer());
    await tester.pump();

    expect(toasts.entries, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stop cancels the run and leaves the canceled toast', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(_delay);

    await tester.tap(find.text('Stop'));
    await tester.pump();

    expect(fake.runs.single.cancelCount, 1);
    expect(_kinds(toasts), [ZodiannToastKind.canceled]);
    expect(
      find.text(
        'Computation canceled. Change the filters or dates to compute again.',
      ),
      findsOneWidget,
    );
    // The dismiss label is the status area's screen-reader hint, not text.
    expect(toasts.entries.single.spec.dismissLabel, 'Dismiss');
    // The results area has the filters only: no rows, counter or message.
    expect(find.byType(WheelCrossingResults), findsNothing);
    expect(find.text(_computing), findsNothing);
    expect(
      tester.widget<ZodiannPanelHead>(find.byType(ZodiannPanelHead)).meta,
      isNull,
    );

    // It stays until the user dismisses it.
    await tester.pump(const Duration(minutes: 5));
    expect(_kinds(toasts), [ZodiannToastKind.canceled]);
    await tester.tap(
      find.text(
        'Computation canceled. Change the filters or dates to compute again.',
      ),
    );
    await tester.pump();
    expect(toasts.entries, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new search after Stop gets its own progress toast', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(_delay);
    await tester.tap(find.text('Stop'));
    await tester.pump();

    await _changeFilter(tester, 7);
    await tester.pump(_delay);

    expect(_kinds(toasts), [
      ZodiannToastKind.canceled,
      ZodiannToastKind.progress,
    ]);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(_kinds(toasts), [
      ZodiannToastKind.canceled,
      ZodiannToastKind.canceled,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failure ends the toast and says so', (tester) async {
    await pump(tester);
    await tester.pump(_delay);

    fake.runs.single.fail(StateError('isolate'));
    await tester.pump();
    await tester.pump();

    expect(toasts.entries, isEmpty);
    expect(find.text(_failed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving while computing stops the run and ends the toast', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(_delay);
    expect(_kinds(toasts), [ZodiannToastKind.progress]);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(fake.runs.single.cancelCount, 1);
    expect(toasts.entries, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first request and a request while one runs both report', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(_delay);
    expect(_kinds(toasts), [ZodiannToastKind.progress]);
    fake.runs.single.progress(0.8);
    await tester.pump();

    await _changeFilter(tester, 9);

    expect(fake.runs.first.cancelCount, 1);
    expect(_kinds(toasts), [ZodiannToastKind.progress]);
    expect(find.text('Computing crossings… 0%'), findsOneWidget);

    await tester.pump(_delay * 2);
    expect(_kinds(toasts), [ZodiannToastKind.progress]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hebrew at text scale 2 has no overflow', (tester) async {
    await pump(tester, locale: const Locale('he'), scale: 2);
    await tester.pump(_delay);
    fake.runs.single.progress(0.5);
    await tester.pump();

    expect(find.text('מחשבים מעברים… 50%'), findsOneWidget);
    expect(find.text('עצירה'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('עצירה'));
    await tester.pump();

    expect(
      find.text('החישוב בוטל. שנו את המסננים או התאריכים כדי לחשב שוב.'),
      findsOneWidget,
    );
    expect(toasts.entries.single.spec.dismissLabel, 'סגירה');
    expect(tester.takeException(), isNull);
  });

  testWidgets('progress steps do not rebuild the panel', (tester) async {
    await pump(tester);
    await tester.pump(_delay);
    final before = debugPrintRebuildDirtyWidgets;
    var rebuilds = 0;
    debugPrintRebuildDirtyWidgets = true;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element.widget is WheelCrossingsPanel) rebuilds++;
    };
    addTearDown(() {
      debugPrintRebuildDirtyWidgets = before;
      debugOnRebuildDirtyWidget = null;
    });

    for (final fraction in [0.1, 0.2, 0.3, 0.4, 0.5]) {
      fake.runs.single.progress(fraction);
      await tester.pump(const Duration(milliseconds: 120));
    }

    // The toast still follows the progress; the panel itself does not redraw.
    expect(find.text('Computing crossings… 50%'), findsOneWidget);
    expect(rebuilds, 0);
  });

  testWidgets('a result of a replaced search never shows', (tester) async {
    await pump(tester);
    await _changeFilter(tester, 3);

    fake.runs.first.complete(_answer() as CrossingQueryResult);
    await tester.pump();

    expect(find.text(_computing), findsOneWidget);
  });
}
