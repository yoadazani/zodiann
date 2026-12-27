import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

XmlElement root(XlsxSheet s, {bool tabSelected = false}) =>
    parseOoxml(s.toXml(tabSelected: tabSelected)).rootElement;

XmlElement cell(XmlElement sheet, String ref) =>
    sheet.findAllElements('c').singleWhere((c) => c.getAttribute('r') == ref);

void main() {
  group('cells', () {
    test('a number is a v element, with s only for a non-default style', () {
      final s = XlsxSheet('S')
        ..set(1, 2, const XlsxNumber(1, style: XlsxStyle.input))
        ..set(1, 3, const XlsxNumber(2.5));
      final r = root(s);
      expect(cell(r, 'B1').toXmlString(), '<c r="B1" s="1"><v>1</v></c>');
      expect(cell(r, 'C1').toXmlString(), '<c r="C1"><v>2.5</v></c>');
    });

    test('a whole double is written without a fraction', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxNumber(3.0));
      expect(cell(root(s), 'A1').toXmlString(), '<c r="A1"><v>3</v></c>');
    });

    test('text is an escaped inline string', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxText('a & <b>'));
      expect(
        s.toXml(),
        contains(
          '<c r="A1" t="inlineStr"><is><t>a &amp; &lt;b&gt;</t></is></c>',
        ),
      );
      expect(cell(root(s), 'A1').innerText, 'a & <b>');
    });

    test('text with leading or trailing spaces keeps them', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxText(' x '));
      final t = cell(root(s), 'A1').findAllElements('t').single;
      expect(t.getAttribute('xml:space'), 'preserve');
      expect(t.innerText, ' x ');
    });

    test('Hebrew text survives', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxText('ריבוע'));
      expect(cell(root(s), 'A1').innerText, 'ריבוע');
    });

    test('a formula is written without "=", with its cached value', () {
      final s = XlsxSheet('S')
        ..set(3, 2, const XlsxFormula(r'Anchor+Helper!B$2', cached: 1))
        ..set(3, 3, const XlsxFormula(r'=Anchor+Helper!C$2', cached: 2));
      final r = root(s);
      expect(
        cell(r, 'B3').toXmlString(),
        r'<c r="B3"><f>Anchor+Helper!B$2</f><v>1</v></c>',
      );
      expect(
        cell(r, 'C3').toXmlString(),
        r'<c r="C3"><f>Anchor+Helper!C$2</f><v>2</v></c>',
      );
    });

    test('every formula cell has a cached value', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxFormula('1+1', cached: 2))
        ..set(2, 1, const XlsxFormula('ROUNDUP(1.2,0)', cached: 2));
      for (final c in root(s).findAllElements('c')) {
        expect(c.getElement('f'), isNotNull);
        expect(c.getElement('v'), isNotNull);
      }
    });

    test('formula text is escaped', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxFormula('1<2', cached: 1));
      expect(cell(root(s), 'A1').getElement('f')!.innerText, '1<2');
      expect(s.toXml(), contains('<f>1&lt;2</f>'));
    });

    test('NaN and infinite numbers are rejected', () {
      final s = XlsxSheet('S');
      expect(
        () => s.set(1, 1, const XlsxNumber(double.nan)),
        throwsArgumentError,
      );
      expect(
        () => s.set(1, 1, const XlsxNumber(double.infinity)),
        throwsArgumentError,
      );
      expect(
        () => s.set(1, 1, const XlsxFormula('1', cached: double.nan)),
        throwsArgumentError,
      );
    });

    test('a row or column below 1 is rejected', () {
      final s = XlsxSheet('S');
      expect(() => s.set(0, 1, const XlsxNumber(1)), throwsRangeError);
      expect(() => s.set(1, 0, const XlsxNumber(1)), throwsRangeError);
    });
  });

  group('layout', () {
    test('rows and cells are ordered whatever the set order', () {
      final s = XlsxSheet('S')
        ..set(3, 2, const XlsxNumber(3))
        ..set(1, 3, const XlsxNumber(2))
        ..set(1, 1, const XlsxNumber(1));
      final r = root(s);
      expect(
        [for (final row in r.findAllElements('row')) row.getAttribute('r')],
        ['1', '3'],
      );
      expect(
        [for (final c in r.findAllElements('c')) c.getAttribute('r')],
        ['A1', 'C1', 'B3'],
      );
    });

    test('setting a cell twice keeps the last one', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxNumber(1))
        ..set(1, 1, const XlsxNumber(2));
      expect(root(s).findAllElements('c'), hasLength(1));
      expect(cell(root(s), 'A1').innerText, '2');
    });

    test('the dimension is the used range', () {
      final s = XlsxSheet('S')
        ..set(2, 3, const XlsxNumber(1))
        ..set(6, 11, const XlsxNumber(1));
      expect(root(s).getElement('dimension')!.getAttribute('ref'), 'C2:K6');
      expect(
        root(XlsxSheet('E')).getElement('dimension')!.getAttribute('ref'),
        'A1',
      );
    });

    test('children follow the schema order', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxNumber(1))
        ..setColumnWidth(1, 12)
        ..addDecimalValidation(range: 'A1', errorTitle: 't', error: 'e')
        ..addConditionalFormat(
          range: 'A1',
          formula: 'A1>1',
          dxf: XlsxDxf.blue,
          priority: 1,
        );
      expect(childNames(root(s)), [
        'dimension',
        'sheetViews',
        'sheetFormatPr',
        'cols',
        'sheetData',
        'conditionalFormatting',
        'dataValidations',
      ]);
    });

    test('tabSelected is written only when asked', () {
      final s = XlsxSheet('S');
      final sel = root(
        s,
        tabSelected: true,
      ).findAllElements('sheetView').single;
      expect(sel.getAttribute('tabSelected'), '1');
      expect(sel.getAttribute('workbookViewId'), '0');
      expect(
        root(s).findAllElements('sheetView').single.getAttribute('tabSelected'),
        isNull,
      );
    });
  });

  group('column widths', () {
    test('are written as custom-width col elements, in column order', () {
      final s = XlsxSheet('S')
        ..setColumnWidth(3, 10.5)
        ..setColumnWidth(1, 22);
      final cols = root(s).getElement('cols')!.findElements('col').toList();
      expect(cols.map((c) => c.getAttribute('min')), ['1', '3']);
      expect(cols.map((c) => c.getAttribute('max')), ['1', '3']);
      expect(cols.map((c) => c.getAttribute('width')), ['22', '10.5']);
      expect(cols.map((c) => c.getAttribute('customWidth')).toSet(), {'1'});
    });

    test('a hidden column keeps its width, or gets the default one', () {
      final s = XlsxSheet('S')
        ..setColumnHidden(12)
        ..setColumnWidth(12, 7)
        ..setColumnWidth(3, 10)
        ..setColumnHidden(5);
      final cols = root(s).getElement('cols')!.findElements('col').toList();
      expect(cols.map((c) => c.getAttribute('min')), ['3', '5', '12']);
      expect(cols.map((c) => c.getAttribute('hidden')), [null, '1', '1']);
      expect(cols.map((c) => c.getAttribute('width')), ['10', '9.140625', '7']);
      expect(cols.map((c) => c.getAttribute('customWidth')), ['1', null, '1']);
    });

    test('a column below 1 or above 16384 cannot be hidden', () {
      final s = XlsxSheet('S');
      expect(() => s.setColumnHidden(0), throwsRangeError);
      expect(() => s.setColumnHidden(16385), throwsRangeError);
      s.setColumnHidden(16384);
    });

    test('no cols element when no width is set', () {
      expect(root(XlsxSheet('S')).getElement('cols'), isNull);
    });

    test('a column below 1 or a width that is not positive is rejected', () {
      final s = XlsxSheet('S');
      expect(() => s.setColumnWidth(0, 10), throwsRangeError);
      expect(() => s.setColumnWidth(1, 0), throwsArgumentError);
      expect(() => s.setColumnWidth(1, double.nan), throwsArgumentError);
    });
  });

  group('conditional formatting', () {
    test('rules on one range share one element, in priority order', () {
      final s = XlsxSheet('S')
        ..addConditionalFormat(
          range: 'B3:K3',
          formula: r'B3>Anchor+4',
          dxf: XlsxDxf.blue,
          priority: 2,
        )
        ..addConditionalFormat(
          range: 'B3:K3',
          formula: r'Helper!B$3=2',
          dxf: XlsxDxf.yellow,
          priority: 1,
        );
      final cfs = root(s).findAllElements('conditionalFormatting').toList();
      expect(cfs, hasLength(1));
      expect(cfs.single.getAttribute('sqref'), 'B3:K3');
      final rules = cfs.single.findElements('cfRule').toList();
      expect(rules.map((r) => r.getAttribute('priority')), ['1', '2']);
      expect(rules.map((r) => r.getAttribute('dxfId')), ['1', '0']);
      expect(rules.map((r) => r.getAttribute('type')).toSet(), {'expression'});
      expect(rules.first.getElement('formula')!.innerText, r'Helper!B$3=2');
      expect(rules.last.getElement('formula')!.innerText, 'B3>Anchor+4');
    });

    test('a formula with a leading "=" is written without it', () {
      final s = XlsxSheet('S')
        ..addConditionalFormat(
          range: 'A1',
          formula: '=A1>1',
          dxf: XlsxDxf.blue,
          priority: 1,
        );
      expect(root(s).findAllElements('formula').single.innerText, 'A1>1');
    });

    test('a duplicate priority is rejected', () {
      final s = XlsxSheet('S')
        ..addConditionalFormat(
          range: 'A1',
          formula: 'A1>1',
          dxf: 0,
          priority: 1,
        );
      expect(
        () => s.addConditionalFormat(
          range: 'B1',
          formula: 'B1>1',
          dxf: 0,
          priority: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('data validation', () {
    test('a decimal validation carries operator, bounds and the message', () {
      final s = XlsxSheet('S')
        ..addDecimalValidation(
          range: 'B1',
          errorTitle: 'Not a number',
          error: 'Enter a number\tplease\nthanks',
        );
      final dvs = root(s).findAllElements('dataValidations').single;
      expect(dvs.getAttribute('count'), '1');
      final dv = dvs.findElements('dataValidation').single;
      expect(dv.getAttribute('type'), 'decimal');
      expect(dv.getAttribute('operator'), 'between');
      expect(dv.getAttribute('allowBlank'), '1');
      expect(dv.getAttribute('showErrorMessage'), '1');
      expect(dv.getAttribute('errorTitle'), 'Not a number');
      expect(dv.getAttribute('error'), 'Enter a number\tplease\nthanks');
      expect(dv.getAttribute('sqref'), 'B1');
      expect(dv.getElement('formula1')!.innerText, '-1E+15');
      expect(dv.getElement('formula2')!.innerText, '1E+15');
      // The whitespace is written as references, or a reader folds it.
      expect(s.toXml(), contains('Enter a number&#9;please&#10;thanks'));
    });
  });

  group('limits and indexes', () {
    test('text over 32767 characters is rejected, 32767 is kept', () {
      final s = XlsxSheet('S');
      s.set(1, 1, XlsxText('x' * 32767));
      expect(() => s.set(1, 2, XlsxText('x' * 32768)), throwsArgumentError);
    });

    test('a validation title over 32 or a message over 255 is rejected', () {
      expect(
        () => XlsxSheet(
          'S',
        ).addDecimalValidation(range: 'A1', errorTitle: 't' * 33, error: 'e'),
        throwsArgumentError,
      );
      expect(
        () => XlsxSheet(
          'S',
        ).addDecimalValidation(range: 'A1', errorTitle: 't', error: 'e' * 256),
        throwsArgumentError,
      );
      XlsxSheet('S').addDecimalValidation(
        range: 'A1',
        errorTitle: 't' * 32,
        error: 'e' * 255,
      );
    });

    test('a style or dxf index outside the style sheet is rejected', () {
      final s = XlsxSheet('S');
      expect(
        () => s.set(1, 1, XlsxNumber(1, style: xlsxCellXfCount)),
        throwsRangeError,
      );
      expect(
        () => s.set(1, 1, const XlsxNumber(1, style: -1)),
        throwsRangeError,
      );
      expect(
        () => s.set(
          1,
          1,
          XlsxFormula('1', cached: 1, style: xlsxCellXfCount + 6),
        ),
        throwsRangeError,
      );
      expect(
        () => s.addConditionalFormat(
          range: 'A1',
          formula: 'A1>1',
          dxf: xlsxDxfCount,
          priority: 1,
        ),
        throwsRangeError,
      );
      s.set(1, 1, const XlsxNumber(1, style: 2));
    });

    test('a text that looks like a _xHHHH_ escape is written protected', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxText('a_x0041_b'))
        ..addDecimalValidation(
          range: 'B1',
          errorTitle: '_x0041_',
          error: '_x0042_ _x0043_',
        );
      final xml = s.toXml();
      expect(xml, contains('<t>a_x005F_x0041_b</t>'));
      expect(xml, contains('errorTitle="_x005F_x0041_"'));
      expect(xml, contains('error="_x005F_x0042_ _x005F_x0043_"'));
    });

    test('a carriage return in text is written as a reference', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxText('a\r\nb'));
      expect(s.toXml(), contains('<t>a&#13;\nb</t>'));
    });

    test('a leading space before "=" in a formula is ignored', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxFormula(' =1+1', cached: 2));
      expect(s.toXml(), contains('<f>1+1</f>'));
    });
  });

  group('name', () {
    test('a valid name is kept, including Hebrew and spaces', () {
      expect(XlsxSheet('Square').name, 'Square');
      expect(XlsxSheet('ריבוע תשע').name, 'ריבוע תשע');
    });

    test('an invalid name is rejected', () {
      for (final bad in [
        '',
        'x' * 32,
        'a\\b',
        'a/b',
        'a?b',
        'a*b',
        'a[b',
        'a]b',
        'a:b',
        "'lead",
        "trail'",
        'A\u0001',
        'A\u0000B',
        'a\uD800',
        'History',
        'history',
      ]) {
        expect(() => XlsxSheet(bad), throwsArgumentError, reason: bad);
      }
      expect(XlsxSheet('x' * 31).name, hasLength(31));
    });
  });
}
