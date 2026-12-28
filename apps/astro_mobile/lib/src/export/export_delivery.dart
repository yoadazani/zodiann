import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The exported workbook: its file name (`exportFileName`) and its bytes.
final class ExportFile {
  /// A file called [name] holding [bytes].
  const ExportFile({required this.name, required this.bytes});

  /// The file name, such as `gann-square-of-nine_dates_17x17.xlsx`.
  final String name;

  /// The `.xlsx` bytes.
  final Uint8List bytes;
}

/// How the save step ended.
enum ExportSaveOutcome {
  /// The file is ready to be shared.
  saved,

  /// The user closed the save step without saving (EX-6 "canceled").
  canceled,
}

/// How the share step ended.
enum ExportShareOutcome {
  /// The user chose a target.
  shared,

  /// The user closed the share sheet without choosing. This is not an error
  /// (EX-7); the Share action is armed again.
  dismissed,
}

/// What happens to the built file: saving it and offering it to the system
/// share sheet (EX-7). This is the seam ZOD-XLS-010 leaves for ZOD-XLS-011,
/// which writes the temporary file and calls `share_plus`.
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

/// The delivery until ZOD-XLS-011: it keeps nothing and shows no sheet.
///
/// **It makes the "Saved" toast claim a file that does not exist, and Share
/// does nothing.** It must be replaced by ZOD-XLS-011's delivery before any
/// release (D8 of the ZOD-XLS-010 plan).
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

/// The app's [ExportDelivery]. Tests override it.
///
/// **Placeholder until ZOD-XLS-011** (see [PendingExportDelivery]): it must not
/// ship in a release as it is.
final Provider<ExportDelivery> exportDeliveryProvider =
    Provider<ExportDelivery>((ref) => const PendingExportDelivery());
