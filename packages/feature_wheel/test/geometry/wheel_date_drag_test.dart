import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final anchor = DateTime.utc(2000, 1, 1, 12);
  const day = Duration(days: 1);

  WheelDateDrag drag(double angle, {DateTime? at}) =>
      WheelDateDrag(touchAngle: angle, moment: at ?? anchor);

  test('right after the grab the moment is the anchor', () {
    expect(drag(90).momentFor(90), anchor);
  });

  test('a counter-clockwise sweep advances one day per degree, clockwise '
      'goes back', () {
    final d = drag(90);
    expect(d.momentFor(105), anchor.add(day * 15));
    expect(d.momentFor(90), anchor);
  });

  test('the drag is continuous, not whole days', () {
    expect(drag(90).momentFor(90.5), anchor.add(const Duration(hours: 12)));
  });

  test('a full counter-clockwise turn is 360 days', () {
    final d = drag(10);
    late DateTime last;
    for (var a = 40.0; a <= 370; a += 30) {
      last = d.momentFor(a % 360);
    }
    expect(last, anchor.add(day * 360));
  });

  test('the shortest arc is taken per event', () {
    expect(drag(350).momentFor(10), anchor.add(day * 20));
    expect(drag(10).momentFor(350), anchor.subtract(day * 20));
    final d = drag(175);
    d.momentFor(185);
    expect(d.momentFor(195), anchor.add(day * 20));
  });

  test('a jump of exactly 180 degrees counts as minus 180', () {
    expect(drag(0).momentFor(180), anchor.subtract(day * 180));
  });

  test('the upper limit is exact, and the first reverse move leaves it', () {
    final d = drag(0, at: DateTime.utc(2100, 12, 30));
    expect(d.momentFor(90), SupportedDateRange.end);
    final back = d.momentFor(80);
    expect(
      back.difference(SupportedDateRange.end.subtract(day * 10)).abs(),
      lessThanOrEqualTo(const Duration(microseconds: 1)),
    );
  });

  test('the lower limit is exact', () {
    final d = drag(90, at: DateTime.utc(1900, 1, 2));
    expect(d.momentFor(30), SupportedDateRange.start);
  });

  test('the result is UTC; a local moment is refused', () {
    expect(drag(0).momentFor(5).isUtc, isTrue);
    expect(
      () => WheelDateDrag(touchAngle: 0, moment: DateTime(2000)),
      throwsArgumentError,
    );
  });
}
