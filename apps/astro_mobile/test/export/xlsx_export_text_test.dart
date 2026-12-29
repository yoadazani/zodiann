// ZOD-XLS-016: the mapper from the app language to the Excel export's texts.
import 'package:astro_mobile/src/export/xlsx_export_text.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';

final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

/// Every visible string of [t], listed by hand: Dart cannot enumerate the
/// fields of the package's text classes. A field added to one of them later is
/// not checked by anything below until it is added here and in the mapper, and
/// until then its export shows the package default (English) in Hebrew too.
Map<String, String> _strings(XlsxExportText t) {
  final s = t.squareText;
  final c = t.cellListText;
  final d = t.detailsText;
  return {
    'sq.modeLabel': s.modeLabel,
    'sq.modeNumbers': s.modeNumbers,
    'sq.modeDates': s.modeDates,
    'sq.modeDateTime': s.modeDateTime,
    'sq.sizeLabel': s.sizeLabel,
    'sq.anchorLabel': s.anchorLabel,
    'sq.stepHoursLabel': s.stepHoursLabel,
    'sq.hint': s.hint,
    'sq.anchorPromptTitle': s.anchorPromptTitle,
    'sq.anchorPrompt': s.anchorPrompt,
    'sq.errorTitle': s.errorTitle,
    'sq.numberError': s.numberError,
    'sq.dateError': s.dateError,
    'sq.dateTimeError': s.dateTimeError,
    'sq.stepHoursError': s.stepHoursError,
    'sq.legendAxis': s.legendAxis,
    'sq.legendAxisAngles': s.legendAxisAngles,
    'sq.legendDiagonal': s.legendDiagonal,
    'sq.legendDiagonalAngles': s.legendDiagonalAngles,
    'sq.legendEighth': s.legendEighth,
    'sq.legendEighthAngles': s.legendEighthAngles,
    'sq.legendCenter': s.legendCenter,
    'sq.legendToday': s.legendToday,
    'sq.legendAngleRule': s.legendAngleRule,
    'cl.headerNumber': c.headerNumber,
    'cl.headerSquare': c.headerSquare,
    'cl.headerSquareRoot': c.headerSquareRoot,
    'cl.headerDate': c.headerDate,
    'cl.headerWeekday': c.headerWeekday,
    'cl.headerTime': c.headerTime,
    'cl.headerRing': c.headerRing,
    'cl.headerAngle': c.headerAngle,
    'cl.headerDirection': c.headerDirection,
    'cl.headerHighlight': c.headerHighlight,
    'cl.headerPosition': c.headerPosition,
    for (var i = 0; i < c.weekdays.length; i++) 'cl.weekday$i': c.weekdays[i],
    for (var i = 0; i < c.directions.length; i++)
      'cl.direction$i': c.directions[i],
    'cl.directionBetween': c.directionBetween,
    'cl.directionCenter': c.directionCenter,
    'cl.highlightAxis': c.highlightAxis,
    'cl.highlightDiagonal': c.highlightDiagonal,
    'cl.highlightEighth': c.highlightEighth,
    'dt.labelMode': d.labelMode,
    'dt.labelSize': d.labelSize,
    'dt.labelAnchor': d.labelAnchor,
    'dt.labelStep': d.labelStep,
    'dt.labelTodayCell': d.labelTodayCell,
    'dt.labelTodayPosition': d.labelTodayPosition,
    'dt.labelSpiralDirection': d.labelSpiralDirection,
    'dt.labelAngleRule': d.labelAngleRule,
    'dt.labelCreated': d.labelCreated,
    'dt.labelReadingNote': d.labelReadingNote,
    'dt.labelLimitReExport': d.labelLimitReExport,
    'dt.labelLimitNoTimeZone': d.labelLimitNoTimeZone,
    'dt.labelNotAdvice': d.labelNotAdvice,
    'dt.modeNumbers': d.modeNumbers,
    'dt.modeDates': d.modeDates,
    'dt.modeDateTime': d.modeDateTime,
    'dt.todayNotInSquare': d.todayNotInSquare,
    'dt.todayNotApplicable': d.todayNotApplicable,
    'dt.spiralDirection': d.spiralDirection,
    'dt.angleRule': d.angleRule,
    'dt.readingNote': d.readingNote,
    'dt.limitReExport': d.limitReExport,
    'dt.limitNoTimeZone': d.limitNoTimeZone,
    'dt.disclaimer': d.disclaimer,
    'name.square': t.squareSheetName,
    'name.cellList': t.cellListSheetName,
    'name.details': t.detailsSheetName,
  };
}

void main() {
  final english = _strings(exportTextFor(_en));
  final hebrew = _strings(exportTextFor(_he));
  // The package's own English, the reference for byte-identical English files.
  final defaults = _strings(
    XlsxExportText(
      squareText: const SquareSheetText(),
      cellListText: CellListText(),
      detailsText: const DetailsSheetText(),
      squareSheetName: 'Square',
      cellListSheetName: CellListLayout.sheetName,
      detailsSheetName: DetailsLayout.sheetName,
      rightToLeft: false,
    ),
  );

  test('the English text equals the package defaults, string by string', () {
    expect(english.keys, defaults.keys);
    for (final key in defaults.keys) {
      expect(english[key], defaults[key], reason: key);
    }
    expect(exportTextFor(_en).rightToLeft, isFalse);
    expect(english['name.square'], 'Square');
    expect(english['name.cellList'], 'Cell list');
    expect(english['name.details'], 'Details');
  });

  test('the Hebrew text is right to left and differs from English', () {
    expect(exportTextFor(_he).rightToLeft, isTrue);
    for (final key in ['name.square', 'name.cellList', 'name.details']) {
      expect(hebrew[key], isNot(english[key]), reason: key);
    }
    expect(hebrew['cl.headerNumber'], isNot(english['cl.headerNumber']));
    for (final key in [
      'dt.labelLimitReExport',
      'dt.labelLimitNoTimeZone',
      'dt.limitReExport',
      'dt.limitNoTimeZone',
    ]) {
      expect(hebrew[key], isNotEmpty, reason: key);
      expect(hebrew[key], isNot(english[key]), reason: key);
      expect(hebrew[key], isNot(contains('{')), reason: key);
    }
    // The header of the squared number is not the Square sheet's name.
    expect(hebrew['cl.headerSquare'], isNot(hebrew['name.square']));
    // The label that names a sheet names the translated Square sheet.
    expect(hebrew['dt.labelTodayPosition'], contains(hebrew['name.square']!));
    expect(
      english['dt.labelTodayPosition'],
      const DetailsSheetText().labelTodayPosition,
    );
  });

  for (final entry in {'en': english, 'he': hebrew}.entries) {
    group('limits, ${entry.key}', () {
      final t = entry.value;
      final names = [
        t['name.square']!,
        t['name.cellList']!,
        t['name.details']!,
        'Helper',
      ];

      test('every sheet name is one Excel accepts', () {
        for (final name in names) {
          expect(name.length, inInclusiveRange(1, 31), reason: name);
          expect(name, isNot(matches(r'[\\/?*\[\]:]')), reason: name);
          expect(name.startsWith("'") || name.endsWith("'"), isFalse);
          expect(name.toLowerCase(), isNot('history'));
        }
      });

      test('the sheet names differ from each other, ignoring case', () {
        expect(names.map((n) => n.toLowerCase()).toSet(), hasLength(4));
      });

      test('validation texts fit Excel', () {
        expect(t['sq.errorTitle']!.length, lessThanOrEqualTo(32));
        expect(t['sq.anchorPromptTitle']!.length, lessThanOrEqualTo(32));
        for (final key in [
          'sq.anchorPrompt',
          'sq.hint',
          'sq.numberError',
          'sq.dateError',
          'sq.dateTimeError',
          'sq.stepHoursError',
        ]) {
          expect(t[key]!.length, lessThanOrEqualTo(255), reason: key);
        }
      });

      test('no text starts like a formula', () {
        for (final e in t.entries) {
          expect(e.value, isNotEmpty, reason: e.key);
          expect(e.value, isNot(matches(RegExp(r'^[=+\-@]'))), reason: e.key);
        }
      });

      test('the lists have the lengths the sheets need', () {
        final weekdays = t.keys.where((k) => k.startsWith('cl.weekday'));
        final directions = t.keys.where(
          (k) => RegExp(r'^cl\.direction\d$').hasMatch(k),
        );
        expect(weekdays, hasLength(7));
        expect(directions, hasLength(8));
      });
    });
  }
}
