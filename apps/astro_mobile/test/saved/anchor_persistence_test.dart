// ZOD-DAT-009 (DATA-4): a saved square reopens with the same anchor instant and
// offset after a clock change and in another time zone, through the real
// storage file and a restart.
import 'dart:io';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/saved/save_current_square.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';
import 'support/dst_zone.dart';

const LocalTimeZone _dst = DstTestZone();

/// What the Square screen shows for an anchor: the field text and some cells.
typedef _Shown = ({String field, List<SquareCellLabel> cells});

/// The saved-squares screen over a real storage file; [restart] closes and
/// reopens the file under a fresh `ProviderScope`, as a relaunch does.
class _Rig {
  _Rig(this.tester, this.dir);

  final WidgetTester tester;
  final Directory dir;
  late SquareStore store;
  late ProviderContainer container;
  var _ids = 0;

  File get file => File('${dir.path}/squares.db');

  Future<void> start(LocalTimeZone zone, DateTime now) async {
    store = (await tester.runAsync(() => openSquareStore(file)))!;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1000);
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
          squareClockProvider.overrideWithValue(() => now),
          squareTimeZoneProvider.overrideWithValue(zone),
          squareIdGeneratorProvider.overrideWithValue(() => 'id-${_ids++}'),
        ],
        child: const ZodiannApp(),
      ),
    );
    await settle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(ZodiannApp)),
      listen: false,
    );
  }

  /// Lets the real storage isolate answer, then the frames that follow.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> restart(LocalTimeZone zone, DateTime now) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(store.close);
    await start(zone, now);
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(store.close);
  }

  SquareController get square => container.read(squareStateProvider.notifier);
  SquareState get state => container.read(squareStateProvider);

  Future<void> go(String path) async {
    container.read(appRouterProvider).go(path);
    await settle();
  }

  /// Saves the current square with the default name through the screen.
  Future<void> save() async {
    await go('/saved');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save current square'));
    await settle();
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await settle();
  }

  /// Opens the only saved square; the app shows the Square screen.
  Future<void> open() async {
    await tester.tap(find.widgetWithText(ZodiannButton, 'Open'));
    await settle();
  }

  Finder get _field => find.descendant(
    of: find.byType(SquareAnchorField),
    matching: find.byType(EditableText),
  );

  String get fieldText => tester.widget<EditableText>(_field).controller.text;

  /// The field text and cells 1, 2 and 225 of the 15 by 15 square now shown.
  Future<_Shown> shown(LocalTimeZone zone) async {
    await go('/square');
    return (field: fieldText, cells: cells(zone));
  }

  List<SquareCellLabel> cells(LocalTimeZone zone) => [
    for (final n in [1, 2, 225])
      squareCellLabel(
        mode: state.mode,
        anchor: state.anchor,
        n: n,
        stepHours: state.stepHours,
        zone: zone,
      ),
  ];

  /// The stored text of every anchor: the database file holds the JSON.
  String storedText() => [
    for (final f in dir.listSync().whereType<File>())
      String.fromCharCodes(f.readAsBytesSync()),
  ].join();
}

void main() {
  setUpAll(loadCellFonts);

  Future<_Rig> rig(WidgetTester tester) async {
    final dir = Directory.systemTemp.createTempSync('zod_dat009_');
    final r = _Rig(tester, dir);
    addTearDown(() {
      tester.view.reset();
      // A failed test may leave the store open (Windows then refuses the
      // delete); the system cleans the temp directory, and the delete must
      // not hide the test's own failure.
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Left to the system.
      }
    });
    return r;
  }

  group('criterion 1: a clock change between save and reopen', () {
    for (final mode in [SquareMode.dates, SquareMode.datetime]) {
      for (final c in [
        (
          name: 'spring',
          anchor: OffsetDateTime(DateTime.utc(2026, 3, 25, 10), 120),
          saveOn: DateTime.utc(2026, 3, 20, 12),
          openOn: DateTime.utc(2026, 4, 2, 12),
          offset: 120,
        ),
        (
          name: 'autumn',
          anchor: OffsetDateTime(DateTime.utc(2026, 10, 20, 9), 180),
          saveOn: DateTime.utc(2026, 10, 18, 12),
          openOn: DateTime.utc(2026, 10, 28, 12),
          offset: 180,
        ),
      ]) {
        testWidgets('${c.name}, ${mode.name}, same zone', (tester) async {
          final r = await rig(tester);
          await r.start(_dst, c.saveOn);
          r.square
            ..setMode(mode)
            ..setSize(15)
            ..setAnchor(c.anchor);
          final before = await r.shown(_dst);
          await r.save();

          await r.restart(_dst, c.openOn);
          await r.open();
          expect(r.state.anchor, c.anchor);
          expect(r.state.anchor.offsetMinutes, c.offset);
          expect(r.state.mode, mode);
          final after = (field: r.fieldText, cells: r.cells(_dst));
          expect(after.field, before.field);
          expect(after.cells, before.cells);
          // The stored text carries the offset the anchor had when saved.
          await r.close();
          expect(
            r.storedText(),
            contains('"anchor":"${c.anchor.toIso8601String()}"'),
          );
        });
      }
    }
  });

  group('criterion 2: another device time zone', () {
    // 2026-04-15 03:30 at +05:30.
    final anchor = OffsetDateTime(DateTime.utc(2026, 4, 14, 22), 330);
    final home = FixedOffsetTimeZone(330);
    final zones =
        <
          String,
          ({
            LocalTimeZone zone,
            String datetimeField,
            List<SquareCellLabel> cells,
          })
        >{
          'UTC-5': (
            zone: FixedOffsetTimeZone(-300),
            datetimeField: '14/04/2026 17:00',
            // 2026-04-14T22:00Z, then 4 and 896 hours later, at UTC-5.
            cells: [
              SquareCellLabel('14.4.26', '17:00'),
              SquareCellLabel('14.4.26', '21:00'),
              SquareCellLabel('22.5.26', '01:00'),
            ],
          ),
          'a DST zone (+3 in April)': (
            zone: _dst,
            datetimeField: '15/04/2026 01:00',
            // The same instants at +03:00.
            cells: [
              SquareCellLabel('15.4.26', '01:00'),
              SquareCellLabel('15.4.26', '05:00'),
              SquareCellLabel('22.5.26', '09:00'),
            ],
          ),
        };
    for (final entry in zones.entries) {
      testWidgets('dates mode keeps the date, in ${entry.key}', (tester) async {
        final r = await rig(tester);
        await r.start(home, DateTime.utc(2026, 4, 1, 12));
        r.square
          ..setMode(SquareMode.dates)
          ..setSize(15)
          ..setAnchor(anchor);
        final before = await r.shown(home);
        expect(before.field, '15/04/2026');
        await r.save();

        await r.restart(entry.value.zone, DateTime.utc(2026, 4, 20, 12));
        await r.open();
        expect(r.state.anchor, anchor);
        expect(r.state.anchor.offsetMinutes, 330);
        expect(r.fieldText, '15/04/2026');
        expect(r.cells(entry.value.zone), before.cells);
        await r.close();
      });

      testWidgets('date and time keeps the instant, in ${entry.key}', (
        tester,
      ) async {
        final r = await rig(tester);
        await r.start(home, DateTime.utc(2026, 4, 1, 12));
        r.square
          ..setMode(SquareMode.datetime)
          ..setSize(15)
          ..setAnchor(anchor);
        final before = await r.shown(home);
        expect(before.field, '15/04/2026 03:30');
        await r.save();

        await r.restart(entry.value.zone, DateTime.utc(2026, 4, 20, 12));
        await r.open();
        expect(r.state.anchor, anchor);
        expect(r.state.anchor.offsetMinutes, 330);
        // The same instant, shown in the new zone (ZOD-GAN-003).
        expect(r.fieldText, entry.value.datetimeField);
        expect(r.state.stepHours, 4);
        expect(r.cells(entry.value.zone), entry.value.cells);
        await r.close();
      });
    }
  });

  group('the repeated hour and the skipped hour', () {
    testWidgets('the second 23:30 stays the second, through every commit', (
      tester,
    ) async {
      final r = await rig(tester);
      // 21:30Z is 23:30 at +120, the second time that wall clock happens.
      final now = DateTime.utc(2026, 10, 24, 21, 30);
      await r.start(_dst, now);
      await r.go('/square');
      r.square
        ..setMode(SquareMode.datetime)
        ..setSize(15);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anchor to now'));
      await tester.pumpAndSettle();
      final saved = OffsetDateTime(now, 120);
      expect(r.state.anchor, saved);
      expect(r.fieldText, '24/10/2026 23:30');
      await r.save();

      await r.restart(_dst, now);
      await r.open();
      expect(r.state.anchor, saved);
      expect(r.fieldText, '24/10/2026 23:30');

      // Leaving the field with its text unchanged must not re-read the text,
      // which would take the first 23:30 (an hour earlier, at +180).
      await tester.tap(
        find.descendant(
          of: find.byType(SquareAnchorField),
          matching: find.byType(EditableText),
        ),
      );
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNotNull);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(r.state.anchor, saved);

      await tester.tap(
        find.descendant(
          of: find.byType(SquareAnchorField),
          matching: find.byType(EditableText),
        ),
      );
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(r.state.anchor, saved);
      expect(r.state.anchor.instant, now);
      await r.close();
    });

    testWidgets('a date whose midnight is skipped keeps the change instant', (
      tester,
    ) async {
      final r = await rig(tester);
      final now = DateTime.utc(2026, 3, 20, 12);
      await r.start(_dst, now);
      await r.go('/square');
      r.square
        ..setMode(SquareMode.dates)
        ..setSize(15);
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(SquareAnchorField),
        matching: find.byType(EditableText),
      );
      await tester.tap(field);
      await tester.enterText(field, '27/03/2026');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      // 27 March 00:00 does not exist: the first valid time is the change.
      final expected = OffsetDateTime(DateTime.utc(2026, 3, 26, 22), 180);
      expect(r.state.anchor, expected);
      await r.save();

      await r.restart(_dst, now);
      await r.open();
      expect(r.state.anchor, expected);
      expect(r.fieldText, '27/03/2026');
      r.square.setMode(SquareMode.datetime);
      await tester.pumpAndSettle();
      expect(r.fieldText, '27/03/2026 01:00');
      await r.close();
    });
  });
}
