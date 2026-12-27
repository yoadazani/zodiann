import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:xml/xml.dart';

import 'formula_eval.dart';
import 'sheet_read.dart';
import 'workbook_bytes.dart';
import 'xml_support.dart';

/// What a spreadsheet gives every cell of a small workbook: each formula is
/// evaluated from its written text (never from the cache), recursively, with
/// the strict evaluator. A defined name resolves to its cell; an override
/// replaces the value of the named cell (the input the user types).
class WorkbookEval {
  WorkbookEval(
    List<XlsxSheet> sheets, {
    required this.names,
    this.overrides = const {},
    this.now,
  }) : _cells = {for (final s in sheets) s.name: readCells(s)};

  /// Evaluates the workbook read back from its bytes (`readWorkbookBytes`),
  /// with the names it declares.
  WorkbookEval.fromRead(
    ReadWorkbook book, {
    this.overrides = const {},
    this.now,
  }) : _cells = {for (final s in book.sheets) s.name: s.cells},
       names = book.names;

  final Map<String, Map<int, Map<String, Written>>> _cells;

  /// Defined name to `(sheet, ref)`, for example `Anchor` to `(Square, E10)`.
  final Map<String, (String, String)> names;

  /// Defined name to the value the user typed into its cell.
  final Map<String, num> overrides;

  /// The clock `NOW()` reads (an Excel serial with a day fraction).
  final num? now;

  final _memo = <String, Object>{};

  /// The value of [ref] (`E10`) on [sheet].
  Object value(String sheet, String ref) {
    final key = '$sheet!$ref';
    final known = _memo[key];
    if (known != null) return known;
    for (final e in names.entries) {
      if (e.value == (sheet, ref) && overrides.containsKey(e.key)) {
        return _memo[key] = overrides[e.key]!;
      }
    }
    final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
    final cell = _cells[sheet]?[int.parse(m[2]!)]?[m[1]!];
    if (cell == null) throw StateError('no cell $key');
    final Object v;
    if (cell.formula != null) {
      v = evaluateFormula(cell.formula!, (r) => _resolve(sheet, r), now: now);
    } else if (cell.type == 'inlineStr') {
      v = cell.value;
    } else if (cell.type == 'b') {
      v = cell.boolean;
    } else {
      v = cell.number;
    }
    return _memo[key] = v;
  }

  Object? _resolve(String sheet, String ref) {
    final named = names[ref];
    if (named != null) return value(named.$1, named.$2);
    final bang = ref.indexOf('!');
    if (bang < 0) return value(sheet, ref);
    return value(ref.substring(0, bang), ref.substring(bang + 1));
  }

  /// Resolver for a conditional-format rule of [sheet].
  Object? Function(String ref) ruleLookup(String sheet) =>
      (ref) => _resolve(sheet, ref);
}

/// One `cfRule` of a sheet, read back from the written XML.
class WrittenRule {
  WrittenRule(this.sqref, this.priority, this.dxf, this.formula);
  final String sqref;
  final int priority;
  final int dxf;
  final String formula;
}

/// The conditional-format rules of [sheet], in priority order.
List<WrittenRule> readRules(XlsxSheet sheet) {
  final doc = parseOoxml(sheet.toXml());
  final rules = [
    for (final cf in doc.findAllElements('conditionalFormatting'))
      for (final r in cf.findElements('cfRule'))
        WrittenRule(
          cf.getAttribute('sqref')!,
          int.parse(r.getAttribute('priority')!),
          int.parse(r.getAttribute('dxfId')!),
          r.getElement('formula')!.innerText,
        ),
  ]..sort((a, b) => a.priority.compareTo(b.priority));
  return rules;
}
