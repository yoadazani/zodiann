// ZOD-XLS-013: the Export button and its format menu in the crossings panel.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossing_run_fakes.dart';
import '../support/crossings_harness.dart';

CrossingQuerySuccess _rows(int count) => CrossingQuerySuccess(
  rows: [
    for (var i = 0; i < count; i++)
      Crossing(
        timeUtc: DateTime.utc(2026, 11, 10).add(Duration(hours: i)),
        body: Body.sun,
        degree: 240,
        retrograde: false,
      ),
  ],
  total: count,
);

final class _Busy extends Notifier<bool> {
  @override
  bool build() => false;

  // A test setter, not production code.
  // ignore: use_setters_to_change_properties
  void set(bool value) => state = value;
}

final _busy = NotifierProvider<_Busy, bool>(_Busy.new);

/// What the fake export was asked.
final class _Calls {
  final formats = <WheelCrossingExportFormat>[];
  final texts = <String>[];
}

List<Override> _export(_Calls calls) => [
  wheelCrossingExportProvider.overrideWithValue(
    WheelCrossingExport(
      busy: _busy,
      run: (format, l10n) async {
        calls.formats.add(format);
        calls.texts.add(l10n.crossingsExport);
      },
    ),
  ),
];

Finder get _button => find.widgetWithText(ZodiannButton, 'Export');

bool _enabled(WidgetTester tester) =>
    tester.widget<ZodiannButton>(_button).onPressed != null;

void main() {
  testWidgets('no button when the export is unbound', (tester) async {
    await pumpCrossingsPanel(tester, searchOf((_) async => _rows(3)));

    expect(find.byType(ZodiannButton), findsNothing);
  });

  testWidgets('the button is enabled when rows are shown', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(_Calls()),
    );

    expect(_button, findsOneWidget);
    expect(_enabled(tester), isTrue);
    expect(find.text('Degree crossings'), findsOneWidget);
    expect(find.text('3 crossings'), findsOneWidget);
  });

  testWidgets('the button is disabled with no rows', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(0)),
      overrides: _export(_Calls()),
    );

    expect(_enabled(tester), isFalse);
  });

  testWidgets('the button is disabled on a rejection', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf(
        (_) async => const CrossingQueryRejected(
          CrossingQueryRejectionReason.endBeforeStart,
        ),
      ),
      overrides: _export(_Calls()),
    );

    expect(_enabled(tester), isFalse);
  });

  testWidgets('the button is disabled while the rows compute', (tester) async {
    await pumpCrossingsPanel(
      tester,
      FakeSearch().call,
      overrides: _export(_Calls()),
    );

    expect(_enabled(tester), isFalse);
  });

  testWidgets('the button is disabled while an export runs', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(_Calls()),
    );
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(_busy.notifier)
        .set(true);
    await tester.pump();

    expect(_enabled(tester), isFalse);
  });

  testWidgets('a tap opens two items and Excel exports an xlsx', (
    tester,
  ) async {
    final calls = _Calls();
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(calls),
    );

    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(MenuItemButton, 'Export to Excel'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(MenuItemButton, 'Export to CSV'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(MenuItemButton, 'Export to Excel'));
    await tester.pumpAndSettle();

    expect(calls.formats, [WheelCrossingExportFormat.xlsx]);
    expect(find.widgetWithText(MenuItemButton, 'Export to CSV'), findsNothing);
  });

  testWidgets('CSV exports a csv, once', (tester) async {
    final calls = _Calls();
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(calls),
    );

    await tester.tap(_button);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Export to CSV'));
    await tester.pumpAndSettle();

    expect(calls.formats, [WheelCrossingExportFormat.csv]);
  });

  testWidgets('a tap while an export runs does nothing', (tester) async {
    final calls = _Calls();
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(calls),
    );
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(_busy.notifier)
        .set(true);
    await tester.pump();

    await tester.tap(_button, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byType(MenuItemButton), findsNothing);
    expect(calls.formats, isEmpty);
  });

  testWidgets('the keyboard opens the menu and chooses an item', (
    tester,
  ) async {
    final calls = _Calls();
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(calls),
    );
    // Tab until the Export button has the focus.
    var focused = false;
    for (var i = 0; i < 40 && !focused; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus?.context;
      focused =
          focus != null &&
          find
              .descendant(of: _button, matching: find.byWidget(focus.widget))
              .evaluate()
              .isNotEmpty;
    }
    expect(focused, isTrue, reason: 'the keyboard reaches the Export button');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(2));

    // The first item has the focus when the menu opens; Enter chooses it.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(calls.formats, hasLength(1));
  });

  testWidgets('the button has a screen-reader label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(_Calls()),
    );

    expect(
      find.bySemanticsLabel('Export the degree crossings'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('Hebrew labels are the owner\'s', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf((_) async => _rows(3)),
      overrides: _export(_Calls()),
      locale: const Locale('he'),
    );

    await tester.tap(find.widgetWithText(ZodiannButton, 'ייצוא'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(MenuItemButton, 'ייצוא ל-Excel'),
      findsOneWidget,
    );
    expect(find.widgetWithText(MenuItemButton, 'ייצוא ל-CSV'), findsOneWidget);
  });
}
