import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

void main() {
  final table = CrossingTable(
    headers: const ['a', 'b'],
    rows: [
      for (var i = 0; i < 50; i++) ['$i,x', 'y'],
    ],
  );

  test('xlsx bytes on an isolate equal the direct build', () async {
    expect(
      await buildCrossingTableBytes(table, sheetName: 'S', rightToLeft: true),
      buildCrossingTableWorkbook(
        table,
        sheetName: 'S',
        rightToLeft: true,
      ).build(),
    );
  });
}
