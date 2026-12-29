import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

void main() {
  final from = DateTime.utc(2026, 1, 5);
  final to = DateTime.utc(2026, 12, 31);

  test('xlsx name from the two dates as yyyyMMdd', () {
    expect(
      crossingExportFileName(from, to, CrossingExportFormat.xlsx),
      'gann-degree-crossings_20260105_20261231.xlsx',
    );
  });

  test('csv name', () {
    expect(
      crossingExportFileName(from, to, CrossingExportFormat.csv),
      'gann-degree-crossings_20260105_20261231.csv',
    );
  });

  test('a one-day range and zero padding', () {
    final day = DateTime.utc(1999, 3, 7);
    expect(
      crossingExportFileName(day, day, CrossingExportFormat.csv),
      'gann-degree-crossings_19990307_19990307.csv',
    );
  });

  test('an end before the start throws', () {
    expect(
      () => crossingExportFileName(to, from, CrossingExportFormat.xlsx),
      throwsArgumentError,
    );
  });
}
