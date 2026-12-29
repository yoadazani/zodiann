import 'cells.dart';
import 'formula_policy.dart';
import 'namespaces.dart';
import 'styles.dart';
import 'xml_text.dart';

const _declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';

final _illegalSheetNameChars = RegExp(r'[\\/?*\[\]:]');

/// The formula as written: without a leading `=`, escaped. In a debug or test
/// build a formula outside the EX-16 allow-list is an [AssertionError]
/// (release builds do not check; the audit test covers the written bytes).
String _formulaText(String formula) {
  final f = formula.trimLeft();
  final text = f.startsWith('=') ? f.substring(1) : f;
  _assertAllowed(text);
  return xmlEscape(text);
}

String _validationBound(String formula) {
  _assertAllowed(formula);
  return xmlEscape(formula);
}

void _assertAllowed(String formula) {
  assert(
    formulaViolations(formula).isEmpty,
    'EX-16: formula $formula leaves the allow-list: '
    '${formulaViolations(formula)}',
  );
}

/// The width Excel gives a column that has none (Calibri 11).
const _defaultColumnWidth = '9.140625';

/// Excel's limits: a cell holds at most 32,767 characters; a validation
/// title at most 32 and its message at most 255.
const _maxCellText = 32767;
const _maxValidationTitle = 32;
const _maxValidationMessage = 255;
const _maxPromptTitle = 32;
const _maxPrompt = 255;

String _number(num n) {
  if (n is double) {
    if (n.isNaN || n.isInfinite) {
      throw ArgumentError.value(n, 'number', 'must be finite');
    }
    if (n == n.truncateToDouble() && n.abs() < 1e15) {
      return n.toInt().toString();
    }
  }
  return n.toString();
}

class _ConditionalRule {
  _ConditionalRule(this.range, this.formula, this.dxf, this.priority);
  final String range;
  final String formula;
  final int dxf;
  final int priority;
}

/// The kinds of data validation the export uses.
enum XlsxValidationType { decimal, whole, date }

class _Validation {
  _Validation({
    required this.type,
    required this.range,
    required this.formula1,
    required this.formula2,
    required this.errorTitle,
    required this.error,
    this.promptTitle,
    this.prompt,
  });
  final XlsxValidationType type;
  final String range;
  final String formula1;
  final String formula2;
  final String errorTitle;
  final String error;
  final String? promptTitle;
  final String? prompt;
}

/// One worksheet: cells, conditional formatting and data validation,
/// written as a `xl/worksheets/sheetN.xml` part.
final class XlsxSheet {
  /// Throws [ArgumentError] when [name] is not a legal sheet name: empty,
  /// over 31 characters, containing any of `\ / ? * [ ] :` or starting or
  /// ending with an apostrophe, the name `History` (reserved by Excel) or a
  /// control or other code point XML cannot carry.
  XlsxSheet(this.name, {this.hidden = false, this.rightToLeft = false}) {
    if (name.isEmpty ||
        name.length > 31 ||
        _illegalSheetNameChars.hasMatch(name) ||
        name.startsWith("'") ||
        name.endsWith("'") ||
        name.toLowerCase() == 'history' ||
        name.runes.any((c) => c < 0x20 || !isLegalXmlCodePoint(c))) {
      throw ArgumentError.value(name, 'name', 'not a legal sheet name');
    }
  }

  final String name;
  final bool hidden;

  /// Lays the sheet out right to left (L-16).
  final bool rightToLeft;

  bool _frozenHeader = false;
  String? _autoFilter;

  final Map<(int, int), XlsxCell> _cells = {};
  final Map<int, double> _columnWidths = {};
  final Set<int> _hiddenColumns = {};
  final Map<int, double> _rowHeights = {};
  final List<_ConditionalRule> _rules = [];
  final List<_Validation> _validations = [];

  /// Puts [cell] at the 1-based [row] and [column], replacing what was there.
  void set(int row, int column, XlsxCell cell) {
    if (row < 1) throw RangeError.range(row, 1, null, 'row');
    if (column < 1) throw RangeError.range(column, 1, null, 'column');
    if (cell.style < 0 || cell.style >= xlsxCellXfCount) {
      throw RangeError.range(cell.style, 0, xlsxCellXfCount - 1, 'style');
    }
    switch (cell) {
      case XlsxNumber(:final value):
        _number(value);
      case XlsxFormula(:final cached):
        _number(cached);
      case XlsxBoolFormula():
      case XlsxTextFormula():
        break;
      case XlsxText(:final text):
        if (text.length > _maxCellText) {
          throw ArgumentError.value(
            text.length,
            'text',
            'a cell holds at most $_maxCellText characters',
          );
        }
    }
    _cells[(row, column)] = cell;
  }

  /// Sets the width of the 1-based [column], in characters of the default
  /// font. Without it a date or a long label shows as `###` or is cut off.
  void setColumnWidth(int column, double width) {
    if (column < 1) throw RangeError.range(column, 1, null, 'column');
    if (width.isNaN || width <= 0 || width.isInfinite) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
    _columnWidths[column] = width;
  }

  /// Hides the 1-based [column] (Excel's last column is 16384). A hidden
  /// column still calculates and keeps its cached values. Its width, if set,
  /// is kept.
  void setColumnHidden(int column) {
    if (column < 1 || column > 16384) {
      throw RangeError.range(column, 1, 16384, 'column');
    }
    _hiddenColumns.add(column);
  }

  /// Sets the height of the 1-based [row], in points. Without it Excel
  /// sizes a row to its default or to wrapped text it can measure; a numeric
  /// cell whose format breaks the line needs an explicit height.
  void setRowHeight(int row, double height) {
    if (row < 1) throw RangeError.range(row, 1, null, 'row');
    if (height.isNaN || height <= 0 || height.isInfinite) {
      throw ArgumentError.value(height, 'height', 'must be positive');
    }
    _rowHeights[row] = height;
  }

  /// An expression rule: [formula] (relative to the top-left cell of
  /// [range]) selects the cells that get the differential format [dxf].
  /// [priority] is unique in the sheet; 1 wins.
  void addConditionalFormat({
    required String range,
    required String formula,
    required int dxf,
    required int priority,
  }) {
    if (dxf < 0 || dxf >= xlsxDxfCount) {
      throw RangeError.range(dxf, 0, xlsxDxfCount - 1, 'dxf');
    }
    if (_rules.any((r) => r.priority == priority)) {
      throw ArgumentError.value(priority, 'priority', 'already used');
    }
    _rules.add(_ConditionalRule(range, formula, dxf, priority));
  }

  /// A "between" data validation on [range]: [formula1] and [formula2] are
  /// the bounds (a number, or a date serial for [XlsxValidationType.date]).
  /// A wrong-type entry is rejected with [errorTitle] and [error]. When
  /// [prompt] is given it is shown as an input message while the cell is
  /// selected (the export's "Change here" note).
  void addValidation({
    required XlsxValidationType type,
    required String range,
    required String formula1,
    required String formula2,
    required String errorTitle,
    required String error,
    String? promptTitle,
    String? prompt,
  }) {
    void limit(String name, String? value, int max) {
      if (value != null && value.length > max) {
        throw ArgumentError.value(value, name, 'at most $max characters');
      }
    }

    limit('errorTitle', errorTitle, _maxValidationTitle);
    limit('error', error, _maxValidationMessage);
    limit('promptTitle', promptTitle, _maxPromptTitle);
    limit('prompt', prompt, _maxPrompt);
    _validations.add(
      _Validation(
        type: type,
        range: range,
        formula1: formula1,
        formula2: formula2,
        errorTitle: errorTitle,
        error: error,
        promptTitle: promptTitle,
        prompt: prompt,
      ),
    );
  }

  /// A decimal validation that rejects text, within +-1E+15 (the probe of
  /// ZOD-XLS-001; kept with its exact output).
  void addDecimalValidation({
    required String range,
    required String errorTitle,
    required String error,
  }) => addValidation(
    type: XlsxValidationType.decimal,
    range: range,
    formula1: '-1E+15',
    formula2: '1E+15',
    errorTitle: errorTitle,
    error: error,
  );

  /// Freezes row 1 (the header) so it stays in view while scrolling.
  void freezeHeaderRow() => _frozenHeader = true;

  /// Turns on the AutoFilter over [range] (header row included), e.g.
  /// `A1:H3722`.
  void setAutoFilter(String range) => _autoFilter = range;

  String _cellXml(int row, int column, XlsxCell cell) {
    final ref = cellRef(row, column);
    final s = cell.style == 0 ? '' : ' s="${cell.style}"';
    return switch (cell) {
      XlsxNumber(:final value) => '<c r="$ref"$s><v>${_number(value)}</v></c>',
      XlsxText(:final text) =>
        '<c r="$ref"$s t="inlineStr"><is><t'
            '${text != text.trim() ? ' xml:space="preserve"' : ''}>'
            '${xmlEscape(protectXstring(text))}</t></is></c>',
      XlsxFormula(:final formula, :final cached) =>
        '<c r="$ref"$s><f>${_formulaText(formula)}</f>'
            '<v>${_number(cached)}</v></c>',
      XlsxBoolFormula(:final formula, :final cached) =>
        '<c r="$ref"$s t="b"><f>${_formulaText(formula)}</f>'
            '<v>${cached ? 1 : 0}</v></c>',
      XlsxTextFormula(:final formula, :final cached) =>
        '<c r="$ref"$s t="str"><f>${_formulaText(formula)}</f>'
            '<v>${xmlEscape(protectXstring(cached))}</v></c>',
    };
  }

  /// The part's XML. [tabSelected] marks the sheet as the active tab; only
  /// the first, visible sheet of a workbook may carry it.
  String toXml({bool tabSelected = false}) {
    final keys = _cells.keys.toList()
      ..sort(
        (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
      );
    var dimension = 'A1';
    if (keys.isNotEmpty) {
      final minRow = keys.first.$1;
      final maxRow = keys.last.$1;
      final minCol = keys.map((k) => k.$2).reduce((a, b) => a < b ? a : b);
      final maxCol = keys.map((k) => k.$2).reduce((a, b) => a > b ? a : b);
      dimension = '${cellRef(minRow, minCol)}:${cellRef(maxRow, maxCol)}';
    }

    final b = StringBuffer()
      ..writeln(_declaration)
      ..write('<worksheet xmlns="$spreadsheetMlNamespace">')
      ..write('<dimension ref="$dimension"/>')
      ..write(
        '<sheetViews><sheetView${tabSelected ? ' tabSelected="1"' : ''}'
        '${rightToLeft ? ' rightToLeft="1"' : ''} workbookViewId="0">'
        '${_frozenHeader ? '<pane ySplit="1" topLeftCell="A2" '
                  'activePane="bottomLeft" state="frozen"/>'
                  '<selection pane="bottomLeft"/>' : ''}'
        '</sheetView></sheetViews>',
      )
      ..write('<sheetFormatPr defaultRowHeight="15"/>');
    if (_columnWidths.isNotEmpty || _hiddenColumns.isNotEmpty) {
      b.write('<cols>');
      for (final c in {
        ..._columnWidths.keys,
        ..._hiddenColumns,
      }.toList()..sort()) {
        final width = _columnWidths[c];
        b.write(
          '<col min="$c" max="$c" '
          'width="${width == null ? _defaultColumnWidth : _number(width)}"'
          '${_hiddenColumns.contains(c) ? ' hidden="1"' : ''}'
          '${width == null ? '' : ' customWidth="1"'}/>',
        );
      }
      b.write('</cols>');
    }
    b.write('<sheetData>');
    final rows = {for (final k in keys) k.$1, ..._rowHeights.keys}.toList()
      ..sort();
    var next = 0; // index into [keys], which is sorted by row then column
    for (final row in rows) {
      final height = _rowHeights[row];
      b.write(
        height == null
            ? '<row r="$row">'
            : '<row r="$row" ht="${_number(height)}" customHeight="1">',
      );
      while (next < keys.length && keys[next].$1 == row) {
        b.write(_cellXml(row, keys[next].$2, _cells[keys[next]]!));
        next++;
      }
      b.write('</row>');
    }
    b.write('</sheetData>');
    if (_autoFilter != null) {
      b.write('<autoFilter ref="${xmlEscapeAttribute(_autoFilter!)}"/>');
    }

    final ranges = <String>[];
    for (final r in _rules) {
      if (!ranges.contains(r.range)) ranges.add(r.range);
    }
    for (final range in ranges) {
      final rules = _rules.where((r) => r.range == range).toList()
        ..sort((a, b) => a.priority.compareTo(b.priority));
      b.write('<conditionalFormatting sqref="${xmlEscapeAttribute(range)}">');
      for (final r in rules) {
        b.write(
          '<cfRule type="expression" dxfId="${r.dxf}" priority="${r.priority}">'
          '<formula>${_formulaText(r.formula)}</formula></cfRule>',
        );
      }
      b.write('</conditionalFormatting>');
    }

    if (_validations.isNotEmpty) {
      b.write('<dataValidations count="${_validations.length}">');
      for (final v in _validations) {
        final prompt = v.prompt == null
            ? ''
            : ' showInputMessage="1" '
                  'promptTitle="${xmlEscapeAttribute(protectXstring(v.promptTitle ?? ''))}" '
                  'prompt="${xmlEscapeAttribute(protectXstring(v.prompt!))}"';
        b.write(
          '<dataValidation type="${v.type.name}" operator="between" '
          'allowBlank="1" showErrorMessage="1"$prompt '
          'errorTitle="${xmlEscapeAttribute(protectXstring(v.errorTitle))}" '
          'error="${xmlEscapeAttribute(protectXstring(v.error))}" '
          'sqref="${xmlEscapeAttribute(v.range)}">'
          '<formula1>${_validationBound(v.formula1)}</formula1>'
          '<formula2>${_validationBound(v.formula2)}</formula2>'
          '</dataValidation>',
        );
      }
      b.write('</dataValidations>');
    }
    b.write('</worksheet>');
    return b.toString();
  }
}
