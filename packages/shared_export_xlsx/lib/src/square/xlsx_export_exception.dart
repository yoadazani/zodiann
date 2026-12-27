/// Why a square cannot be written to the Excel file as asked.
library;

/// The reasons the export refuses a square. The user-facing message for each
/// is written by ZOD-XLS-010 and ZOD-XLS-017.
enum XlsxExportProblem {
  /// The anchor date is before 1900-01-01, which Excel cannot hold.
  anchorBefore1900,

  /// The last cell would pass 9999-12-31, Excel's last day.
  rangeBeyondExcelMax,

  /// The grid would reach Excel's non-existent 29.2.1900 (serial 60), which
  /// shows every later date one day late (ZOD-XLS-003, owner decision).
  crossesFebruary1900,

  /// The step in hours is outside 1 to 24 (SET-004), so it would contradict
  /// the validation of its own cell.
  stepHoursOutOfRange,

  /// The spiral does not start left and run clockwise; no other orientation
  /// exists yet (ZOD-EXT-010).
  unsupportedOrientation,
}

/// Thrown when a square or its anchor cannot be exported.
final class XlsxExportException implements Exception {
  const XlsxExportException(this.problem, this.message);

  final XlsxExportProblem problem;
  final String message;

  @override
  String toString() => 'XlsxExportException(${problem.name}): $message';
}
