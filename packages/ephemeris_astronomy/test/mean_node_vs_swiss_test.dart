// ZOD-TST-005: ACC-2's node part. ACC-1 judges the mean ascending node against
// Swiss Ephemeris, not JPL Horizons; this judges the node the Backup adapter
// answers against that reference at every shared instant, inside the covered
// range or not. The reference's frame and flags are asserted by astro_core's
// test/accuracy/mean_node_vs_swiss_test.dart.
//
// Run from `packages/ephemeris_astronomy` (as `melos exec` does): the fixture
// paths are relative to the package.
import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:test/test.dart';

/// The node's tolerance (ZOD-TST-001 decision D6), degrees.
const _toleranceDegrees = 0.01;

/// The shortest angle between two longitudes, in degrees.
double _degreesBetween(double a, double b) => ((b - a + 180) % 360 - 180).abs();

bool _within(double a, double b) => _degreesBetween(a, b) <= _toleranceDegrees;

/// The node is formula-based: the source is never asked.
final class _UnusedSource implements BodyStateSource {
  @override
  BodyState bodyState(Body body, DateTime utc) => fail('not asked');

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) =>
      fail('not asked');
}

Map<String, Object?> _read(String name) =>
    jsonDecode(File('../astro_core/test/fixtures/$name').readAsStringSync())
        as Map<String, Object?>;

void main() {
  final node = _read('swiss_mean_node.json');
  final dates = _read('reference_dates.json');
  final entries = (node['entries']! as List<Object?>)
      .cast<Map<String, Object?>>();
  final port = AstronomyEphemeris(source: _UnusedSource());

  test('the node reference holds the 64 shared instants, three of them after '
      'the covered range', () {
    expect(node['referenceDatesVersion'], dates['version']);
    final instants = [for (final e in entries) e['utc']! as String];
    expect(instants, hasLength(64));
    expect(instants.toSet(), (dates['dates']! as List<Object?>).toSet());
    expect(
      instants.where((s) => !port.coveredRange.contains(DateTime.parse(s))),
      hasLength(3),
    );
  });

  test('the judgement rejects 0.0101 degrees, accepts 0.0099, and wraps '
      'around 360', () {
    expect(_within(10, 10.0101), isFalse);
    expect(_within(10, 10.0099), isTrue);
    expect(_within(359.999, 0.002), isTrue);
    expect(_within(359.995, 0.006), isFalse);
  });

  test('the node of this adapter is within 0.01 degrees of Swiss Ephemeris at '
      'every shared instant', () {
    final off = <String>[];
    for (final entry in entries) {
      final utc = entry['utc']! as String;
      final result = port.position(Body.node, DateTime.parse(utc));
      expect(result, isA<EphemerisSuccess>(), reason: utc);
      final longitude = (result as EphemerisSuccess).position.longitude;
      final reference = (entry['meanNodeDegrees']! as num).toDouble();
      if (!_within(reference, longitude)) {
        off.add('$utc: ${_degreesBetween(reference, longitude)} degrees');
      }
    }
    expect(off, isEmpty);
  });
}
