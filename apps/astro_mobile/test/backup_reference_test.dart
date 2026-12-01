// ZOD-EPH-006: the rows of the shared Horizons dataset the backup is judged
// against on a device (integration_test/astronomy_accuracy_test.dart, ACC-2).
// This host test pins the selection and the bound.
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

  test('the bound is ACC-2\'s one arcminute, not the primary\'s', () {
    expect(backupToleranceArcseconds, 60);
    expect(backupToleranceArcseconds, isNot(horizonsToleranceArcseconds));
  });
}
