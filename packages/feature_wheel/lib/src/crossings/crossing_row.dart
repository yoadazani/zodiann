import 'package:astro_core/astro_core.dart'
    show BodyMotion, Crossing, ZodiacPosition;

// The values one degree-crossings row shows (ZOD-WHL-021, WH-17, WH-18).

/// The instant a row shows: [crossing]'s, rounded to the nearest second, so a
/// crossing a hair before a minute does not read as the minute before.
DateTime crossingDisplayInstant(Crossing crossing) {
  const second = Duration.microsecondsPerSecond;
  final shifted = crossing.timeUtc.microsecondsSinceEpoch + second ~/ 2;
  return DateTime.fromMicrosecondsSinceEpoch(
    shifted - shifted % second,
    isUtc: true,
  );
}

/// The motion a row marks; the node is always the mean retrograde.
BodyMotion crossingMotion(Crossing crossing) {
  if (crossing.body.hasConstantMeanRetrograde) {
    return BodyMotion.meanRetrograde;
  }
  return crossing.retrograde ? BodyMotion.retrograde : BodyMotion.direct;
}

/// The sign and degree within it of the degree crossed.
ZodiacPosition crossingPosition(Crossing crossing) =>
    ZodiacPosition.fromLongitude(crossing.degree.toDouble());
