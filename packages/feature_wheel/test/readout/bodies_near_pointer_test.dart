import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool near(double body, double pointer) =>
      bodiesNearPointer({Body.sun: body}, pointer).isNotEmpty;

  test('the orb is 3 degrees (WH-7)', () => expect(pointerOrbDegrees, 3));

  test('3 degrees is near, on either side, and a hair more is not', () {
    expect(near(103, 100), isTrue);
    expect(near(97, 100), isTrue);
    expect(near(103.0000001, 100), isFalse);
    expect(near(96.9999999, 100), isFalse);
  });

  test('counts the short way across 0 degrees', () {
    expect(near(2, 359), isTrue);
    expect(near(358, 1), isTrue);
    expect(near(2.0000001, 359), isFalse);
  });

  test('returns every near body, the node included, in Body order', () {
    expect(
      bodiesNearPointer({
        Body.node: 100,
        Body.mars: 200,
        Body.moon: 101,
        Body.sun: 99,
      }, 100),
      [Body.sun, Body.moon, Body.node],
    );
  });

  test('no bodies, none near', () {
    expect(bodiesNearPointer(const {}, 100), isEmpty);
  });

  test('refuses a longitude that is not finite', () {
    expect(() => near(double.nan, 100), throwsArgumentError);
  });
}
