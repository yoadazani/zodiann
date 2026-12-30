import 'package:astro_core/astro_core.dart' show Crossing;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_test/flutter_test.dart';

import 'fake_port.dart';

import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'test_moment.dart';

/// Mounts the degree-crossings filter row under one `ProviderScope`: the clock
/// at [testMoment] (2026-11-09 10:00Z) and [zone] (default UTC+2), in a view of
/// [window], [width] wide (default the view's width).
///
/// Returns the language, which a test may change.
Future<ValueNotifier<Locale>> pumpFilters(
  WidgetTester tester, {
  LocalTimeZone? zone,
  Locale locale = const Locale('en'),
  Size window = const Size(1440, 900),
  double? width,
  double textScale = 1,
  ValueListenable<DateOrder>? order,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = window;
  addTearDown(tester.view.reset);
  final language = ValueNotifier(locale);
  addTearDown(language.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(
          zone ?? FixedOffsetTimeZone(120),
        ),
      ],
      child: ValueListenableBuilder<Locale>(
        valueListenable: language,
        builder: (context, value, _) => MaterialApp(
          theme: ZodiannTheme.graphite,
          locale: value,
          localizationsDelegates: const [
            ZodiannLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: ZodiannLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: order == null
                ? child!
                : ValueListenableBuilder<DateOrder>(
                    valueListenable: order,
                    builder: (context, value, _) =>
                        DateOrderScope(order: value, child: child!),
                  ),
          ),
          home: Material(
            child: SingleChildScrollView(
              child: Align(
                alignment: Alignment.topLeft,
                child: width == null
                    ? const WheelCrossingFilters()
                    : SizedBox(
                        width: width,
                        child: const WheelCrossingFilters(),
                      ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return language;
}

CrossingFilter shownFilter(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingFilters)))
        .read(wheelStateProvider)
        .crossingFilter;

/// The From (0) or To (1) field's text input.
Finder dateInput(int index) => find.byType(EditableText).at(index);

String dateText(WidgetTester tester, int index) =>
    tester.widget<EditableText>(dateInput(index)).controller.text;

/// The error shown by the From (0) or To (1) field, or null.
String? dateError(WidgetTester tester, int index) => tester
    .widget<ZodiannTextField>(find.byType(ZodiannTextField).at(index))
    .errorText;

/// Types [text] into a date field and presses the keyboard's action key.
Future<void> submitDate(WidgetTester tester, int index, String text) async {
  await tester.tap(dateInput(index));
  await tester.pump();
  await tester.enterText(dateInput(index), text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

/// A themed app in [locale] around [child], for the crossings widgets.
Widget crossingsApp({
  required Widget child,
  Locale locale = const Locale('en'),
  double textScale = 1,
  EdgeInsets padding = EdgeInsets.zero,
  bool disableAnimations = false,
  bool reduceMotion = false,
}) => MaterialApp(
  theme: ZodiannTheme.graphite,
  locale: locale,
  localizationsDelegates: const [
    ZodiannLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: ZodiannLocalizations.supportedLocales,
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      padding: padding,
      disableAnimations: disableAnimations,
      reduceMotion: reduceMotion,
    ),
    child: Theme(
      data: withZodiannScript(
        Theme.of(context),
        ZodiannScript.forLocale(Localizations.localeOf(context)),
      ),
      child: app!,
    ),
  ),
  home: Material(child: child),
);

/// Mounts [WheelCrossingResults] over [rows] in a view of [window], [width]
/// wide (default the view's width), [left] from the left edge, times shown in
/// [zone] (default UTC+2).
Future<void> pumpCrossingResults(
  WidgetTester tester,
  List<Crossing> rows, {
  Size window = const Size(1440, 900),
  double? width,
  double left = 0,
  LocalTimeZone? zone,
  Locale locale = const Locale('en'),
  double textScale = 1,
  EdgeInsets padding = EdgeInsets.zero,
  ValueChanged<Crossing>? onSelected,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = window;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(
          zone ?? FixedOffsetTimeZone(120),
        ),
      ],
      child: crossingsApp(
        locale: locale,
        textScale: textScale,
        padding: padding,
        child: Padding(
          padding: EdgeInsets.only(left: left),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width ?? window.width - left,
              child: WheelCrossingResults(
                rows: rows,
                onSelected: onSelected ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Mounts [WheelCrossingsPanel] over [search] on a view of [window], the clock
/// at [testMoment], in [zone] (default UTC+2).
///
/// The toasts go to [toasts] (a new controller when null), drawn by a real
/// [ZodiannToastHost] over the panel, as the app's `ToastLayer` does.
Future<void> pumpCrossingsPanel(
  WidgetTester tester,
  WheelCrossingSearch search, {
  LocalTimeZone? zone,
  Locale locale = const Locale('en'),
  Size window = const Size(1440, 900),
  double textScale = 1,
  ZodiannToastController? toasts,
  List<Override> overrides = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = window;
  addTearDown(tester.view.reset);
  final controller = toasts ?? ZodiannToastController();
  if (toasts == null) addTearDown(controller.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(
          zone ?? FixedOffsetTimeZone(120),
        ),
        wheelCrossingSearchProvider.overrideWithValue(search),
        wheelToastControllerProvider.overrideWithValue(controller),
        ...overrides,
      ],
      child: crossingsApp(
        locale: locale,
        textScale: textScale,
        // Nothing carries the key, so a tap scrolls nothing.
        child: ZodiannToastHost(
          controller: controller,
          child: SingleChildScrollView(
            child: WheelCrossingsPanel(wheelKey: GlobalKey()),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Mounts [WheelCrossingsPanel] far down a page shaped like the app's: a
/// 64-high top bar the content scrolls behind, then a 300 gap, the 500-high
/// box the returned key names (the wheel's place), the time field when
/// [withField], a 700 gap, the panel and a 900 gap.
Future<GlobalKey> pumpCrossingsPage(
  WidgetTester tester,
  WheelCrossingSearch search, {
  Size window = const Size(1440, 900),
  bool reducedMotion = false,
  bool iosReduceMotion = false,
  bool withField = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = window;
  addTearDown(tester.view.reset);
  final toasts = ZodiannToastController();
  addTearDown(toasts.dispose);
  final wheelKey = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        wheelCrossingSearchProvider.overrideWithValue(search),
        wheelToastControllerProvider.overrideWithValue(toasts),
      ],
      child: crossingsApp(
        disableAnimations: reducedMotion,
        reduceMotion: iosReduceMotion,
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: const PreferredSize(
            preferredSize: Size.fromHeight(64),
            child: SizedBox.expand(),
          ),
          body: Builder(
            builder: (context) => SingleChildScrollView(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 300),
                  SizedBox(key: wheelKey, height: 500),
                  if (withField) const WheelTimeField(),
                  const SizedBox(height: 700),
                  WheelCrossingsPanel(wheelKey: wheelKey),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return wheelKey;
}
