// ZOD-DAT-002: the "Save current square" flow on the Saved squares screen.
import 'package:astro_mobile/src/saved/saved_squares_route.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/saved/save_current_square.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../settings/settings_harness.dart';
import 'fake_square_store.dart';

final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);

// 2026-04-15 03:30 at +05:30: not a whole-hour or zero offset.
final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 22),
  330,
);

List<Override> _overrides(SquareStore? store) => [
  squareStoreProvider.overrideWithValue(store),
  squareClockProvider.overrideWithValue(() => _now),
  squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
  squareDefaultsProvider.overrideWithValue(
    const SquareDefaults(mode: SquareMode.dates, size: 17, stepHours: 6),
  ),
  squareIdGeneratorProvider.overrideWithValue(() => 'new-id'),
];

Future<ProviderContainer> _pump(
  WidgetTester tester,
  SquareStore? store, {
  Locale locale = const Locale('en'),
  double width = 1200,
}) async {
  await pumpAt(
    tester,
    const SavedSquaresRoute(),
    width: width,
    locale: locale,
    scroll: false,
    overrides: _overrides(store),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(SavedSquaresScreen)),
    listen: false,
  );
}

final Finder _saveButton = find.widgetWithText(
  ZodiannButton,
  'Save current square',
);
final Finder _field = find.byType(EditableText);

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller.text;

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(_saveButton);
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
  await tester.pumpAndSettle();
}

List<SquareConfig> _full(int n) => [
  for (var i = 0; i < n; i++) fakeSquare('Square $i', day: 1 + i % 28),
];

void main() {
  testWidgets('opens the dialog with the default name selected; dismissing '
      'saves nothing', (tester) async {
    final store = FakeSquareStore([]);
    final c = await _pump(tester, store);
    c.read(squareStateProvider.notifier).setAnchor(_anchor);
    await _openDialog(tester);
    expect(find.text('Save square'), findsOneWidget);
    expect(
      find.text('Saves the mode, anchor, size and highlights.'),
      findsOneWidget,
    );
    expect(_fieldText(tester), 'Dates 15/04/2026');
    final controller = tester.widget<EditableText>(_field).controller;
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 16),
    );

    await tester.tap(find.widgetWithText(ZodiannButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Save square'), findsNothing);
    await _openDialog(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Save square'), findsNothing);
    expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNotNull);
    expect(store.saved, isEmpty);
  });

  testWidgets('the default name follows the mode', (tester) async {
    final c = await _pump(tester, FakeSquareStore([]));
    final state = c.read(squareStateProvider.notifier);
    state.setAnchor(_anchor);
    state.setSize(9);
    state.setMode(SquareMode.numbers);
    await _openDialog(tester);
    expect(_fieldText(tester), 'Numbers 9×9');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Cancel'));
    await tester.pumpAndSettle();
    state.setMode(SquareMode.datetime);
    await _openDialog(tester);
    expect(_fieldText(tester), 'Date and time 15/04/2026 03:30');
  });

  testWidgets('confirming saves the Square screen as it is and the list shows '
      'it', (tester) async {
    final store = FakeSquareStore([]);
    final c = await _pump(tester, store);
    final state = c.read(squareStateProvider.notifier);
    state.setAnchor(_anchor);
    state.setSize(21);
    await _openDialog(tester);
    await _confirm(tester);

    expect(store.saved, hasLength(1));
    final saved = store.saved.single;
    expect(saved.id, 'new-id');
    expect(saved.name, 'Dates 15/04/2026');
    expect(saved.mode, SquareMode.dates);
    expect(saved.anchor, _anchor);
    expect(saved.anchor!.offsetMinutes, 330);
    expect(saved.size, 21);
    expect(saved.stepHours, 6);
    expect(saved.createdAt, _now);
    expect(saved.updatedAt, _now);
    expect(find.text('1 of 100 saved'), findsOneWidget);
    expect(find.text('Dates 15/04/2026'), findsOneWidget);
    expect(find.text('Save square'), findsNothing);
  });

  testWidgets('numbers mode saves no anchor', (tester) async {
    final store = FakeSquareStore([]);
    final c = await _pump(tester, store);
    c.read(squareStateProvider.notifier).setMode(SquareMode.numbers);
    await _openDialog(tester);
    await _confirm(tester);
    expect(store.saved.single.mode, SquareMode.numbers);
    expect(store.saved.single.anchor, isNull);
  });

  testWidgets('Enter in the field saves a typed name, trimmed', (tester) async {
    final store = FakeSquareStore([]);
    await _pump(tester, store);
    await _openDialog(tester);
    await tester.enterText(_field, '  Spring equinox  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(store.saved.single.name, 'Spring equinox');
  });

  testWidgets('a 200-character name saves and its row does not overflow', (
    tester,
  ) async {
    final store = FakeSquareStore([]);
    await _pump(tester, store, width: 400);
    await _openDialog(tester);
    final long = 'N' * 200;
    await tester.enterText(_field, long);
    await _confirm(tester);
    expect(store.saved.single.name, long);
    expect(tester.takeException(), isNull);
    expect(find.text('1 of 100 saved'), findsOneWidget);
  });

  testWidgets('a blank name shows an error and saves nothing', (tester) async {
    final store = FakeSquareStore([]);
    await _pump(tester, store);
    await _openDialog(tester);
    await tester.enterText(_field, '   ');
    await _confirm(tester);
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Save square'), findsOneWidget);
    expect(store.saved, isEmpty);
    // Typing again clears the error and the name can be saved.
    await tester.enterText(_field, 'Ok');
    await tester.pump();
    expect(find.text('Enter a name.'), findsNothing);
    await _confirm(tester);
    expect(store.saved.single.name, 'Ok');
  });

  group('the 100-square cap (DATA-2)', () {
    for (final stored in [100, 101]) {
      testWidgets('$stored stored: a clear message, no dialog, nothing saved', (
        tester,
      ) async {
        final store = FakeSquareStore(_full(stored));
        await _pump(tester, store);
        await tester.tap(_saveButton);
        await tester.pumpAndSettle();
        expect(find.text('Saved squares are full'), findsOneWidget);
        expect(
          find.text(
            'You have saved the most squares allowed (100). Delete one to save another.',
          ),
          findsOneWidget,
        );
        expect(find.text('Save square'), findsNothing);
        await tester.tap(find.widgetWithText(ZodiannButton, 'OK'));
        await tester.pumpAndSettle();
        expect(find.text('Saved squares are full'), findsNothing);
        expect(store.saved, isEmpty);
        // The button works again.
        expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNotNull);
      });
    }

    testWidgets('99 listed and 1 damaged row: the message, no dialog', (
      tester,
    ) async {
      final store = FakeSquareStore(_full(99))..unreadable = 1;
      await _pump(tester, store);
      await tester.tap(_saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Saved squares are full'), findsOneWidget);
      expect(find.text('Save square'), findsNothing);
      expect(store.saved, isEmpty);
    });

    testWidgets('the check before the dialog reads the count, not the list', (
      tester,
    ) async {
      final store = FakeSquareStore(_full(5));
      await _pump(tester, store);
      final lists = store.listCalls;
      final counts = store.countCalls;
      await _openDialog(tester);
      expect(find.text('Save square'), findsOneWidget);
      expect(store.countCalls, greaterThan(counts));
      expect(store.listCalls, lists);
    });

    testWidgets('99 stored: the save succeeds and reaches 100', (tester) async {
      final store = FakeSquareStore(_full(99));
      await _pump(tester, store);
      await _openDialog(tester);
      await _confirm(tester);
      expect(store.saved, hasLength(1));
      expect(find.text('100 of 100 saved'), findsOneWidget);
    });

    testWidgets('the cap is checked again after the dialog', (tester) async {
      final store = FakeSquareStore(_full(99));
      await _pump(tester, store);
      await _openDialog(tester);
      store.squares.add(fakeSquare('One more'));
      await _confirm(tester);
      expect(find.text('Saved squares are full'), findsOneWidget);
      expect(store.saved, isEmpty);
      expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNull);
      await tester.tap(find.widgetWithText(ZodiannButton, 'OK'));
      await tester.pumpAndSettle();
      // The flow ended: Save works again.
      expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNotNull);
    });
  });

  group('storage failures', () {
    final failure = StorageException(StorageFailureKind.unavailable, 'down');

    testWidgets('a failed save ends the flow and enables Save again', (
      tester,
    ) async {
      final store = FakeSquareStore([])..saveFailure = failure;
      await _pump(tester, store);
      await _openDialog(tester);
      await _confirm(tester);
      expect(find.text('Save square'), findsNothing);
      expect(store.saved, isEmpty);
      expect(find.text('0 of 100 saved'), findsOneWidget);
      expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNotNull);
    });

    testWidgets('a failed count before the dialog shows nothing and ends', (
      tester,
    ) async {
      final store = FakeSquareStore([]);
      await _pump(tester, store);
      store.countFailure = failure;
      await tester.tap(_saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Save square'), findsNothing);
      expect(find.text('Saved squares are full'), findsNothing);
      expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNotNull);
    });
  });

  testWidgets('no store bound: Save is disabled', (tester) async {
    await _pump(tester, null);
    expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNull);
  });

  testWidgets('Save is disabled while the dialog is open', (tester) async {
    await _pump(tester, FakeSquareStore([]));
    await _openDialog(tester);
    expect(tester.widget<ZodiannButton>(_saveButton).onPressed, isNull);
  });

  testWidgets('Hebrew: localized dialog and default name', (tester) async {
    final store = FakeSquareStore([]);
    final c = await _pump(tester, store, locale: const Locale('he'));
    c.read(squareStateProvider.notifier).setAnchor(_anchor);
    await tester.tap(find.widgetWithText(ZodiannButton, 'שמירת הריבוע הנוכחי'));
    await tester.pumpAndSettle();
    expect(find.text('שמירת ריבוע'), findsOneWidget);
    expect(_fieldText(tester), 'תאריכים 15.4.2026');
    expect(
      Directionality.of(tester.element(find.text('שמירת ריבוע'))),
      TextDirection.rtl,
    );
  });
}
