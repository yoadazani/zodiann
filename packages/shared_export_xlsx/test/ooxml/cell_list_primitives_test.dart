import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet_names.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

XmlElement root(XlsxSheet s) => parseOoxml(s.toXml()).rootElement;

void main() {
  group('XlsxTextFormula', () {
    test('is a str cell with the formula and the cached text', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxTextFormula('IF(A2<0,"","x")', cached: 'x'));
      final c = root(s).findAllElements('c').single;
      expect(c.getAttribute('t'), 'str');
      expect(c.getElement('f')!.innerText, 'IF(A2<0,"","x")');
      expect(c.getElement('v')!.innerText, 'x');
    });

    test('an empty cached text writes an empty v element', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxTextFormula('IF(1=1,"","x")', cached: ''));
      final c = root(s).findAllElements('c').single;
      expect(c.getAttribute('t'), 'str');
      expect(c.getElement('v')!.innerText, '');
      expect(c.toXmlString(), contains('<v></v>'));
    });

    test('escapes markup in the cached text', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxTextFormula('A2', cached: 'a<b&"c'));
      final c = root(s).findAllElements('c').single;
      expect(c.getElement('v')!.innerText, 'a<b&"c');
    });
  });

  group('sheet view and filter', () {
    test('freezeHeaderRow writes a frozen pane and its selection', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxNumber(1))
        ..freezeHeaderRow();
      final view = root(s).findAllElements('sheetView').single;
      final pane = view.getElement('pane')!;
      expect(pane.getAttribute('ySplit'), '1');
      expect(pane.getAttribute('topLeftCell'), 'A2');
      expect(pane.getAttribute('activePane'), 'bottomLeft');
      expect(pane.getAttribute('state'), 'frozen');
      expect(view.getElement('selection')!.getAttribute('pane'), 'bottomLeft');
      expect(view.childElements.map((e) => e.name.local).toList(), [
        'pane',
        'selection',
      ]);
    });

    test('no pane without freezeHeaderRow', () {
      final s = XlsxSheet('S')..set(1, 1, const XlsxNumber(1));
      expect(root(s).findAllElements('pane'), isEmpty);
    });

    test(
      'setAutoFilter sits after sheetData and before conditional formats',
      () {
        final s = XlsxSheet('S')
          ..set(1, 1, const XlsxNumber(1))
          ..addConditionalFormat(
            range: 'A1',
            formula: 'A1=1',
            dxf: 0,
            priority: 1,
          )
          ..setAutoFilter('A1:H10');
        final names = root(s).childElements.map((e) => e.name.local).toList();
        expect(
          names.indexOf('autoFilter'),
          greaterThan(names.indexOf('sheetData')),
        );
        expect(
          names.indexOf('autoFilter'),
          lessThan(names.indexOf('conditionalFormatting')),
        );
        expect(
          root(s).findAllElements('autoFilter').single.getAttribute('ref'),
          'A1:H10',
        );
      },
    );

    test('rightToLeft is written only when requested', () {
      final on = XlsxSheet('S', rightToLeft: true)
        ..set(1, 1, const XlsxNumber(1));
      final off = XlsxSheet('S')..set(1, 1, const XlsxNumber(1));
      expect(
        root(on)
            .findAllElements('sheetView')
            .single
            .getAttribute('rightToLeft'),
        '1',
      );
      expect(
        root(off)
            .findAllElements('sheetView')
            .single
            .getAttribute('rightToLeft'),
        isNull,
      );
    });
  });

  group('styles', () {
    test('time and root formats exist', () {
      final doc = parseOoxml(stylesXml());
      final fmts = {
        for (final e in doc.findAllElements('numFmt'))
          e.getAttribute('numFmtId'): e.getAttribute('formatCode'),
      };
      expect(fmts['167'], 'hh:mm');
      expect(fmts['168'], '0.0000');
      expect(xlsxCellXfCount, 22);
      expect(XlsxStyle.time, 19);
      expect(XlsxStyle.rootNumber, 20);
      expect(doc.findAllElements('cellXfs').single.getAttribute('count'), '22');
    });
  });

  group('quoteSheetName', () {
    test('plain names stay bare', () {
      expect(quoteSheetName('Square'), 'Square');
      expect(quoteSheetName('Cell_list'), 'Cell_list');
    });

    test('names with a space, Hebrew letters or an apostrophe are quoted', () {
      expect(quoteSheetName('Cell list'), "'Cell list'");
      expect(quoteSheetName('ריבוע'), "'ריבוע'");
      expect(quoteSheetName("It's"), "'It''s'");
    });

    test('names that read as a cell reference are quoted', () {
      for (final n in ['A1', 'XFD1048576', 'R1C1', 'r2c3', 'RC']) {
        expect(quoteSheetName(n), "'$n'");
      }
    });
  });
}
