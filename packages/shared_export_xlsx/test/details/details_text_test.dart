import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/details/details_layout.dart';
import 'package:shared_export_xlsx/src/details/details_sheet_text.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_text.dart';

void main() {
  test('the disclaimer is the About screen sentence, exactly (R-5)', () {
    final arb = jsonDecode(
      File('../shared_ui/lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final about = arb['aboutNotAdviceText'] as String;
    expect(about, startsWith('Zodiann computes positions'));
    expect(const DetailsSheetText().disclaimer, about);
  });

  test('the angle rule is the Square legend rule', () {
    expect(
      const DetailsSheetText().angleRule,
      const SquareSheetText().legendAngleRule,
    );
    expect(defaultAngleRule, contains('45°'));
  });

  test(
    'the reading note tells what moves with the Anchor and what does not',
    () {
      final note = const DetailsSheetText().readingNote;
      expect(note, contains('position'));
      expect(note, contains("today's mark"));
      expect(note, contains('not the geometry'));
    },
  );

  test(
    'the limits say re-export and no time zone in plain words (EX limits)',
    () {
      const t = DetailsSheetText();
      expect(t.limitReExport, contains('Export again'));
      expect(t.limitNoTimeZone, contains('no time zone'));
      expect(t.limitNoTimeZone, contains('daylight saving'));
    },
  );

  test('every field has a label and the helpers read the values', () {
    const t = DetailsSheetText();
    for (final f in DetailsField.values) {
      expect(t.label(f), isNotEmpty, reason: '$f');
    }
    expect(t.label(DetailsField.notAdvice), 'Not advice');
    expect(t.label(DetailsField.limitReExport), 'Changing size or mode');
    expect(t.label(DetailsField.limitNoTimeZone), 'No time zone');
    expect(t.modeName(SquareMode.numbers), 'Numbers');
    expect(t.modeName(SquareMode.dates), 'Dates');
    expect(t.modeName(SquareMode.datetime), 'Date and time');
    expect(t.sizeValue(9), '9 × 9');
    expect(t.todayNotInSquare, 'Not in this square');
    expect(t.todayNotApplicable, 'Numbers mode has no today');
    expect(t.spiralDirection, contains('clockwise'));
  });
}
