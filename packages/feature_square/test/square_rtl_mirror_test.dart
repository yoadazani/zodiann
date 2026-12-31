// ZOD-L10-004 (L-5): the Square of Nine screen's Hebrew layout mirrors the
// English one at every width; the board itself does not change direction
// (ZOD-SQR-016).
import 'package:feature_square/feature_square.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import 'support/load_cell_fonts.dart';
import 'support/mirror_probe.dart';
import 'support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

Future<void> _pump(WidgetTester tester, Locale locale, Size size) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: size,
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))
      .read(squareStateProvider.notifier)
      .select(139);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadCellFonts);

  for (final size in const [
    Size(390, 3000),
    Size(834, 3000),
    Size(1180, 3000),
    Size(1440, 3000),
  ]) {
    testWidgets('the square screen at ${size.width} mirrors', (tester) async {
      await expectMirrored(
        tester,
        width: size.width,
        pump: (locale) => _pump(tester, locale, size),
        probes: {
          'controls panel': Probe(
            find.byType(SquareControlsPanel),
            Mirror.exact,
          ),
          'details': Probe(find.byType(SquareCellDetails), Mirror.exact),
          'legend': Probe(find.byType(SquareLegend), Mirror.exact),
          // Direction-sensitive: where the text starts, also when stacked.
          'legend text': Probe(
            find.descendant(
              of: find.byType(SquareLegend),
              matching: find.byType(Text),
            ),
            Mirror.start,
          ),
          'controls label': Probe(
            find.descendant(
              of: find.byType(SquareControlsPanel),
              matching: find.byType(Text),
            ),
            Mirror.start,
          ),
          'details label': Probe(
            find.descendant(
              of: find.byType(SquareCellDetails),
              matching: find.byType(Text),
            ),
            Mirror.start,
          ),
          // The viewport, not the board: the board is wider than the screen and
          // scrolls inside it.
          'board viewport': Probe(find.byType(SquareScroller), Mirror.exact),
        },
      );
      expect(
        Directionality.of(
          tester.element(
            find
                .descendant(
                  of: find.byType(SquareCanvas),
                  matching: find.byType(CustomPaint),
                )
                .first,
          ),
        ),
        TextDirection.ltr,
        reason: 'the board is left to right in both languages',
      );
    });
  }
}
