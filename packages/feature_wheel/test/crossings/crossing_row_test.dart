// ZOD-WHL-021: the values one results row shows.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

Crossing _crossing({
  Body body = Body.mercury,
  int degree = 0,
  bool retrograde = false,
  DateTime? at,
}) => Crossing(
  timeUtc: at ?? DateTime.utc(2026),
  body: body,
  degree: degree,
  retrograde: retrograde,
);

void main() {
  test('the shown instant is rounded to the nearest second', () {
    DateTime shown(DateTime at) => crossingDisplayInstant(_crossing(at: at));

    expect(
      shown(DateTime.utc(2026, 11, 22, 7, 36, 59, 700)),
      DateTime.utc(2026, 11, 22, 7, 37),
    );
    expect(
      shown(DateTime.utc(2026, 11, 22, 7, 36, 59, 400)),
      DateTime.utc(2026, 11, 22, 7, 36, 59),
    );
    expect(
      shown(DateTime.utc(2016, 12, 31, 23, 59, 59, 999, 999)),
      DateTime.utc(2017),
    );
    expect(
      shown(DateTime.utc(1900, 6, 1, 12, 0, 0, 400)),
      DateTime.utc(1900, 6, 1, 12),
    );
  });

  test('the node is mean retrograde whatever its flag says', () {
    for (final retrograde in [true, false]) {
      expect(
        crossingMotion(_crossing(body: Body.node, retrograde: retrograde)),
        BodyMotion.meanRetrograde,
      );
    }
  });

  test('a planet follows the crossing flag', () {
    expect(crossingMotion(_crossing(retrograde: true)), BodyMotion.retrograde);
    expect(crossingMotion(_crossing()), BodyMotion.direct);
  });

  test('sign and degree come from the crossed degree', () {
    for (final (degree, sign, within) in [
      (240, ZodiacSign.sagittarius, 0),
      (359, ZodiacSign.pisces, 29),
      (0, ZodiacSign.aries, 0),
    ]) {
      final position = crossingPosition(_crossing(degree: degree));
      expect((position.sign, position.degree), (sign, within));
    }
  });
}
