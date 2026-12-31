import 'package:astro_core/astro_core.dart' show queryCrossings;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'crossing_ports.dart';
import 'crossing_run_fakes.dart';
import 'fake_port.dart';
import 'test_moment.dart';

/// The top padding the app shell gives its body (the top bar's height).
const double shellTopPadding = 56;

/// Mounts the assembled [WheelScreen] on a view of [size], under one
/// `ProviderScope`, with the shell's top padding, a fake position port and a
/// crossing search over a linear port.
///
/// [deltaTForecast] answers the wheel's delta T forecast check (never a
/// forecast by default); [bindDeltaTForecast] false leaves it unbound.
///
/// [textScale] and [locale] change the text; the view is the logical [size]
/// (device pixel ratio 1). A test changes the width later with
/// `tester.view.physicalSize`. [light] picks the light theme; a
/// [localeNotifier] changes the locale of the mounted app (a live language
/// switch) without rebuilding the providers.
Future<void> pumpWheelScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  double textScale = 1,
  FakePort? port,
  Key? screenKey,
  WheelCrossingSearch? search,
  EdgeInsets insets = EdgeInsets.zero,
  WheelDeltaTForecast? deltaTForecast,
  bool bindDeltaTForecast = true,
  bool light = false,
  ValueNotifier<Locale>? localeNotifier,
}) async {
  final notifier = localeNotifier ?? ValueNotifier(locale);
  if (localeNotifier == null) addTearDown(notifier.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final linear = FunctionPort(longitude: (d) => d, speed: (_) => 1);
  final toasts = ZodiannToastController();
  addTearDown(toasts.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        wheelEphemerisProvider.overrideWithValue(port ?? FakePort()),
        if (bindDeltaTForecast)
          wheelDeltaTForecastProvider.overrideWithValue(
            deltaTForecast ?? (_) => false,
          ),
        wheelToastControllerProvider.overrideWithValue(toasts),
        wheelCrossingSearchProvider.overrideWithValue(
          search ?? searchOf((query) async => queryCrossings(linear, query)),
        ),
      ],
      child: ValueListenableBuilder<Locale>(
        valueListenable: notifier,
        builder: (context, current, _) => MaterialApp(
          theme: ZodiannTheme.porcelain,
          darkTheme: ZodiannTheme.graphite,
          themeMode: light ? ThemeMode.light : ThemeMode.dark,
          locale: current,
          localizationsDelegates: const [
            ZodiannLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: ZodiannLocalizations.supportedLocales,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                padding: insets.copyWith(top: shellTopPadding),
                textScaler: TextScaler.linear(textScale),
              ),
              child: Theme(
                data: withZodiannScript(
                  Theme.of(context),
                  ZodiannScript.forLocale(Localizations.localeOf(context)),
                ),
                child: child!,
              ),
            );
          },
          home: Material(child: WheelScreen(key: screenKey)),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The nearest panel around [inner].
Finder panelAround(Finder inner) =>
    find.ancestor(of: inner, matching: find.byType(ZodiannPanel)).first;

/// The wheel screen's provider container.
ProviderContainer screenContainer(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelScreen)));

/// Any horizontal scroll view that is not the inside of a text field (every
/// single-line `EditableText` scrolls sideways within itself).
Finder horizontalScrollables() => find.byElementPredicate((element) {
  final widget = element.widget;
  if (widget is! Scrollable || widget.axis != Axis.horizontal) return false;
  var inTextField = false;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is EditableText) {
      inTextField = true;
      return false;
    }
    return true;
  });
  return !inTextField;
});
