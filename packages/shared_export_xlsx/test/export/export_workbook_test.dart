import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:xml/xml.dart';

SquareSheetInput _input(SquareMode mode) => SquareSheetInput(
  mode: mode,
  size: 9,
  anchor: switch (mode) {
    SquareMode.numbers => 1,
    SquareMode.dates => 46383,
    SquareMode.datetime => 46383.25,
  },
  stepHours: 6,
);

final _at = DateTime.utc(2026, 12, 30, 12);

XmlDocument _part(List<int> bytes, String name) {
  final a = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  final f = a.files.firstWhere((f) => f.name == name);
  return XmlDocument.parse(utf8.decode(f.content as List<int>));
}

void main() {
  sizesAndModes();
  test('visible sheets in order, the Helper hidden last, the first active', () {
    final book = buildExportWorkbook(_input(SquareMode.dates), exportedAt: _at);
    expect(
      [for (final s in book.sheets) s.name],
      ['Square', 'Cell list', 'Details', 'Helper'],
    );
    expect(
      [for (final s in book.sheets) s.hidden],
      [false, false, false, true],
    );
    final xml = _part(book.build(), 'xl/workbook.xml');
    expect(
      xml.findAllElements('workbookView').single.getAttribute('activeTab'),
      '0',
    );
  });

  test('defined names come from the Square sheet', () {
    for (final mode in SquareMode.values) {
      final book = buildExportWorkbook(_input(mode), exportedAt: _at);
      expect(
        book.definedNames.keys.toSet(),
        mode == SquareMode.datetime ? {'Anchor', 'StepHours'} : {'Anchor'},
        reason: '$mode',
      );
    }
  });

  test('the recalculate-on-open flag is written and has no switch', () {
    for (final mode in SquareMode.values) {
      final bytes = buildExportWorkbook(_input(mode), exportedAt: _at).build();
      final calc = _part(bytes, 'xl/workbook.xml').findAllElements('calcPr');
      expect(calc.single.getAttribute('fullCalcOnLoad'), '1');
    }
  });

  test('a build is deterministic and reopens, every part parsing as XML', () {
    List<int> build() => buildExportWorkbook(
      _input(SquareMode.datetime),
      exportedAt: _at,
    ).build();
    final bytes = build();
    expect(build(), bytes);
    final back = ZipDecoder().decodeBytes(
      Uint8List.fromList(bytes),
      verify: true,
    );
    for (final f in back.files) {
      XmlDocument.parse(utf8.decode(f.content as List<int>));
    }
  });

  test('renamed sheets flow into formulas and defined names, quoted', () {
    for (final square in ['Cuadrado', 'Mi cuadrado', "It's"]) {
      final book = buildExportWorkbook(
        _input(SquareMode.dates),
        exportedAt: _at,
        squareSheetName: square,
        cellListSheetName: 'Lista',
        detailsSheetName: 'Datos',
      );
      final quoted = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(square)
          ? square
          : "'${square.replaceAll("'", "''")}'";
      expect(book.definedNames['Anchor'], startsWith('$quoted!'));
      expect(
        [for (final s in book.sheets) s.name],
        [square, 'Lista', 'Datos', 'Helper'],
      );
      String formulas(XlsxSheet s) =>
          XmlDocument.parse(s.toXml())
              .findAllElements('f')
              .map((e) => e.innerText)
              .join(' ');
      final list = formulas(book.sheets[1]);
      expect(list, contains('$quoted!'));
      expect(formulas(book.sheets[2]), contains('Lista!'));
      expect(book.build, returnsNormally);
    }
  });

  test('every sheet-name collision is rejected by the assembler', () {
    final input = _input(SquareMode.dates);
    void collide({
      String s = 'Square',
      String l = 'Cell list',
      String d = 'Details',
    }) => buildExportWorkbook(
      input,
      exportedAt: _at,
      squareSheetName: s,
      cellListSheetName: l,
      detailsSheetName: d,
    );
    expect(() => collide(l: 'SQUARE'), throwsArgumentError);
    expect(() => collide(d: 'square'), throwsArgumentError);
    expect(() => collide(s: 'Helper'), throwsArgumentError);
    expect(() => collide(d: 'cell list'), throwsArgumentError);
    expect(() => collide(l: 'helper'), throwsArgumentError);
    expect(() => collide(d: 'HELPER'), throwsArgumentError);
    expect(collide, returnsNormally);
  });

  test('right to left reaches the Cell list and Details only', () {
    final book = buildExportWorkbook(
      _input(SquareMode.dates),
      exportedAt: _at,
      rightToLeft: true,
    );
    final rtl = [
      for (final XlsxSheet s in book.sheets)
        XmlDocument.parse(s.toXml())
                .findAllElements('sheetView')
                .first
                .getAttribute('rightToLeft') ==
            '1',
    ];
    expect(rtl, [false, true, true, false]);
  });
}

void sizesAndModes() {
  for (final mode in SquareMode.values) {
    for (final size in [3, 9, 61]) {
      test('${mode.name} $size x $size: order, names, flag, reopens', () {
        final input = SquareSheetInput(
          mode: mode,
          size: size,
          anchor: switch (mode) {
            SquareMode.numbers => 1,
            SquareMode.dates => 46383,
            SquareMode.datetime => 46383.25,
          },
          stepHours: 6,
        );
        final book = buildExportWorkbook(input, exportedAt: _at);
        expect(
          [for (final s in book.sheets) s.name],
          ['Square', 'Cell list', 'Details', 'Helper'],
        );
        expect(book.sheets.last.hidden, isTrue);
        expect(book.definedNames.keys.toSet(), {
          'Anchor',
          if (mode == SquareMode.datetime) 'StepHours',
        });
        final bytes = book.build();
        final back = ZipDecoder().decodeBytes(
          Uint8List.fromList(bytes),
          verify: true,
        );
        for (final f in back.files) {
          XmlDocument.parse(utf8.decode(f.content as List<int>));
        }
        expect(
          _part(
            bytes,
            'xl/workbook.xml',
          ).findAllElements('calcPr').single.getAttribute('fullCalcOnLoad'),
          '1',
        );
      });
    }
  }
}
