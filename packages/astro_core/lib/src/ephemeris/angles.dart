/// Normalizes an angle in degrees into `[0, 360)`, the range every longitude
/// in the app uses (spec "Planet position"; T-CRS-3: never 360).
///
/// Use this instead of a bare `degrees % 360`: in Dart, `x % 360` returns
/// exactly `360.0` for tiny negative `x` (e.g. `-1e-15`), which
/// `EclipticPosition` rejects. Such a result, and `-0.0`, are returned as
/// `0.0`.
///
/// Throws [ArgumentError] if [degrees] is NaN or infinite.
double normalizeDegrees(double degrees) {
  if (!degrees.isFinite) {
    throw ArgumentError.value(degrees, 'degrees', 'must be finite');
  }
  final result = degrees % 360;
  return (result == 360 || result == 0) ? 0.0 : result;
}

/// The shortest signed angle from [from] to [to], in degrees, in `[-180, 180)`:
/// positive when [to] is ahead of [from] in the direction of growing longitude.
/// Across 0° it takes the short way.
///
/// Throws [ArgumentError] if the difference is NaN or infinite.
double signedDegreesBetween(double from, double to) =>
    normalizeDegrees(to - from + 180) - 180;

/// The unsigned separation of two angles in degrees, in `[0, 180]`: the spec's
/// `|wrap180(l₁ − l₂)|`, the same in either order.
///
/// For angles already in `[0, 360)` it rounds at most once (the `360 − d` step
/// is exact for `d` in `[180, 360]`). Another angle is first normalized, which
/// can round for a negative one.
///
/// Throws [ArgumentError] if either angle is NaN or infinite.
double degreesApart(double first, double second) {
  final difference = (normalizeDegrees(first) - normalizeDegrees(second)).abs();
  return difference > 180 ? 360 - difference : difference;
}
