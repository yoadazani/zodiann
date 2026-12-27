import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:xml/xml.dart';

import 'xml_support.dart';

/// One written cell, read back from the serialized sheet XML.
class Written {
  Written(
    this.type,
    this.formula,
    this.value,
    this.style, {
    this.hasValue = true,
  });
  final String? type;
  final String? formula;
  final String value;
  final String? style;

  /// Whether the cell has a `<v>` element (an inline text has none).
  final bool hasValue;

  num get number => num.parse(value);
  bool get boolean => value == '1';
}

/// Rows of the sheet XML: row number to column letter to cell.
Map<int, Map<String, Written>> readCells(XlsxSheet sheet) =>
    readCellsFromXml(sheet.toXml());

/// The same, from the text of one worksheet part.
Map<int, Map<String, Written>> readCellsFromXml(String xml) {
  final doc = parseOoxml(xml);
  final rows = <int, Map<String, Written>>{};
  for (final c in doc.findAllElements('c')) {
    final ref = c.getAttribute('r')!;
    final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
    rows.putIfAbsent(int.parse(m[2]!), () => {})[m[1]!] = Written(
      c.getAttribute('t'),
      c.getElement('f')?.innerText,
      c.getElement('v')?.innerText ??
          c.findAllElements('t').firstOrNull?.innerText ??
          '',
      c.getAttribute('s'),
      hasValue: c.getElement('v') != null,
    );
  }
  return rows;
}
