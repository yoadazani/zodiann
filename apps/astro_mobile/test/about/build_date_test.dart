// ZOD-ABT-001: the build date shown on the About screen. `parseBuildDate`
// turns the compile-time ISO value into the "YYYY.MM.DD" shown to users.
import 'dart:io';

import 'package:astro_mobile/src/about/build_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseBuildDate', () {
    test('formats an ISO date as YYYY.MM.DD', () {
      expect(parseBuildDate('2026-12-23'), '2026.12.23');
      expect(parseBuildDate('2026-01-09'), '2026.01.09');
    });

    test('accepts a leap day', () {
      expect(parseBuildDate('2028-02-29'), '2028.02.29');
    });

    for (final bad in <String>[
      '2026-02-29', // not a leap year
      '2026-13-01',
      '2026-00-10',
      '2026-12-00',
      '2026-12-32',
      '2026-1-5',
      '20261223',
      '2026.12.23',
      ' 2026-12-23',
      '2026-12-23 ',
      '2026-12-23T00:00:00Z',
      '',
    ]) {
      test('gives null for "$bad"', () {
        expect(parseBuildDate(bad), isNull);
      });
    }
  });

  // A lint-level tripwire, not the evidence: the build date must come from the
  // build (the compile-time define), never from the runtime clock, because a
  // user may install the app long after it was built. The define test and the
  // device check are the real evidence. Scoped to lib/src/about/: the backup
  // directory legitimately reads the clock.
  test('nothing under lib/src/about reads the clock', () {
    final clock = RegExp(
      r'DateTime\.(now|timestamp)|\bclock\b|Stopwatch|'
      r'fromMillisecondsSinceEpoch|fromMicrosecondsSinceEpoch',
    );
    final files = Directory('lib/src/about')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      final code = file
          .readAsLinesSync()
          .map((line) => line.replaceFirst(RegExp(r'//.*'), ''))
          .join('\n');
      expect(clock.hasMatch(code), isFalse, reason: file.path);
    }
  });
}
