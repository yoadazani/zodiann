import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:xml/xml.dart';

import 'package:shared_export_xlsx/src/ooxml/zip_times.dart';

import '../support/xml_support.dart';
import '../support/zip_support.dart';

XlsxWorkbook sample({bool fullCalcOnLoad = true}) {
  final wb = XlsxWorkbook(fullCalcOnLoad: fullCalcOnLoad);
  wb.sheets.add(XlsxSheet('Square')..set(1, 2, const XlsxNumber(1)));
  wb.sheets.add(
    XlsxSheet('Helper', hidden: true)..set(2, 2, const XlsxNumber(0)),
  );
  wb.definedNames['Anchor'] = r'Square!$B$1';
  return wb;
}

Archive unzip(XlsxWorkbook wb) =>
    ZipDecoder().decodeBytes(wb.build(), verify: true);

String part(Archive a, String name) =>
    utf8.decode(a.findFile(name)!.content as List<int>);

void main() {
  const mainCt = 'application/vnd.openxmlformats-officedocument.spreadsheetml';

  test('the archive holds exactly the expected parts, content types first', () {
    final a = unzip(sample());
    expect(
      [for (final f in a.files) f.name],
      [
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
        'xl/worksheets/sheet2.xml',
      ],
    );
  });

  test('every XML part is well-formed and starts with the declaration', () {
    final a = unzip(sample());
    for (final f in a.files) {
      expect(
        () => parseOoxml(part(a, f.name)),
        returnsNormally,
        reason: f.name,
      );
    }
  });

  test('content types: defaults plus an override for each part', () {
    final a = unzip(sample());
    final types = parseOoxml(part(a, '[Content_Types].xml')).rootElement;
    expect(
      types.getAttribute('xmlns'),
      'http://schemas.openxmlformats.org/package/2006/content-types',
    );
    final defaults = {
      for (final e in types.findElements('Default'))
        e.getAttribute('Extension'): e.getAttribute('ContentType'),
    };
    expect(defaults, {
      'rels': 'application/vnd.openxmlformats-package.relationships+xml',
      'xml': 'application/xml',
    });
    final overrides = {
      for (final e in types.findElements('Override'))
        e.getAttribute('PartName'): e.getAttribute('ContentType'),
    };
    expect(overrides, {
      '/xl/workbook.xml': '$mainCt.sheet.main+xml',
      '/xl/styles.xml': '$mainCt.styles+xml',
      '/xl/worksheets/sheet1.xml': '$mainCt.worksheet+xml',
      '/xl/worksheets/sheet2.xml': '$mainCt.worksheet+xml',
    });
  });

  test('the package rels point officeDocument at the workbook', () {
    final a = unzip(sample());
    final rel = parseOoxml(part(a, '_rels/.rels')).rootElement
        .findElements('Relationship')
        .single;
    expect(
      rel.getAttribute('Type'),
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument',
    );
    expect(rel.getAttribute('Target'), 'xl/workbook.xml');
  });

  test('workbook rels and workbook.xml agree on every r:id', () {
    final a = unzip(sample());
    final rels = {
      for (final r in parseOoxml(
        part(a, 'xl/_rels/workbook.xml.rels'),
      ).rootElement.findElements('Relationship'))
        r.getAttribute('Id')!: (
          r.getAttribute('Type')!,
          r.getAttribute('Target')!,
        ),
    };
    const base =
        'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    final wb = parseOoxml(part(a, 'xl/workbook.xml')).rootElement;
    final sheets = wb.getElement('sheets')!.findElements('sheet').toList();
    expect(sheets, hasLength(2));
    for (final (i, s) in sheets.indexed) {
      final id = s.getAttribute('r:id')!;
      expect(rels[id], ('$base/worksheet', 'worksheets/sheet${i + 1}.xml'));
      expect(s.getAttribute('sheetId'), '${i + 1}');
    }
    expect(
      rels.values.where((v) => v.$1 == '$base/styles').single.$2,
      'styles.xml',
    );
    expect(rels.keys.toSet(), hasLength(3));
  });

  test('workbook.xml: child order, sheet states, names and calcPr', () {
    final a = unzip(sample());
    final wb = parseOoxml(part(a, 'xl/workbook.xml')).rootElement;
    expect(
      wb.getAttribute('xmlns'),
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
    );
    expect(childNames(wb), ['bookViews', 'sheets', 'definedNames', 'calcPr']);
    expect(
      wb
          .getElement('bookViews')!
          .getElement('workbookView')!
          .getAttribute('activeTab'),
      '0',
    );
    final sheets = wb.getElement('sheets')!.findElements('sheet').toList();
    expect(
      [for (final s in sheets) s.getAttribute('name')],
      ['Square', 'Helper'],
    );
    expect([for (final s in sheets) s.getAttribute('state')], [null, 'hidden']);
    final name = wb
        .getElement('definedNames')!
        .findElements('definedName')
        .single;
    expect(name.getAttribute('name'), 'Anchor');
    expect(name.innerText, r'Square!$B$1');
    final calc = wb.getElement('calcPr')!;
    expect(calc.getAttribute('calcId'), '191029');
    expect(calc.getAttribute('fullCalcOnLoad'), '1');
  });

  test('fullCalcOnLoad false leaves the flag out; no names, no element', () {
    final wb = XlsxWorkbook(fullCalcOnLoad: false)
      ..sheets.add(XlsxSheet('Only'));
    final root = parseOoxml(part(unzip(wb), 'xl/workbook.xml')).rootElement;
    expect(root.getElement('calcPr')!.getAttribute('fullCalcOnLoad'), isNull);
    expect(root.getElement('definedNames'), isNull);
  });

  test('only the first sheet is the selected tab', () {
    final a = unzip(sample());
    String? sel(String n) =>
        parseOoxml(part(a, n)).rootElement
            .findAllElements('sheetView')
            .single
            .getAttribute('tabSelected');
    expect(sel('xl/worksheets/sheet1.xml'), '1');
    expect(sel('xl/worksheets/sheet2.xml'), isNull);
  });

  test('a workbook with no sheet, or a hidden first sheet, is rejected', () {
    expect(() => XlsxWorkbook().build(), throwsStateError);
    final hidden = XlsxWorkbook()..sheets.add(XlsxSheet('H', hidden: true));
    expect(hidden.build, throwsStateError);
  });

  test('duplicate sheet names are rejected, ignoring case', () {
    final wb = XlsxWorkbook()
      ..sheets.addAll([XlsxSheet('Square'), XlsxSheet('SQUARE')]);
    expect(wb.build, throwsArgumentError);
  });

  test('a defined name must be a legal name and not look like a cell', () {
    for (final bad in ['', '1abc', 'a b', 'A1', 'XFD1048576', 'R1C1', 'a-b']) {
      final wb = XlsxWorkbook()
        ..sheets.add(XlsxSheet('S'))
        ..definedNames[bad] = r'S!$A$1';
      expect(wb.build, throwsArgumentError, reason: bad);
    }
    for (final ok in ['Anchor', 'StepHours', '_x', 'a.b', 'Anchor2']) {
      final wb = XlsxWorkbook()
        ..sheets.add(XlsxSheet('S'))
        ..definedNames[ok] = r'S!$A$1';
      expect(wb.build, returnsNormally, reason: ok);
    }
  });

  test('defined names that differ only in case are rejected', () {
    final wb = XlsxWorkbook()
      ..sheets.add(XlsxSheet('S'))
      ..definedNames['Anchor'] = r'S!$A$1'
      ..definedNames['ANCHOR'] = r'S!$A$2';
    expect(wb.build, throwsArgumentError);
  });

  test(
    'a defined name over 255 characters, a reserved one or TRUE is rejected',
    () {
      for (final bad in [
        'a' * 256,
        '_xlnm.Print_Area',
        '_XLNM.Print_Titles',
        'TRUE',
        'false',
      ]) {
        final wb = XlsxWorkbook()
          ..sheets.add(XlsxSheet('S'))
          ..definedNames[bad] = r'S!$A$1';
        expect(wb.build, throwsArgumentError, reason: bad);
      }
      final ok = XlsxWorkbook()
        ..sheets.add(XlsxSheet('S'))
        ..definedNames['a' * 255] = r'S!$A$1';
      expect(ok.build, returnsNormally);
    },
  );

  test(
    'a sheet name that looks like a _xHHHH_ escape is written protected',
    () {
      final wb = XlsxWorkbook()..sheets.add(XlsxSheet('A_x0041_'));
      expect(
        utf8.decode(
          unzip(wb).findFile('xl/workbook.xml')!.content as List<int>,
        ),
        contains('name="A_x005F_x0041_"'),
      );
    },
  );

  test('a defined name reference is escaped', () {
    final wb = XlsxWorkbook()
      ..sheets.add(XlsxSheet('R&D'))
      ..definedNames['Anchor'] = r"'R&D'!$A$1";
    final root = parseOoxml(part(unzip(wb), 'xl/workbook.xml')).rootElement;
    expect(root.findAllElements('definedName').single.innerText, r"'R&D'!$A$1");
  });

  test('two builds are byte-identical', () {
    expect(sample().build(), orderedEquals(sample().build()));
  });

  test('the timestamps do not depend on the host time zone', () {
    final bytes = sample().build();
    // The extended timestamp field holds the instant: a UTC constant.
    final fixed = DateTime.utc(2026, 1, 1, 12).millisecondsSinceEpoch ~/ 1000;
    for (final f in ZipDecoder().decodeBytes(bytes).files) {
      expect(f.lastModTime, fixed, reason: f.name);
    }
    // The DOS fields are the local clock; they are fixed by normalisation.
    final t = readZipTimes(bytes);
    expect(t.central, hasLength(7));
    expect(t.central.toSet(), {(zipFixedDosTime, zipFixedDosDate)});
    expect(t.local.toSet(), {(zipFixedDosTime, zipFixedDosDate)});
  });
}
