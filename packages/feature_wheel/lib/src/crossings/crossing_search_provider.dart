import 'package:astro_core/astro_core.dart'
    show CrossingQuery, CrossingQueryResult;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Answers one degree-crossing query without blocking the UI (ARCH-1).
typedef WheelCrossingSearch = Future<CrossingQueryResult> Function(
  CrossingQuery query,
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
