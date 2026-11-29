// ZOD-TST-007 test support: a port made of functions of days.
import 'package:astro_core/astro_core.dart';

/// Day 0 of the synthetic motions.
final epoch = DateTime.utc(2000);

/// The instant [d] days after [epoch].
DateTime day(double d) => epoch.add(
  Duration(microseconds: (d * Duration.microsecondsPerDay).round()),
);

double _daysOf(DateTime utc) =>
    utc.difference(epoch).inMicroseconds / Duration.microsecondsPerDay;

/// A port whose every body follows [longitude], a function of days since
/// [epoch] that may leave [0, 360). The speed is 0 unless [speed] is given.
final class SyntheticPort implements EphemerisPort {
  SyntheticPort({required this.longitude, this.speed, this.failWhen});

  final double Function(double d) longitude;
  final double Function(double d)? speed;

  /// Instants answered with [OutOfCoveredRange].
  final bool Function(DateTime utc)? failWhen;

  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) {
    if (failWhen?.call(utc) ?? false) {
      return OutOfCoveredRange(requested: utc, covered: coveredRange);
    }
    final d = _daysOf(utc);
    return EphemerisSuccess(
      EclipticPosition(
        longitude: normalizeDegrees(longitude(d)),
        speed: speed?.call(d) ?? 0,
      ),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnsupportedError('not used');
}
