import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:shared_ui/shared_ui.dart' show ZodiannLocalizations;

/// The formats the degree-crossings table can be exported in (ZOD-XLS-013).
/// The feature's own enum, so the wheel does not import the export package;
/// the app maps it.
enum WheelCrossingExportFormat {
  /// An Excel workbook.
  xlsx,

  /// Comma separated values.
  csv,
}

/// What the crossings panel's Export button calls (ZOD-XLS-013).
final class WheelCrossingExport {
  /// An export that runs through [run] and is busy while [busy] is true.
  const WheelCrossingExport({required this.run, required this.busy});

  /// Exports every crossing of the filter applied now, in [format], with the
  /// texts of the language of the `l10n` (taken at the tap). Never throws:
  /// the app shows what went wrong.
  final Future<void> Function(
    WheelCrossingExportFormat format,
    ZodiannLocalizations l10n,
  )
  run;

  /// True while an export runs, which disables the button.
  final ProviderListenable<bool> busy;
}

/// The crossings export: the app binds it to its export flow, which the
/// feature package cannot build itself.
///
/// Unbound it is null and the panel shows no Export button, so an unbound
/// export never offers an action that does nothing. It is one of the named
/// injection providers in the ARCH-3 guard.
final Provider<WheelCrossingExport?> wheelCrossingExportProvider =
    Provider<WheelCrossingExport?>((ref) => null);
