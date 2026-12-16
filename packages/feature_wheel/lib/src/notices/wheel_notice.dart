import 'package:astro_core/astro_core.dart'
    show Body, EphemerisResult, OutOfCoveredRange, OutsideSupportedRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether delta T is a forecast at a UTC instant (ZOD-NFR-017, R-2).
typedef WheelDeltaTForecast = bool Function(DateTime utc);

/// The delta T forecast check (ZOD-NFR-017, D8): a feature package cannot
/// import the app layer, so the wheel declares its own provider and the app
/// binds it from `EphemerisStatus`. The boundary is a UTC instant.
///
/// Unbound it throws: an unbound check must never silently hide the banner.
/// It is one of the named injection providers in the ARCH-3 guard.
final Provider<WheelDeltaTForecast> wheelDeltaTForecastProvider =
    Provider<WheelDeltaTForecast>(
      (ref) => throw StateError(
        'No delta T forecast check is bound for the wheel. '
        'bootstrapOverrides (apps/astro_mobile/lib/src/bootstrap.dart) '
        'binds wheelDeltaTForecastProvider.',
      ),
    );

/// The one banner the wheel shows (ZOD-NFR-017).
sealed class WheelNotice {
  const WheelNotice();
}

/// A body's position is outside the supported date range.
final class WheelOutsideSupportedNotice extends WheelNotice {
  const WheelOutsideSupportedNotice();
}

/// A body's position data is not available for a date inside the range.
final class WheelDataUnavailableNotice extends WheelNotice {
  const WheelDataUnavailableNotice();
}

/// Delta T is a forecast, so the Moon is less accurate.
final class WheelDeltaTForecastNotice extends WheelNotice {
  const WheelDeltaTForecastNotice();
}

/// The notice for [results], or null (D5). Out of range wins over missing
/// data, which wins over the forecast, so at most one banner shows and a
/// failed position is never shown as a silently wrong one.
WheelNotice? wheelNoticeFor(
  Map<Body, EphemerisResult> results, {
  required bool deltaTForecast,
}) {
  final failures = results.values;
  if (failures.any((r) => r is OutsideSupportedRange)) {
    return const WheelOutsideSupportedNotice();
  }
  if (failures.any((r) => r is OutOfCoveredRange)) {
    return const WheelDataUnavailableNotice();
  }
  return deltaTForecast ? const WheelDeltaTForecastNotice() : null;
}
