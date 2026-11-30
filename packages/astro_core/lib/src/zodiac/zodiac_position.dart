import '../ephemeris/angles.dart';
import 'zodiac_sign.dart';

/// A longitude as sign, whole degree in the sign (0…29) and whole minute
/// (0…59), both rounded down (spec "Position format", WH-15).
final class ZodiacPosition {
  const ZodiacPosition._(this.sign, this.degree, this.minute);

  /// The position at [longitude] in degrees, normalized into `[0, 360)` first.
  ///
  /// The minute is the floor of the stored number: a longitude stored a hair
  /// below a whole minute shows the minute before it.
  ///
  /// Throws [ArgumentError] if [longitude] is NaN or infinite.
  factory ZodiacPosition.fromLongitude(double longitude) {
    final normalized = normalizeDegrees(longitude);
    final whole = normalized.floor();
    return ZodiacPosition._(
      ZodiacSign.values[whole ~/ 30],
      whole % 30,
      _wholeMinutes(normalized - whole),
    );
  }

  final ZodiacSign sign;
  final int degree;
  final int minute;

  /// `17°03′`: the degree unpadded, the minute in two digits, then U+2032.
  String get degreeMinute => '$degree°${minute.toString().padLeft(2, '0')}′';

  @override
  bool operator ==(Object other) =>
      other is ZodiacPosition &&
      other.sign == sign &&
      other.degree == degree &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(sign, degree, minute);

  @override
  String toString() => 'ZodiacPosition(${sign.name} $degreeMinute)';
}

/// `⌊fraction × 60⌋`, exactly, for a [fraction] of a degree in `[0, 1)`.
///
/// Plain `(fraction * 60).floor()` is one minute high when the product rounds up
/// onto a whole number, which can happen below 8°.
int _wholeMinutes(double fraction) {
  final high = fraction * 64; // exact
  final low = fraction * 4; // exact
  final product = high - low; // fraction × 60, rounded to nearest
  final minute = product.floor();
  // (high − product) − low is the exact rounding error. Rounding never crosses a
  // representable whole number, so only a product rounded up onto one is high.
  if (product == minute && (high - product) - low < 0) return minute - 1;
  return minute;
}
