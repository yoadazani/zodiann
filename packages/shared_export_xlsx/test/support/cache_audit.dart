import 'sheet_read.dart';
import 'workbook_bytes.dart';
import 'workbook_eval.dart';

/// One formula cell whose written cache is not what recalculating its formula
/// gives (or that has no usable cache).
class Mismatch {
  Mismatch(this.sheet, this.ref, this.formula, this.cache, this.recomputed);

  final String sheet;
  final String ref;
  final String formula;
  final Object? cache;
  final Object? recomputed;

  @override
  String toString() =>
      '$sheet!$ref  =$formula  cache=$cache  recomputed=$recomputed';
}

/// The formula cells of every sheet of [bytes] (the hidden Helper included),
/// counted per sheet name.
Map<String, int> countFormulaCells(List<int> bytes) => {
  for (final s in readWorkbookBytes(bytes).sheets)
    s.name: [
      for (final r in s.cells.values)
        for (final c in r.values)
          if (c.formula != null) c,
    ].length,
};

/// Recalculates every formula cell of every sheet of the workbook [bytes]
/// from its written formula text (never from the cache), with the strict
/// evaluator, at the clock [now] and with the typed cells in [overrides], and
/// returns each cell whose cache differs: a missing `<v>`, a cache of another
/// type (`t="str"` text, `t="b"` Boolean, none for a number), or another
/// value. Numbers are compared with `==`, with no tolerance. Never throws for
/// a bad cell: an evaluator error is returned as the recomputed value.
List<Mismatch> auditCaches(
  List<int> bytes, {
  required num now,
  Map<String, num> overrides = const {},
}) {
  final book = readWorkbookBytes(bytes);
  final eval = WorkbookEval.fromRead(book, now: now, overrides: overrides);
  final bad = <Mismatch>[];
  for (final sheet in book.sheets) {
    for (final entry in sheet.cells.entries) {
      for (final cell in entry.value.entries) {
        final w = cell.value;
        if (w.formula == null) continue;
        final ref = '${cell.key}${entry.key}';
        final Object recomputed;
        try {
          recomputed = eval.value(sheet.name, ref);
        } on Object catch (e) {
          bad.add(
            Mismatch(sheet.name, ref, w.formula!, _cache(w), 'error: $e'),
          );
          continue;
        }
        if (!w.hasValue || !_same(w, recomputed)) {
          bad.add(
            Mismatch(
              sheet.name,
              ref,
              w.formula!,
              w.hasValue ? _cache(w) : '(no <v>)',
              recomputed,
            ),
          );
        }
      }
    }
  }
  return bad;
}

Object? _cache(Written w) => switch (w.type) {
  'str' => w.value,
  'b' => w.boolean,
  null => num.tryParse(w.value) ?? w.value,
  _ => '${w.type}:${w.value}',
};

bool _same(Written w, Object recomputed) => switch (recomputed) {
  final String s => w.type == 'str' && w.value == s,
  final bool b =>
    w.type == 'b' && (w.value == '0' || w.value == '1') && w.boolean == b,
  final num n => w.type == null && num.tryParse(w.value) == n,
  _ => false,
};
