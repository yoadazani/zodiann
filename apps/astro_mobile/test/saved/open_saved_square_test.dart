// ZOD-DAT-005: "Open" loads a saved square into the Square screen (UC10,
// DATA-4); also closes ZOD-DAT-002 criterion 1 (save, then reopen).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/saved/save_current_square.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';
import 'fake_square_store.dart';

final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);

// 2026-04-15 03:30 at +05:30: not today, not a whole-hour or zero offset.
final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 22),
  330,
);

/// A zone that shifts by an hour at [shiftAt] (a daylight-saving change).
class _ShiftingZone implements LocalTimeZone {
  _ShiftingZone(this.shiftAt, this.before, this.after);
  final DateTime shiftAt;
  final int before;
  final int after;
  @override
  int offsetMinutesAt(DateTime utc) => utc.isBefore(shiftAt) ? before : after;
}

SquareConfig _saved(
  String name, {
  SquareMode mode = SquareMode.dates,
  int size = 15,
  int stepHours = 6,
}) => SquareConfig(
  id: name,
  name: name,
  mode: mode,
  anchor: mode == SquareMode.numbers ? null : _anchor,
  size: size,
  stepHours: stepHours,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 1, 2),
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  SquareStore? store, {
  LocalTimeZone? zone,
  double width = 1200,
  List<Override> extra = const [],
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
        squareTimeZoneProvider.overrideWithValue(
          zone ?? FixedOffsetTimeZone(0),
        ),
        squareIdGeneratorProvider.overrideWithValue(() => 'new-id'),
        ...extra,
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

Finder _open(String name) => find.descendant(
  of: find.ancestor(of: find.text(name), matching: find.byType(SavedSquareRow)),
  matching: find.widgetWithText(ZodiannButton, 'Open'),
);

SquareCellLabel _label(SquareState s, LocalTimeZone zone, int n) =>
    squareCellLabel(
      mode: s.mode,
      anchor: s.anchor,
      n: n,
      stepHours: s.stepHours,
      zone: zone,
      monthFirst: false,
    );

void main() {
  setUpAll(loadCellFonts);

  testWidgets('Open loads that square and shows the Square screen', (
    tester,
  ) async {
    final store = FakeSquareStore([
      _saved('Spring'),
      _saved('Plain', mode: SquareMode.numbers, size: 9),
    ]);
    final c = await _pump(tester, store);
    await tester.tap(_open('Spring'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareScreen), findsOneWidget);
    final s = c.read(squareStateProvider);
    expect(s.mode, SquareMode.dates);
    expect(s.anchor, _anchor);
    expect(s.anchor.offsetMinutes, 330);
    expect(s.size, 15);
    expect(s.stepHours, 6);
    expect(find.text('15/04/2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each row opens its own square', (tester) async {
    final store = FakeSquareStore([
      _saved('Spring'),
      _saved('Plain', mode: SquareMode.numbers, size: 9),
    ]);
    final c = await _pump(tester, store);
    await tester.tap(_open('Plain'));
    await tester.pumpAndSettle();
    final s = c.read(squareStateProvider);
    expect(s.mode, SquareMode.numbers);
    expect(s.size, 9);
  });

  testWidgets('a tapped cell from before is dropped', (tester) async {
    final c = await _pump(tester, FakeSquareStore([_saved('Spring')]));
    c.read(squareStateProvider.notifier)
      ..setSize(9)
      ..select(5);
    await tester.tap(_open('Spring'));
    await tester.pumpAndSettle();
    expect(c.read(squareStateProvider).pickedCell, isNull);
  });

  testWidgets('phone: the overflow menu opens the square', (tester) async {
    final c = await _pump(
      tester,
      FakeSquareStore([_saved('Spring')]),
      width: 390,
    );
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is ZodiannIconButton &&
            w.semanticLabel == 'More actions for Spring',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Open'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareScreen), findsOneWidget);
    expect(c.read(squareStateProvider).size, 15);
  });

  testWidgets('Open stays enabled while a save runs', (tester) async {
    final c = await _pump(tester, FakeSquareStore([_saved('Spring')]));
    final button = tester.widget<ZodiannButton>(
      find.widgetWithText(ZodiannButton, 'Open'),
    );
    expect(button.onPressed, isNotNull);
    c.read(saveInFlightProvider.notifier).set(true);
    await tester.pump();
    expect(
      tester
          .widget<ZodiannButton>(find.widgetWithText(ZodiannButton, 'Open'))
          .onPressed,
      isNotNull,
    );
  });

  group('identity across time zones (DATA-4)', () {
    // The saved dates and cells, read before and after the device zone moved.
    for (final entry in {
      'a different fixed zone': FixedOffsetTimeZone(-300) as LocalTimeZone,
      'a daylight-saving shift': _ShiftingZone(
        DateTime.utc(2026, 3, 29),
        60,
        120,
      ),
    }.entries) {
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        testWidgets('${mode.name} in ${entry.key}', (tester) async {
          final saved = _saved('Trip', mode: mode);
          final c = await _pump(
            tester,
            FakeSquareStore([saved]),
            zone: entry.value,
          );
          await tester.tap(_open('Trip'));
          await tester.pumpAndSettle();
          final s = c.read(squareStateProvider);
          expect(s.anchor, saved.anchor);
          expect(s.anchor.offsetMinutes, 330);
          expect(s.mode, mode);
          if (mode == SquareMode.dates) {
            // The saved dates, whatever the device zone.
            final home = FixedOffsetTimeZone(330);
            for (final n in [1, 2, 10]) {
              expect(
                _label(s, entry.value, n),
                _label(s, home, n),
                reason: 'cell $n',
              );
            }
            expect(find.text('15/04/2026'), findsOneWidget);
          }
        });
      }
    }
  });

  testWidgets(
    'save then reopen reproduces the square (ZOD-DAT-002 criterion 1)',
    (tester) async {
      final store = FakeSquareStore([]);
      final c = await _pump(tester, store);
      c.read(squareStateProvider.notifier)
        ..setMode(SquareMode.datetime)
        ..setAnchor(_anchor)
        ..setSize(21)
        ..selectCustomSize();
      final before = c.read(squareStateProvider);
      await tester.tap(
        find.widgetWithText(ZodiannButton, 'Save current square'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
      await tester.pumpAndSettle();
      expect(store.saved, hasLength(1));
      // The saved config carries the defaults, so not restoring spiral and
      // highlights loses nothing today (D2).
      expect(store.saved.single.highlights, defaultHighlightRules);
      expect(store.saved.single.spiralStart, SpiralStart.left);
      expect(store.saved.single.spiralRotation, SpiralRotation.cw);

      c.read(squareStateProvider.notifier)
        ..setMode(SquareMode.numbers)
        ..setSize(9);
      await tester.tap(find.widgetWithText(ZodiannButton, 'Open').first);
      await tester.pumpAndSettle();
      final after = c.read(squareStateProvider);
      expect(after.mode, before.mode);
      expect(after.anchor, before.anchor);
      expect(after.size, before.size);
      expect(after.stepHours, before.stepHours);
    },
  );
}
