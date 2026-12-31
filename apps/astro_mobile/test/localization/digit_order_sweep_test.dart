// ZOD-L10-005 (L-6, L-14, MASTER §13): no number on the app's own Hebrew
// screens reverses its digit order. The wheel and the square screens are swept
// in their packages (test/layout/digit_order_sweep_test.dart).
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';

import '../saved/fake_square_store.dart';
import '../support/bundled_fonts.dart';
import '../support/digit_order_probe.dart';
import '../support/page_harness.dart';

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('the probe flags a reversed range (control)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('שמש 3:45–4:10'),
          ),
        ),
      ),
    );
    expect(scanDigitOrder(tester).reversed, hasLength(1));
  });

  Future<DigitOrderReport> sweep(
    WidgetTester tester,
    Widget screen, {
    required double width,
    List<Override> overrides = const [],
  }) async {
    await pumpAt(
      tester,
      screen,
      width: width,
      height: 2400,
      locale: const Locale('he'),
      scroll: false,
      overrides: overrides,
    );
    await tester.pumpAndSettle();
    return scanDigitOrder(tester);
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('L-6: no number reverses on the Hebrew saved squares '
        '($width wide)', (tester) async {
      final report = await sweep(
        tester,
        const SavedSquaresScreen(),
        width: width,
        overrides: [
          squareStoreProvider.overrideWithValue(
            FakeSquareStore([
              fakeSquare('A', mode: SquareMode.numbers, size: 17),
              fakeSquare('B', mode: SquareMode.dates, day: 2),
              fakeSquare('C', mode: SquareMode.datetime, size: 13, day: 21),
            ]),
          ),
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      expect(report.reversed, isEmpty);
      // A floor, not an exact count: it stops a sweep that read nothing.
      expect(report.tokens, greaterThanOrEqualTo(6));
    });

    testWidgets(
      'L-6: no number reverses on the Hebrew settings ($width wide)',
      (tester) async {
        final report = await sweep(
          tester,
          const SettingsScreen(),
          width: width,
        );
        expect(report.reversed, isEmpty);
        expect(report.tokens, greaterThanOrEqualTo(2));
      },
    );

    testWidgets('L-6: no number reverses on the Hebrew about ($width wide)', (
      tester,
    ) async {
      final report = await sweep(tester, const AboutScreen(), width: width);
      expect(report.reversed, isEmpty);
      expect(report.tokens, greaterThanOrEqualTo(4));
    });
  }
}
