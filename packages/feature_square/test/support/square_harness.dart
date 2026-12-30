import 'package:feature_square/feature_square.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Mounts [child] under one root `ProviderScope` in the graphite theme (or
/// porcelain, with a light [themeMode]), in a view of [size], in [locale].
Future<void> pumpSquare(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1200, 800),
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.dark,
  List<ProviderObserver> observers = const [],
  List<Override> overrides = const [],
  ValueNotifier<DateOrder>? order,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      observers: observers,
      overrides: overrides,
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, inner) => Theme(
          data: withZodiannScript(
            Theme.of(context),
            ZodiannScript.forLocale(Localizations.localeOf(context)),
          ),
          child: order == null
              ? inner!
              : ValueListenableBuilder<DateOrder>(
                  valueListenable: order,
                  builder: (context, value, _) =>
                      DateOrderScope(order: value, child: inner!),
                ),
        ),
        home: Material(
          child: Align(alignment: AlignmentDirectional.topStart, child: child),
        ),
      ),
    ),
  );
}

/// A clock a test can move: bind it with [squareOverrides], then set [now].
final class FakeClock {
  /// A clock reading [now].
  FakeClock(this.now);

  /// The UTC instant the clock reads.
  DateTime now;

  /// How many times the clock was read.
  int reads = 0;

  /// The clock as the provider's function.
  DateTime call() {
    reads++;
    return now;
  }
}

/// Overrides that fix the Square screen's clock and zone.
List<Override> squareOverrides(FakeClock clock, {LocalTimeZone? zone}) => [
  squareClockProvider.overrideWithValue(clock.call),
  squareTimeZoneProvider.overrideWithValue(zone ?? FixedOffsetTimeZone(120)),
];
