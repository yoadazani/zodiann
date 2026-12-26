import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

void main() {
  final doc = parseOoxml(stylesXml());
  final root = doc.rootElement;

  XmlElement part(String name) => root.getElement(name)!;

  test('root is styleSheet in the spreadsheetml main namespace', () {
    expect(root.name.local, 'styleSheet');
    expect(
      root.getAttribute('xmlns'),
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
    );
  });

  test('children follow the schema order', () {
    expect(childNames(root), [
      'numFmts',
      'fonts',
      'fills',
      'borders',
      'cellStyleXfs',
      'cellXfs',
      'cellStyles',
      'dxfs',
    ]);
  });

  test('the two mandatory default fills come first', () {
    final fills = part('fills').childElements.toList();
    expect(fills[0].firstElementChild!.getAttribute('patternType'), 'none');
    expect(fills[1].firstElementChild!.getAttribute('patternType'), 'gray125');
  });

  test('every count attribute matches its children', () {
    for (final name in [
      'numFmts',
      'fonts',
      'fills',
      'borders',
      'cellStyleXfs',
      'cellXfs',
      'cellStyles',
      'dxfs',
    ]) {
      final e = part(name);
      expect(
        int.parse(e.getAttribute('count')!),
        e.childElements.length,
        reason: name,
      );
    }
  });

  test(
    'cellXfs and dxfs counts match the constants the sheet checks against',
    () {
      expect(part('cellXfs').childElements, hasLength(xlsxCellXfCount));
      expect(part('dxfs').childElements, hasLength(xlsxDxfCount));
      final xfs = part('cellXfs').childElements.toList();
      // normal is the plain default; input and date differ from it.
      expect(xfs[XlsxStyle.normal].getAttribute('applyFont'), isNull);
      expect(xfs[XlsxStyle.normal].getAttribute('numFmtId'), '0');
      expect(xfs[XlsxStyle.input].getAttribute('fontId'), isNot('0'));
      expect(xfs[XlsxStyle.date].getAttribute('numFmtId'), isNot('0'));
    },
  );

  test('the input style has the amber border and a bold font', () {
    final xf = part('cellXfs').childElements.elementAt(XlsxStyle.input);
    final border = part('borders').childElements
        .elementAt(int.parse(xf.getAttribute('borderId')!));
    expect(border.toXmlString(), contains('FFD97706'));
    for (final side in ['left', 'right', 'top', 'bottom']) {
      expect(border.getElement(side)!.getAttribute('style'), 'medium');
    }
    final font = part('fonts').childElements
        .elementAt(int.parse(xf.getAttribute('fontId')!));
    expect(font.getElement('b'), isNotNull);
    expect(xf.getAttribute('applyBorder'), '1');
    expect(xf.getAttribute('applyFont'), '1');
  });

  test('the date xf points at the custom d.m.yyyy number format', () {
    final xf = part('cellXfs').childElements.elementAt(XlsxStyle.date);
    expect(xf.getAttribute('numFmtId'), '164');
    expect(xf.getAttribute('applyNumberFormat'), '1');
    final fmts = part('numFmts');
    expect(fmts.getAttribute('count'), '1');
    final fmt = fmts.childElements.single;
    expect(fmt.getAttribute('numFmtId'), '164');
    expect(fmt.getAttribute('formatCode'), 'd.m.yyyy');
  });

  test('dxfs: blue and yellow fills use bgColor, not fgColor', () {
    final dxfs = part('dxfs').childElements.toList();
    expect(dxfs, hasLength(2));
    expect(XlsxDxf.blue, 0);
    expect(XlsxDxf.yellow, 1);
    for (final (i, rgb) in [
      (XlsxDxf.blue, 'FFDCE8FF'),
      (XlsxDxf.yellow, 'FFFBEFC2'),
    ]) {
      final pattern = dxfs[i].getElement('fill')!.getElement('patternFill')!;
      expect(pattern.getElement('bgColor')!.getAttribute('rgb'), rgb);
      expect(pattern.getElement('fgColor'), isNull);
    }
  });
}
