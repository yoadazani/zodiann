import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_port.dart';

import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import 'test_moment.dart';

/// Mounts an [UnderPointerReadout] in a themed app on a view of [size] logical
/// pixels (which is what picks the breakpoint), with the pointer at [pointer].
/// [boxWidth] narrows the readout's box without changing the view.
/// [child] replaces the readout (for the legend and the readout block); the
/// pointer is then set only if a readout is in the tree.
Future<void> pumpReadout(
  WidgetTester tester, {
  Map<Body, double> longitudes = const {},
  double pointer = 0,
  Size size = const Size(1200, 1000),
  double? boxWidth,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool boldText = false,
  List<ProviderObserver> observers = const [],
  Widget Function()? child,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final readout = child != null
      ? child()
      : UnderPointerReadout(longitudes: longitudes);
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
        // The script follows the locale, as in the app (ZOD-UI-002).
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            boldText: boldText,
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
            child: boxWidth == null
                ? readout
                : SizedBox(width: boxWidth, child: readout),
          ),
        ),
      ),
    ),
  );
  if (find.byType(UnderPointerReadout).evaluate().isNotEmpty) {
    await setPointer(tester, pointer);
  }
}

/// Turns the wheel so that [longitude] is under the pointer.
Future<void> setPointer(WidgetTester tester, double longitude) async {
  ProviderScope.containerOf(tester.element(find.byType(UnderPointerReadout)))
      .read(wheelStateProvider.notifier)
      .setPointerLongitude(longitude);
  await tester.pump();
}
