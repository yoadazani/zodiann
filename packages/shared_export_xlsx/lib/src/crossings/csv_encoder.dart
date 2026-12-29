/// A small RFC 4180 writer, shared by the CSV exports (ZOD-XLS-013).
library;

/// [headers] then [rows] as CSV text: comma separated, every line ended by
/// CRLF (the last included), a field quoted when it holds a comma, a quote, a
/// carriage return or a line feed, with its quotes doubled. No byte-order mark.
///
/// It does not neutralise cells that start with `=`, `+`, `-` or `@` (formula
/// injection in a spreadsheet): a caller that writes text a user typed must.
/// Every cell of the degree-crossings export is app-generated.
String encodeCsv(List<String> headers, List<List<String>> rows) {
  final out = StringBuffer();
  void line(List<String> cells) {
    out
      ..writeAll(cells.map(_field), ',')
      ..write('\r\n');
  }

  line(headers);
  rows.forEach(line);
  return out.toString();
}

String _field(String value) {
  final needsQuotes =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\r') ||
      value.contains('\n');
  return needsQuotes ? '"${value.replaceAll('"', '""')}"' : value;
}
