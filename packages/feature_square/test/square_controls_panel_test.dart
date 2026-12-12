import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

List<Override> _overrides() =>
    squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12)), zone: _zone);

void main() {
  setUpAll(loadCellFonts);

  testWidgets('arrange gets Size and Cells as separate parts', (tester) async {
    await pumpSquare(
      tester,
      SquareSizeField(
        arrange: (size, cells) =>
            Column(mainAxisSize: MainAxisSize.min, children: [cells, size]),
      ),
      overrides: _overrides(),
    );
    final cells = tester.getTopLeft(find.byType(ZodiannTextField)).dy;
    final size = tester
        .getTopLeft(find.byType(ZodiannSegmentedControl<SquareSizeChoice>))
        .dy;
    expect(cells, lessThan(size));
  });

  testWidgets('arrange gets the button, and no button in numbers mode', (
    tester,
  ) async {
    Widget? got;
    await pumpSquare(
      tester,
      SquareShowTodayButton(
        arrange: (button, banner) {
          got = button;
          return button ?? const SizedBox.shrink();
        },
      ),
      overrides: _overrides(),
    );
    expect(got, isNotNull);
    ProviderScope.containerOf(
      tester.element(find.byType(SquareShowTodayButton)),
    ).read(squareStateProvider.notifier).setMode(SquareMode.numbers);
    await tester.pump();
    expect(got, isNull);
  });
}
