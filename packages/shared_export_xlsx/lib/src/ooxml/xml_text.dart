/// Text helpers for hand-written OOXML parts: escaping, column letters and
/// cell references.
library;

/// Whether XML 1.0 can carry the code point [c].
bool isLegalXmlCodePoint(int c) =>
    c == 0x9 ||
    c == 0xA ||
    c == 0xD ||
    (c >= 0x20 && c <= 0xD7FF) ||
    (c >= 0xE000 && c <= 0xFFFD) ||
    (c >= 0x10000 && c <= 0x10FFFF);

/// Escapes [s] for XML text or attribute content and removes every code
/// point that XML 1.0 cannot carry (control characters, lone surrogates,
/// U+FFFE and U+FFFF).
String xmlEscape(String s) {
  final out = StringBuffer();
  for (final c in s.runes) {
    // `runes` yields a lone surrogate as its own value (0xD800 to 0xDFFF),
    // which is not a legal code point and is dropped here.
    if (!isLegalXmlCodePoint(c)) continue;
    switch (c) {
      case 0x26:
        out.write('&amp;');
      case 0x3C:
        out.write('&lt;');
      case 0x3E:
        out.write('&gt;');
      case 0x22:
        out.write('&quot;');
      case 0x27:
        out.write('&apos;');
      case 0xD:
        // XML end-of-line handling turns a raw CR into LF on reading.
        out.write('&#13;');
      default:
        out.writeCharCode(c);
    }
  }
  return out.toString();
}

/// [xmlEscape] for an attribute value: tab and line feed are written as
/// character references too, so that a reader does not fold them into spaces.
String xmlEscapeAttribute(String s) =>
    xmlEscape(s).replaceAll('\t', '&#9;').replaceAll('\n', '&#10;');

/// Spreadsheet strings (`ST_Xstring`: cell text, validation messages, sheet
/// names) decode `_xHHHH_` as the character U+HHHH. Text that merely looks
/// like one is shown altered, so its leading underscore is itself escaped
/// (`_x005F_`). Apply before [xmlEscape].
String protectXstring(String s) =>
    s.replaceAllMapped(RegExp(r'_(x[0-9A-Fa-f]{4}_)'), (m) => '_x005F_${m[1]}');

/// The column letters of a 1-based [column]: 1 is `A`, 26 is `Z`, 27 is `AA`.
String columnLetters(int column) {
  if (column < 1) throw RangeError.range(column, 1, null, 'column');
  var n = column;
  final letters = <int>[];
  while (n > 0) {
    final rem = (n - 1) % 26;
    letters.add(0x41 + rem);
    n = (n - 1) ~/ 26;
  }
  return String.fromCharCodes(letters.reversed);
}

/// An A1-style reference for a 1-based [row] and [column]; [absolute] gives
/// `$B$2`.
String cellRef(int row, int column, {bool absolute = false}) {
  if (row < 1) throw RangeError.range(row, 1, null, 'row');
  final col = columnLetters(column);
  return absolute ? '\$$col\$$row' : '$col$row';
}
