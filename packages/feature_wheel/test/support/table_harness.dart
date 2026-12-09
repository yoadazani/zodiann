import 'package:astro_core/astro_core.dart'
    show Body, EclipticPosition, EphemerisResult, EphemerisSuccess;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_port.dart';

import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import 'test_moment.dart';

/// A success at [longitude] moving at [speed] degrees a day.
EphemerisSuccess at(double longitude, [double speed = 1]) =>
    EphemerisSuccess(EclipticPosition(longitude: longitude, speed: speed));

/// The kit's sample positions for the positions table (wheel.html, 9 Nov 2026),
/// as the screen's results: Sun to the node, with the speeds the kit marks
/// retrograde. Longitudes are literals: 17°03′ Scorpio is 227.05.
Map<Body, EphemerisResult> kitResults() => {
  Body.sun: at(227.05),
  Body.moon: at(228.69),
  Body.mercury: at(216.2, -0.5),
  Body.venus: at(202.8, -0.2),
  Body.mars: at(138.45),
  Body.jupiter: at(143.6),
  Body.saturn: at(3.75, -0.1),
  Body.uranus: at(61.97, -0.05),
  Body.neptune: at(359.7, -0.02),
  Body.pluto: at(302.87),
  Body.node: at(326.32, -0.05),
};

/// Mounts a [WheelPositionsTable] over [results] in a themed app on a view of
/// [size] logical pixels (which picks the layout), the pointer at [pointer].
/// [panelWidth] is the table's own width. [reducedMotion] is Android's "Remove
/// animations" and [iosReduceMotion] iOS's "Reduce Motion". With [resultsAt]
/// the table's results are built from the state's moment, as the screen builds
/// them, and [results] is ignored.
Future<void> pumpPositionsTable(
  WidgetTester tester, {
  required Map<Body, EphemerisResult> results,
  double pointer = 0,
  Size size = const Size(1440, 1000),
  double panelWidth = 470,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  List<ProviderObserver> observers = const [],
  bool reducedMotion = false,
  bool iosReduceMotion = false,
  Map<Body, EphemerisResult> Function(DateTime moment)? resultsAt,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
      observers: observers,
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reducedMotion,
            reduceMotion: iosReduceMotion,
          ),
          child: Theme(
            data: withZodiannScript(
              Theme.of(context),
              ZodiannScript.forLocale(Localizations.localeOf(context)),
            ),
            child: child!,
          ),
        ),
        home: Material(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: panelWidth,
              child: resultsAt == null
                  ? WheelPositionsTable(results: results)
                  : Consumer(
                      builder: (context, ref, _) => WheelPositionsTable(
                        results: resultsAt(
                          ref.watch(wheelStateProvider.select((s) => s.moment)),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
  await setTablePointer(tester, pointer);
}

/// Turns the wheel so that [longitude] is under the pointer.
Future<void> setTablePointer(WidgetTester tester, double longitude) async {
  ProviderScope.containerOf(tester.element(find.byType(WheelPositionsTable)))
      .read(wheelStateProvider.notifier)
      .setPointerLongitude(longitude);
  await tester.pump();
}
