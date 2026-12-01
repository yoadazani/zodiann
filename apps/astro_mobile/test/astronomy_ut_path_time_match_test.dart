// ZOD-EPH-006: the device test (integration_test/astronomy_time_path_test.dart)
// uses a Dart const copy of the pre-1972 time fixture, because the fixture is not
// an app asset. This host test keeps the copy equal to it, entry for entry.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/astronomy_ut_path_time.dart';

void main() {
  final fixture = jsonDecode(
    File(
      '../../packages/ephemeris_astronomy/test/fixtures/'
      'ut_path_time_pre1972.json',
    ).readAsStringSync(),
  ) as Map<String, Object?>;
  final entries = (fixture['entries']! as List<Object?>)
      .cast<Map<String, Object?>>();

  test('the const copy has the same number of entries', () {
    expect(astronomyUtPathTimes.length, entries.length);
  });

  test('every const entry equals the fixture entry (utc, utDays, ttDays)', () {
    for (var i = 0; i < entries.length; i++) {
      final c = astronomyUtPathTimes[i];
      final e = entries[i];
      expect(c.utc, e['utc'], reason: 'entry $i');
      expect(c.utDays, (e['utDays']! as num).toDouble(), reason: 'entry $i');
      expect(c.ttDays, (e['ttDays']! as num).toDouble(), reason: 'entry $i');
    }
  });
}
