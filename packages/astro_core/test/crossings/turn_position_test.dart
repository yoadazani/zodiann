// ZOD-CRS-002: longitudes compared by turn count, without any rounding sum.
import 'package:astro_core/src/crossings/turn_position.dart';
import 'package:test/test.dart';

void main() {
  test('a position short by one unit stays short after passing 0 degrees', () {
    const longitude = 40.99999999999999;
    expect(longitude + 360, 401.0, reason: 'precondition: the sum rounds');
    final p = const TurnPosition(0, 359.5).follow(longitude);

    expect(p.turns, 1);
    expect(p.compareTo(TurnPosition.degree(401)), lessThan(0));
  });

  test('backward past 0 degrees takes one turn off, without rounding', () {
    const longitude = 100.00000000000001;
    expect(
      longitude - 360,
      -260.0,
      reason: 'precondition: the difference rounds',
    );
    final p = const TurnPosition(-1, 101).follow(longitude);

    expect(p.compareTo(TurnPosition.degree(-260)), greaterThan(0));
    expect(
      const TurnPosition(0, 0.5).follow(358.5),
      const TurnPosition(-1, 358.5),
    );
  });

  test('a difference of exactly half a circle keeps the turn', () {
    expect(const TurnPosition(2, 10).follow(190).turns, 2);
    expect(const TurnPosition(2, 190).follow(10).turns, 2);
  });

  test('an unwrapped whole degree has a turn and a longitude', () {
    expect(TurnPosition.degree(-1), const TurnPosition(-1, 359));
    expect(TurnPosition.degree(360), const TurnPosition(1, 0));
    expect(TurnPosition.degree(-360), const TurnPosition(-1, 0));
    expect(TurnPosition.degree(5).hashCode, const TurnPosition(0, 5).hashCode);
  });

  test('a position knows the whole degree it is exactly on', () {
    expect(const TurnPosition(1, 0).wholeDegree, 360);
    expect(const TurnPosition(-1, 359).wholeDegree, -1);
    expect(const TurnPosition(0, 40.5).wholeDegree, isNull);
  });

  test('turns are compared before longitudes', () {
    expect(
      const TurnPosition(1, 0).compareTo(const TurnPosition(0, 359.9)),
      greaterThan(0),
    );
    expect(const TurnPosition(0, 2).compareTo(const TurnPosition(0, 2)), 0);
  });

  test('degrees strictly between, in the order of travel', () {
    List<int> between(int t1, double a, int t2, double b) =>
        degreesBetween(TurnPosition(t1, a), TurnPosition(t2, b));

    expect(between(0, 39.5, 0, 41), [40]);
    expect(between(0, 41, 0, 39.5), [40]);
    expect(between(0, 40, 0, 40), isEmpty);
    expect(between(0, 40, 0, 41), isEmpty);
    expect(between(0, 39.5, 0, 42.5), [40, 41, 42]);
    expect(between(0, 42.5, 0, 39.5), [42, 41, 40]);
    expect(between(0, 359.5, 1, 1.5), [360, 361]);
    expect(between(0, 0.5, -1, 358.5), [0, -1]);
  });
}
