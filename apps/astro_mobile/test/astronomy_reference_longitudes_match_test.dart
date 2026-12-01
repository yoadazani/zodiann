// ZOD-EPH-004 Task 5: the backup's Universal Time Horizons fixture is frozen,
// informational data (ZOD-TST-005). The device test
// (integration_test/astronomy_accuracy_test.dart) prints its Dart const copy
// and takes its frame-check instants from it, because the fixture is not an app
// asset; ACC-2 is judged on horizons_reference.dart. This host test keeps the
// copy equal to the fixture, entry for entry.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/astronomy_reference_longitudes.dart';

void main() {
  final fixture = jsonDecode(
    File(
      '../../packages/ephemeris_astronomy/test/fixtures/'
      'reference_longitudes.json',
    ).readAsStringSync(),
  ) as Map<String, Object?>;
  final entries = (fixture['entries']! as List<Object?>)
      .cast<Map<String, Object?>>();

  test('the const copy has the fixture tolerance', () {
    expect(
      astronomyToleranceArcseconds,
      (fixture['toleranceArcseconds']! as num),
    );
  });

  test('the const copy has the same number of entries', () {
    expect(astronomyReferenceLongitudes.length, entries.length);
  });

  test('every const entry equals the fixture entry (body, utc, longitude)', () {
    for (var i = 0; i < entries.length; i++) {
      expect(
        astronomyReferenceLongitudes[i].body,
        entries[i]['body'],
        reason: 'entry $i',
      );
      expect(
        astronomyReferenceLongitudes[i].utc,
        entries[i]['utc'],
        reason: 'entry $i',
      );
      expect(
        astronomyReferenceLongitudes[i].longitudeDegrees,
        (entries[i]['longitudeDegrees']! as num).toDouble(),
        reason: 'entry $i',
      );
    }
  });
}
