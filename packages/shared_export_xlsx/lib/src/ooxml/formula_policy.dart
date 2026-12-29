/// EX-16: the workbook may use only basic functions that work in Excel,
/// LibreOffice and Google Sheets: no dynamic array functions, no custom
/// functions, no macros.
///
/// [allowedFormulaFunctions] is the one reviewable list of every function a
/// written formula may call. Extending it is a reviewed change: edit the list
/// together with `test/ooxml/formula_policy_test.dart` and the function-set
/// test of the sheet that needs the function. [formulaViolations] and
/// [packageViolations] are what the audit (`test/export/`) and the debug
/// assertions of the sheet writer use. This library is a pure string scanner:
/// it imports nothing.
library;

/// The functions a written formula may call (EX-16). Operators are not
/// functions and are not restricted here.
const allowedFormulaFunctions = <String>{
  // The Helper and Square sheets (ZOD-XLS-002, 003, 004).
  'IF', 'AND', 'NOT', 'SQRT', 'MOD', 'ROUNDUP', 'ROUNDDOWN', 'INT', 'NOW',
  // The Cell list (ZOD-XLS-005).
  'CHOOSE', 'WEEKDAY', 'ADDRESS', 'ROW', 'COLUMN',
  // The Details sheet (ZOD-XLS-006).
  'INDEX', 'MATCH', 'ISNUMBER',
};

// Text literals ("" escapes) and quoted sheet names ('' escapes).
final _literalOrQuotedName = RegExp(
  r'"(?:[^"]|"")*"|'
  "'(?:[^']|'')*'",
);
final _call = RegExp(r'([A-Za-z_][A-Za-z0-9_.]*)\s*\(');
final _spill = RegExp(r'[A-Za-z0-9_.$)]#');

/// ASCII upper-casing of a function name (names are ASCII). Not
/// `toUpperCase`, which the sentence-case guard reserves for UI text.
String _upperAscii(String s) => String.fromCharCodes([
  for (final c in s.codeUnits) c >= 0x61 && c <= 0x7a ? c - 0x20 : c,
]);

/// What in [formula] (with or without the leading `=`) leaves EX-16: a sorted,
/// de-duplicated list of `function <NAME>` (the full upper-case name, prefixes
/// such as `_XLFN.` included) for a call outside [allowedFormulaFunctions],
/// and the markers `spill reference`, `implicit intersection`,
/// `array constant` and `external reference`. Empty when the formula is fine.
List<String> formulaViolations(String formula) {
  // A quoted sheet name never holds `[`: one that does is an external link.
  final f = formula.replaceAllMapped(
    _literalOrQuotedName,
    (m) => m[0]!.startsWith("'") && m[0]!.contains('[') ? ' [ ' : ' ',
  );
  final found = <String>{};
  for (final m in _call.allMatches(f)) {
    final name = _upperAscii(m[1]!);
    if (!allowedFormulaFunctions.contains(name)) found.add('function $name');
  }
  if (_spill.hasMatch(f)) found.add('spill reference');
  if (f.contains('@')) found.add('implicit intersection');
  if (f.contains('{')) found.add('array constant');
  if (f.contains('[')) found.add('external reference');
  return found.toList()..sort();
}

final _forbiddenPart = RegExp(
  r'^(?:xl/vbaProject\.bin|xl/metadata\.xml|xl/externalLinks/|xl/macrosheets/'
  r'|xl/dialogsheets/|xl/activeX/)',
);

/// What in a package leaves EX-16: a macro, an external link or the cell
/// metadata of dynamic arrays, as a part name or a content type.
List<String> packageViolations({
  required Iterable<String> partNames,
  required Iterable<String> contentTypes,
}) => [
  for (final p in partNames)
    if (_forbiddenPart.hasMatch(p)) 'part $p',
  for (final t in contentTypes)
    if (t.contains('macroEnabled') || t.contains('vbaProject'))
      'content type $t',
];
