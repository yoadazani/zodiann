import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the square image name carries mode, size and theme', () {
    expect(
      squareImageFileName(
        SquareMode.dates,
        43,
        ExportImageTheme.dark,
        ImageExportFormat.png,
      ),
      'gann-square-of-nine_dates_43x43_dark.png',
    );
  });

  test('the wheel image name carries the local moment and theme', () {
    expect(
      wheelImageFileName(
        DateTime(2026, 12, 29, 9, 5),
        ExportImageTheme.light,
        ImageExportFormat.pdf,
      ),
      'gann-zodiac-wheel_20261229-0905_light.pdf',
    );
  });

  test('names use only safe characters', () {
    final name = squareImageFileName(
      SquareMode.datetime,
      61,
      ExportImageTheme.light,
      ImageExportFormat.pdf,
    );
    expect(RegExp(r'^[a-z0-9_.-]+$').hasMatch(name), isTrue);
  });

  test('the square image name rejects a size the square cannot have', () {
    expect(
      () => squareImageFileName(
        SquareMode.numbers,
        4,
        ExportImageTheme.light,
        ImageExportFormat.png,
      ),
      throwsArgumentError,
    );
  });
}
