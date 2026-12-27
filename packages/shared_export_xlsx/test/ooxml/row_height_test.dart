import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';

void main() {
  group('setRowHeight', () {
    test('writes ht and customHeight on the row', () {
      final s = XlsxSheet('S')
        ..set(3, 1, const XlsxNumber(1))
        ..setRowHeight(3, 30);
      expect(s.toXml(), contains('<row r="3" ht="30" customHeight="1">'));
    });

    test('a row with a height and no cell is still written, in order', () {
      final s = XlsxSheet('S')
        ..set(1, 1, const XlsxNumber(1))
        ..set(5, 1, const XlsxNumber(2))
        ..setRowHeight(3, 24.5);
      final xml = s.toXml();
      expect(xml, contains('<row r="3" ht="24.5" customHeight="1"></row>'));
      expect(xml.indexOf('<row r="1"'), lessThan(xml.indexOf('<row r="3"')));
      expect(xml.indexOf('<row r="3"'), lessThan(xml.indexOf('<row r="5"')));
    });

    test('a row without a height has no ht attribute', () {
      final s = XlsxSheet('S')..set(2, 1, const XlsxNumber(1));
      expect(s.toXml(), contains('<row r="2">'));
    });

    test('a bad height or row throws', () {
      final s = XlsxSheet('S');
      expect(() => s.setRowHeight(0, 10), throwsRangeError);
      expect(() => s.setRowHeight(1, 0), throwsArgumentError);
      expect(() => s.setRowHeight(1, -3), throwsArgumentError);
      expect(() => s.setRowHeight(1, double.nan), throwsArgumentError);
      expect(() => s.setRowHeight(1, double.infinity), throwsArgumentError);
    });
  });
}
