import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/xml_text.dart';

void main() {
  group('xmlEscape', () {
    test('escapes the five XML special characters', () {
      expect(xmlEscape('a&b<c>"d\''), 'a&amp;b&lt;c&gt;&quot;d&apos;');
    });

    test('removes code points illegal in XML 1.0', () {
      expect(xmlEscape('x\u0001y'), 'xy');
      expect(xmlEscape('x\u0000y\u000by'), 'xyy');
      expect(xmlEscape('x\uFFFEy\uFFFF'), 'xy');
    });

    test('keeps tab, line feed and carriage return', () {
      expect(xmlEscape('a\tb\nc\rd'), 'a\tb\nc\rd');
    });

    test('removes a lone surrogate and keeps a valid pair', () {
      expect(xmlEscape('a\uD800b'), 'ab');
      expect(xmlEscape('a\uDC00b'), 'ab');
      expect(xmlEscape('a\u{1F600}b'), 'a\u{1F600}b');
    });

    test('keeps Hebrew text unchanged', () {
      expect(xmlEscape('ריבוע'), 'ריבוע');
    });
  });

  group('xmlEscapeAttribute', () {
    test('writes tab, line feed and carriage return as references', () {
      expect(xmlEscapeAttribute('a\tb\nc\rd'), 'a&#9;b&#10;c&#13;d');
    });

    test('escapes like xmlEscape otherwise', () {
      expect(xmlEscapeAttribute('"<&>"'), '&quot;&lt;&amp;&gt;&quot;');
    });
  });

  group('columnLetters', () {
    test('maps 1-based indexes to letters', () {
      expect(columnLetters(1), 'A');
      expect(columnLetters(26), 'Z');
      expect(columnLetters(27), 'AA');
      expect(columnLetters(52), 'AZ');
      expect(columnLetters(703), 'AAA');
    });

    test('rejects an index below 1', () {
      expect(() => columnLetters(0), throwsRangeError);
      expect(() => columnLetters(-3), throwsRangeError);
    });
  });

  group('cellRef', () {
    test('builds a relative and an absolute reference', () {
      expect(cellRef(2, 2), 'B2');
      expect(cellRef(2, 2, absolute: true), r'$B$2');
      expect(cellRef(1, 27), 'AA1');
    });

    test('rejects a row below 1', () {
      expect(() => cellRef(0, 1), throwsRangeError);
    });
  });
}
