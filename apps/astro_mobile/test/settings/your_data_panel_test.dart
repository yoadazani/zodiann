// ZOD-SET-005: the Your data panel: Export, Import and Delete all data behind a
// confirmation dialog whose confirm calls a hook (Export and Import: ZOD-DAT-008).
import 'dart:async';

import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/settings/your_data_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

/// A counting hook; [body] runs after the count.
class _Hook {
  int calls = 0;
  Future<void> Function()? body;
  DeleteAllResult result = DeleteAllResult.done;

  Future<DeleteAllResult> call() async {
    calls++;
    await body?.call();
    return result;
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Hook hook, {
  double width = 1200,
  Locale locale = const Locale('en'),
  double textScale = 1,
  Widget child = const YourDataPanel(),
}) => pumpAt(
  tester,
  child,
  width: width,
  locale: locale,
  textScale: textScale,
  overrides: [deleteAllDataProvider.overrideWithValue(hook.call)],
);

Finder _button(String label) => find.widgetWithText(ZodiannButton, label);
Finder _dialog() => find.byType(ZodiannDialog);
Finder _confirm() => find.descendant(
  of: _dialog(),
  matching: find.widgetWithText(ZodiannButton, 'Delete all data'),
);
Finder _cancel() => find.descendant(
  of: _dialog(),
  matching: find.widgetWithText(ZodiannButton, 'Cancel'),
);

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(_button('Delete'));
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, Finder f) =>
    tester.widget<ZodiannButton>(f).onPressed != null;

void main() {
  testWidgets('shows the three rows with their hints (en)', (tester) async {
    await _pump(tester, _Hook());
    expect(find.text('Export backup'), findsOneWidget);
    expect(
      find.text('One JSON file with your settings and saved squares'),
      findsOneWidget,
    );
    expect(find.text('Import backup'), findsOneWidget);
    expect(
      find.text('Replaces settings and adds the squares from the file'),
      findsOneWidget,
    );
    expect(find.text('Delete all data'), findsOneWidget);
    expect(
      find.text('Removes settings and all saved squares from this device'),
      findsOneWidget,
    );
  });

  testWidgets('shows the three rows (he)', (tester) async {
    await _pump(tester, _Hook(), locale: const Locale('he'));
    expect(find.text('ייצוא גיבוי'), findsOneWidget);
    expect(find.text('ייבוא גיבוי'), findsOneWidget);
    expect(find.text('מחיקת כל הנתונים'), findsOneWidget);
    expect(find.text('מחיקה'), findsOneWidget);
  });

  testWidgets('Export and Import are enabled (ZOD-DAT-008)', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _Hook());
    for (final label in ['Export', 'Import']) {
      expect(_enabled(tester, _button(label)), isTrue, reason: label);
      expect(
        tester.getSemantics(_button(label)),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
        reason: label,
      );
    }
    semantics.dispose();
  });

  testWidgets('Delete is a danger row with an enabled danger button', (
    tester,
  ) async {
    await _pump(tester, _Hook());
    final button = tester.widget<ZodiannButton>(_button('Delete'));
    expect(button.variant, ZodiannButtonVariant.danger);
    expect(button.onPressed, isNotNull);
    final context = tester.element(find.text('Delete all data'));
    final danger = Theme.of(context).extension<ZodiannSurfaces>()!.danger;
    expect(
      tester.widget<Text>(find.text('Delete all data')).style?.color,
      danger,
    );
  });

  testWidgets('Cancel closes the dialog and runs nothing', (tester) async {
    final hook = _Hook();
    await _pump(tester, hook);
    await _openDialog(tester);
    expect(find.text('Delete all data?'), findsOneWidget);
    expect(
      find.text(
        'Your settings and all saved squares will be removed from this '
        'device. This cannot be undone. Export a backup first if you may '
        'need them.',
      ),
      findsOneWidget,
    );
    await tester.tap(_cancel());
    await tester.pumpAndSettle();
    expect(_dialog(), findsNothing);
    expect(hook.calls, 0);
  });

  group('dismissal is not consent', () {
    testWidgets('Escape', (tester) async {
      final hook = _Hook();
      await _pump(tester, hook);
      await _openDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_dialog(), findsNothing);
      expect(hook.calls, 0);
    });

    testWidgets('a scrim tap', (tester) async {
      final hook = _Hook();
      await _pump(tester, hook);
      await _openDialog(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(_dialog(), findsNothing);
      expect(hook.calls, 0);
    });

    testWidgets('the back button', (tester) async {
      final hook = _Hook();
      await _pump(tester, hook);
      await _openDialog(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_dialog(), findsNothing);
      expect(hook.calls, 0);
    });
  });

  testWidgets('confirm runs the hook once, and only after the tap', (
    tester,
  ) async {
    final hook = _Hook();
    await _pump(tester, hook);
    await _openDialog(tester);
    expect(hook.calls, 0);
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(_dialog(), findsNothing);
    expect(hook.calls, 1);
  });

  testWidgets('the Delete button is disabled while the dialog is open', (
    tester,
  ) async {
    await _pump(tester, _Hook());
    await _openDialog(tester);
    expect(_enabled(tester, _button('Delete')), isFalse);
    await tester.tap(_cancel());
    await tester.pumpAndSettle();
    expect(_enabled(tester, _button('Delete')), isTrue);
  });

  testWidgets('a busy wipe says so and frees the button (en)', (tester) async {
    final hook = _Hook()..result = DeleteAllResult.busy;
    await _pump(tester, hook);
    await _openDialog(tester);
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(find.text('Another operation is running'), findsOneWidget);
    expect(
      find.text(
        'Nothing was deleted, because an import is still running. '
        'Wait for it to finish and try again.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ZodiannButton, 'OK'));
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannDialog), findsNothing);
    expect(_enabled(tester, _button('Delete')), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a busy wipe says so (he)', (tester) async {
    final hook = _Hook()..result = DeleteAllResult.busy;
    await _pump(tester, hook, locale: const Locale('he'));
    await tester.tap(_button('מחיקה'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: _dialog(),
        matching: find.widgetWithText(ZodiannButton, 'מחיקת כל הנתונים'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('פעולה אחרת מתבצעת'), findsOneWidget);
    expect(
      find.text('לא נמחק דבר, כי ייבוא עדיין מתבצע. המתינו לסיומו ונסו שוב.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ZodiannButton, 'אישור'), findsOneWidget);
  });

  testWidgets('a hook that throws still frees the button', (tester) async {
    final hook = _Hook()..body = () async => throw StateError('wipe failed');
    await _pump(tester, hook);
    await _openDialog(tester);
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isA<StateError>());
    expect(_enabled(tester, _button('Delete')), isTrue);
  });

  testWidgets('a slow hook keeps the button disabled until it completes', (
    tester,
  ) async {
    final done = Completer<void>();
    final hook = _Hook()..body = () => done.future;
    await _pump(tester, hook);
    await _openDialog(tester);
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(_enabled(tester, _button('Delete')), isFalse);
    done.complete();
    await tester.pumpAndSettle();
    expect(_enabled(tester, _button('Delete')), isTrue);
  });

  testWidgets('confirm after the panel left the tree still runs the hook', (
    tester,
  ) async {
    final hook = _Hook();
    final show = ValueNotifier(true);
    await _pump(
      tester,
      hook,
      child: ValueListenableBuilder<bool>(
        valueListenable: show,
        builder: (_, on, _) =>
            on ? const YourDataPanel() : const SizedBox.shrink(),
      ),
    );
    await _openDialog(tester);
    show.value = false;
    await tester.pump();
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(hook.calls, 1);
  });

  testWidgets('Cancel has focus when the dialog opens', (tester) async {
    await _pump(tester, _Hook());
    await _openDialog(tester);
    var onCancel = false;
    FocusManager.instance.primaryFocus!.context!.visitAncestorElements((e) {
      final w = e.widget;
      if (w is ZodiannButton) {
        onCancel = w.label == 'Cancel';
        return false;
      }
      return true;
    });
    expect(onCancel, isTrue);
  });

  testWidgets('the default hook is a no-op', (tester) async {
    await pumpAt(tester, const YourDataPanel(), width: 1200);
    await _openDialog(tester);
    await tester.tap(_confirm());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_dialog(), findsNothing);
  });

  for (final locale in [const Locale('en'), const Locale('he')]) {
    for (final width in [360.0, 600.0, 1200.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('layout: ${locale.languageCode} $width x$scale', (
          tester,
        ) async {
          await _pump(
            tester,
            _Hook(),
            width: width,
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final rects = [
            for (final e in find.byType(ZodiannButton).evaluate())
              tester.getRect(find.byWidget(e.widget)),
          ];
          expect(rects, hasLength(3));
          for (final r in rects) {
            expect(r.height, greaterThanOrEqualTo(minTarget));
            expect(r.width, greaterThanOrEqualTo(minTarget));
          }
          for (var i = 1; i < rects.length; i++) {
            expect(
              rects[i].top - rects[i - 1].bottom,
              greaterThanOrEqualTo(minTargetGap),
            );
          }
          if (width == 360 && scale == 1) {
            // Each button sits beside its label, not stacked below it.
            final labels = locale.languageCode == 'en'
                ? ['Export backup', 'Import backup', 'Delete all data']
                : ['ייצוא גיבוי', 'ייבוא גיבוי', 'מחיקת כל הנתונים'];
            for (var i = 0; i < 3; i++) {
              final l = tester.getRect(find.text(labels[i]));
              if (locale.languageCode == 'en') {
                expect(
                  rects[i].left,
                  greaterThanOrEqualTo(l.right),
                  reason: labels[i],
                );
              } else {
                expect(
                  rects[i].right,
                  lessThanOrEqualTo(l.left),
                  reason: labels[i],
                );
              }
            }
          }
        });
      }
    }
  }
}
