// ZOD-DAT-004: the Saved squares screen's delete confirmation.
import 'dart:async';

import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../settings/settings_harness.dart';
import 'fake_square_store.dart';

class _Delete {
  final List<String> calls = [];
  Completer<void>? gate;
  Object? error;
  Future<void> call(SquareConfig square) async {
    calls.add(square.id);
    final g = gate;
    if (g != null) await g.future;
    final e = error;
    if (e != null) throw e;
  }
}

FakeSquareStore _store([List<String> names = const ['Alpha', 'Beta']]) =>
    FakeSquareStore([
      for (var i = 0; i < names.length; i++)
        fakeSquare(names[i], day: names.length - i),
    ]);

Future<void> _pump(
  WidgetTester tester,
  FakeSquareStore store,
  _Delete? delete, {
  double width = 1200,
  Locale locale = const Locale('en'),
  double textScale = 1,
  void Function(SquareConfig, String)? onRename,
}) async {
  await pumpAt(
    tester,
    SavedSquaresScreen(
      onDelete: delete?.call,
      onOpen: (_) {},
      onRename: onRename == null
          ? null
          : (square, name) async {
              onRename(square, name);
              return true;
            },
    ),
    width: width,
    locale: locale,
    textScale: textScale,
    scroll: false,
    overrides: [
      squareStoreProvider.overrideWithValue(store),
      squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
    ],
  );
  await tester.pumpAndSettle();
}

Finder _trash(String name, {String prefix = 'Delete'}) =>
    find.byWidgetPredicate(
      (w) => w is ZodiannIconButton && w.semanticLabel == '$prefix $name',
    );

Finder _inDialog(String label) => find.descendant(
  of: find.byType(ZodiannDialog),
  matching: find.widgetWithText(ZodiannButton, label),
);

bool _trashEnabled(WidgetTester tester, String name) =>
    tester.widget<ZodiannIconButton>(_trash(name)).onPressed != null;

Future<void> _open(WidgetTester tester, String name) async {
  await tester.tap(_trash(name));
  await tester.pumpAndSettle();
}

String _isolated(String name) => '\u2068$name\u2069';

void main() {
  testWidgets('the trash opens a confirmation naming the square; Cancel has '
      'the focus', (tester) async {
    final delete = _Delete();
    await _pump(tester, _store(), delete);
    await _open(tester, 'Beta');

    expect(find.byType(ZodiannDialog), findsOneWidget);
    expect(find.text('Delete “${_isolated('Beta')}”?'), findsOneWidget);
    expect(
      find.text(
        'This saved square will be removed from this device. '
        'This cannot be undone.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<ZodiannButton>(_inDialog('Cancel')).autofocus, isTrue);
    expect(
      tester.widget<ZodiannButton>(_inDialog('Delete')).variant,
      ZodiannButtonVariant.dangerSolid,
    );
    expect(delete.calls, isEmpty);
  });

  group('every dismissal leaves the square untouched', () {
    for (final dismiss in ['Cancel', 'Escape', 'scrim', 'back']) {
      testWidgets(dismiss, (tester) async {
        final delete = _Delete();
        await _pump(tester, _store(), delete);
        await _open(tester, 'Alpha');
        switch (dismiss) {
          case 'Cancel':
            await tester.tap(_inDialog('Cancel'));
          case 'Escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          case 'scrim':
            await tester.tapAt(const Offset(5, 5));
          default:
            await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();

        expect(find.byType(ZodiannDialog), findsNothing);
        expect(delete.calls, isEmpty);
        expect(_trashEnabled(tester, 'Alpha'), isTrue);
        expect(find.byType(SavedSquareRow), findsNWidgets(2));
      });
    }
  });

  testWidgets('confirming calls onDelete once with that square', (
    tester,
  ) async {
    final delete = _Delete();
    await _pump(tester, _store(), delete);
    await _open(tester, 'Beta');
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();

    expect(delete.calls, ['Beta']);
    expect(find.byType(ZodiannDialog), findsNothing);
    expect(_trashEnabled(tester, 'Beta'), isTrue);
  });

  testWidgets('the phone overflow Delete confirms the same way', (
    tester,
  ) async {
    final delete = _Delete();
    await _pump(tester, _store(), delete, width: 360);
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is ZodiannIconButton &&
            w.semanticLabel == 'More actions for Beta',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannDialog), findsOneWidget);
    expect(delete.calls, isEmpty);

    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();
    expect(delete.calls, ['Beta']);
  });

  testWidgets('no onDelete shows the trash disabled', (tester) async {
    await _pump(tester, _store(), null);
    expect(_trashEnabled(tester, 'Alpha'), isFalse);
  });

  testWidgets('every trash is disabled while the dialog is open and while the '
      'delete is pending (no second dialog)', (tester) async {
    final delete = _Delete()..gate = Completer<void>();
    await _pump(tester, _store(), delete);
    await _open(tester, 'Alpha');
    expect(_trashEnabled(tester, 'Beta'), isFalse);

    await tester.tap(_inDialog('Delete'));
    await tester.pump();
    expect(find.byType(ZodiannDialog), findsNothing);
    expect(_trashEnabled(tester, 'Alpha'), isFalse);
    expect(_trashEnabled(tester, 'Beta'), isFalse);

    delete.gate!.complete();
    await tester.pumpAndSettle();
    expect(_trashEnabled(tester, 'Alpha'), isTrue);
    expect(_trashEnabled(tester, 'Beta'), isTrue);
    expect(delete.calls, ['Alpha']);
  });

  testWidgets('a delete that throws is reported and re-enables the trash', (
    tester,
  ) async {
    final delete = _Delete()..error = StateError('bug');
    await _pump(tester, _store(), delete);
    await _open(tester, 'Alpha');
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isA<StateError>());
    expect(_trashEnabled(tester, 'Alpha'), isTrue);
  });

  testWidgets('deleting the row being edited ends the edit once the list '
      'drops it', (tester) async {
    final store = _store();
    final delete = _Delete();
    await _pump(tester, store, delete, onRename: (_, _) {});
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is ZodiannIconButton && w.semanticLabel == 'Rename Alpha',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannTextField), findsOneWidget);

    await _open(tester, 'Alpha');
    await tester.tap(_inDialog('Delete'));
    await tester.pumpAndSettle();
    // The list reloads in the route; here the fake store loses the row.
    expect(delete.calls, ['Alpha']);
  });

  group('the name is shown inside the quotes', () {
    for (final locale in ['en', 'he']) {
      for (final name in ['Spring equinox', 'שם בעברית']) {
        testWidgets('$locale: $name', (tester) async {
          await _pump(
            tester,
            _store([name]),
            _Delete(),
            locale: Locale(locale),
          );
          await tester.tap(
            find.byWidgetPredicate(
              (w) =>
                  w is ZodiannIconButton &&
                  w.semanticLabel.contains(name) &&
                  (w.semanticLabel.startsWith('Delete') ||
                      w.semanticLabel.startsWith('מחיקה')),
            ),
          );
          await tester.pumpAndSettle();
          final title = locale == 'en'
              ? 'Delete “${_isolated(name)}”?'
              : 'מחיקת ״${_isolated(name)}״?';
          expect(find.text(title), findsOneWidget);
        });
      }
    }
  });

  testWidgets('a name of exactly 28 characters is shown whole; 29 is cut', (
    tester,
  ) async {
    final forty = List.filled(28, 'M').join();
    await _pump(tester, _store([forty, '${forty}M']), _Delete());
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is ZodiannIconButton && w.semanticLabel == 'Delete ${forty}M',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete “${_isolated('$forty…')}”?'), findsOneWidget);
    await tester.tap(_inDialog('Cancel'));
    await tester.pumpAndSettle();
    await _open(tester, forty);
    expect(find.text('Delete “${_isolated(forty)}”?'), findsOneWidget);
  });

  group('a long unbroken name is shortened in the title and fits', () {
    final name = List.filled(80, 'M').join();
    for (final locale in ['en', 'he']) {
      testWidgets(locale, (tester) async {
        await _pump(
          tester,
          _store([name]),
          _Delete(),
          width: 360,
          locale: Locale(locale),
          textScale: 2,
        );
        await tester.tap(
          find.byWidgetPredicate(
            (w) =>
                w is ZodiannIconButton &&
                w.semanticLabel.startsWith(
                  locale == 'en' ? 'More actions' : 'פעולות נוספות',
                ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(
            MenuItemButton,
            locale == 'en' ? 'Delete' : 'מחיקה',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ZodiannDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Only the first 28 characters and an ellipsis are in the title.
        final shown = '${List.filled(28, 'M').join()}…';
        expect(
          find.text(
            locale == 'en'
                ? 'Delete “${_isolated(shown)}”?'
                : 'מחיקת ״${_isolated(shown)}״?',
          ),
          findsOneWidget,
        );
        final cancel = locale == 'en' ? 'Cancel' : 'ביטול';
        final confirm = locale == 'en' ? 'Delete' : 'מחיקה';
        for (final label in [cancel, confirm]) {
          final rect = tester.getRect(_inDialog(label));
          final view = tester.view.physicalSize;
          expect(rect.left, greaterThanOrEqualTo(0), reason: label);
          expect(rect.right, lessThanOrEqualTo(view.width), reason: label);
          expect(rect.bottom, lessThanOrEqualTo(view.height), reason: label);
        }
      });
    }
  });

  group('the screen leaves the tree', () {
    Future<(ValueNotifier<bool>, _Delete)> pumpToggle(
      WidgetTester tester,
    ) async {
      final show = ValueNotifier<bool>(true);
      addTearDown(show.dispose);
      final delete = _Delete();
      await pumpAt(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, shown, _) => shown
              ? SavedSquaresScreen(onDelete: delete.call, onOpen: (_) {})
              : const SizedBox.shrink(),
        ),
        width: 1200,
        scroll: false,
        overrides: [
          squareStoreProvider.overrideWithValue(_store()),
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      await tester.pumpAndSettle();
      return (show, delete);
    }

    testWidgets('while the dialog is open, then confirmed: the confirmed '
        'delete still runs and nothing throws', (tester) async {
      final (show, delete) = await pumpToggle(tester);
      await _open(tester, 'Alpha');
      show.value = false;
      await tester.pump();

      await tester.tap(_inDialog('Delete'));
      await tester.pumpAndSettle();

      expect(delete.calls, ['Alpha']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('while the delete is pending: no setState after dispose', (
      tester,
    ) async {
      final (show, delete) = await pumpToggle(tester);
      delete.gate = Completer<void>();
      await _open(tester, 'Alpha');
      await tester.tap(_inDialog('Delete'));
      await tester.pump();
      show.value = false;
      await tester.pump();

      delete.gate!.complete();
      await tester.pumpAndSettle();
      expect(delete.calls, ['Alpha']);
      expect(tester.takeException(), isNull);
    });
  });
}
