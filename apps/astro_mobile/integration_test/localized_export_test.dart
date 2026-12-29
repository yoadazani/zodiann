// ZOD-XLS-016: the localized Excel and cell-list CSV exports on the phone, with
// the real app: a Hebrew and an English export of the same square go through the
// real isolate build and the real delivery, which writes each file to the app's
// temporary storage; the test reads the written files back and checks the sheet
// names, the Cell list headers, the reading direction of each sheet and the CSV
// header row.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/localized_export_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// The result is read from logcat (`adb logcat -d -s flutter`).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:xml/xml.dart';

void _mark(String line) {
  // ignore: avoid_print
  print('XLS016 $line');
}

/// What the test reads back from a written workbook.
class _Book {
  _Book(Uint8List bytes) {
    final zip = ZipDecoder().decodeBytes(bytes);
    String text(String name) => utf8.decode(
      zip.files.firstWhere((f) => f.name == name).content as List<int>,
    );
    final book = XmlDocument.parse(text('xl/workbook.xml'));
    final rels = {
      for (final r in XmlDocument.parse(
        text('xl/_rels/workbook.xml.rels'),
      ).findAllElements('Relationship'))
        r.getAttribute('Id')!: 'xl/${r.getAttribute('Target')!}',
    };
    for (final s in book.findAllElements('sheet')) {
      final name = s.getAttribute('name')!;
      final doc = XmlDocument.parse(text(rels[s.getAttribute('r:id')]!));
      names.add(name);
      hidden[name] = s.getAttribute('state') == 'hidden';
      rightToLeft[name] =
          doc.findAllElements('sheetView').first.getAttribute('rightToLeft') ==
          '1';
      inlineStrings[name] = [
        for (final c in doc.findAllElements('c'))
          if (c.getAttribute('t') == 'inlineStr') c.innerText,
      ];
    }
    for (final d in book.findAllElements('definedName')) {
      definedNames.add(d.getAttribute('name')!);
    }
  }

  final names = <String>[];
  final hidden = <String, bool>{};
  final rightToLeft = <String, bool>{};
  final inlineStrings = <String, List<String>>{};
  final definedNames = <String>[];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Hebrew and English exports differ in the language of the file', (
    tester,
  ) async {
    final overrides = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: const [Locale('en')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZodiannApp)),
    );
    container.read(squareStateProvider.notifier)
      ..setMode(SquareMode.dates)
      ..setSize(17);

    for (final lang in ['he', 'en']) {
      final l = lookupZodiannLocalizations(Locale(lang));
      // Only this language's files: the folder is this test app's own
      // temporary storage.
      final exports = await container.read(exportDirectoryProvider)();
      if (exports.existsSync()) exports.deleteSync(recursive: true);

      await container.read(exportControllerProvider.notifier).run(l);
      await container.read(exportControllerProvider.notifier).runCellListCsv(l);

      final root = await container.read(exportDirectoryProvider)();
      final written = {
        for (final f in root.listSync(recursive: true).whereType<File>())
          f.uri.pathSegments.last: f,
      };
      final xlsx = written['gann-square-of-nine_dates_17x17.xlsx'];
      final csv = written['gann-square-of-nine_dates_17x17_cell-list.csv'];
      expect(xlsx, isNotNull, reason: '$lang xlsx');
      expect(csv, isNotNull, reason: '$lang csv');

      final book = _Book(xlsx!.readAsBytesSync());
      final square = l.xlsSheetSquare;
      final cellList = l.xlsSheetCellList;
      final details = l.xlsSheetDetails;
      expect(book.names, [square, cellList, details, 'Helper']);
      expect(book.hidden['Helper'], isTrue);
      final hebrew = lang == 'he';
      expect(book.rightToLeft, {
        square: false,
        cellList: hebrew,
        details: hebrew,
        'Helper': false,
      });
      expect(book.definedNames.toSet(), {'Anchor'});
      expect(
        book.inlineStrings[cellList],
        containsAll([l.xlsHeaderNumber, l.xlsHeaderDate, l.xlsHeaderWeekday]),
      );
      expect(
        book.inlineStrings[details],
        containsAll([
          l.xlsDetailsSpiral,
          l.xlsDetailsTodayCell,
          l.aboutNotAdviceText,
        ]),
      );
      expect(
        book.inlineStrings[square],
        containsAll([
          l.xlsSquareHint,
          '${l.squareModeLabel}: ${l.squareModeDates}',
        ]),
      );
      if (hebrew) {
        // The four reviewed strings, as the owner approved them.
        expect(l.xlsHeaderSquare, 'ריבוע המספר');
        expect(
          l.xlsDetailsSpiral,
          'מתחילה מערבית למרכז וממשיכה עם כיוון השעון.',
        );
        expect(l.xlsErrorTitle, 'ערך לא חוקי');
        expect(l.xlsDetailsTodayNotApplicable, 'במצב מספרים אין תא של היום');
        expect(l.xlsSheetSquare, 'ריבוע');
      }

      final bytes = csv!.readAsBytesSync();
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final header = utf8
          .decode(Uint8List.sublistView(bytes, 3))
          .split('\r\n')
          .first;
      expect(
        header,
        [
          l.xlsHeaderNumber,
          l.xlsHeaderDate,
          l.xlsHeaderWeekday,
          l.squareDetailsRing,
          l.squareDetailsAngle,
          l.squareDetailsDirection,
          l.xlsHeaderHighlight,
          l.xlsHeaderPosition,
        ].join(','),
      );

      // The Square column exists in numbers mode only.
      container.read(squareStateProvider.notifier).setMode(SquareMode.numbers);
      await container.read(exportControllerProvider.notifier).run(l);
      final numbersFile = {
        for (final f in (await container.read(
          exportDirectoryProvider,
        )()).listSync(recursive: true).whereType<File>())
          f.uri.pathSegments.last: f,
      }['gann-square-of-nine_numbers_17x17.xlsx'];
      expect(numbersFile, isNotNull, reason: '$lang numbers xlsx');
      final numbers = _Book(numbersFile!.readAsBytesSync());
      expect(numbers.inlineStrings[cellList], contains(l.xlsHeaderSquare));
      expect(numbers.inlineStrings[cellList], contains(l.squareDetailsRoot));
      container.read(squareStateProvider.notifier).setMode(SquareMode.dates);
      _mark(
        '$lang numbersCellListHeaders='
        '${numbers.inlineStrings[cellList]!.take(8)}',
      );
      _mark('$lang sheets=${book.names}');
      _mark('$lang rightToLeft=${book.rightToLeft}');
      _mark('$lang cellListHeaders=${book.inlineStrings[cellList]!.take(9)}');
      _mark('$lang csvHeader=$header');
      _mark('$lang definedNames=${book.definedNames}');
    }
  });
}
