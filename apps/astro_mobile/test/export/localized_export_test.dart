// ZOD-XLS-016: a Hebrew export against an English one of the same square. The
// formulas, the conditional-format and validation formulas and the defined
// names are the same once the translated sheet names are mapped back (D2); only
// labels, sheet names and the direction of two sheets differ.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:astro_mobile/src/export/xlsx_export_text.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:xml/xml.dart';

final _en = exportTextFor(lookupZodiannLocalizations(const Locale('en')));
final _he = exportTextFor(lookupZodiannLocalizations(const Locale('he')));

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0,
  SquareMode.datetime: 46383.25,
};

List<int> _build(SquareMode mode, XlsxExportText t, {String? cellListName}) =>
    buildExportWorkbook(
      SquareSheetInput(
        mode: mode,
        size: 9,
        anchor: _anchors[mode]!,
        stepHours: 6,
      ),
      exportedAt: DateTime.utc(2026, 12, 30, 12),
      squareText: t.squareText,
      cellListText: t.cellListText,
      detailsText: t.detailsText,
      squareSheetName: t.squareSheetName,
      cellListSheetName: cellListName ?? t.cellListSheetName,
      detailsSheetName: t.detailsSheetName,
      rightToLeft: t.rightToLeft,
    ).build();

/// What the test reads back from a written workbook.
class _Read {
  _Read(List<int> bytes) {
    final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes));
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
      sheetNames.add(name);
      hidden[name] = s.getAttribute('state') == 'hidden';
      rightToLeft[name] =
          doc.findAllElements('sheetView').first.getAttribute('rightToLeft') ==
          '1';
      final forms = formulas[name] = <String>[];
      for (final f in doc.findAllElements('f')) {
        forms.add(f.innerText);
      }
      for (final r in doc.findAllElements('cfRule')) {
        forms.addAll(r.findElements('formula').map((x) => x.innerText));
      }
      for (final v in doc.findAllElements('dataValidation')) {
        for (final tag in ['formula1', 'formula2']) {
          forms.addAll(v.findElements(tag).map((x) => x.innerText));
        }
      }
      final strings = <String>[];
      for (final c in doc.findAllElements('c')) {
        if (c.getAttribute('t') == 'inlineStr') strings.add(c.innerText);
      }
      inlineStrings[name] = strings;
      final nums = <String, String>{};
      for (final c in doc.findAllElements('c')) {
        final v = c.getElement('v');
        if (v != null && c.getAttribute('t') == null) {
          nums[c.getAttribute('r')!] = v.innerText;
        }
      }
      numbers[name] = nums;
    }
    for (final d in book.findAllElements('definedName')) {
      definedNames[d.getAttribute('name')!] = d.innerText;
    }
  }

  final sheetNames = <String>[];
  final hidden = <String, bool>{};
  final rightToLeft = <String, bool>{};
  final formulas = <String, List<String>>{};
  final inlineStrings = <String, List<String>>{};
  final numbers = <String, Map<String, String>>{};
  final definedNames = <String, String>{};
}

/// [text] with each translated sheet-name reference prefix written back as the
/// English one (D2).
String _mapBack(String text, XlsxExportText from, XlsxExportText to) {
  var out = text;
  for (final (f, t) in [
    (from.squareSheetName, to.squareSheetName),
    (from.cellListSheetName, to.cellListSheetName),
    (from.detailsSheetName, to.detailsSheetName),
  ]) {
    out = out.replaceAll('${quoteSheetName(f)}!', '${quoteSheetName(t)}!');
  }
  return out;
}

final _hebrewLetter = RegExp(r'[\u0590-\u05FF]');

void main() {
  for (final mode in SquareMode.values) {
    group(mode.name, () {
      final en = _Read(_build(mode, _en));
      final he = _Read(_build(mode, _he));

      test('no part of either file holds an isolate mark or a word joiner '
          '(ZOD-L10-006)', () {
        final marks = RegExp('[\u2060\u2066-\u2069]');
        for (final bytes in [_build(mode, _en), _build(mode, _he)]) {
          final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes));
          var parts = 0;
          for (final f in zip.files.where((f) => f.isFile)) {
            if (!f.name.endsWith('.xml') && !f.name.endsWith('.rels')) continue;
            parts++;
            expect(
              marks.hasMatch(utf8.decode(f.content as List<int>)),
              isFalse,
              reason: f.name,
            );
          }
          expect(parts, greaterThan(4));
        }
      });

      test('Hebrew sheets are named in Hebrew, in the same order', () {
        expect(en.sheetNames, ['Square', 'Cell list', 'Details', 'Helper']);
        expect(he.sheetNames, [
          _he.squareSheetName,
          _he.cellListSheetName,
          _he.detailsSheetName,
          'Helper',
        ]);
        expect(he.hidden['Helper'], isTrue);
      });

      test('headers and notes are Hebrew in the Hebrew file', () {
        expect(
          he.inlineStrings[_he.cellListSheetName],
          containsAll([
            _he.cellListText.headerNumber,
            _he.cellListText.headerRing,
          ]),
        );
        expect(
          he.inlineStrings[_he.detailsSheetName],
          containsAll([_he.detailsText.labelMode, _he.detailsText.disclaimer]),
        );
        expect(
          en.inlineStrings['Cell list'],
          contains(_en.cellListText.headerNumber),
        );
      });

      test('the Details sheet carries the file limits (ZOD-XLS-017)', () {
        for (final (read, t) in [(en, _en), (he, _he)]) {
          final strings = read.inlineStrings[t.detailsSheetName]!;
          expect(strings, contains(t.detailsText.limitReExport));
          expect(
            strings.contains(t.detailsText.limitNoTimeZone),
            mode == SquareMode.datetime,
          );
          // The disclaimer stays the last row, apart from the limits.
          expect(strings.last, t.detailsText.disclaimer);
        }
        expect(
          he.inlineStrings[_he.detailsSheetName],
          contains(_he.detailsText.limitReExport),
        );
        expect(_he.detailsText.limitReExport, matches(_hebrewLetter));
      });

      test('only the Cell list and the Details sheets read right to left', () {
        expect(he.rightToLeft, {
          _he.squareSheetName: false,
          _he.cellListSheetName: true,
          _he.detailsSheetName: true,
          'Helper': false,
        });
        expect(en.rightToLeft.values, everyElement(isFalse));
      });

      test('formulas and defined names match once sheet names are mapped', () {
        // The Hebrew file carries Hebrew sheet-name prefixes before mapping.
        final hebrewFormulas = [
          for (final list in he.formulas.values) ...list,
          ...he.definedNames.values,
        ];
        // Wherever the English file refers to a sheet (which sheets are
        // referred to depends on the mode), the Hebrew file refers to it by
        // its Hebrew name, so the mapping below has something to map.
        final englishFormulas = [
          for (final list in en.formulas.values) ...list,
          ...en.definedNames.values,
        ];
        var referenced = 0;
        for (final (enName, heName) in [
          ('Square', _he.squareSheetName),
          ('Cell list', _he.cellListSheetName),
          ('Details', _he.detailsSheetName),
        ]) {
          final enPrefix = '${quoteSheetName(enName)}!';
          final hePrefix = '${quoteSheetName(heName)}!';
          if (englishFormulas.any((f) => f.contains(enPrefix))) {
            referenced++;
            expect(
              hebrewFormulas.any((f) => f.contains(hePrefix)),
              isTrue,
              reason: 'no reference to $heName before mapping',
            );
          }
        }
        expect(referenced, greaterThanOrEqualTo(1));
        for (final (enName, heName) in [
          ('Square', _he.squareSheetName),
          ('Cell list', _he.cellListSheetName),
          ('Details', _he.detailsSheetName),
          ('Helper', 'Helper'),
        ]) {
          final enList = en.formulas[enName]!;
          final heList = [
            for (final f in he.formulas[heName]!) _mapBack(f, _he, _en),
          ];
          expect(enList, isNotEmpty, reason: enName);
          expect(heList, enList, reason: enName);
          expect(heList.join(), isNot(matches(_hebrewLetter)), reason: enName);
        }
        // The names stay English in both languages (L-17); StepHours exists
        // in date-and-time mode only.
        expect(he.definedNames.keys.toSet(), en.definedNames.keys.toSet());
        expect(en.definedNames.keys, contains('Anchor'));
        expect(
          en.definedNames.keys.toSet().difference({'Anchor', 'StepHours'}),
          isEmpty,
        );
        for (final k in en.definedNames.keys) {
          expect(_mapBack(he.definedNames[k]!, _he, _en), en.definedNames[k]);
        }
      });

      test('the Square sheet formulas are identical with no mapping', () {
        expect(he.formulas[_he.squareSheetName], en.formulas['Square']);
        expect(he.formulas['Helper'], en.formulas['Helper']);
      });

      test('the numbers do not change with the language', () {
        for (final (enName, heName) in [
          ('Square', _he.squareSheetName),
          ('Cell list', _he.cellListSheetName),
          ('Details', _he.detailsSheetName),
          ('Helper', 'Helper'),
        ]) {
          expect(he.numbers[heName], en.numbers[enName], reason: enName);
        }
      });
    });
  }

  test('a sheet name with an apostrophe is quoted and doubled', () {
    final read = _Read(_build(SquareMode.dates, _he, cellListName: "It's"));
    final all = [
      for (final list in read.formulas.values) ...list,
      ...read.definedNames.values,
    ];
    expect(all.any((f) => f.contains("'It''s'!")), isTrue);
    expect(read.sheetNames, contains("It's"));
  });

  test('the check can fail: unmapped Hebrew formulas differ from English', () {
    final en = _Read(_build(SquareMode.dates, _en));
    final he = _Read(_build(SquareMode.dates, _he));
    expect(he.formulas[_he.cellListSheetName], isNot(en.formulas['Cell list']));
  });
}
