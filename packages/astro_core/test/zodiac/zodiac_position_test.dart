// ZOD-EPH-005: a longitude as sign, whole degree and floored minute (spec
// "Position format"), and its `17°03′` text.
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

/// The next double toward zero from a positive [x].
double _below(double x) {
  final bytes = ByteData(8)..setFloat64(0, x);
  bytes.setInt64(0, bytes.getInt64(0) - 1);
  return bytes.getFloat64(0);
}

void _expectPosition(
  double longitude,
  ZodiacSign sign,
  int degree,
  int minute,
) {
  final position = ZodiacPosition.fromLongitude(longitude);
  expect(
    (position.sign, position.degree, position.minute),
    (sign, degree, minute),
    reason: '$longitude',
  );
}

void main() {
  test('zero, minus zero, 360 and a tiny negative are the start of Aries', () {
    for (final longitude in [0.0, -0.0, 360.0, -1e-15]) {
      _expectPosition(longitude, ZodiacSign.aries, 0, 0);
    }
  });

  test('every sign starts at 0°00′', () {
    for (var k = 0; k < 12; k++) {
      _expectPosition(k * 30.0, ZodiacSign.values[k], 0, 0);
    }
  });

  test('just before the next sign is 29°59′', () {
    for (var k = 0; k < 12; k++) {
      _expectPosition(_below((k + 1) * 30.0), ZodiacSign.values[k], 29, 59);
    }
  });

  test('the minute is rounded down, never to the nearest', () {
    _expectPosition(29 + 59.99 / 60, ZodiacSign.aries, 29, 59);
    _expectPosition(14 + 32.99 / 60, ZodiacSign.aries, 14, 32);
    _expectPosition(227.0665, ZodiacSign.scorpio, 17, 3);
  });

  test('the minute is the floor of the stored number', () {
    // Both are stored a hair below a whole minute (1′ and 9′).
    _expectPosition(0.016666666666666666, ZodiacSign.aries, 0, 0);
    _expectPosition(0.15, ZodiacSign.aries, 0, 8);
    // Stored a hair below 14°32′.
    _expectPosition(14 + 32 / 60, ZodiacSign.aries, 14, 31);
  });

  test('a longitude outside [0, 360) is normalized first', () {
    _expectPosition(390.5, ZodiacSign.taurus, 0, 30);
    _expectPosition(-10, ZodiacSign.pisces, 20, 0);
  });

  test('rejects NaN and infinite longitudes', () {
    for (final bad in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(
        () => ZodiacPosition.fromLongitude(bad),
        throwsArgumentError,
        reason: '$bad',
      );
    }
  });

  test('writes the degree unpadded and the minute in two digits', () {
    expect(ZodiacPosition.fromLongitude(227.0665).degreeMinute, '17°03′');
    expect(ZodiacPosition.fromLongitude(0.0).degreeMinute, '0°00′');
    expect(
      ZodiacPosition.fromLongitude(29 + 59.99 / 60).degreeMinute,
      '29°59′',
    );
    expect(ZodiacPosition.fromLongitude(227.0665).degreeMinute.runes, [
      0x31,
      0x37,
      0xB0,
      0x30,
      0x33,
      0x2032,
    ]);
  });

  test('equal positions are equal', () {
    final position = ZodiacPosition.fromLongitude(227.0665);
    final same = ZodiacPosition.fromLongitude(227.0660);

    expect(position, same);
    expect(position.hashCode, same.hashCode);
    for (final other in [227.09, 228.0665, 257.0665]) {
      expect(position, isNot(ZodiacPosition.fromLongitude(other)));
    }
    expect(position.toString(), 'ZodiacPosition(scorpio 17°03′)');
  });
}
