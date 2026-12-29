import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

String _decode(List<int> bytes) => utf8.decode(bytes.sublist(3));

void main() {
  final table = CrossingTable(
    headers: ['Date', 'Body'],
    rows: [
      ['2026-01-05 14:30', 'Sun'],
    ],
  );

  test('starts with the UTF-8 byte-order mark', () {
    expect(buildCrossingTableCsv(table).sublist(0, 3), [0xEF, 0xBB, 0xBF]);
  });

  test('header first, every line ends with CRLF', () {
    expect(
      _decode(buildCrossingTableCsv(table)),
      'Date,Body\r\n2026-01-05 14:30,Sun\r\n',
    );
  });

  test('quotes a field with comma, quote and line break, doubling quotes', () {
    expect(
      encodeCsv(
        ['h'],
        [
          ['a,"b"\nc'],
          ['plain'],
        ],
      ),
      'h\r\n"a,""b""\nc"\r\nplain\r\n',
    );
  });

  test('keeps Hebrew and the retrograde mark intact', () {
    final hebrew = CrossingTable(
      headers: ['גוף'],
      rows: [
        ['℞ נסיגה'],
      ],
    );
    expect(_decode(buildCrossingTableCsv(hebrew)), 'גוף\r\n℞ נסיגה\r\n');
  });

  test('2,600 rows give 2,601 lines', () {
    final big = CrossingTable(
      headers: const ['a'],
      rows: [
        for (var i = 0; i < 2600; i++) ['$i'],
      ],
    );
    final lines = _decode(buildCrossingTableCsv(big)).split('\r\n');
    // The last element is the empty text after the final line end.
    expect(lines.length - 1, 2601);
  });

  test('a short row is rejected', () {
    expect(
      () => CrossingTable(
        headers: const ['a', 'b'],
        rows: const [
          ['only one'],
        ],
      ),
      throwsArgumentError,
    );
  });
}
