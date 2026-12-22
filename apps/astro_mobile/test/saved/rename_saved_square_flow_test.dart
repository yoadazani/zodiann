// ZOD-DAT-003: renaming a saved square through the app, from the pencil to the
// stored square (UC10).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_squares_route.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';
import '../settings/settings_harness.dart';
import 'fake_square_store.dart';

final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);
final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 22),
  330,
);

SquareConfig _saved(String name, int day, {int size = 15}) => SquareConfig(
  id: name,
  name: name,
  mode: SquareMode.dates,
  anchor: _anchor,
  size: size,
  stepHours: 6,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 1, day),
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  FakeSquareStore store, {
  double width = 1200,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            initialLocation: '/saved',
            screenBuilder: appScreenFor,
          );
          ref.onDispose(router.dispose);
          return router;
        }),
        squareStoreProvider.overrideWithValue(store),
        squareClockProvider.overrideWithValue(() => _now),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

Finder _pencil(String name) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == 'Rename $name',
);

List<String> _names(WidgetTester tester) => [
  for (final e in find.byType(SavedSquareRow).evaluate())
    (e.widget as SavedSquareRow).square.name,
];

void main() {
  setUpAll(loadCellFonts);

  testWidgets('rename saves the name, moves the row to the top and keeps '
      'everything else; Open then shows the same square', (tester) async {
    final store = FakeSquareStore([
      _saved('Newest', 20, size: 9),
      _saved('Teaching', 10),
      _saved('Oldest', 5),
    ], orderLikeStore: true);
    // The clock is later than every fixture, so the renamed row is the newest.
    expect(_now.isAfter(store.squares.first.updatedAt), isTrue);
    final c = await _pump(tester, store);
    expect(_names(tester), ['Newest', 'Teaching', 'Oldest']);

    await tester.tap(_pencil('Teaching'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '  Spring equinox  ');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.byType(ZodiannTextField), findsNothing);
    expect(_names(tester), ['Spring equinox', 'Newest', 'Oldest']);
    final stored = store.squares.firstWhere((s) => s.id == 'Teaching');
    final before = _saved('Teaching', 10);
    expect(stored.name, 'Spring equinox');
    expect(stored.updatedAt, _now);
    expect(find.text('22.12.26'), findsOneWidget);
    expect(stored.createdAt, before.createdAt);
    expect(stored.mode, before.mode);
    expect(stored.anchor, before.anchor);
    expect(stored.size, before.size);
    expect(stored.stepHours, before.stepHours);
    expect(stored.highlights, before.highlights);

    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Spring equinox'),
          matching: find.byType(SavedSquareRow),
        ),
        matching: find.widgetWithText(ZodiannButton, 'Open'),
      ),
    );
    await tester.pumpAndSettle();
    final s = c.read(squareStateProvider);
    expect(s.mode, SquareMode.dates);
    expect(s.anchor, _anchor);
    expect(s.size, 15);
    expect(s.stepHours, 6);
  });

  testWidgets('a blank name keeps the editor open and writes nothing', (
    tester,
  ) async {
    final store = FakeSquareStore([_saved('One', 5)], orderLikeStore: true);
    await _pump(tester, store);
    await tester.tap(_pencil('One'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '  ');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(store.saved, isEmpty);
  });

  testWidgets('an unchanged name closes the edit and keeps Updated', (
    tester,
  ) async {
    final store = FakeSquareStore([_saved('One', 5)], orderLikeStore: true);
    await _pump(tester, store);
    await tester.tap(_pencil('One'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannTextField), findsNothing);
    expect(store.saved, isEmpty);
    expect(find.text('5.1.26'), findsOneWidget);
  });

  for (final width in [1200.0, 360.0]) {
    testWidgets('Hebrew at $width: rename works with no overflow', (
      tester,
    ) async {
      final store = FakeSquareStore([
        _saved('ראשון', 5),
        _saved('שני', 3),
      ], orderLikeStore: true);
      await pumpAt(
        tester,
        const SavedSquaresRoute(),
        width: width,
        locale: const Locale('he'),
        scroll: false,
        overrides: [
          squareStoreProvider.overrideWithValue(store),
          squareClockProvider.overrideWithValue(() => _now),
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      await tester.pumpAndSettle();
      if (width > 700) {
        await tester.tap(_hePencil('שני'));
      } else {
        await tester.tap(
          find.byWidgetPredicate(
            (w) =>
                w is ZodiannIconButton &&
                w.semanticLabel == 'פעולות נוספות עבור שני',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('שינוי שם'));
      }
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'שלישי');
      await tester.tap(find.widgetWithText(ZodiannButton, 'שמירה'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_names(tester), ['שלישי', 'ראשון']);
      expect(store.saved.single.name, 'שלישי');
    });
  }
}

Finder _hePencil(String name) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == 'שינוי שם: $name',
);
