import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';

void main() {
  group('XlsxBoolFormula', () {
    test('is written with t="b" and a 1 or 0 cached value', () {
      final s = XlsxSheet('S')
        ..set(2, 2, const XlsxBoolFormula('A1>0', cached: true))
        ..set(3, 2, const XlsxBoolFormula('A1>0', cached: false));
      final xml = s.toXml();
      expect(xml, contains('<c r="B2" t="b"><f>A1&gt;0</f><v>1</v></c>'));
      expect(xml, contains('<c r="B3" t="b"><f>A1&gt;0</f><v>0</v></c>'));
    });

    test('strips a leading = and keeps a non-default style', () {
      final s = XlsxSheet('S')
        ..set(
          1,
          1,
          const XlsxBoolFormula('=A2<1', cached: true, style: XlsxStyle.input),
        );
      expect(
        s.toXml(),
        contains('<c r="A1" s="1" t="b"><f>A2&lt;1</f><v>1</v></c>'),
      );
    });

    test('counts in the dimension', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxNumber(1))
        ..set(4, 3, const XlsxBoolFormula('A1>0', cached: true));
      expect(s.toXml(), contains('<dimension ref="A1:C4"/>'));
    });
  });
}
