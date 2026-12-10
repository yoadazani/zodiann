import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import 'fake_port.dart';
import 'test_moment.dart';

/// Mounts [WheelStepControl], [width] wide at the top left of a [screen] wide
/// view, under one `ProviderScope` with the clock at [testMoment]. With a
/// [port] the wheel screen is mounted below it.
Future<void> pumpStepControl(
  WidgetTester tester, {
  double screen = 1440,
  double width = 428,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  FakePort? port,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(screen, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        wheelEphemerisProvider.overrideWithValue(port ?? sunAtZeroPort()),
      ],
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Theme(
            data: withZodiannScript(
              Theme.of(context),
              ZodiannScript.forLocale(Localizations.localeOf(context)),
            ),
            child: child!,
          ),
        ),
        home: Material(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                // Physical, so measured positions are the same in Hebrew.
                alignment: Alignment.topLeft,
                child: SizedBox(width: width, child: const WheelStepControl()),
              ),
              if (port != null) const Expanded(child: WheelDrawing()),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

WheelState stepState(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelStepControl)))
        .read(wheelStateProvider);
