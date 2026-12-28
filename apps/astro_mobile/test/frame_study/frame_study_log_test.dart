// ZOD-XLS-009 frame-isolation study: the log line encoding, the length guard
// and the reconciliation, so a record cannot be cut or lost without notice.
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/frame_study_log.dart';

// Realistic records: frame number, vsync (engine clock, 12 digits), build us,
// raster us, raster finish (12 digits).
List<List<int>> _frames(int n) => [
  for (var i = 0; i < n; i++)
    [
      10000 + i,
      451696216407 + i * 16667,
      1000 + (i * 37) % 9000,
      4000 + (i * 91) % 60000,
      451696226407 + i * 16667,
    ],
];

void main() {
  test('no encoded line exceeds the guard, and none holds over 25 records', () {
    final lines = encodeLines('frames', _frames(12400));
    expect(lines, isNotEmpty);
    for (final l in lines) {
      expect(l.length, lessThanOrEqualTo(maxLineChars));
      expect(l.length, lessThan(androidLineLimit));
      expect(
        decodeLine(l).records.length,
        lessThanOrEqualTo(maxRecordsPerLine),
      );
    }
  });

  test('lines round-trip to the same records, in contiguous chunks', () {
    final recs = _frames(1000);
    final lines = encodeLines('frames', recs);
    final decoded = lines.map(decodeLine).toList();
    expect([for (final d in decoded) ...d.records], recs);
    expect(decoded.map((d) => d.chunk), [
      for (var i = 0; i < lines.length; i++) i,
    ]);
  });

  test('a cut at any position of a line is detected', () {
    final line = encodeLines('frames', _frames(25)).first;
    for (var cut = 1; cut < line.length; cut++) {
      expect(
        () => decodeLine(line.substring(0, cut)),
        throwsA(isA<FormatException>()),
        reason: 'cut at $cut of ${line.length}',
      );
    }
  });

  test('a changed digit is detected by the line checksum', () {
    final line = encodeLines('frames', _frames(25)).first;
    final i = line.indexOf(';') + 3;
    final bad = line.replaceRange(i, i + 1, line[i] == '7' ? '8' : '7');
    expect(() => decodeLine(bad), throwsA(isA<FormatException>()));
  });

  test(
    'a line of 1023 characters or more is refused, whatever its content',
    () {
      final line = encodeLines('frames', _frames(25)).first;
      expect(
        () => decodeLine('$line${' ' * androidLineLimit}'),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test(
    'a single record too long for the guard is an error, not a cut line',
    () {
      expect(
        () => encodeLines('frames', [List<int>.filled(200, 123456789012)]),
        throwsStateError,
      );
    },
  );

  test(
    'a short run of records still stays within the guard when records are long',
    () {
      final fat = [
        for (var i = 0; i < 100; i++) List<int>.filled(12, 4516962164070 + i),
      ];
      for (final l in encodeLines('frames', fat)) {
        expect(l.length, lessThanOrEqualTo(maxLineChars));
      }
    },
  );

  test('the 25-record cap binds for short records', () {
    final tiny = [
      for (var i = 0; i < 100; i++) [i, i + 1],
    ];
    final lines = encodeLines('ftimes', tiny);
    expect(lines.map((l) => decodeLine(l).records.length), [25, 25, 25, 25]);
  });

  test('a long record after a short one is an error, not a cut line', () {
    expect(
      () => encodeLines('frames', [
        [1, 2],
        List<int>.filled(200, 123456789012),
      ]),
      throwsStateError,
    );
  });

  test('decodeLine accepts only plain integers, as the Node checker does', () {
    final good = encodeLines('frames', [
      [1, 2, 3, 4, 5],
    ]).first;
    expect(decodeLine(good).records, [
      [1, 2, 3, 4, 5],
    ]);
    expect(
      () => decodeLine(good.replaceFirst('1,2', '+1,2')),
      throwsFormatException,
    );
    expect(
      () => decodeLine(good.replaceFirst('1,2', '01,2')),
      throwsFormatException,
    );
    expect(() => decodeLine('$good '), throwsFormatException);
    expect(() => decodeLine('$good\r'), throwsFormatException);
  });

  test('reconcile names each fault, including a missing last line', () {
    final recs = _frames(500);
    final lines = encodeLines('frames', recs);
    final total = recs.length;
    final crc = recordsChecksum(recs);
    List<String> check(List<String> ls) => reconcile(
      'frames',
      ls,
      expectedRecords: total,
      expectedChecksum: crc,
      expectedLines: lines.length,
    );

    expect(check(lines), isEmpty);
    expect(
      check([...lines, lines[2]]).join(' | '),
      contains('duplicate chunk 2'),
    );
    expect(
      check([...lines]..removeAt(3)).join(' | '),
      contains('chunk 3 missing'),
    );
    expect(
      check([...lines]..removeLast()).join(' | '),
      contains('lines ${lines.length - 1}, expected ${lines.length}'),
    );
    expect(
      check([lines.first.substring(0, 40), ...lines.skip(1)]).join(' | '),
      contains('bad line'),
    );
  });

  test('reconcile finds a missing line, a duplicate line, a wrong total and a wrong checksum', () {
    final recs = _frames(500);
    final lines = encodeLines('frames', recs);
    final total = recs.length;
    final crc = recordsChecksum(recs);
    expect(
      reconcile('frames', lines, expectedRecords: total, expectedChecksum: crc),
      isEmpty,
    );

    final missing = [...lines]..removeAt(3);
    expect(
      reconcile(
        'frames',
        missing,
        expectedRecords: total,
        expectedChecksum: crc,
      ),
      isNotEmpty,
    );

    final dup = [...lines, lines[2]];
    expect(
      reconcile('frames', dup, expectedRecords: total, expectedChecksum: crc),
      isNotEmpty,
    );

    expect(
      reconcile(
        'frames',
        lines,
        expectedRecords: total + 1,
        expectedChecksum: crc,
      ),
      isNotEmpty,
    );
    expect(
      reconcile(
        'frames',
        lines,
        expectedRecords: total,
        expectedChecksum: crc + 1,
      ),
      isNotEmpty,
    );
  });

  test('the checksum is the one the Node checker computes', () {
    // sum of all values modulo 1000000007; 784918373 is the Node checker's
    // own crc() of the first vector (the realistic one)
    expect(
      recordsChecksum([
        [1, 451696216407, 1020, 4649, 451696226407],
        [2, 451696233074, 1062, 5319, 451696243074],
      ]),
      784918373,
    );
    expect(
      recordsChecksum([
        [1, 2],
        [3, 4],
      ]),
      10,
    );
    expect(
      recordsChecksum([
        [1000000006, 2],
      ]),
      1,
    );
  });
}
