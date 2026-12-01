// ZOD-EPH-006: the Terrestrial Time the backup's Universal Time path assigns at
// the reference instants before 1972, beside the primary source's. The fixture
// is written by tool/gen_pre1972_time.dart from the vendored library on the
// host; the device test astronomy_time_path_test.dart pins the real shim to it.
import 'dart:convert';
import 'dart:io';

import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:test/test.dart';

/// The largest gap the dense measurement found between the two libraries before
/// 1972 is 1.2090 s (docs/spikes/ZOD-EPH-006/measure_time_gap.c).
const double _largestGapSeconds = 1.21;

void main() {
  Map<String, Object?> read(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

  List<Map<String, Object?>> entries(Map<String, Object?> json) =>
      (json['entries']! as List<Object?>).cast<Map<String, Object?>>();

  late List<Map<String, Object?>> backup;

  /// The primary source's TT − UT, in seconds, at each reference instant before
  /// 1972.
  late Map<String, double> primary;

  setUpAll(() {
    backup = entries(read('test/fixtures/ut_path_time_pre1972.json'));
    primary = {
      for (final row in entries(
        read('../astro_core/test/fixtures/horizons_reference.json'),
      ))
        if (DateTime.parse(row['utc']! as String).isBefore(DateTime.utc(1972)))
          row['utc']! as String: (row['ttMinusUtSeconds']! as num).toDouble(),
    };
  });

  test('one entry for each of the 22 reference instants before 1972', () {
    expect(backup, hasLength(22));
    expect([for (final e in backup) e['utc']], primary.keys.toList()..sort());
  });

  test(
    'utDays is exactly the adapter\'s own daysSinceJ2000 of the instant',
    () {
      for (final e in backup) {
        expect(
          (e['utDays']! as num).toDouble(),
          daysSinceJ2000(DateTime.parse(e['utc']! as String)),
          reason: '${e['utc']}',
        );
      }
    },
  );

  test('the backup\'s TT − UT is within 1.21 seconds of the primary\'s', () {
    for (final e in backup) {
      final ut = (e['utDays']! as num).toDouble();
      final tt = (e['ttDays']! as num).toDouble();
      final gap = (tt - ut) * 86400 - primary[e['utc']]!;
      expect(
        gap.abs(),
        lessThanOrEqualTo(_largestGapSeconds),
        reason: '${e['utc']}',
      );
    }
  });
}
