// ZOD-L10-006 (D4): the Hebrew angle rule draws the formula as one unit.
import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _lri = '\u2066';
const _pdi = '\u2069';

String _i(String s) => '$_lri$s$_pdi';

Future<String> _rule(WidgetTester tester, Locale locale) async {
  await pumpSquare(
    tester,
    const SquareLegend(),
    size: const Size(1200, 800),
    locale: locale,
  );
  final text = tester.widget<Text>(
    find.byKey(const ValueKey('square-legend-rule')),
  );
  return text.data!;
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('Hebrew: 45° × i ÷ k is one unit, k and i are runs', (
    tester,
  ) async {
    final drawn = await _rule(tester, const Locale('he'));
    expect(
      drawn,
      'זווית = ${_i('45° × i ÷ k')}, כאשר ${_i('k')} היא הטבעת ו-${_i('i')} '
      'סופר צעדים עם כיוון השעון מהציר של תא 2, ממערב למרכז.',
    );
  });

  testWidgets('English is drawn as written', (tester) async {
    final drawn = await _rule(tester, const Locale('en'));
    expect(drawn, isNot(contains(_lri)));
  });
}
