import 'dart:convert';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/spike_workbook.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

/// The ring of step [k], by integers only: the smallest r with (2r+1)^2 > k.
int ringOf(int k) {
  var r = 0;
  while ((2 * r + 1) * (2 * r + 1) <= k) {
    r++;
  }
  return r;
}

XmlElement partRoot(Archive a, String name) =>
    parseOoxml(utf8.decode(a.findFile(name)!.content as List<int>)).rootElement;

XmlElement cellAt(XmlElement sheet, String ref) =>
    sheet.findAllElements('c').singleWhere((c) => c.getAttribute('r') == ref);

const cols = ['B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K'];

void main() {
  final a = ZipDecoder().decodeBytes(
    buildSpikeWorkbook().build(),
    verify: true,
  );
  final workbook = partRoot(a, 'xl/workbook.xml');
  final square = partRoot(a, 'xl/worksheets/sheet1.xml');
  final helper = partRoot(a, 'xl/worksheets/sheet2.xml');

  test('the ring helper agrees with the spec formula for k 0 to 9', () {
    for (var k = 0; k <= 9; k++) {
      final spec = k == 0 ? 0 : (((math.sqrt(k + 1) - 1) / 2)).ceil();
      expect(ringOf(k), spec, reason: 'k=$k');
    }
    expect(
      [for (var k = 0; k <= 9; k++) ringOf(k)],
      [0, 1, 1, 1, 1, 1, 1, 1, 1, 2],
    );
  });

  test('sheets: Square visible first, Helper hidden second', () {
    final sheets = workbook.findAllElements('sheet').toList();
    expect(
      [for (final s in sheets) s.getAttribute('name')],
      ['Square', 'Helper'],
    );
    expect([for (final s in sheets) s.getAttribute('state')], [null, 'hidden']);
  });

  test('the defined name Anchor points at the input cell', () {
    final n = workbook.findAllElements('definedName').single;
    expect(n.getAttribute('name'), 'Anchor');
    expect(n.innerText, r'Square!$B$1');
  });

  test('the workbook recalculates on open', () {
    expect(workbook.getElement('calcPr')!.getAttribute('fullCalcOnLoad'), '1');
  });

  test('B1 is the anchor input: number 1, input style, validated', () {
    final b1 = cellAt(square, 'B1');
    expect(b1.getAttribute('s'), '${XlsxStyle.input}');
    expect(b1.getElement('v')!.innerText, '1');
    final dv = square.findAllElements('dataValidation').single;
    expect(dv.getAttribute('sqref'), 'B1');
    expect(dv.getAttribute('type'), 'decimal');
    expect(dv.getAttribute('error'), 'Enter a number');
  });

  test('row 3: ten formulas Anchor + k, cached 1 + k', () {
    for (final (i, col) in cols.indexed) {
      final c = cellAt(square, '${col}3');
      expect(
        c.getElement('f')!.innerText,
        'Anchor+Helper!$col\$2',
        reason: col,
      );
      expect(c.getElement('v')!.innerText, '${1 + i}', reason: col);
      expect(c.getAttribute('s'), isNull);
    }
  });

  test(
    'conditional formatting: the cross-sheet rule first, then the anchor rule',
    () {
      final cf = square.findAllElements('conditionalFormatting').single;
      expect(cf.getAttribute('sqref'), 'B3:K3');
      final rules = cf.findElements('cfRule').toList();
      expect(rules, hasLength(2));
      expect(rules[0].getAttribute('priority'), '1');
      expect(rules[0].getAttribute('dxfId'), '${XlsxDxf.yellow}');
      expect(rules[0].getElement('formula')!.innerText, r'Helper!B$3=2');
      expect(rules[1].getAttribute('priority'), '2');
      expect(rules[1].getAttribute('dxfId'), '${XlsxDxf.blue}');
      expect(rules[1].getElement('formula')!.innerText, 'B3>Anchor+4');
    },
  );

  test('1900 probe: row 5 serials and row 6 date-styled formulas', () {
    const serials = [1, 31, 32, 59, 60, 61];
    for (final (i, serial) in serials.indexed) {
      final c = cellAt(square, '${cols[i]}5');
      expect(c.getElement('v')!.innerText, '$serial');
      expect(c.getAttribute('s'), '${XlsxStyle.date}');
      expect(c.getElement('f'), isNull);
    }
    final row5 = [
      for (final c in square.findAllElements('c'))
        if (RegExp(r'^[B-Z]5$').hasMatch(c.getAttribute('r')!))
          c.getAttribute('r'),
    ];
    expect(row5, ['B5', 'C5', 'D5', 'E5', 'F5', 'G5']);
    for (final (i, col) in cols.indexed) {
      final c = cellAt(square, '${col}6');
      expect(c.getElement('f')!.innerText, 'Anchor+Helper!$col\$2');
      expect(c.getElement('v')!.innerText, '${1 + i}');
      expect(c.getAttribute('s'), '${XlsxStyle.date}');
    }
  });

  test('Helper: k constants in row 2, ring formulas in row 3', () {
    for (final (k, col) in cols.indexed) {
      expect(cellAt(helper, '${col}2').getElement('v')!.innerText, '$k');
      expect(cellAt(helper, '${col}2').getElement('f'), isNull);
      final ring = cellAt(helper, '${col}3');
      expect(
        ring.getElement('f')!.innerText,
        'IF(${col}2=0,0,ROUNDUP((SQRT(${col}2+1)-1)/2,0))',
      );
      expect(ring.getElement('v')!.innerText, '${ringOf(k)}', reason: 'k=$k');
    }
  });

  test('columns are wide enough to show a date and the labels', () {
    final widths = {
      for (final c in square.findAllElements('col'))
        int.parse(c.getAttribute('min')!): double.parse(
          c.getAttribute('width')!,
        ),
    };
    expect(widths[1], greaterThanOrEqualTo(20));
    for (var col = 2; col <= 11; col++) {
      expect(widths[col], greaterThanOrEqualTo(12), reason: 'column $col');
    }
  });

  test('every formula in the file is within the EX-16 allow-list', () {
    const allowed = {
      'SQRT',
      'ROUNDUP',
      'IF',
      'MOD',
      'AND',
      'NOT',
      'INT',
      'NOW',
    };
    final texts = [
      for (final p in [
        'xl/worksheets/sheet1.xml',
        'xl/worksheets/sheet2.xml',
      ]) ...[
        for (final e in partRoot(a, p).findAllElements('f')) e.innerText,
        for (final e in partRoot(a, p).findAllElements('formula')) e.innerText,
      ],
    ];
    expect(texts.length, greaterThan(30));
    final fn = RegExp(r'([A-Za-z_][A-Za-z0-9_.]*)\(');
    final functions = {
      for (final t in texts)
        for (final m in fn.allMatches(t)) m.group(1)!,
    };
    expect(functions, isNotEmpty);
    expect(functions.difference(allowed), isEmpty);
    for (final t in texts) {
      expect(t, isNot(contains('{')));
      expect(t, isNot(contains('@')));
      expect(t, isNot(contains('_xlfn.')));
    }
  });
}
