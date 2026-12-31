import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_port.dart';

import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_moment.dart';

/// Mounts the date field, the step control and the transport row, [width] wide
/// at the top left of a [screen] wide view, under one `ProviderScope` with the
/// clock at [initial] (default [testMoment]) and a UTC+2 zone.
Future<void> pumpTransport(
  WidgetTester tester, {
  DateTime? initial,
  Locale locale = const Locale('en'),
  double width = 428,
  double screen = 1440,
  double textScale = 1,
  String zoneName = 'Asia/Jerusalem',
  Widget? after,
  ValueNotifier<DateOrder>? order,
}) async {
  tester.view.devicePixelRatio = 1;
  // Tall: at large text and a narrow width the three widgets pass 900 px.
  tester.view.physicalSize = Size(screen, 2000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        wheelClockProvider.overrideWithValue(() => initial ?? testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        deviceZoneNameProvider.overrideWithValue(zoneName),
      ],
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Theme(
            data: withZodiannScript(
              Theme.of(context),
              ZodiannScript.forLocale(Localizations.localeOf(context)),
            ),
            child: order == null
                ? child!
                : ValueListenableBuilder<DateOrder>(
                    valueListenable: order,
                    builder: (context, value, _) =>
                        DateOrderScope(order: value, child: child!),
                  ),
          ),
        ),
        home: Material(
          child: Align(
            // Physical, so measured positions are the same in Hebrew.
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const WheelTimeField(),
                  const WheelStepControl(),
                  const WheelTransportRow(),
                  ?after,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

WheelState transportState(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelTransportRow)))
        .read(wheelStateProvider);
