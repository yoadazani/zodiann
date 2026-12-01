// ZOD-EPH-006: the astronomy-engine backup's part of the shared JPL Horizons
// dataset (ZOD-TST-001), and ACC-2's bound. Pure Dart: the host test
// test/backup_reference_test.dart pins both.
import '../horizons_reference.dart';

/// ACC-2: the backup is within one arcminute of the reference.
const double backupToleranceArcseconds = 60;

/// The rows from 1899-12-31T12:00Z to 2100-01-01T12:00Z, the backup's covered
/// range.
List<HorizonsReference> backupReference() {
  final first = DateTime.utc(1899, 12, 31, 12);
  final last = DateTime.utc(2100, 1, 1, 12);
  return [
    for (final row in horizonsReference)
      if (!DateTime.parse(row.utc).isBefore(first) &&
          !DateTime.parse(row.utc).isAfter(last))
        row,
  ];
}
