/// A small formula evaluator for tests (ZOD-XLS-002). It follows the
/// semantics of Excel, LibreOffice and Google Sheets for the few things the
/// workbook formulas use, and it refuses everything else, so a formula that
/// leaves the allowed set fails a test instead of being silently accepted.
///
/// Values are `num`, `bool` or a [FormulaError]. `AND` evaluates every
/// argument (no spreadsheet short-circuits it); `IF` yields the chosen branch.
library;

import 'dart:math' as math;

/// A spreadsheet error value such as `#DIV/0!`.
final class FormulaError {
  const FormulaError(this.code);
  final String code;

  @override
  String toString() => code;
}

const divZero = FormulaError('#DIV/0!');
const badValue = FormulaError('#VALUE!');

/// The functions the evaluator knows (EX-16 set used by the Helper sheet).
const supportedFunctions = {
  'IF',
  'AND',
  'NOT',
  'SQRT',
  'MOD',
  'ROUNDUP',
  'INT',
  'NOW',
  // ZOD-XLS-005, the Cell list sheet.
  'CHOOSE',
  'WEEKDAY',
  'ADDRESS',
  'ROW',
  'COLUMN',
  // ZOD-XLS-006, the Details sheet.
  'ISNUMBER',
  'INDEX',
  'MATCH',
};

enum _T { number, name, op, open, close, comma, string, end }

class _Tok {
  _Tok(this.type, this.text);
  final _T type;
  final String text;
}

final _tokenPattern = RegExp(
  r"""\s*(?:(\d+(?:\.\d+)?)|((?:'(?:[^']|'')+'!|[A-Za-z_][A-Za-z0-9_]*!)?[A-Za-z_$][A-Za-z0-9_$]*(?::\$?[A-Z]+\$?\d+)?)|(<>|>=|<=|[-+*/=<>^])|(\()|(\))|(,)|"((?:[^"]|"")*)")""",
);

List<_Tok> _tokenize(String formula) {
  final f = formula.trimLeft().startsWith('=')
      ? formula.trimLeft().substring(1)
      : formula;
  final out = <_Tok>[];
  var pos = 0;
  while (pos < f.length) {
    if (f.substring(pos).trim().isEmpty) break;
    final m = _tokenPattern.matchAsPrefix(f, pos);
    if (m == null) {
      throw FormatException('unexpected character', f, pos);
    }
    pos = m.end;
    if (m[1] != null) out.add(_Tok(_T.number, m[1]!));
    if (m[2] != null) out.add(_Tok(_T.name, m[2]!));
    if (m[3] != null) out.add(_Tok(_T.op, m[3]!));
    if (m[4] != null) out.add(_Tok(_T.open, '('));
    if (m[5] != null) out.add(_Tok(_T.close, ')'));
    if (m[6] != null) out.add(_Tok(_T.comma, ','));
    if (m[7] != null) out.add(_Tok(_T.string, m[7]!.replaceAll('""', '"')));
  }
  out.add(_Tok(_T.end, ''));
  return out;
}

/// The upper-case names of the functions [formula] calls: a name directly
/// followed by `(`. Cell references and `TRUE`/`FALSE` are not functions.
Set<String> functionNames(String formula) {
  final toks = _tokenize(formula);
  return {
    for (var i = 0; i + 1 < toks.length; i++)
      if (toks[i].type == _T.name && toks[i + 1].type == _T.open)
        toks[i].text.toUpperCase(),
  };
}

/// Evaluates [formula]. [now] is the clock `NOW()` reads (an Excel serial with
/// a day fraction). [lookup] resolves a cell reference (`B7`, `$B$7`,
/// without a sheet name) to a `num` or `bool`.
///
/// Throws [UnsupportedError] for an unknown function or the `^` operator and
/// [FormatException] for a malformed formula.
Object evaluateFormula(
  String formula,
  Object? Function(String ref) lookup, {
  num? now,
}) {
  final p = _Parser(_tokenize(formula), lookup, now);
  final v = p.parseComparison();
  if (p.peek.type != _T.end) {
    throw FormatException('unexpected "${p.peek.text}"', formula);
  }
  return v;
}

/// The cells of a range, as values.
class _Range {
  _Range(this.cells);
  final List<Object> cells;
}

class _Parser {
  _Parser(this._toks, this._lookup, this._now);

  final num? _now;
  final List<_Tok> _toks;
  final Object? Function(String ref) _lookup;
  var _pos = 0;

  _Tok get peek => _toks[_pos];
  _Tok _next() => _toks[_pos++];

  bool _isOp(String text) => peek.type == _T.op && peek.text == text;

  Object parseComparison() {
    var left = _additive();
    while (peek.type == _T.op &&
        const {'=', '<>', '<', '>', '<=', '>='}.contains(peek.text)) {
      final op = _next().text;
      final right = _additive();
      left = _compare(op, left, right);
    }
    return left;
  }

  Object _additive() {
    var left = _multiplicative();
    while (_isOp('+') || _isOp('-')) {
      final op = _next().text;
      final right = _multiplicative();
      left = _arith(op, left, right);
    }
    return left;
  }

  Object _multiplicative() {
    var left = _unary();
    while (_isOp('*') || _isOp('/')) {
      final op = _next().text;
      final right = _unary();
      left = _arith(op, left, right);
    }
    return left;
  }

  Object _unary() {
    if (_isOp('-')) {
      _next();
      final v = _unary();
      return v is num ? -v : (v is FormulaError ? v : badValue);
    }
    if (_isOp('^')) throw UnsupportedError('the ^ operator is not allowed');
    final v = _primary();
    if (_isOp('^')) throw UnsupportedError('the ^ operator is not allowed');
    return v;
  }

  Object _primary() {
    final t = _next();
    switch (t.type) {
      case _T.number:
        return num.parse(t.text);
      case _T.string:
        return t.text;
      case _T.open:
        final v = parseComparison();
        _expect(_T.close);
        return v;
      case _T.name:
        if (peek.type == _T.open) return _call(t.text.toUpperCase());
        final upper = t.text.toUpperCase();
        if (upper == 'TRUE') return true;
        if (upper == 'FALSE') return false;
        if (t.text.contains(':')) return _range(t.text);
        final v = _lookup(_plainRef(t.text));
        if (v is num || v is bool || v is String || v is FormulaError) {
          return v!;
        }
        throw StateError('no value for the reference ${t.text}');
      default:
        throw FormatException('unexpected "${t.text}"');
    }
  }

  void _expect(_T type) {
    if (peek.type != type) {
      throw FormatException('expected $type, found "${peek.text}"');
    }
    _next();
  }

  Object _call(String name) {
    if (!supportedFunctions.contains(name)) {
      throw UnsupportedError('function $name is not allowed');
    }
    _expect(_T.open);
    if (name == 'IF') return _if();
    if (name == 'CHOOSE') return _choose();
    if (name == 'ROW' || name == 'COLUMN') return _rowOrColumn(name);
    final args = <Object>[];
    if (peek.type != _T.close) {
      args.add(parseComparison());
      while (peek.type == _T.comma) {
        _next();
        args.add(parseComparison());
      }
    }
    _expect(_T.close);
    // ISNUMBER is FALSE for an error, not the error (as in the three apps).
    if (name == 'ISNUMBER') return args.length == 1 && args[0] is num;
    for (final a in args) {
      if (a is FormulaError) return a; // every argument was evaluated
    }
    switch (name) {
      case 'INDEX':
        if (args.length != 2 || args[0] is! _Range || args[1] is! num) {
          return badValue;
        }
        final cells = (args[0] as _Range).cells;
        final n = (args[1] as num).floor();
        return n < 1 || n > cells.length
            ? const FormulaError('#REF!')
            : cells[n - 1];
      case 'MATCH':
        if (args.length != 3 || args[1] is! _Range || args[2] != 0) {
          throw UnsupportedError('MATCH only as MATCH(x, range, 0)');
        }
        final cells = (args[1] as _Range).cells;
        for (var i = 0; i < cells.length; i++) {
          if (_compare('=', args[0], cells[i]) == true) return i + 1;
        }
        return const FormulaError('#N/A');
      case 'AND':
        if (args.isEmpty || args.any((a) => a is! bool)) return badValue;
        return args.every((a) => a as bool);
      case 'NOW':
        if (args.isNotEmpty) return badValue;
        final now = _now;
        if (now == null) throw StateError('NOW() needs an injected clock');
        return now;
      case 'INT':
        if (args.length != 1 || args[0] is! num) return badValue;
        return (args[0] as num).floor();
      case 'NOT':
        return args.length == 1 && args[0] is bool
            ? !(args[0] as bool)
            : badValue;
      case 'SQRT':
        if (args.length != 1 || args[0] is! num) return badValue;
        final x = args[0] as num;
        return x < 0 ? const FormulaError('#NUM!') : math.sqrt(x);
      case 'MOD':
        if (args.length != 2 || args.any((a) => a is! num)) return badValue;
        return _mod(args[0] as num, args[1] as num);
      case 'WEEKDAY':
        if (args.length != 1 || args[0] is! num) return badValue;
        return (((args[0] as num).floor() - 1) % 7) + 1;
      case 'ADDRESS':
        if (args.length != 3 || args.any((a) => a is! num)) return badValue;
        if (args[2] != 4) throw UnsupportedError('ADDRESS only with type 4');
        final row = (args[0] as num).toInt();
        final column = (args[1] as num).toInt();
        if (row < 1 || column < 1) return badValue;
        return '${_columnLetters(column)}$row';
      case 'ROUNDUP':
        if (args.length != 2 || args.any((a) => a is! num)) return badValue;
        if (args[1] != 0) throw UnsupportedError('ROUNDUP digits other than 0');
        final x = args[0] as num;
        // Exact for the integers and perfect-square roots the Helper uses; a
        // spreadsheet also snaps to 15 significant digits, which this does not.
        return x >= 0 ? x.ceil() : x.floor();
    }
    throw StateError('unreachable');
  }

  /// `IF(test, then, else)`: the result is the chosen branch's value; an error
  /// in the other branch is dropped, as in a spreadsheet. Both branches are
  /// parsed, so an unsupported function in either throws.
  Object _if() {
    final test = parseComparison();
    _expect(_T.comma);
    final whenTrue = parseComparison();
    _expect(_T.comma);
    final whenFalse = parseComparison();
    _expect(_T.close);
    if (test is FormulaError) return test;
    if (test is! bool) return badValue;
    return test ? whenTrue : whenFalse;
  }

  /// `CHOOSE(index, a, b, ...)`: every argument is parsed, only the chosen
  /// one counts (an error in another is dropped, as in a spreadsheet).
  Object _choose() {
    final index = parseComparison();
    final options = <Object>[];
    while (peek.type == _T.comma) {
      _next();
      options.add(parseComparison());
    }
    _expect(_T.close);
    if (index is FormulaError) return index;
    if (index is! num) return badValue;
    final i = index.floor();
    if (i < 1 || i > options.length) return badValue;
    return options[i - 1];
  }

  /// A one-column range (`Sheet!$H$2:$H$9`) read cell by cell through the
  /// lookup.
  _Range _range(String text) {
    final plain = _plainRef(text);
    final colon = plain.indexOf(':');
    final first = plain.substring(0, colon);
    final last = plain.substring(colon + 1);
    final bang = first.lastIndexOf('!');
    final sheet = bang < 0 ? '' : first.substring(0, bang + 1);
    final a = _parseCell(first.substring(bang + 1));
    final b = _parseCell(last);
    if (a.column != b.column) {
      throw UnsupportedError('only one-column ranges are supported');
    }
    return _Range([
      for (var r = a.row; r <= b.row; r++)
        _lookup('$sheet${_columnLetters(a.column)}$r') ?? '',
    ]);
  }

  /// `ROW(ref)` / `COLUMN(ref)`: the argument is a reference, not a value.
  Object _rowOrColumn(String name) {
    final t = _next();
    if (t.type != _T.name) throw const FormatException('a reference expected');
    _expect(_T.close);
    final m = RegExp(r'^([A-Z]{1,3})(\d+)$')
        .firstMatch(_plainRef(t.text).split('!').last.toUpperCase());
    if (m == null) throw FormatException('not a cell reference: ${t.text}');
    return name == 'ROW' ? int.parse(m[2]!) : _columnNumber(m[1]!);
  }

  Object _mod(num n, num d) {
    if (d == 0) return divZero;
    var r = n % d.abs();
    if (d < 0 && r != 0) r += d;
    return r;
  }

  Object _arith(String op, Object a, Object b) {
    if (a is FormulaError) return a;
    if (b is FormulaError) return b;
    if (a is! num || b is! num) return badValue;
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      default:
        return b == 0 ? divZero : a / b;
    }
  }

  Object _compare(String op, Object a, Object b) {
    if (a is FormulaError) return a;
    if (b is FormulaError) return b;
    if (a is num && b is num) {
      return switch (op) {
        '=' => a == b,
        '<>' => a != b,
        '<' => a < b,
        '>' => a > b,
        '<=' => a <= b,
        _ => a >= b,
      };
    }
    if (a is String && b is String) {
      return switch (op) {
        '=' => a.toLowerCase() == b.toLowerCase(),
        '<>' => a.toLowerCase() != b.toLowerCase(),
        _ => badValue,
      };
    }
    if (a is bool && b is bool) {
      return switch (op) {
        '=' => a == b,
        '<>' => a != b,
        _ => badValue,
      };
    }
    // Mixed types: equal is FALSE and not-equal is TRUE, anything else is
    // #VALUE! (as in the three apps).
    return switch (op) {
      '=' => false,
      '<>' => true,
      _ => badValue,
    };
  }
}

/// Evaluates a conditional-format [formula] written for the top-left cell
/// [topLeft] of its range, for [cell]: every relative reference moves by the
/// offset between the two cells, an absolute one (`$C$4`) stays, and a mixed
/// one (`$A6`, `A$6`) keeps its fixed part, as a spreadsheet does.
Object evaluateRule(
  String formula, {
  required String topLeft,
  required String cell,
  required Object? Function(String ref) lookup,
  num? now,
}) {
  final from = _parseCell(topLeft);
  final to = _parseCell(cell);
  final dRow = to.row - from.row;
  final dColumn = to.column - from.column;
  final shifted = formula.replaceAllMapped(_refPattern, (m) {
    final column = _columnNumber(m[2]!) + (m[1]!.isEmpty ? dColumn : 0);
    final row = int.parse(m[4]!) + (m[3]!.isEmpty ? dRow : 0);
    return '${m[1]}${_columnLetters(column)}${m[3]}$row';
  });
  return evaluateFormula(shifted, lookup, now: now);
}

/// A cell reference that is not part of a longer name or a sheet-qualified
/// one. Groups: 1 the column's `$` or empty, 2 the letters, 3 the row's `$` or
/// empty, 4 the row.
final _refPattern = RegExp(
  r'(?<![A-Za-z0-9_!$.])(\$?)([A-Z]{1,3})(\$?)(\d+)(?![A-Za-z0-9_(])',
);

({int row, int column}) _parseCell(String ref) {
  final m = RegExp(r'^\$?([A-Z]{1,3})\$?(\d+)$').firstMatch(ref)!;
  return (row: int.parse(m[2]!), column: _columnNumber(m[1]!));
}

int _columnNumber(String letters) =>
    letters.codeUnits.fold(0, (n, c) => n * 26 + (c - 0x40));

String _columnLetters(int column) {
  var n = column;
  var out = '';
  while (n > 0) {
    out = String.fromCharCode(0x41 + (n - 1) % 26) + out;
    n = (n - 1) ~/ 26;
  }
  return out;
}

/// A reference as the workbook resolves it: `$` removed and a quoted sheet
/// name unquoted (`'It''s'!A1` becomes `It's!A1`).
String _plainRef(String text) {
  final plain = text.replaceAll(r'$', '');
  if (!plain.startsWith("'")) return plain;
  final bang = plain.lastIndexOf("'!");
  final sheet = plain.substring(1, bang).replaceAll("''", "'");
  return '$sheet!${plain.substring(bang + 2)}';
}
