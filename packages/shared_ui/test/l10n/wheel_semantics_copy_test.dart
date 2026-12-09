// ZOD-WHL-013: the wheel's spoken label, value and turn actions (WH-10).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  test('English wheel semantics copy', () {
    final l = lookupZodiannLocalizations(const Locale('en'));
    expect(l.wheelSemanticsLabel, 'Zodiac wheel, pointer position');
    expect(
      l.wheelSemanticsValue('Cancer', 10, 30),
      'Cancer, degree 10, minute 30',
    );
    expect(l.wheelActionCcw1, 'Turn 1 degree counterclockwise');
    expect(l.wheelActionCcw10, 'Turn 10 degrees counterclockwise');
    expect(l.wheelActionCw1, 'Turn 1 degree clockwise');
    expect(l.wheelActionCw10, 'Turn 10 degrees clockwise');
  });

  test('Hebrew wheel semantics copy', () {
    final l = lookupZodiannLocalizations(const Locale('he'));
    expect(l.wheelSemanticsValue('סרטן', 10, 30), 'סרטן, מעלה 10, דקה 30');
    final actions = {
      l.wheelActionCcw1,
      l.wheelActionCcw10,
      l.wheelActionCw1,
      l.wheelActionCw10,
    };
    expect(actions, hasLength(4), reason: 'identity of an action is its label');
    expect(l.wheelSemanticsLabel, 'גלגל המזלות, מיקום המחוג');
    expect(l.wheelActionCcw1, 'סיבוב במעלה אחת נגד כיוון השעון');
    expect(l.wheelActionCcw10, 'סיבוב בעשר מעלות נגד כיוון השעון');
    expect(l.wheelActionCw1, 'סיבוב במעלה אחת עם כיוון השעון');
    expect(l.wheelActionCw10, 'סיבוב בעשר מעלות עם כיוון השעון');
  });
}
