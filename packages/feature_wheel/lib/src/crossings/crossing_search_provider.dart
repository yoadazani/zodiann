import 'package:astro_core/astro_core.dart' show CrossingQuery;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'crossing_run.dart';

/// Starts one degree-crossing query in the background (ARCH-1). [onProgress]
/// gets each fraction, 0 to 1, the computation reports. The returned run can be
/// stopped (ZOD-NFR-001).
typedef WheelCrossingSearch =
    CrossingRun Function(
      CrossingQuery query,
      void Function(double fraction) onProgress,
    );

/// The wheel's crossing search (ZOD-WHL-021): the app binds it to a background
/// isolate over the position source it chose, which a feature package cannot
/// build itself.
///
/// Unbound it throws: an unbound search must never produce rows. It is one of
/// the named injection providers in the ARCH-3 guard.
final Provider<WheelCrossingSearch> wheelCrossingSearchProvider =
    Provider<WheelCrossingSearch>(
      (ref) => throw StateError(
        'No crossing search is bound for the wheel. bootstrapOverrides '
        '(apps/astro_mobile/lib/src/bootstrap.dart) binds '
        'wheelCrossingSearchProvider.',
      ),
    );
