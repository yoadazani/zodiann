// ZOD-CRS-002: the event and result types of the crossing search.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

const _microsecond = Duration(microseconds: 1);

DateTime _hour(int hour) => DateTime.utc(2000, 1, 1, hour);

LongitudeSample _sample(DateTime utc, [double longitude = 10]) =>
    LongitudeSample(timeUtc: utc, longitude: longitude, speed: 1);

final _segment = MotionSegment(
  retrograde: false,
  samples: [_sample(_hour(0)), _sample(_hour(6))],
);

DegreeCrossing _crossing({int degree = 10, DateTime? at}) => DegreeCrossing(
  degree: degree,
  retrograde: false,
  segment: _segment,
  timeUtc: at ?? _hour(1),
  longitude: 10,
  touch: false,
);

DegreeJump _jump({int degree = 10, DateTime? before, DateTime? after}) =>
    DegreeJump(
      degree: degree,
      retrograde: false,
      segment: _segment,
      before: _sample(before ?? _hour(2), 9.9),
      after: _sample(after ?? _hour(2).add(_microsecond), 10.1),
    );

void main() {
  test('an event rejects a degree outside 0 to 359', () {
    expect(() => _crossing(degree: -1), throwsArgumentError);
    expect(() => _crossing(degree: 360), throwsArgumentError);
    expect(() => _jump(degree: 360), throwsArgumentError);
    expect(_crossing(degree: 0).degree, 0);
    expect(_crossing(degree: 359).degree, 359);
  });

  test('a crossing rejects a local instant, a jump an unordered pair', () {
    expect(() => _crossing(at: DateTime(2000)), throwsArgumentError);
    expect(() => _jump(before: _hour(2), after: _hour(2)), throwsArgumentError);
  });

  test('a jump is ordered by its earlier instant', () {
    expect(_jump().instant, _hour(2));
    expect(_crossing(at: _hour(3)).instant, _hour(3));
  });

  test(
    'a success needs strictly increasing instants and cannot be changed',
    () {
      CrossingSearchSuccess success(List<CrossingEvent> events) =>
          CrossingSearchSuccess(body: Body.mars, events: events);
      final early = _crossing(at: _hour(1));
      final late = _crossing(at: _hour(3), degree: 11);

      expect(() => success([early, early]), throwsArgumentError);
      expect(() => success([late, early]), throwsArgumentError);
      final source = <CrossingEvent>[early];
      final result = success(source);
      source.add(late);

      expect(result.events, [early]);
      expect(() => result.events.add(late), throwsUnsupportedError);
    },
  );

  test('a consumer must handle both kinds', () {
    String kind(CrossingEvent event) => switch (event) {
      DegreeCrossing() => 'crossing',
      DegreeJump() => 'jump',
    };

    expect(kind(_crossing()), 'crossing');
    expect(kind(_jump()), 'jump');
  });

  test('descriptions name the degree, the instants and the direction', () {
    expect(
      '${_crossing()}',
      allOf(contains('10'), contains('01:00'), contains('forward')),
    );
    expect(
      '${_jump()}',
      allOf(contains('10'), contains('02:00:00.000001'), contains('forward')),
    );
    final failure = CrossingUnexplainedJump(
      body: Body.mars,
      degree: 10,
      before: _sample(_hour(2), 9.9),
      after: _sample(_hour(3), 10.1),
    );
    expect(
      '$failure',
      allOf(contains('mars'), contains('10'), contains('03:00')),
    );
  });
}
