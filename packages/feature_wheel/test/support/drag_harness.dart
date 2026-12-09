import 'dart:math' as math;

import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;

import 'fake_port.dart';
import 'test_moment.dart';

/// Mounts the wheel screen (canvas inside the drag surface) and an
/// [UnderPointerReadout] under one [ProviderScope], on a view of [size].
/// [wrap] places the screen (default: filling a `SizedBox` of [boxSize]).
Future<void> pumpDragWheel(
  WidgetTester tester, {
  Size size = const Size(1200, 1000),
  Size boxSize = const Size(700, 720),
  Widget Function(Widget screen)? wrap,
  Locale locale = const Locale('en'),
  List<ProviderObserver> observers = const [],
  Map<Body, double> longitudes = const {},
  Widget screen = const WheelDrawing(),
  FakePort? port,
  bool pinPointer = true,
  LocalTimeZone? zone,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(zone ?? FixedOffsetTimeZone(0)),
        wheelEphemerisProvider.overrideWithValue(port ?? FakePort()),
      ],
      observers: observers,
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: ThemeMode.dark,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, child) => Theme(
          data: withZodiannScript(
            Theme.of(context),
            ZodiannScript.forLocale(Localizations.localeOf(context)),
          ),
          child: child!,
        ),
        home: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                wrap != null
                    ? wrap(screen)
                    : SizedBox.fromSize(size: boxSize, child: screen),
                UnderPointerReadout(longitudes: longitudes),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  if (pinPointer) {
    // Tests built before ZOD-WHL-023 assume the pointer starts at 0, not at the
    // Sun the state now opens on.
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp).first))
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(0);
    await tester.pump();
  }
}

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)));

double pointerLongitude(WidgetTester tester) =>
    containerOf(tester).read(wheelStateProvider).pointerLongitude;

WheelState wheelState(WidgetTester tester) =>
    containerOf(tester).read(wheelStateProvider);

/// The wheel the painter draws, in global coordinates: the geometry fitted to
/// the canvas box, centre moved to where the canvas sits on screen.
WheelGeometry drawnGeometry(
  WidgetTester tester, {
  WheelProportions proportions = WheelProportions.desktop,
}) {
  final finder = find.byType(WheelCanvas);
  final fitted = WheelGeometry.fit(tester.getSize(finder), proportions);
  return WheelGeometry(
    proportions: proportions,
    radius: fitted.radius,
    center: tester.getTopLeft(finder) + fitted.center,
  );
}

/// The global point at [degrees] (counter-clockwise from 3 o'clock) and a
/// [fraction] of the radius from the centre.
Offset pointAt(WheelGeometry g, double degrees, double fraction) {
  final a = degrees * math.pi / 180;
  final r = g.radius * fraction;
  return g.center + Offset(r * math.cos(a), -r * math.sin(a));
}

/// Puts [longitude] under the pointer.
Future<void> setPointer(WidgetTester tester, double longitude) async {
  containerOf(tester)
      .read(wheelStateProvider.notifier)
      .setPointerLongitude(longitude);
  await tester.pump();
}

/// The readout's visible text, joined.
String readoutText(WidgetTester tester) {
  final texts = tester.widgetList<Text>(
    find.descendant(
      of: find.byType(UnderPointerReadout),
      matching: find.byType(Text),
    ),
  );
  return texts.map((t) => t.data ?? t.textSpan?.toPlainText() ?? '').join('|');
}

/// Drags a finger from [from] about [g]'s centre, through the angles in
/// [angles] at [fraction] of the radius, pumping after each step.
Future<TestGesture> dragThrough(
  WidgetTester tester,
  WheelGeometry g,
  double from,
  List<double> angles, {
  double fraction = 0.6,
  bool release = true,
}) async {
  final gesture = await tester.startGesture(pointAt(g, from, fraction));
  for (final a in angles) {
    await gesture.moveTo(pointAt(g, a, fraction));
    await tester.pump();
  }
  if (release) await gesture.up();
  await tester.pump();
  return gesture;
}
