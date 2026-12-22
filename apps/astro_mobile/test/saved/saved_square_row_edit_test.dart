// ZOD-DAT-003: a saved square's row while its name is being edited.
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../settings/settings_harness.dart';

SquareConfig _square({String name = 'Spring equinox 2026'}) => SquareConfig(
  id: 'a',
  name: name,
  mode: SquareMode.dates,
  anchor: OffsetDateTime(DateTime.utc(2026, 3, 20), 0),
  size: 17,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 11, 2),
);

class _Calls {
  final List<String> submitted = [];
  int cancel = 0;
  int rename = 0;
  bool result = true;
}

Widget _row(
  SquareConfig square,
  _Calls calls, {
  bool compact = false,
  bool editing = true,
  bool saving = false,
}) => SavedSquareRow(
  square: square,
  compact: compact,
  editing: editing,
  saving: saving,
  onOpen: () {},
  onRename: () => calls.rename++,
  onDelete: () {},
  onRenameSubmit: (name) async {
    calls.submitted.add(name);
    return calls.result;
  },
  onRenameCancel: () => calls.cancel++,
);

Future<void> _pump(
  WidgetTester tester,
  Widget row, {
  double width = 1200,
  Locale locale = const Locale('en'),
  double textScale = 1,
}) => pumpAt(
  tester,
  row,
  width: width,
  locale: locale,
  textScale: textScale,
  overrides: [squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0))],
);

Finder get _field => find.byType(ZodiannTextField);
Finder get _editable => find.byType(EditableText);
Finder get _save => find.widgetWithText(ZodiannButton, 'Save');
Finder get _cancel => find.widgetWithText(ZodiannButton, 'Cancel');
Finder _icon(String label) => find.byWidgetPredicate(
  (w) => w is ZodiannIconButton && w.semanticLabel == label,
);

void main() {
  testWidgets('wide: an inline field with the whole name selected and '
      'focused, Save in place of Open, pencil and trash kept', (tester) async {
    await _pump(tester, _row(_square(), _Calls()));
    await tester.pump();
    final field = tester.widget<ZodiannTextField>(_field);
    expect(field.inline, isTrue);
    expect(field.controller!.text, 'Spring equinox 2026');
    expect(
      field.controller!.selection,
      const TextSelection(baseOffset: 0, extentOffset: 19),
    );
    expect(field.focusNode!.hasFocus, isTrue);
    expect(tester.getSize(find.byKey(ZodiannTextField.inputBoxKey)).height, 36);
    expect(
      tester.getSize(find.byKey(ZodiannTextField.inputBoxKey)).width,
      lessThanOrEqualTo(380),
    );
    final save = tester.widget<ZodiannButton>(_save);
    expect(save.variant, ZodiannButtonVariant.primary);
    expect(save.size, ZodiannButtonSize.small);
    expect(save.icon, isNotNull);
    expect(find.text('Open'), findsNothing);
    expect(_icon('Rename Spring equinox 2026'), findsOneWidget);
    expect(_icon('Delete Spring equinox 2026'), findsOneWidget);
    expect(find.text('Updated'), findsOneWidget);
  });

  testWidgets('the field is named for the screen reader with the square', (
    tester,
  ) async {
    await _pump(tester, _row(_square(), _Calls()));
    // Not the pencil's "Rename <name>": two nodes would announce the same.
    expect(field(tester).label, 'Name Spring equinox 2026');
    expect(find.bySemanticsLabel('Rename Spring equinox 2026'), findsOneWidget);
  });

  testWidgets('Escape does nothing while the name is being saved', (
    tester,
  ) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls, saving: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(calls.cancel, 0);
  });

  testWidgets('typing then Save submits the typed text', (tester) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.enterText(_editable, 'Autumn');
    await tester.tap(_save);
    await tester.pump();
    expect(calls.submitted, ['Autumn']);
  });

  testWidgets('Enter submits', (tester) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.enterText(_editable, 'Autumn');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(calls.submitted, ['Autumn']);
  });

  testWidgets('a blank name shows the error, does not submit, and typing '
      'clears it', (tester) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.enterText(_editable, '   ');
    await tester.tap(_save);
    await tester.pump();
    expect(calls.submitted, isEmpty);
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(_editable, 'x');
    await tester.pump();
    expect(find.text('Enter a name.'), findsNothing);
  });

  testWidgets('Escape cancels from the field and from the Save button', (
    tester,
  ) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(calls.cancel, 1);
    tester.widget<ZodiannButton>(_save); // exists
    // Focus the Save button, then Escape.
    final saveFocus = Focus.of(tester.element(_save), scopeOk: false);
    saveFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(calls.cancel, 2);
  });

  testWidgets('while saving, Save is disabled and Enter does nothing', (
    tester,
  ) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls, saving: true));
    expect(tester.widget<ZodiannButton>(_save).onPressed, isNull);
    await tester.enterText(_editable, 'Autumn');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(calls.submitted, isEmpty);
  });

  testWidgets('the wide pencil, while editing, calls onRename', (tester) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.tap(_icon('Rename Spring equinox 2026'));
    expect(calls.rename, 1);
  });

  testWidgets('leaving and re-entering edit mode starts from the stored name', (
    tester,
  ) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls));
    await tester.enterText(_editable, 'Draft');
    await _pump(tester, _row(_square(), calls, editing: false));
    expect(_field, findsNothing);
    expect(find.text('Spring equinox 2026'), findsOneWidget);
    await _pump(tester, _row(_square(), calls));
    expect(field(tester).controller!.text, 'Spring equinox 2026');
  });

  testWidgets('phone: Cancel and Save under the meta, no overflow button', (
    tester,
  ) async {
    final calls = _Calls();
    await _pump(tester, _row(_square(), calls, compact: true), width: 360);
    expect(_cancel, findsOneWidget);
    expect(_save, findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is ZodiannIconButton && w.semanticLabel.startsWith('More'),
      ),
      findsNothing,
    );
    final meta = tester.getRect(find.byType(ZodiannTag));
    expect(tester.getRect(_save).top, greaterThan(meta.bottom - 1));
    await tester.tap(_cancel);
    expect(calls.cancel, 1);
    await tester.tap(_save);
    await tester.pump();
    expect(calls.submitted, ['Spring equinox 2026']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(calls.cancel, 2);
  });

  testWidgets('Hebrew: the field text starts at the right, Save is mirrored, '
      'no overflow', (tester) async {
    await _pump(
      tester,
      _row(_square(name: 'שוויון האביב'), _Calls()),
      locale: const Locale('he'),
    );
    expect(tester.takeException(), isNull);
    final render = tester.state<EditableTextState>(_editable).renderEditable;
    final caret = render.localToGlobal(
      render.getLocalRectForCaret(const TextPosition(offset: 0)).topLeft,
    );
    final box = tester.getRect(find.byKey(ZodiannTextField.inputBoxKey));
    expect(caret.dx, greaterThan(box.center.dx));
    // Mirrored: Save is right of the pencil (left of it in English).
    expect(
      tester.getRect(find.byType(ZodiannButton)).center.dx,
      greaterThan(tester.getRect(_icon('שינוי שם: שוויון האביב')).center.dx),
    );
  });

  for (final locale in [const Locale('en'), const Locale('he')]) {
    for (final entry in {360.0: true, 1200.0: false}.entries) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'layout: ${locale.languageCode} ${entry.key} x$scale, targets >= 44',
          (tester) async {
            await _pump(
              tester,
              _row(
                _square(name: 'א' * 30 + ' b' * 15),
                _Calls(),
                compact: entry.value,
              ),
              width: entry.key,
              locale: locale,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            for (final e in [
              ...find.byType(ZodiannButton).evaluate(),
              ...find.byType(ZodiannIconButton).evaluate(),
            ]) {
              final r = tester.getRect(find.byWidget(e.widget));
              expect(r.height, greaterThanOrEqualTo(minTarget));
              expect(r.width, greaterThanOrEqualTo(minTarget));
            }
          },
        );
      }
    }
  }
}

ZodiannTextField field(WidgetTester tester) =>
    tester.widget<ZodiannTextField>(find.byType(ZodiannTextField));
