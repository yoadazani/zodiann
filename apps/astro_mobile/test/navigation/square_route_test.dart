// ZOD-SQR-020: the app's router shows the Square screen at /square.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart' show Size;
import 'package:shared_ui/shared_ui.dart' show ZodiannTopBar;

// Without the real faces every glyph is one em wide, and the controls' labels
// overflow a phone.
import '../../../../packages/feature_square/test/support/load_cell_fonts.dart';

/// How often the Square screen read its clock.
int _reads = 0;

/// The app on the square, with a fixed clock and zone: otherwise it reads the
/// machine's.
Future<ProviderContainer> _pump(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  _reads = 0;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            initialLocation: '/square',
            screenBuilder: appScreenFor,
          );
          ref.onDispose(router.dispose);
          return router;
        }),
        squareClockProvider.overrideWithValue(() {
          _reads++;
          return DateTime.utc(2026, 11, 9, 12);
        }),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('the square route shows the square screen, not the stub', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(SquareScreen), findsOneWidget);
    expect(find.byType(ScreenStub), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first panel starts below the top bar', (tester) async {
    await _pump(tester);
    final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
    final panel = tester.getTopLeft(find.byType(SquareControlsPanel)).dy;
    expect(panel, bar + 12);
  });

  testWidgets('leaving and returning keeps the screen state', (tester) async {
    // /saved, not /wheel: the wheel screen needs a position source.
    final container = await _pump(tester);
    container.read(squareStateProvider.notifier).select(5);
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/saved');
    await tester.pumpAndSettle();
    expect(find.byType(SquareScreen), findsNothing);
    // No timer is left ticking: the clock is not read again.
    final reads = _reads;
    await tester.pump(const Duration(minutes: 2));
    expect(_reads, reads);

    container.read(appRouterProvider).go('/square');
    await tester.pumpAndSettle();
    expect(container.read(squareStateProvider).selectedCell, 5);
  });
}
