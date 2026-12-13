import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

/// One zone instance whose offset the test moves, as the device's does when
/// the user changes its time zone.
final class _MovingZone implements LocalTimeZone {
  int minutes = 120;

  @override
  int offsetMinutesAt(DateTime utc) => minutes;
}

const _hide = [AppLifecycleState.inactive, AppLifecycleState.hidden];
const _show = [AppLifecycleState.inactive, AppLifecycleState.resumed];

Future<void> _lifecycle(
  WidgetTester tester,
  List<AppLifecycleState> states,
) async {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

/// The screen in [mode] with cell 2 selected, anchored at 15.4.2026 00:00 in
/// the zone's first offset.
Future<_MovingZone> _pump(WidgetTester tester, SquareMode mode) async {
  final zone = _MovingZone();
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: const Size(1200, 900),
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: zone,
    ),
  );
  ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))
      .read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setAnchor(anchorAtLocalMidnight(2026, 4, 15, zone))
    ..select(2);
  await tester.pumpAndSettle();
  return zone;
}

SquarePainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(SquareCanvas),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as SquarePainter;

String? _centreTime(WidgetTester tester) =>
    _painter(tester).labels.entries.first.label.secondary;

String _detailsDate(WidgetTester tester) => tester
    .widget<Text>(
      find
          .descendant(
            of: find.byType(SquareCellDate),
            matching: find.byType(Text),
          )
          .first,
    )
    .data!;

Finder get _field => find.descendant(
  of: find.byType(SquareAnchorField),
  matching: find.byType(EditableText),
);

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller.text;

int _resumes(WidgetTester tester) =>
    SquareTodayHost.resumesOf(tester.element(find.byType(SquareControlsPanel)))
        .value;

void main() {
  setUpAll(loadCellFonts);

  testWidgets('a zone change shows in the cells and details after a return', (
    tester,
  ) async {
    final zone = await _pump(tester, SquareMode.datetime);
    expect(_centreTime(tester), '00:00');
    final date = _detailsDate(tester);
    final resumes = _resumes(tester);

    await _lifecycle(tester, _hide);
    zone.minutes = 180;
    await _lifecycle(tester, _show);

    expect(_resumes(tester), resumes + 1);
    expect(_centreTime(tester), '01:00');
    expect(_detailsDate(tester), isNot(date));
  });

  testWidgets('the anchor field follows the zone after a return', (
    tester,
  ) async {
    final zone = await _pump(tester, SquareMode.datetime);
    expect(_fieldText(tester), contains('00:00'));
    await _lifecycle(tester, _hide);
    zone.minutes = 180;
    await _lifecycle(tester, _show);
    expect(_fieldText(tester), contains('01:00'));
  });

  testWidgets('a return keeps half-typed text in the anchor field', (
    tester,
  ) async {
    final zone = await _pump(tester, SquareMode.datetime);
    await tester.enterText(_field, '1/');
    await _lifecycle(tester, _hide);
    zone.minutes = 180;
    await _lifecycle(tester, _show);
    expect(_fieldText(tester), '1/');
  });

  testWidgets('an interruption keeps the cursor in the anchor field', (
    tester,
  ) async {
    await _pump(tester, SquareMode.datetime);
    await tester.tap(_field);
    await tester.pump();
    final controller = tester.widget<EditableText>(_field).controller;
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 2);
    await tester.pump();
    // The notification shade: inactive, then back, never hidden.
    await _lifecycle(tester, _show);
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );
  });

  testWidgets('inactive without hidden rebuilds nothing', (tester) async {
    final zone = await _pump(tester, SquareMode.datetime);
    final labels = _painter(tester).labels;
    final resumes = _resumes(tester);
    zone.minutes = 180;
    await _lifecycle(tester, _show);
    expect(_resumes(tester), resumes);
    expect(_painter(tester).labels, same(labels));
  });

  testWidgets('numbers and dates modes keep their labels on return', (
    tester,
  ) async {
    for (final mode in [SquareMode.numbers, SquareMode.dates]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, mode);
      final labels = _painter(tester).labels;
      await _lifecycle(tester, _hide);
      await _lifecycle(tester, _show);
      expect(_painter(tester).labels, same(labels), reason: mode.name);
    }
  });
}
