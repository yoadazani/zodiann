// ZOD-SQR-011: "not selected" is not kit.js copy. TalkBack on Android says
// nothing for a cell whose selected flag is false, so the label says it
// (product owner, 2026-12-14).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  test('squareCellNotSelected', () {
    String text(String language) =>
        lookupZodiannLocalizations(Locale(language)).squareCellNotSelected;
    expect(text('en'), 'not selected');
    expect(text('he'), 'לא נבחר');
  });
}
