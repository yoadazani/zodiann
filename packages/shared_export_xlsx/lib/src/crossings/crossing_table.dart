/// The degree-crossing table as text (ZOD-XLS-013).
library;

/// The rows of the degree-crossings table as the user reads them: a header and
/// text cells, built by the wheel from the same formatters the on-screen rows
/// use. Plain data, so it can be sent to a background isolate.
final class CrossingTable {
  /// A table of [headers] and [rows].
  ///
  /// Throws [ArgumentError] when a row does not have one cell per header.
  CrossingTable({required this.headers, required this.rows}) {
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].length != headers.length) {
        throw ArgumentError.value(
          rows[i].length,
          'rows[$i].length',
          'must equal the ${headers.length} headers',
        );
      }
    }
  }

  /// The column headers.
  final List<String> headers;

  /// The data rows, each with one cell per header.
  final List<List<String>> rows;
}
