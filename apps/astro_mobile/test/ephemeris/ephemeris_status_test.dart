// ZOD-EPH-002, ZOD-EPH-006: what the app reports about the active source. The
// time basis is the same for the primary source and the backup, which convert
// time the same way; the delta T data status describes the primary source only.
// Both come from the pure functions in astro_core, never from an adapter's type.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/ephemeris/ephemeris_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the primary source and the backup', () {
    const primary = EphemerisStatus(ActiveEphemerisSource.primary);
    const backup = EphemerisStatus(ActiveEphemerisSource.backup);

    for (final (utc, basis, data) in [
      (
        DateTime.utc(1971, 12, 31),
        ReportedTimeBasis.historicalDeltaT,
        DeltaTStatus.observed,
      ),
      (
        DateTime.utc(2000),
        ReportedTimeBasis.publishedLeapSeconds,
        DeltaTStatus.observed,
      ),
      (
        DateTime.utc(2027, 6, 28),
        ReportedTimeBasis.assumedContinuousUtc,
        DeltaTStatus.estimated,
      ),
      (
        DateTime.utc(2030),
        ReportedTimeBasis.assumedContinuousUtc,
        DeltaTStatus.forecast,
      ),
    ]) {
      test('at $utc', () {
        expect(primary.timeBasisAt(utc), basis);
        expect(backup.timeBasisAt(utc), basis);
        expect(primary.dataStatusAt(utc), data);
        expect(backup.dataStatusAt(utc), isNull);
      });
    }
  });

  test('with no source there is nothing to report', () {
    const status = EphemerisStatus(ActiveEphemerisSource.none);

    expect(status.timeBasisAt(DateTime.utc(2000)), isNull);
    expect(status.dataStatusAt(DateTime.utc(2000)), isNull);
  });

  test('a non-UTC instant is rejected for every source', () {
    for (final source in ActiveEphemerisSource.values) {
      final status = EphemerisStatus(source);

      expect(() => status.timeBasisAt(DateTime(2000)), throwsArgumentError);
      expect(() => status.dataStatusAt(DateTime(2000)), throwsArgumentError);
    }
  });
}
