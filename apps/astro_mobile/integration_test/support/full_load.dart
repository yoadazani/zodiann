// ZOD-NFR-002: the heaviest wheel, for measuring the frame rate of a drag. It
// is a calculation source, never a port, so the app starts as it does for
// real, with its own adapter and range guard around it.
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';

/// The longitude of Sun to Pluto, by Swiss body number 0 to 9. Every pair is
/// within 3° of a multiple of 60°, inside the orb of an aspect, so all 45 pairs
/// draw a chord.
const List<double> fullLoadLongitudes = [
  10, 71, 130, 191, 250, 311, 12, 69, 132, 189, //
];

/// Holds no state: the crossing search sends it to another isolate.
final class _FullLoadSource implements SwissCalculationSource {
  const _FullLoadSource();

  // Retrograde, so every planet label also carries ℞.
  SwissCalcResult _at(int body) => SwissCalcResult(
    longitude: fullLoadLongitudes[body],
    speed: -0.1,
    returnFlags: swissAdapterFlags,
    error: '',
  );

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) =>
      _at(body);

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) =>
      _at(body);
}

/// Startup dependencies whose primary source reports [fullLoadLongitudes] at
/// every moment. There is no backup.
EphemerisDependencies fullLoadDependencies() => EphemerisDependencies(
  swissLoads: () => true,
  prepareSwissData: () async => '',
  openSwissSource: (_) => const _FullLoadSource(),
  backupLoads: () => false,
  openBackupSource: () => throw UnsupportedError('the load has no backup'),
);
