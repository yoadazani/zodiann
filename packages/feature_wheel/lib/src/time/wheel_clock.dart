import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show DeviceTimeZone, LocalTimeZone;

// Injection points for the Time panel (ZOD-WHL-014). None holds screen state:
// the app or a test binds them. They are the named allowlist in
// test/architecture/wheel_single_provider.dart (ARCH-3).

/// The current UTC instant. Tests override it to fix the time (D3).
final Provider<DateTime Function()> wheelClockProvider =
    Provider<DateTime Function()>(
      (ref) =>
          () => DateTime.now().toUtc(),
    );

/// The device's IANA zone name (for example `Asia/Jerusalem`), resolved once
/// by the app, or null when it is unknown (D2).
final Provider<String?> deviceZoneNameProvider = Provider<String?>(
  (ref) => null,
);

/// The zone the field shows and reads times in: the device's (NFR-A3).
/// Tests inject a fake zone, never the machine's (D7).
final Provider<LocalTimeZone> wheelTimeZoneProvider = Provider<LocalTimeZone>(
  (ref) => const DeviceTimeZone(),
);
