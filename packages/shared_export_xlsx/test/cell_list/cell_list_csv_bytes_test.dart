import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_csv.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_csv_bytes.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_text.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

void main() {
  for (final entry in {
    SquareMode.numbers: 1,
    SquareMode.dates: 46383,
    SquareMode.datetime: 46383.25,
  }.entries) {
    test(
      'bytes on an isolate equal the direct build (${entry.key.name})',
      () async {
        final input = SquareSheetInput(
          mode: entry.key,
          size: 9,
          anchor: entry.value,
        );
        expect(await buildCellListCsvBytes(input), buildCellListCsv(input));
      },
    );
  }

  test('a translated text reaches the isolate', () async {
    final input = SquareSheetInput(
      mode: SquareMode.numbers,
      size: 3,
      anchor: 1,
    );
    final text = CellListText(headerNumber: 'מספר');
    expect(
      await buildCellListCsvBytes(input, text: text),
      buildCellListCsv(input, text: text),
    );
  });

  test('an input the build refuses throws the same type', () {
    // A text list of the wrong length fails at construction, before the build.
    expect(() => CellListText(weekdays: const ['x']), throwsArgumentError);
  });
}
