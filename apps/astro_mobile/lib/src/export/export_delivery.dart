import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The exported workbook: its file name (`exportFileName`) and its bytes.
final class ExportFile {
  /// A file called [name] holding [bytes].
  const ExportFile({required this.name, required this.bytes});

  /// The file name, such as `gann-square-of-nine_dates_17x17.xlsx` or
  /// `gann-degree-crossings_20260101_20261231.csv`.
  final String name;

  /// The file's bytes (an `.xlsx` or a `.csv`).
  final Uint8List bytes;
}

/// How the save step ended.
enum ExportSaveOutcome {
  /// The file is ready to be shared.
  saved,

  /// The user closed the save step without saving (EX-6 "canceled"). The
  /// app's delivery has no save dialog, so it never returns this; the state
  /// stays for a delivery that has one.
  canceled,
}

/// How the share step ended.
enum ExportShareOutcome {
  /// The user chose a target.
  shared,

  /// The user closed the share sheet without choosing, or the platform cannot
  /// say what happened. This is not an error (EX-7); the Share action is armed
  /// again.
  dismissed,
}

/// What happens to the built file: saving it and offering it to the system
/// share sheet (EX-7). `FileExportDelivery` (ZOD-XLS-011) writes the temporary
/// file and calls `share_plus`.
///
/// Both methods may throw an `ExportDeliveryException` (or any error, which
/// the export reports as an unexpected failure); neither may return before the
/// step has ended.
abstract interface class ExportDelivery {
  /// Saves [file]. Returns [ExportSaveOutcome.canceled] when the user closes
  /// the save step.
  Future<ExportSaveOutcome> save(ExportFile file);

  /// Offers [file] to the system share sheet.
  Future<ExportShareOutcome> share(ExportFile file);
}

/// A delivery that keeps nothing and shows no sheet: the default of
/// [exportDeliveryProvider] in tests and previews.
///
/// **It makes the "Saved" toast claim a file that does not exist, and Share
/// does nothing,** so the app never uses it: `appOverrides` binds the real
/// delivery (`FileExportDelivery`, ZOD-XLS-011).
final class PendingExportDelivery implements ExportDelivery {
  /// The placeholder.
  const PendingExportDelivery();

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async =>
      ExportSaveOutcome.saved;

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.dismissed;
}

/// The app's [ExportDelivery]. The default is the placeholder
/// [PendingExportDelivery]; `appOverrides` binds `FileExportDelivery` in the
/// app (ZOD-XLS-011), and tests override it.
final Provider<ExportDelivery> exportDeliveryProvider =
    Provider<ExportDelivery>((ref) => const PendingExportDelivery());
