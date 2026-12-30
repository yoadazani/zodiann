// The ZOD-L10-010 guard: every displayed date goes through `DateFormatRule`
// (L-12), so no production file builds a date string by hand.

/// Files that may format a date themselves, each with the reason. A file that
/// is not here and builds a date string fails `date_format_single_source_test`.
const dateFormatAllowList = <String, String>{
  'packages/shared_ui/lib/src/l10n/date_format_rule.dart':
      'the one date-format rule',
  'packages/gann_core/lib/src/dates/cell_format.dart':
      'the cell date `d.m.yy` (T-FMT-1), which the rule calls',
  'packages/shared_export_xlsx/lib/src/crossings/crossing_export_file_name.dart':
      'a file name, not a displayed date (ZOD-L10-010, D8)',
  'packages/shared_export_xlsx/lib/src/image/image_file_name.dart':
      'a file name, not a displayed date (ZOD-L10-010, D8)',
};

final _lineComment = RegExp(r'^\s*//.*$', multiLine: true);
final _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);

/// A day or month written into a string: `${x.day}` or `${x.month}`
/// interpolation, or `.day.toString()` / `.month.toString()` (padded or not,
/// joined by `+` or not). Plain `$name` interpolation of a local is not
/// matched; review catches that.
final _interpolated = RegExp(r'\$\{[^}]*\.(day|month)\b[^}]*\}');
final _padded = RegExp(r'\.(day|month)\.toString\(\)');

/// The framework's own date formatters (`MaterialLocalizations`).
final _framework = RegExp(
  r'\bformat(Short|Compact|Medium|Full)Date\(|\bformatMonthYear\(',
);

/// The `DateFormat` class of `intl`, used directly.
final _dateFormat = RegExp(r'\bDateFormat\s*[(.]');

/// The ways [source] builds a date string by hand, outside comments.
List<String> handBuiltDates(String source) {
  final code = source
      .replaceAll(_blockComment, '')
      .replaceAll(_lineComment, '');
  return [
    for (final m in _interpolated.allMatches(code)) m.group(0)!,
    for (final m in _padded.allMatches(code)) m.group(0)!,
    for (final m in _dateFormat.allMatches(code)) m.group(0)!,
    for (final m in _framework.allMatches(code)) m.group(0)!,
  ];
}
