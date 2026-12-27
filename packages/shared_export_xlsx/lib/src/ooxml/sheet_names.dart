/// How a sheet name is written inside a formula or a defined name.
library;

final _plainSheetName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

/// A name Excel reads as a cell reference (`A1`, `XFD1`, `R1C1`, `RC`) needs
/// quotes even though it is made of plain characters.
final _looksLikeReference = RegExp(
  r'^(?:[A-Za-z]{1,3}\d+|[Rr]\d*[Cc]\d*|[Rr]|[Cc])$',
);

/// [name] as a reference prefix: bare when it is a plain identifier that is
/// not a cell reference, else single-quoted with `'` doubled.
String quoteSheetName(String name) =>
    _plainSheetName.hasMatch(name) && !_looksLikeReference.hasMatch(name)
    ? name
    : "'${name.replaceAll("'", "''")}'";
