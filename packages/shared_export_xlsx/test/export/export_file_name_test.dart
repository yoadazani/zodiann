import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

void main() {
  test('the spec example, character for character (EX-4)', () {
    expect(
      exportFileName(SquareMode.dates, 43),
      'gann-square-of-nine_dates_43x43.xlsx',
    );
  });

  test('all three modes', () {
    expect(
      exportFileName(SquareMode.numbers, 9),
      'gann-square-of-nine_numbers_9x9.xlsx',
    );
    expect(
      exportFileName(SquareMode.dates, 17),
      'gann-square-of-nine_dates_17x17.xlsx',
    );
    expect(
      exportFileName(SquareMode.datetime, 61),
      'gann-square-of-nine_datetime_61x61.xlsx',
    );
  });

  test('the smallest and the largest size, no padding', () {
    for (final mode in SquareMode.values) {
      expect(
        exportFileName(mode, 3),
        'gann-square-of-nine_${mode.name}_3x3.xlsx',
      );
      expect(
        exportFileName(mode, 61),
        'gann-square-of-nine_${mode.name}_61x61.xlsx',
      );
    }
  });

  test('every valid size in every mode: pattern, allow-list, distinct', () {
    final pattern = RegExp(
      r'^gann-square-of-nine_(numbers|dates|datetime)_(\d+)x\2\.xlsx$',
    );
    final allowed = RegExp(r'^[a-z0-9_.-]+$');
    final names = <String>{};
    for (final mode in SquareMode.values) {
      for (var s = 3; s <= 61; s += 2) {
        final name = exportFileName(mode, s);
        final m = pattern.firstMatch(name);
        expect(m, isNotNull, reason: name);
        expect(m!.group(1), mode.name);
        expect(int.parse(m.group(2)!), s);
        expect(allowed.hasMatch(name), isTrue, reason: name);
        names.add(name);
      }
    }
    expect(names, hasLength(90));
  });

  test('refuses a size the file cannot hold', () {
    for (final mode in SquareMode.values) {
      for (final s in [-3, 0, 1, 2, 4, 60, 62, 63, 99]) {
        expect(
          () => exportFileName(mode, s),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'size')),
          reason: '$mode $s',
        );
      }
    }
  });
}
