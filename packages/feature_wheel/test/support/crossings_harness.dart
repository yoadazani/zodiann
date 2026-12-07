import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
            child: child!,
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
