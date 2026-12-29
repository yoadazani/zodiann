import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/details/details_layout.dart';

void main() {
  test('the sheet name and columns', () {
    expect(DetailsLayout.sheetName, 'Details');
    expect(DetailsLayout.labelColumn, 1);
    expect(DetailsLayout.valueColumn, 2);
    expect(DetailsLayout.hiddenLabelColumn, 4);
    expect(DetailsLayout.hiddenLabelRef, r'$D$1');
  });

  test('the fields of each mode, in order; the step only in date-and-time', () {
    const common = [DetailsField.mode, DetailsField.size, DetailsField.anchor];
    const tail = [
      DetailsField.todayCell,
      DetailsField.todayPosition,
      DetailsField.spiralDirection,
      DetailsField.angleRule,
      DetailsField.created,
      DetailsField.readingNote,
      DetailsField.limitReExport,
    ];
    // ZOD-XLS-017: the file limits come after the reading note and before the
    // disclaimer, which stays last; the time-zone limit is date-and-time only.
    expect(DetailsLayout.fields(SquareMode.numbers), [
      ...common,
      ...tail,
      DetailsField.notAdvice,
    ]);
    expect(DetailsLayout.fields(SquareMode.dates), [
      ...common,
      ...tail,
      DetailsField.notAdvice,
    ]);
    expect(DetailsLayout.fields(SquareMode.datetime), [
      ...common,
      DetailsField.step,
      ...tail,
      DetailsField.limitNoTimeZone,
      DetailsField.notAdvice,
    ]);
    expect(DetailsLayout.fields(SquareMode.numbers), hasLength(11));
    expect(DetailsLayout.fields(SquareMode.dates), hasLength(11));
    expect(DetailsLayout.fields(SquareMode.datetime), hasLength(13));
  });

  test('rows are 1-based and follow the order; an absent field throws', () {
    expect(DetailsLayout.rowOf(SquareMode.dates, DetailsField.mode), 1);
    expect(DetailsLayout.rowOf(SquareMode.dates, DetailsField.todayCell), 4);
    expect(DetailsLayout.rowOf(SquareMode.datetime, DetailsField.step), 4);
    expect(DetailsLayout.rowOf(SquareMode.datetime, DetailsField.todayCell), 5);
    expect(DetailsLayout.rowOf(SquareMode.dates, DetailsField.notAdvice), 11);
    expect(
      DetailsLayout.rowOf(SquareMode.datetime, DetailsField.notAdvice),
      13,
    );
    expect(
      () => DetailsLayout.rowOf(SquareMode.dates, DetailsField.step),
      throwsArgumentError,
    );
  });
}
