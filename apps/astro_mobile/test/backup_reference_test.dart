// ZOD-EPH-006: the rows of the shared Horizons dataset the backup is judged
// against on a device (integration_test/astronomy_accuracy_test.dart, ACC-2).
// This host test pins the selection and the bound.
// ZOD-TST-005: the 30 rows after the range are refused.
// ZOD-TST-017: ACC-2 also runs in CI over the host-built library
// (packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart);
// the Android build and the FFI binding are checked only on a device.
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:flutter_test/flutter_test.dart';

import '../integration_test/horizons_reference.dart';
import '../integration_test/support/backup_reference.dart';

/// A source that is never asked: only the covered range is read.
final class _UnusedSource implements BodyStateSource {
  @override
  BodyState bodyState(Body body, DateTime utc) => fail('not asked');

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) =>
      fail('not asked');
}

void main() {
  final rows = backupReference();
  final instants = {for (final r in rows) DateTime.parse(r.utc)}.toList()
    ..sort();

  test('610 rows: ten bodies at 61 instants', () {
    expect(rows, hasLength(610));
    expect(instants, hasLength(61));
    expect({for (final r in rows) r.body}, hasLength(10));
    expect({for (final r in rows) '${r.body}|${r.utc}'}, hasLength(610));
  });

  test('from the first to the last instant of the backup\'s covered range', () {
    final covered = AstronomyEphemeris(source: _UnusedSource()).coveredRange;
    expect(instants.first, DateTime.utc(1899, 12, 31, 12));
    expect(instants.last, DateTime.utc(2100, 1, 1, 12));
    for (final row in horizonsReference) {
      expect(
        rows.contains(row),
        covered.contains(DateTime.parse(row.utc)),
        reason: '${row.body} ${row.utc}',
      );
    }
  });

  test('the other 30 rows, at the three instants after the range, are refused '
      'without asking the source', () {
    final refused = [
      for (final row in horizonsReference)
        if (!rows.contains(row)) row,
    ];
    expect(horizonsReference, hasLength(640));
    expect(refused, hasLength(30));
    expect(
      {for (final r in refused) r.utc},
      {'2100-07-01T00:00:00Z', '2100-12-31T00:00:00Z', '2100-12-31T23:59:59Z'},
    );
    expect({for (final r in refused) '${r.body}|${r.utc}'}, hasLength(30));
    final port = AstronomyEphemeris(source: _UnusedSource());
    for (final row in refused) {
      final utc = DateTime.parse(row.utc);
      expect(
        port.position(Body.fromJson(row.body), utc),
        OutOfCoveredRange(requested: utc, covered: port.coveredRange),
        reason: '${row.body} ${row.utc}',
      );
    }
  });

  test('the bound is ACC-2\'s one arcminute, not the primary\'s', () {
    expect(backupToleranceArcseconds, 60);
    expect(backupToleranceArcseconds, isNot(horizonsToleranceArcseconds));
  });
}
