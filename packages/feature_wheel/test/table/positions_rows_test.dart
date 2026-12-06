// ZOD-WHL-018: what each row of the positions table shows, and which row is
// selected. Expected values are literals; nothing is derived with the code
// under test.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

EphemerisSuccess _at(double longitude, [double speed = 1]) =>
    EphemerisSuccess(EclipticPosition(longitude: longitude, speed: speed));

void main() {
  group('bodyUnderPointer', () {
    test('picks the nearest body within 3 degrees', () {
      final longitudes = {Body.sun: 227.05, Body.moon: 228.69};
      expect(bodyUnderPointer(longitudes, 227.05), Body.sun);
      expect(bodyUnderPointer(longitudes, 228.5), Body.moon);
    });

    test('an exact tie goes to the earlier body', () {
      // 1 and 3 are 1 degree from 2: exactly representable, a true tie.
      final longitudes = {Body.moon: 3.0, Body.sun: 1.0};
      expect(bodyUnderPointer(longitudes, 2), Body.sun);
      expect(bodyUnderPointer({Body.mars: 3, Body.moon: 1}, 2), Body.moon);
    });

    test('the 3 degree limit is inclusive and has no tolerance', () {
      expect(bodyUnderPointer({Body.sun: 13}, 10), Body.sun);
      expect(bodyUnderPointer({Body.sun: 13.0000001}, 10), isNull);
    });

    test('measures the short way round 0 and 360', () {
      // 359 is 1.5 from 0.5 across 0; 1.5 is 1 from it.
      expect(bodyUnderPointer({Body.sun: 359, Body.moon: 1.5}, 0.5), Body.moon);
      // 359 and 2 are both 1.5 from 0.5: the tie goes to the earlier body.
      expect(bodyUnderPointer({Body.sun: 359, Body.moon: 2}, 0.5), Body.sun);
      expect(bodyUnderPointer({Body.sun: 359}, 0.5), Body.sun);
      expect(bodyUnderPointer({Body.sun: 357}, 0.5), isNull);
    });

    test('a longitude that is not a number is refused', () {
      expect(
        () => bodyUnderPointer({Body.sun: double.nan}, 10),
        throwsArgumentError,
      );
      expect(
        () => bodyUnderPointer({Body.sun: 10}, double.infinity),
        throwsArgumentError,
      );
    });

    test('no body near, an empty map, and a missing body give null', () {
      expect(bodyUnderPointer({Body.sun: 100}, 200), isNull);
      expect(bodyUnderPointer(const {}, 10), isNull);
      expect(bodyUnderPointer({Body.moon: 10}, 10), Body.moon);
    });
  });

  group('positionsRows', () {
    test('has one row per body, in Body order', () {
      final rows = positionsRows(
        computeWheelPositions(FakePort(), DateTime.utc(2026)),
      );
      expect(rows.map((row) => row.body), Body.values);
      expect(rows, hasLength(11));
    });

    test('a success gives its sign, degree and minute', () {
      // 227.05 = 17 degrees 3 minutes in Scorpio (the kit's Sun).
      final rows = positionsRows({Body.sun: _at(227.05)});
      final sun = rows.firstWhere((row) => row.body == Body.sun);
      expect(sun.position!.sign, ZodiacSign.scorpio);
      expect(sun.position!.degreeMinute, '17°03′');
    });

    test('the minute is floored, not rounded', () {
      // 14 degrees 32.9 minutes of Aries.
      final rows = positionsRows({Body.sun: _at(14 + 32.9 / 60)});
      expect(
        rows.firstWhere((row) => row.body == Body.sun).position!.degreeMinute,
        '14°32′',
      );
    });

    test('the motion follows the speed, and the node is always mean', () {
      final rows = positionsRows({
        Body.sun: _at(10, 0.9),
        Body.moon: _at(20, 0),
        Body.mercury: _at(30, -0.5),
        Body.node: _at(40, 0.05),
      });
      BodyMotion? motion(Body body) =>
          rows.firstWhere((row) => row.body == body).motion;
      expect(motion(Body.sun), BodyMotion.direct);
      expect(motion(Body.moon), BodyMotion.direct);
      expect(motion(Body.mercury), BodyMotion.retrograde);
      expect(motion(Body.node), BodyMotion.meanRetrograde);
    });

    test('a failure keeps its row with no position and no motion', () {
      final rows = positionsRows(
        computeWheelPositions(
          FakePort(failing: {Body.moon}),
          DateTime.utc(2026),
        ),
      );
      final moon = rows.firstWhere((row) => row.body == Body.moon);
      expect(moon.position, isNull);
      expect(moon.motion, isNull);
      expect(rows, hasLength(11));
    });

    test('a body missing from the map also keeps a row', () {
      final rows = positionsRows({Body.sun: _at(10)});
      expect(rows, hasLength(11));
      expect(rows.where((row) => row.position != null), hasLength(1));
    });

    test('ten failures still give eleven rows', () {
      final rows = positionsRows(
        computeWheelPositions(
          FakePort(failing: {...Body.values}..remove(Body.pluto)),
          DateTime.utc(2026),
        ),
      );
      expect(rows, hasLength(11));
      expect(rows.where((row) => row.position != null).map((r) => r.body), [
        Body.pluto,
      ]);
    });
  });
}
