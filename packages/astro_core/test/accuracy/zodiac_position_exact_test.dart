// ZOD-EPH-005: the sign, degree and minute against exact integer arithmetic,
// around every whole minute of the circle. The expected values use no floating
// point: a double is read as mantissa × 2^exponent.
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart' show ZodiacPosition;
import 'package:test/test.dart';

int _bitsOf(double x) => (ByteData(8)..setFloat64(0, x)).getInt64(0);

double _fromBits(int bits) => (ByteData(8)..setInt64(0, bits)).getFloat64(0);

/// `⌊l·60⌋` of the stored double [l], which is in `[0, 360)`, so its exponent
/// is always negative.
int _wholeMinutes(double l) {
  if (l == 0) return 0;
  final bits = _bitsOf(l);
  final biased = (bits >> 52) & 0x7ff;
  var mantissa = bits & ((1 << 52) - 1);
  if (biased != 0) mantissa |= 1 << 52;
  final exponent = (biased == 0 ? 1 : biased) - 1075;
  return ((BigInt.from(mantissa) * BigInt.from(60)) >> -exponent).toInt();
}

void main() {
  test('matches exact arithmetic around every whole minute', () {
    final differences = <String>[];
    var checked = 0;
    for (var t = 0; t <= 360 * 60; t++) {
      final bits = _bitsOf(t / 60);
      // Stepping the bits of 0.0 downward does not give a number.
      for (var step = t == 0 ? 0 : -4; step <= 4; step++) {
        final longitude = _fromBits(bits + step);
        if (longitude >= 360) continue;
        checked++;
        final total = _wholeMinutes(longitude);
        final want = (total ~/ 1800, total % 1800 ~/ 60, total % 60);
        final position = ZodiacPosition.fromLongitude(longitude);
        final got = (position.sign.index, position.degree, position.minute);
        if (got != want) differences.add('$longitude: $got, expected $want');
      }
    }

    expect(checked, greaterThan(190000));
    expect(differences, isEmpty);
  });
}
