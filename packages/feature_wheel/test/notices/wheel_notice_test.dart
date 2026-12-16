// ZOD-NFR-017 (R-2): which banner the wheel shows, from the position results
// and the delta T forecast check. One notice at most (D5).
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

EphemerisResult _ok() =>
    EphemerisSuccess(EclipticPosition(longitude: 10, speed: 1));

final _outside = OutsideSupportedRange(
  requested: DateTime.utc(2200),
  supported: UtcRange(SupportedDateRange.start, SupportedDateRange.end),
);

final _missing = OutOfCoveredRange(
  requested: DateTime.utc(2100, 6),
  covered: UtcRange(DateTime.utc(1800), DateTime.utc(2100)),
);

void main() {
  Map<Body, EphemerisResult> all(EphemerisResult r) => {
    for (final b in Body.values) b: r,
  };

  group('wheelNoticeFor', () {
    test('no notice for a normal date', () {
      expect(wheelNoticeFor(all(_ok()), deltaTForecast: false), isNull);
    });
    test('the forecast notice when delta T is a forecast', () {
      expect(
        wheelNoticeFor(all(_ok()), deltaTForecast: true),
        isA<WheelDeltaTForecastNotice>(),
      );
    });
    test('out of range wins over the forecast', () {
      final results = {...all(_ok()), Body.moon: _outside};
      for (final f in [true, false]) {
        expect(
          wheelNoticeFor(results, deltaTForecast: f),
          isA<WheelOutsideSupportedNotice>(),
        );
      }
    });
    test('missing data shows the data-unavailable notice', () {
      final results = {...all(_ok()), Body.sun: _missing};
      expect(
        wheelNoticeFor(results, deltaTForecast: true),
        isA<WheelDataUnavailableNotice>(),
      );
    });
    test('out of range wins over missing data', () {
      final results = {...all(_ok()), Body.sun: _missing, Body.moon: _outside};
      expect(
        wheelNoticeFor(results, deltaTForecast: false),
        isA<WheelOutsideSupportedNotice>(),
      );
    });
    test('no results, no notice', () {
      expect(wheelNoticeFor(const {}, deltaTForecast: false), isNull);
    });
  });

  test('the provider unbound throws and names its binding', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      () => container.read(wheelDeltaTForecastProvider),
      throwsA(
        predicate((e) => e.toString().contains('wheelDeltaTForecastProvider')),
      ),
    );
  });
}
