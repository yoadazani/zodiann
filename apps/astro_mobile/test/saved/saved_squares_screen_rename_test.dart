// ZOD-DAT-003: the Saved squares screen's edit mode (one row at a time).
import 'dart:async';

import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_squares_provider.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../settings/settings_harness.dart';
import 'fake_square_store.dart';

class _Rename {
  final List<(String, String)> calls = [];
  bool result = true;
  Future<bool> call(SquareConfig square, String name) async {
    calls.add((square.id, name));
    return result;
  }
}

Future<void> _pump(
  WidgetTester tester,
  FakeSquareStore store,
  _Rename? rename, {
  double width = 1200,
}) async {
  await pumpAt(
    tester,
    SavedSquaresScreen(onRename: rename?.call, onOpen: (_) {}),
    width: width,
    scroll: false,
    overrides: [
      squareStoreProvider.overrideWithValue(store),
      squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
    ],
  );
  await tester.pumpAndSettle();
}

Finder _pencil(String name) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == 'Rename $name',
);

FakeSquareStore _store() =>
    FakeSquareStore([fakeSquare('Alpha', day: 3), fakeSquare('Beta', day: 2)]);

bool _editing(WidgetTester tester, String name) => tester
    .widget<SavedSquareRow>(
      find.byWidgetPredicate(
        (w) => w is SavedSquareRow && w.square.name == name,
      ),
    )
    .editing;

void main() {
  testWidgets('the pencil edits that row only; another pencil moves the edit '
      'and drops the draft', (tester) async {
    await _pump(tester, _store(), _Rename());
    expect(find.byType(ZodiannTextField), findsNothing);
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Alpha'), isTrue);
    expect(_editing(tester, 'Beta'), isFalse);
    await tester.enterText(find.byType(EditableText), 'Draft');
    await tester.tap(_pencil('Beta'));
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Alpha'), isFalse);
    expect(_editing(tester, 'Beta'), isTrue);
    expect(find.text('Draft'), findsNothing);
    expect(find.byType(ZodiannTextField), findsOneWidget);
  });

  testWidgets('Save calls onRename with the row and the name; true closes', (
    tester,
  ) async {
    final rename = _Rename();
    await _pump(tester, _store(), rename);
    await tester.tap(_pencil('Beta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Gamma');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pumpAndSettle();
    expect(rename.calls, [('Beta', 'Gamma')]);
    expect(find.byType(ZodiannTextField), findsNothing);
  });

  testWidgets('false keeps the editor open with the typed text', (
    tester,
  ) async {
    final rename = _Rename()..result = false;
    await _pump(tester, _store(), rename);
    await tester.tap(_pencil('Beta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Gamma');
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannTextField), findsOneWidget);
    expect(find.text('Gamma'), findsOneWidget);
  });

  testWidgets('Escape and the pencil cancel without calling onRename', (
    tester,
  ) async {
    final rename = _Rename();
    await _pump(tester, _store(), rename);
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannTextField), findsNothing);
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannTextField), findsNothing);
    expect(rename.calls, isEmpty);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('a refresh that drops the editing row clears the edit', (
    tester,
  ) async {
    final store = _store();
    await _pump(tester, store, _Rename());
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SavedSquaresScreen)),
    );
    store.squares.removeWhere((s) => s.name == 'Alpha');
    container.invalidate(savedSquaresProvider);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ZodiannTextField), findsNothing);
    // A square that returns under the same id is not left in edit mode.
    store.squares.add(fakeSquare('Alpha', day: 3));
    container.invalidate(savedSquaresProvider);
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Alpha'), isFalse);
  });

  testWidgets('without onRename every pencil is disabled', (tester) async {
    await _pump(tester, _store(), null);
    final pencil = tester.widget<ZodiannIconButton>(_pencil('Alpha'));
    expect(pencil.onPressed, isNull);
  });

  testWidgets('phone: Rename in the menu starts the edit', (tester) async {
    await _pump(tester, _store(), _Rename(), width: 360);
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is ZodiannIconButton &&
            w.semanticLabel == 'More actions for Alpha',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Alpha'), isTrue);
    expect(find.widgetWithText(ZodiannButton, 'Cancel'), findsOneWidget);
  });

  testWidgets('a slow save finishing does not close another editor', (
    tester,
  ) async {
    final gate = Completer<bool>();
    await pumpAt(
      tester,
      SavedSquaresScreen(onRename: (_, _) => gate.future, onOpen: (_) {}),
      width: 1200,
      scroll: false,
      overrides: [
        squareStoreProvider.overrideWithValue(_store()),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save'));
    await tester.pump();
    // The edit moves to Beta while Alpha write is still running.
    await tester.tap(_pencil('Beta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Draft');
    gate.complete(true);
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Beta'), isTrue);
    expect(find.text('Draft'), findsOneWidget);
  });

  testWidgets('the pencil and Escape do not cancel while renaming', (
    tester,
  ) async {
    await pumpAt(
      tester,
      SavedSquaresScreen(
        onRename: (_, _) async => true,
        renaming: true,
        onOpen: (_) {},
      ),
      width: 1200,
      scroll: false,
      overrides: [
        squareStoreProvider.overrideWithValue(_store()),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(_pencil('Alpha'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_editing(tester, 'Alpha'), isTrue);
  });
}
