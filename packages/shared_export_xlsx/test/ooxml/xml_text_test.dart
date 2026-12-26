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

    test(
      'keeps tab and line feed, and writes a carriage return as a reference',
      () {
        // XML end-of-line handling turns a raw CR into LF on reading, so a CR
        // that must survive has to be a character reference.
        expect(xmlEscape('a\tb\nc'), 'a\tb\nc');
        expect(xmlEscape('a\rb'), 'a&#13;b');
        expect(xmlEscape('a\r\nb'), 'a&#13;\nb');
      },
    );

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

  group('protectXstring', () {
    test('neutralises a _xHHHH_ escape so that Excel shows it literally', () {
      expect(protectXstring('a_x0041_b'), 'a_x005F_x0041_b');
      expect(protectXstring('_xABCD_'), '_x005F_xABCD_');
      expect(protectXstring('_x0041__x0042_'), '_x005F_x0041__x005F_x0042_');
    });

    test('leaves text that is not an escape alone', () {
      for (final s in [
        'plain',
        '_x',
        '_x00zz_',
        'a_x41_b',
        '_x0041',
        'x0041_',
      ]) {
        expect(protectXstring(s), s, reason: s);
      }
    });
  });

  group('isLegalXmlCodePoint', () {
    test('accepts tab, LF, CR and ordinary text; rejects controls', () {
      for (final c in [0x9, 0xA, 0xD, 0x20, 0x41, 0x5D0, 0x1F600]) {
        expect(isLegalXmlCodePoint(c), isTrue, reason: '$c');
      }
      for (final c in [0x0, 0x1, 0x8, 0xB, 0x1F, 0xD800, 0xFFFE, 0xFFFF]) {
        expect(isLegalXmlCodePoint(c), isFalse, reason: '$c');
      }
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
