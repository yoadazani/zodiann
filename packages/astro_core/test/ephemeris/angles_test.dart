import 'dart:typed_data';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

void main() {
  group('signedDegreesBetween', () {
    test('the signed angle takes the short way, across zero too', () {
      expect(signedDegreesBetween(359.5, 0.5), closeTo(1, 1e-12));
      expect(signedDegreesBetween(0.5, 359.5), closeTo(-1, 1e-12));
      expect(signedDegreesBetween(10, 10), 0);
      expect(signedDegreesBetween(0, 180), -180);
      expect(() => signedDegreesBetween(0, double.nan), throwsArgumentError);
    });
  });

  group('degreesApart', () {
    double up(double x) {
      final data = ByteData(8)..setFloat64(0, x);
      data.setInt64(0, data.getInt64(0) + 1);
      return data.getFloat64(0);
    }

    test('is the short way round, 0 to 180, in either order', () {
      for (final (a, b, apart) in <(double, double, double)>[
        (10, 10, 0),
        (0, 64, 64),
        (0, 180, 180),
        (0, 181, 179),
        (356, 4, 8),
        (359.5, 0.5, 1),
        (-10, 10, 20),
        (370, 0, 10),
      ]) {
        expect(degreesApart(a, b), apart, reason: '$a $b');
        expect(degreesApart(b, a), apart, reason: '$b $a');
      }
    });

    test('keeps the last bit of a difference from 0', () {
      for (final edge in <double>[8, 64, 96, 126]) {
        final x = up(edge);
        expect(degreesApart(x, 0), x, reason: '$x');
        expect(degreesApart(0, x), x, reason: '$x');
      }
    });

    test('refuses a non-finite angle', () {
      for (final bad in [double.nan, double.infinity]) {
        expect(() => degreesApart(bad, 0), throwsArgumentError);
        expect(() => degreesApart(0, bad), throwsArgumentError);
      }
    });
  });

  group('normalizeDegrees', () {
    test('maps -1e-15 to 0.0 (the x % 360 == 360.0 edge)', () {
      expect((-1e-15) % 360, 360.0, reason: 'precondition: the Dart edge');
      final result = normalizeDegrees(-1e-15);

      expect(result, 0.0);
      expect(result.isNegative, isFalse);
    });

    test('normalizes negatives', () {
      expect(normalizeDegrees(-10), 350.0);
      expect(normalizeDegrees(-370), 350.0);
      expect(
        normalizeDegrees(-394.51134378648874),
        closeTo(325.48865621351126, 1e-9),
      );
    });

    test('normalizes values at or above 360', () {
      expect(normalizeDegrees(360), 0.0);
      expect(normalizeDegrees(725), 5.0);
      expect(
        normalizeDegrees(2059.1543041175773),
        closeTo(259.15430411757734, 1e-9),
      );
    });

    test('keeps values already in range', () {
      expect(normalizeDegrees(0), 0.0);
      expect(normalizeDegrees(359.5), 359.5);
      expect(normalizeDegrees(-0.0).isNegative, isFalse);
    });

    test('rejects non-finite input', () {
      expect(() => normalizeDegrees(double.nan), throwsArgumentError);
      expect(() => normalizeDegrees(double.infinity), throwsArgumentError);
      expect(
        () => normalizeDegrees(double.negativeInfinity),
        throwsArgumentError,
      );
    });
  });
}
