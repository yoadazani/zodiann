// ZOD-WHL-020: the crossing filter in the wheel's state.
import 'package:astro_core/astro_core.dart'
    show Body, CrossingQueryRejectionReason;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;

DateTime _day(int y, [int m = 1, int d = 1]) => DateTime.utc(y, m, d);

/// A zone a test can move.
final class _MovingZone implements LocalTimeZone {
  int minutes = 120;

  @override
  int offsetMinutesAt(DateTime utc) => minutes;
}

ProviderContainer _container({DateTime? now, LocalTimeZone? zone}) {
  final c = ProviderContainer(
    overrides: [
      wheelClockProvider.overrideWithValue(
        () => now ?? DateTime.utc(2026, 11, 9, 23),
      ),
      wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
      wheelTimeZoneProvider.overrideWithValue(zone ?? FixedOffsetTimeZone(120)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  CrossingFilter filter(ProviderContainer c) =>
      c.read(wheelStateProvider).crossingFilter;
  WheelController controller(ProviderContainer c) =>
      c.read(wheelStateProvider.notifier);
  final other = CrossingFilter(
    body: Body.mars,
    from: _day(2030),
    to: _day(2031),
    degree: 12,
  );

  test("the initial filter uses the zone's local today", () {
    final c = _container();
    expect(filter(c).from, _day(2026, 11, 10));
    expect(filter(c).to, _day(2027, 11, 10));
  });

  test('moving the moment or the pointer leaves the filter', () {
    final c = _container();
    controller(c).setCrossingFilter(other);
    controller(c).setMoment(DateTime.utc(2040, 3, 1));
    controller(c).stepBy(1);
    controller(c).setPointerLongitude(10);
    expect(filter(c), other);
  });

  test('setCrossingFilter changes only the filter', () {
    final c = _container();
    final before = c.read(wheelStateProvider);
    controller(c).setCrossingFilter(other);
    expect(c.read(wheelStateProvider), before.copyWith(crossingFilter: other));
    expect(c.read(wheelStateProvider).moment, before.moment);
  });

  test('setCrossingFilter rejects a reversed, too long or unsupported '
      'filter', () {
    final c = _container();
    final before = c.read(wheelStateProvider);
    final bad = {
      CrossingQueryRejectionReason.endBeforeStart: (_day(2030), _day(2029)),
      CrossingQueryRejectionReason.rangeTooLong: (_day(2030), _day(2045)),
      CrossingQueryRejectionReason.outsideSupportedRange: (
        _day(2200),
        _day(2200),
      ),
    };
    bad.forEach((reason, dates) {
      expect(
        () => controller(c)
            .setCrossingFilter(CrossingFilter(from: dates.$1, to: dates.$2)),
        throwsArgumentError,
        reason: reason.name,
      );
    });
    expect(c.read(wheelStateProvider), before);
  });

  test('a body change with unchanged dates is accepted after the zone moves '
      'them out of bounds', () {
    final zone = _MovingZone();
    final c = _container(zone: zone);
    controller(c)
        .setCrossingFilter(CrossingFilter(from: _day(2101), to: _day(2101)));
    zone.minutes = -300;
    controller(c).setCrossingFilter(filter(c).withBody(Body.venus));
    expect(filter(c).body, Body.venus);
  });

  test('states differing only in the filter are unequal', () {
    final a = WheelState(moment: DateTime.utc(2026));
    final b = a.copyWith(crossingFilter: other);
    expect(b, isNot(a));
    expect(b.hashCode, isNot(a.hashCode));
    expect(a.copyWith(), a);
  });
}
