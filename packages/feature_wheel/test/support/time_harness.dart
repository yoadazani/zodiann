import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_port.dart';

import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_moment.dart';

/// The clock the harness reads: tests move it to change what Now shows.
class MutableClock {
  /// A clock at [now].
  MutableClock(this.now);

  /// The instant `wheelClockProvider` returns.
  DateTime now;
}

/// Mounts the Time panel's field and zone label under one `ProviderScope`.
/// The first moment is [initial] (default [testMoment], 2026-11-09 10:00Z),
/// shown in [zone] (default UTC+2, so 12:00).
Future<MutableClock> pumpTimePanel(
  WidgetTester tester, {
  DateTime? initial,
  LocalTimeZone? zone,
  String? zoneName = 'Asia/Jerusalem',
  Locale locale = const Locale('en'),
  Size size = const Size(1200, 800),
  double width = 560,
  Brightness brightness = Brightness.dark,
  Widget Function(Widget panel)? wrap,
  ValueNotifier<DateOrder>? order,
  ValueNotifier<Locale>? language,
}) async {
  final lang = language ?? ValueNotifier<Locale>(locale);
  if (language == null) addTearDown(lang.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final clock = MutableClock(initial ?? testMoment);
  final panel = Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: const [WheelTimeField(), WheelTimeZoneLabel()],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => clock.now),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(
          zone ?? FixedOffsetTimeZone(120),
        ),
        deviceZoneNameProvider.overrideWithValue(zoneName),
      ],
      child: ValueListenableBuilder<Locale>(
        valueListenable: lang,
        builder: (context, currentLocale, _) => MaterialApp(
          theme: ZodiannTheme.porcelain,
          darkTheme: ZodiannTheme.graphite,
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          locale: currentLocale,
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
            child: order == null
                ? child!
                : ValueListenableBuilder<DateOrder>(
                    valueListenable: order,
                    builder: (context, value, _) =>
                        DateOrderScope(order: value, child: child!),
                  ),
          ),
          home: Material(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: width,
                  child: wrap != null ? wrap(panel) : panel,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return clock;
}

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelTimeField)));

DateTime shownMoment(WidgetTester tester) =>
    containerOf(tester).read(wheelStateProvider).moment;

Finder get timeInput => find.byType(EditableText);

/// Types [text] into the field and presses the keyboard's action key.
Future<void> submitTime(WidgetTester tester, String text) async {
  await tester.tap(timeInput);
  await tester.pump();
  await tester.enterText(timeInput, text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

String inputText(WidgetTester tester) =>
    tester.widget<EditableText>(timeInput).controller.text;
