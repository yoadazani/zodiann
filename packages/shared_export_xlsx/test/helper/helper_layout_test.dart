import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/helper/helper_layout.dart';

void main() {
  group('HelperLayout', () {
    test('the sheet name is Helper and data starts under the header', () {
      expect(HelperLayout.sheetName, 'Helper');
      expect(HelperLayout.firstDataRow, 2);
    });

    test('step k is on row k + 2', () {
      expect(HelperLayout.rowOf(0), 2);
      expect(HelperLayout.rowOf(3720), 3722);
    });

    test('a negative step throws', () {
      expect(() => HelperLayout.rowOf(-1), throwsRangeError);
    });

    test('the row count is the header plus size squared', () {
      expect(HelperLayout.rowCount(61), 3722);
      expect(HelperLayout.rowCount(9), 82);
    });

    test('columns A to G in the order of the table', () {
      expect(
        [for (final c in HelperColumn.values) c.letter],
        [
          'A', 'B', 'C', 'D', 'E', 'F', 'G', //
        ],
      );
      expect(
        [for (final c in HelperColumn.values) c.number],
        [
          1, 2, 3, 4, 5, 6, 7, //
        ],
      );
      expect(HelperColumn.k.letter, 'A');
      expect(HelperColumn.gray.letter, 'G');
    });

    test('ref gives a sheet-qualified relative or absolute reference', () {
      expect(HelperLayout.ref(HelperColumn.ring, 7), 'Helper!B9');
      expect(
        HelperLayout.ref(HelperColumn.ring, 7, absolute: true),
        r'Helper!$B$9',
      );
    });
  });
}
