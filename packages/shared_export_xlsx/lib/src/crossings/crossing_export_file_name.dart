/// The name of the degree-crossings export file (ZOD-XLS-013).
library;

/// The formats the degree-crossings table is exported in.
enum CrossingExportFormat {
  /// An Excel workbook.
  xlsx,

  /// Comma separated values.
  csv;

  /// The file extension, without the dot.
  String get extension => name;
}

const String _prefix = 'gann-degree-crossings_';

/// `gann-degree-crossings_<from>_<to>.<extension>`, both dates as `yyyyMMdd`,
/// for example `gann-degree-crossings_20260101_20261231.xlsx`.
///
/// [from] and [to] are the filter's calendar dates (the date fields of a UTC
/// [DateTime]). The name is fixed text, digits and an extension, so it is safe
/// on every platform and never translated.
///
/// Throws [ArgumentError] when [to] is before [from].
String crossingExportFileName(
  DateTime from,
  DateTime to,
  CrossingExportFormat format,
) {
  if (to.isBefore(from)) {
    throw ArgumentError.value(to, 'to', 'must not be before from');
  }
  return '$_prefix${_date(from)}_${_date(to)}.${format.extension}';
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}'
    '${d.month.toString().padLeft(2, '0')}'
    '${d.day.toString().padLeft(2, '0')}';
