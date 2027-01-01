// ZOD-DAT-008: the Export and Import rows of the Your data panel: the flows run
// from the buttons, every outcome has its message in both languages, and no
// button can start while another operation is pending.
import 'dart:async';

import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/export_backup.dart';
import 'package:astro_mobile/src/backup/import_backup.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/settings/your_data_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

/// An import the test scripts.
class _Session implements ImportSession {
  _Session({this.preview, this.pickError, this.result = ImportResult.done});

  final ImportPreview? preview;
  final Object? pickError;
  ImportResult result;
  Object? applyError;
  Completer<void>? applyGate;
  Completer<void>? pickGate;
  void Function()? onApply;
  int applies = 0;

  @override
  Future<ImportPreview?> pick() async {
    await pickGate?.future;
    if (pickError != null) throw pickError!;
    return preview;
  }

  @override
  Future<ImportResult> apply() async {
    applies++;
    onApply?.call();
    await applyGate?.future;
    if (applyError != null) throw applyError!;
    return result;
  }
}

const _preview = ImportPreview(squaresToAdd: 3, stored: 4, settingCount: 2);

class _Rig {
  _Rig({this.session, this.exportResult = const ExportShared()});

  final _Session? session;
  ExportResult exportResult;
  Object? exportError;
  Completer<void>? exportGate;
  int exports = 0;
  int deletes = 0;

  List<Override> get overrides => [
    exportBackupProvider.overrideWithValue(() async {
      exports++;
      await exportGate?.future;
      if (exportError != null) throw exportError!;
      return exportResult;
    }),
    if (session != null) importBackupProvider.overrideWithValue(() => session!),
    deleteAllDataProvider.overrideWithValue(() async {
      deletes++;
      return DeleteAllResult.done;
    }),
  ];
}

Future<void> _pump(
  WidgetTester tester,
  _Rig rig, {
  Locale locale = const Locale('en'),
  double width = 1200,
}) => pumpAt(
  tester,
  const YourDataPanel(),
  width: width,
  locale: locale,
  overrides: rig.overrides,
);

Finder _button(String label) => find.descendant(
  of: find.byType(YourDataPanel),
  matching: find.widgetWithText(ZodiannButton, label),
);
bool _enabled(WidgetTester tester, String label) =>
    tester.widget<ZodiannButton>(_button(label)).onPressed != null;

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_button(label));
  await tester.pumpAndSettle();
}

Finder _dialogText(String text) =>
    find.descendant(of: find.byType(ZodiannDialog), matching: find.text(text));

Future<void> _ok(WidgetTester tester, [String label = 'OK']) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ZodiannDialog),
      matching: find.widgetWithText(ZodiannButton, label),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('export', () {
    testWidgets('runs the flow and shows nothing after a clean share', (
      tester,
    ) async {
      final rig = _Rig();
      await _pump(tester, rig);
      await _tap(tester, 'Export');
      expect(rig.exports, 1);
      expect(find.byType(ZodiannDialog), findsNothing);
      expect(_enabled(tester, 'Export'), isTrue);
    });

    testWidgets('a failed export says so', (tester) async {
      final rig = _Rig(exportResult: const ExportFailed());
      await _pump(tester, rig);
      await _tap(tester, 'Export');
      expect(_dialogText('Export failed'), findsOneWidget);
      expect(
        _dialogText('The backup could not be made. Please try again.'),
        findsOneWidget,
      );
      await _ok(tester);
      expect(find.byType(ZodiannDialog), findsNothing);
    });

    testWidgets('unreadable squares left out are announced (he)', (
      tester,
    ) async {
      final rig = _Rig(exportResult: const ExportSharedWithSkipped(2));
      await _pump(tester, rig, locale: const Locale('he'));
      await _tap(tester, 'ייצוא');
      expect(_dialogText('חלק מהריבועים חסרים'), findsOneWidget);
      expect(
        _dialogText('לא ניתן היה לקרוא שני ריבועים שמורים, והם אינם בגיבוי.'),
        findsOneWidget,
      );
    });

    testWidgets('a bug is reported, the user is told, the buttons return', (
      tester,
    ) async {
      final rig = _Rig()..exportError = StateError('bug');
      await _pump(tester, rig);
      await tester.tap(_button('Export'));
      await tester.pumpAndSettle();
      expect(_dialogText('Export failed'), findsOneWidget);
      await _ok(tester);
      expect(tester.takeException(), isA<StateError>());
      expect(_enabled(tester, 'Export'), isTrue);
    });
  });

  group('import', () {
    testWidgets('confirms with the counts, then imports (en)', (tester) async {
      final session = _Session(preview: _preview);
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      expect(_dialogText('Import this backup?'), findsOneWidget);
      expect(
        _dialogText(
          '3 squares will be added, and your current settings will be '
          'replaced. Your saved squares are kept.',
        ),
        findsOneWidget,
      );
      expect(session.applies, 0);
      await _ok(tester, 'Import');
      expect(session.applies, 1);
      expect(_dialogText('Backup imported'), findsOneWidget);
      expect(
        _dialogText('3 squares were added, and your settings were replaced.'),
        findsOneWidget,
      );
    });

    testWidgets('confirms with the counts, then imports (he)', (tester) async {
      final session = _Session(preview: _preview);
      await _pump(tester, _Rig(session: session), locale: const Locale('he'));
      await _tap(tester, 'ייבוא');
      expect(_dialogText('לייבא את הגיבוי?'), findsOneWidget);
      expect(
        _dialogText(
          '3 ריבועים יתווספו, וההגדרות הנוכחיות שלכם יוחלפו. '
          'הריבועים השמורים שלכם יישארו.',
        ),
        findsOneWidget,
      );
      await _ok(tester, 'ייבוא');
      expect(_dialogText('הגיבוי יובא'), findsOneWidget);
    });

    testWidgets('the result speaks the language the import switched to', (
      tester,
    ) async {
      final locale = ValueNotifier(const Locale('en'));
      addTearDown(locale.dispose);
      final session = _Session(preview: _preview)
        ..onApply = () => locale.value = const Locale('he');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: _Rig(session: session).overrides,
          child: ValueListenableBuilder<Locale>(
            valueListenable: locale,
            builder: (context, value, _) => MaterialApp(
              theme: ZodiannTheme.porcelain,
              locale: value,
              localizationsDelegates: const [
                ZodiannLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: ZodiannLocalizations.supportedLocales,
              home: const Scaffold(
                body: SingleChildScrollView(child: YourDataPanel()),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _tap(tester, 'Import');
      await _ok(tester, 'Import');
      expect(_dialogText('הגיבוי יובא'), findsOneWidget);
      expect(_dialogText('Backup imported'), findsNothing);
    });

    testWidgets('Cancel and Escape import nothing', (tester) async {
      final session = _Session(preview: _preview);
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      await _ok(tester, 'Cancel');
      expect(session.applies, 0);
      expect(find.byType(ZodiannDialog), findsNothing);
      await _tap(tester, 'Import');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(session.applies, 0);
      expect(_enabled(tester, 'Import'), isTrue);
    });

    testWidgets('a cancelled picker shows nothing', (tester) async {
      final session = _Session();
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      expect(find.byType(ZodiannDialog), findsNothing);
      expect(_enabled(tester, 'Import'), isTrue);
    });

    for (final (problem, english) in [
      (BackupProblem.notJson, "This file can't be read as a backup."),
      (BackupProblem.notABackup, 'This file is not a Zodiann backup.'),
      (BackupProblem.noVersion, 'This backup has no version number'),
      (BackupProblem.newerVersion, 'This backup was made by a newer version'),
      (BackupProblem.invalid, 'This backup is damaged or incomplete.'),
      (BackupProblem.tooLarge, 'This file is too large to be a backup'),
      (
        BackupProblem.tooManySquares,
        'This backup holds more than the 100 squares',
      ),
    ]) {
      testWidgets('a ${problem.name} file is refused with its message', (
        tester,
      ) async {
        final session = _Session(pickError: BackupFormatException(problem));
        await _pump(tester, _Rig(session: session));
        await _tap(tester, 'Import');
        expect(_dialogText("This file can't be imported"), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ZodiannDialog),
            matching: find.textContaining(english),
          ),
          findsOneWidget,
        );
        expect(find.text('Import this backup?'), findsNothing);
        expect(session.applies, 0);
        await _ok(tester);
        expect(_enabled(tester, 'Import'), isTrue);
      });
    }

    testWidgets('a refusal in Hebrew isolates the Latin names (ZOD-L10-006)', (
      tester,
    ) async {
      final session = _Session(
        pickError: const BackupFormatException(BackupProblem.notABackup),
      );
      await _pump(tester, _Rig(session: session), locale: const Locale('he'));
      await _tap(tester, 'ייבוא');
      expect(
        _dialogText('הקובץ אינו גיבוי של \u2066Zodiann\u2069. לא יובא דבר.'),
        findsOneWidget,
      );
      await _ok(
        tester,
        lookupZodiannLocalizations(const Locale('he')).settingsDataResultOk,
      );
    });

    testWidgets('a backup that would pass the cap says how many (en)', (
      tester,
    ) async {
      final session = _Session(
        pickError: const BackupTooManySquaresException(99, 2),
      );
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      expect(_dialogText('Not enough room'), findsOneWidget);
      expect(
        _dialogText(
          'The backup has 2 squares and you already have 99 saved. That would '
          'pass the limit of 100. Nothing was imported. Delete some saved '
          'squares and try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Import this backup?'), findsNothing);
    });

    testWidgets('a backup that would pass the cap says how many (he)', (
      tester,
    ) async {
      final session = _Session(
        pickError: const BackupTooManySquaresException(100, 1),
      );
      await _pump(tester, _Rig(session: session), locale: const Locale('he'));
      await _tap(tester, 'ייבוא');
      expect(_dialogText('אין מספיק מקום'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ZodiannDialog),
          matching: find.textContaining('בגיבוי יש ריבוע אחד'),
        ),
        findsOneWidget,
      );
    });

    for (final (result, title, body) in [
      (
        ImportResult.squaresAddedSettingsFailed,
        'Import incomplete',
        'The squares were added, but your settings could not be replaced.',
      ),
      (
        ImportResult.full,
        'Not enough room',
        'Your saved squares filled up before the import finished.',
      ),
      (ImportResult.failed, 'Import failed', 'Nothing was imported.'),
    ]) {
      testWidgets('the ${result.name} result has its message', (tester) async {
        final session = _Session(preview: _preview, result: result);
        await _pump(tester, _Rig(session: session));
        await _tap(tester, 'Import');
        await _ok(tester, 'Import');
        expect(_dialogText(title), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ZodiannDialog),
            matching: find.textContaining(body),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('an unexpected error while picking is reported and told', (
      tester,
    ) async {
      final session = _Session(pickError: StateError('picker crashed'));
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      expect(_dialogText('Import failed'), findsOneWidget);
      await _ok(tester);
      expect(tester.takeException(), isA<StateError>());
      expect(_enabled(tester, 'Import'), isTrue);
    });

    testWidgets('a storage failure while picking says it failed', (
      tester,
    ) async {
      final session = _Session(
        pickError: StorageException(StorageFailureKind.unavailable, 'down'),
      );
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      expect(_dialogText('Import failed'), findsOneWidget);
    });

    testWidgets('a bug while applying is reported and the buttons return', (
      tester,
    ) async {
      final session = _Session(preview: _preview)..applyError = StateError('x');
      await _pump(tester, _Rig(session: session));
      await _tap(tester, 'Import');
      await _ok(tester, 'Import');
      expect(_dialogText('Import failed'), findsOneWidget);
      await _ok(tester);
      expect(tester.takeException(), isA<StateError>());
      expect(_enabled(tester, 'Import'), isTrue);
    });
  });

  group('one operation at a time', () {
    testWidgets('while the import dialog is open, Export and Delete are off', (
      tester,
    ) async {
      final session = _Session(preview: _preview);
      final rig = _Rig(session: session);
      await _pump(tester, rig);
      await _tap(tester, 'Import');
      for (final label in ['Export', 'Import', 'Delete']) {
        expect(_enabled(tester, label), isFalse, reason: label);
      }
      await _ok(tester, 'Cancel');
      for (final label in ['Export', 'Import', 'Delete']) {
        expect(_enabled(tester, label), isTrue, reason: label);
      }
    });

    testWidgets('while the import works, nothing else can start', (
      tester,
    ) async {
      final session = _Session(preview: _preview)..applyGate = Completer();
      final rig = _Rig(session: session);
      await _pump(tester, rig);
      await _tap(tester, 'Import');
      await tester.tap(
        find.descendant(
          of: find.byType(ZodiannDialog),
          matching: find.widgetWithText(ZodiannButton, 'Import'),
        ),
      );
      await tester.pump();
      for (final label in ['Export', 'Import', 'Delete']) {
        expect(_enabled(tester, label), isFalse, reason: label);
      }
      session.applyGate!.complete();
      await tester.pumpAndSettle();
      await _ok(tester);
      for (final label in ['Export', 'Import', 'Delete']) {
        expect(_enabled(tester, label), isTrue, reason: label);
      }
      expect(rig.deletes, 0);
    });

    testWidgets('while the delete dialog is open, Export and Import are off', (
      tester,
    ) async {
      final rig = _Rig(session: _Session(preview: _preview));
      await _pump(tester, rig);
      await _tap(tester, 'Delete');
      expect(find.text('Delete all data?'), findsOneWidget);
      expect(_enabled(tester, 'Export'), isFalse);
      expect(_enabled(tester, 'Import'), isFalse);
    });

    testWidgets('while an export runs, Import and Delete are off', (
      tester,
    ) async {
      final rig = _Rig(session: _Session(preview: _preview))
        ..exportGate = Completer();
      await _pump(tester, rig);
      await tester.tap(_button('Export'));
      await tester.pump();
      expect(_enabled(tester, 'Import'), isFalse);
      expect(_enabled(tester, 'Delete'), isFalse);
      rig.exportGate!.complete();
      await tester.pumpAndSettle();
      expect(_enabled(tester, 'Import'), isTrue);
    });
  });
}
