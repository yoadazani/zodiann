// ZOD-TST-006: the on-device ACC-3 comparison
// (integration_test/astrolog_cross_check_test.dart) uses a Dart const copy of
// the Astrolog reference's matched longitudes, because a fixture is not an app
// asset. This host test keeps the copy equal to the fixture, row for row.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../integration_test/astrolog_reference.dart';

void main() {
  final reference = jsonDecode(
    File('../../packages/astro_core/test/fixtures/astrolog_reference.json')
        .readAsStringSync(),
  ) as Map<String, Object?>;

  test('the const copy has the fixture version and tolerance', () {
    expect(astrologReferenceVersion, reference['version']);
    expect(
      astrologToleranceArcseconds,
      reference['toleranceArcseconds']! as num,
    );
  });

  test('every const entry equals the fixture row (body, utc, matched '
      'longitude)', () {
    final entries = (reference['entries']! as List<Object?>)
        .cast<Map<String, Object?>>();
    expect(entries, hasLength(640));
    expect(astrologReference.length, entries.length);
    for (var i = 0; i < entries.length; i++) {
      final c = astrologReference[i];
      final e = entries[i];
      expect(c.body, e['body'], reason: 'entry $i');
      expect(c.utc, e['utc'], reason: 'entry $i');
      expect(
        c.longitudeDegrees,
        (e['matchedDegrees']! as num).toDouble(),
        reason: 'entry $i',
      );
    }
  });
}
