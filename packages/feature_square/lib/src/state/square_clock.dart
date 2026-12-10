import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show DeviceTimeZone, LocalTimeZone;

// Injection points for the Square screen's anchor (ZOD-SQR-002). Neither holds
// screen state: the app or a test binds them. They are the named allowlist in
// test/architecture/square_single_provider_test.dart (ARCH-3).

/// Reads the current UTC instant.
typedef SquareClock = DateTime Function();

/// The current UTC instant. Tests override it to fix the time.
final Provider<SquareClock> squareClockProvider = Provider<SquareClock>(
  (ref) =>
      () => DateTime.now().toUtc(),
);

/// The zone the anchor is shown and read in: the device's (NFR-A3). Tests
/// inject a fake zone, never the machine's.
final Provider<LocalTimeZone> squareTimeZoneProvider = Provider<LocalTimeZone>(
  (ref) => const DeviceTimeZone(),
);
