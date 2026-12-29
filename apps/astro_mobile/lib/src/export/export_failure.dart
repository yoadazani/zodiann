import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show XlsxExportException, XlsxExportProblem;
import 'package:shared_storage/shared_storage.dart'
    show StorageException, StorageFailureKind;

/// Why an export failed, in the three ways the user is told about (EX-6: an
/// error with an explanation; D4 of the ZOD-XLS-010 plan). Each has one
/// message with its cause and its remedy.
enum ExportFailure {
  /// The device is out of storage space.
  storageFull,

  /// The anchor date is before 1900, which Excel cannot hold (ZOD-XLS-017). It
  /// has its own message, so the user is told what to change.
  anchorBeforeExcelStart,

  /// The square holds another value the file cannot (a range past Excel's last
  /// date, a grid over Excel's 29.2.1900, a spiral other than the default).
  unsupported,

  /// Anything else: a bug or a platform failure. It is also reported through
  /// `FlutterError.reportError`, so it is never silent.
  unexpected,
}

/// A failure of the save or share step, with the cause the user is told.
///
/// ZOD-XLS-011's delivery throws it for what it can name (no space left on the
/// device); anything else it lets through, and [exportFailureOf] calls it
/// [ExportFailure.unexpected].
final class ExportDeliveryException implements Exception {
  /// A failure of the given [failure].
  const ExportDeliveryException(this.failure);

  /// The cause the user is told.
  final ExportFailure failure;

  @override
  String toString() => 'ExportDeliveryException(${failure.name})';
}

/// The cause to tell the user for [error].
///
/// A delivery failure keeps its own; a full store is [ExportFailure.storageFull];
/// an anchor before 1900 is [ExportFailure.anchorBeforeExcelStart]; any other
/// value the file cannot hold ([XlsxExportException]) is
/// [ExportFailure.unsupported]; everything else, an `ArgumentError` from the
/// builder included (a programming error, not the user's), is
/// [ExportFailure.unexpected].
ExportFailure exportFailureOf(Object error) => switch (error) {
  ExportDeliveryException(:final failure) => failure,
  StorageException(kind: StorageFailureKind.full) => ExportFailure.storageFull,
  XlsxExportException(problem: XlsxExportProblem.anchorBefore1900) =>
    ExportFailure.anchorBeforeExcelStart,
  XlsxExportException() => ExportFailure.unsupported,
  _ => ExportFailure.unexpected,
};
