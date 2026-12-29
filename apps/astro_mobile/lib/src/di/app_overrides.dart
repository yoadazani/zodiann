import 'package:feature_wheel/feature_wheel.dart'
    show
        WheelCrossingExport,
        wheelCrossingExportProvider,
        wheelToastControllerProvider;
import 'package:flutter_riverpod/misc.dart' show Override;

import '../export/export_controller.dart' show exportControllerProvider;
import '../export/export_delivery.dart' show exportDeliveryProvider;
import '../export_files/file_export_delivery.dart'
    show fileExportDeliveryProvider;
import '../toast/toast.dart';

/// The DI bindings that need no startup work (ARCH-4). `bootstrapOverrides`
/// includes them in the root `ProviderScope`.
///
/// It binds the wheel's toast controller to the app's one (ZOD-NFR-001), so the
/// crossing search can show its progress toast from a feature package. It binds
/// the export's delivery to the real one, which writes the file to temporary
/// storage and opens the share sheet (ZOD-XLS-011; EX-7), and the crossings
/// panel's Export button to the export controller (ZOD-XLS-013).
///
/// A binding that depends on something resolved at startup is made there
/// instead: the position source and the crossing search over it are chosen and
/// bound by `ephemerisOverrides` (`ephemeris_wiring.dart`, ZOD-EPH-002).
///
/// Deliberately not a `const` literal: `ProviderScope`'s default `overrides`
/// is `const <Override>[]`, and a const list here would be the same canonical
/// object, hiding a `main()` that forgets to pass `appOverrides`.
final List<Override> appOverrides = List<Override>.unmodifiable([
  wheelToastControllerProvider.overrideWith(
    (ref) => ref.watch(toastControllerProvider),
  ),
  exportDeliveryProvider.overrideWith(
    (ref) => ref.watch(fileExportDeliveryProvider),
  ),
  // The degree-crossings Export button runs through the same export flow
  // (ZOD-XLS-013): one export at a time, shared with the Square's.
  wheelCrossingExportProvider.overrideWith(
    (ref) => WheelCrossingExport(
      busy: exportControllerProvider,
      run: (format, l10n) => ref
          .read(exportControllerProvider.notifier)
          .runCrossings(l10n, format),
    ),
  ),
]);
