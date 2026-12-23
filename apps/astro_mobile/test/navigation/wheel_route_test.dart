// ZOD-WHL-025: the app's router shows the real wheel screen at /wheel.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannToastController, ZodiannTopBar;

/// Every body at a fixed longitude, so the wheel screen can draw.
class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) => EphemerisSuccess(
    EclipticPosition(longitude: body.index * 30.0, speed: 1),
  );

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

/// A search that has already answered and cannot be stopped.
final class _AnsweredRun implements CrossingRun {
  _AnsweredRun(CrossingQueryResult answer) : result = Future.value(answer);

  @override
  final Future<CrossingQueryResult> result;

  @override
  void cancel() {}
}

Future<ProviderContainer> _pump(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  final toasts = ZodiannToastController();
  addTearDown(toasts.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelDeltaTForecastProvider.overrideWithValue((_) => false),
        wheelCrossingSearchProvider.overrideWithValue(
          (query, onProgress) =>
              _AnsweredRun(CrossingQuerySuccess(rows: const [], total: 0)),
        ),
        wheelToastControllerProvider.overrideWithValue(toasts),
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
  testWidgets('the wheel route shows the wheel screen, not the stub', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(WheelScreen), findsOneWidget);
    expect(find.byType(ScreenStub), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('About shows the About screen (ZOD-ABT-001)', (tester) async {
    final container = await _pump(tester);
    container.read(appRouterProvider).go('/about');
    await tester.pumpAndSettle();
    expect(find.byType(WheelScreen), findsNothing);
    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.byType(ScreenStub), findsNothing);
  });

  testWidgets('the first panel starts below the top bar', (tester) async {
    await _pump(tester);
    final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
    final panel = tester.getTopLeft(find.byType(WheelDragModeBar)).dy;
    expect(panel, greaterThan(bar));
  });
}
