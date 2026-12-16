// ZOD-EPH-002, ZOD-EPH-006: what the app reports about the active source. The
// time basis is the same for the primary source and the backup, which convert
// time the same way; the delta T data status describes the primary source only.
// Both come from the pure functions in astro_core, never from an adapter's type.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/ephemeris/ephemeris_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  deltaTForecastTests();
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

// ZOD-NFR-017: the delta T forecast check behind the wheel's banner. It covers
// the backup too, because from 1972 both sources convert time the same way.
void deltaTForecastTests() {
  group('deltaTForecastAt', () {
    for (final source in [
      ActiveEphemerisSource.primary,
      ActiveEphemerisSource.backup,
    ]) {
      final status = EphemerisStatus(source);
      test('${source.name}: false until the end of 2028, true from 2029', () {
        expect(
          status.deltaTForecastAt(DateTime.utc(2028, 12, 31, 23, 59, 59)),
          isFalse,
        );
        expect(status.deltaTForecastAt(DateTime.utc(2029)), isTrue);
        expect(status.deltaTForecastAt(DateTime.utc(2100, 12, 31)), isTrue);
      });
      test('${source.name}: the instant is UTC, whatever the wall clock', () {
        // 2028-12-31 19:00 in UTC-5 is 2029-01-01 00:00Z: already a forecast.
        expect(status.deltaTForecastAt(DateTime.utc(2029, 1, 1, 0, 0)), isTrue);
      });
      test('${source.name}: a local DateTime throws', () {
        expect(
          () => status.deltaTForecastAt(DateTime(2050)),
          throwsArgumentError,
        );
      });
    }

    test('no source: never a forecast notice', () {
      const none = EphemerisStatus(ActiveEphemerisSource.none);
      expect(none.deltaTForecastAt(DateTime.utc(2050)), isFalse);
    });

    test('the data status of the backup stays null', () {
      const backup = EphemerisStatus(ActiveEphemerisSource.backup);
      expect(backup.dataStatusAt(DateTime.utc(2050)), isNull);
    });
  });
}
