// ZOD-DAT-004: deleting a saved square through the app, from the trash to the
// store (UC10).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/saved/rename_saved_square.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';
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

Finder _trash(String name) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == 'Delete $name',
);

Finder _inDialog(String label) => find.descendant(
  of: find.byType(ZodiannDialog),
  matching: find.widgetWithText(ZodiannButton, label),
);

List<String> _names(WidgetTester tester) => [
  for (final e in find.byType(SavedSquareRow).evaluate())
    (e.widget as SavedSquareRow).square.name,
];

FakeSquareStore _store() => FakeSquareStore([
  _saved('Newest', 20),
  _saved('Teaching', 10),
  _saved('Oldest', 5),
], orderLikeStore: true);

void main() {
  setUpAll(loadCellFonts);

  testWidgets('confirming removes the row, updates the counter and empties '
      'the store entry', (tester) async {
    final store = _store();
    await _pump(tester, store);
    expect(find.text('3 of 100 saved'), findsOneWidget);

    await tester.tap(_trash('Teaching'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();

    expect(_names(tester), ['Newest', 'Oldest']);
    expect(find.text('2 of 100 saved'), findsOneWidget);
    expect(store.squares.map((s) => s.id), ['Newest', 'Oldest']);
    expect(store.deleted, ['Teaching']);
  });

  testWidgets('cancelling leaves the list, the counter and the store alone', (
    tester,
  ) async {
    final store = _store();
    await _pump(tester, store);
    await tester.tap(_trash('Teaching'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Cancel'));
    await tester.pumpAndSettle();

    expect(_names(tester), ['Newest', 'Teaching', 'Oldest']);
    expect(find.text('3 of 100 saved'), findsOneWidget);
    expect(store.squares, hasLength(3));
    expect(store.deleted, isEmpty);
  });

  testWidgets('deleting the last square shows the empty state', (tester) async {
    final store = FakeSquareStore([_saved('Only', 5)]);
    await _pump(tester, store);
    await tester.tap(_trash('Only'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No saved squares yet'), findsOneWidget);
    expect(store.squares, isEmpty);
  });

  testWidgets('a storage failure keeps the row', (tester) async {
    final store = _store()
      ..deleteFailure = StorageException(
        StorageFailureKind.unavailable,
        'down',
      );
    await _pump(tester, store);
    await tester.tap(_trash('Teaching'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();

    expect(_names(tester), ['Newest', 'Teaching', 'Oldest']);
    expect(find.text('3 of 100 saved'), findsOneWidget);
    expect(store.squares, hasLength(3));
  });

  testWidgets('the trash is disabled while a rename is being written', (
    tester,
  ) async {
    final store = _store();
    final c = await _pump(tester, store);
    c.read(renameInFlightProvider.notifier).set(true);
    await tester.pump();
    expect(
      tester.widget<ZodiannIconButton>(_trash('Teaching')).onPressed,
      isNull,
    );
    c.read(renameInFlightProvider.notifier).set(false);
    await tester.pump();
    expect(
      tester.widget<ZodiannIconButton>(_trash('Teaching')).onPressed,
      isNotNull,
    );
  });
}
