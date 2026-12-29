import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'sheet_read.dart';

/// One worksheet read back from the written file.
class ReadSheet {
  ReadSheet(this.name, this.hidden, this.part, this.cells);

  final String name;
  final bool hidden;

  /// The ZIP part, for example `xl/worksheets/sheet1.xml`.
  final String part;
  final Map<int, Map<String, Written>> cells;
}

/// A workbook read back from its bytes: the sheets in workbook order, the
/// defined names resolved to `(sheet, ref)` and the `calcPr` attributes.
class ReadWorkbook {
  ReadWorkbook(this.sheets, this.names, this.calcPr);

  final List<ReadSheet> sheets;
  final Map<String, (String, String)> names;
  final Map<String, String> calcPr;

  ReadSheet sheet(String name) => sheets.firstWhere((s) => s.name == name);
}

final _reference = RegExp(
  r"^(?:'((?:[^']|'')+)'|([^!']+))!\$?([A-Z]+)\$?(\d+)$",
);

/// Unzips [bytes] and reads `xl/workbook.xml`, its relationships and every
/// worksheet part, with the same reader the per-sheet tests use.
ReadWorkbook readWorkbookBytes(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  String text(String name) => utf8.decode(
    zip.files.firstWhere((f) => f.name == name).content as List<int>,
  );
  final book = XmlDocument.parse(text('xl/workbook.xml'));
  final rels = {
    for (final r in XmlDocument.parse(
      text('xl/_rels/workbook.xml.rels'),
    ).findAllElements('Relationship'))
      r.getAttribute('Id')!: r.getAttribute('Target')!,
  };
  final sheets = [
    for (final s in book.findAllElements('sheet'))
      () {
        final part = 'xl/${rels[s.getAttribute('r:id')]!}';
        return ReadSheet(
          s.getAttribute('name')!,
          s.getAttribute('state') == 'hidden',
          part,
          readCellsFromXml(text(part)),
        );
      }(),
  ];
  final names = <String, (String, String)>{};
  for (final d in book.findAllElements('definedName')) {
    final m = _reference.firstMatch(d.innerText);
    if (m == null) throw StateError('not a cell reference: ${d.innerText}');
    final sheet = m[1] != null ? m[1]!.replaceAll("''", "'") : m[2]!;
    names[d.getAttribute('name')!] = (sheet, '${m[3]}${m[4]}');
  }
  final calc = book.findAllElements('calcPr').firstOrNull;
  return ReadWorkbook(sheets, names, {
    for (final a in calc?.attributes ?? <XmlAttribute>[]) a.name.local: a.value,
  });
}

/// A copy of the workbook [bytes] in which the cached value `<v>` of [ref] on
/// [sheet] is [value]; every other part is unchanged.
Uint8List rewriteSheetValue(
  List<int> bytes,
  String sheet,
  String ref,
  String value,
) {
  final part = readWorkbookBytes(bytes).sheet(sheet).part;
  final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  final out = Archive();
  for (final f in zip.files) {
    var content = f.content as List<int>;
    if (f.name == part) {
      final doc = XmlDocument.parse(utf8.decode(content));
      final cell = doc
          .findAllElements('c')
          .firstWhere((c) => c.getAttribute('r') == ref);
      final v = cell.getElement('v');
      if (v == null) throw StateError('$sheet!$ref has no <v>');
      v.children
        ..clear()
        ..add(XmlText(value));
      content = utf8.encode(doc.toXmlString());
    }
    out.add(ArchiveFile.bytes(f.name, content));
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(out));
}

/// A copy of the workbook [bytes] in which [from] is replaced by [to] in the
/// text of [part]; every other part is unchanged. Fails when [from] is absent.
Uint8List replaceInPart(List<int> bytes, String part, String from, String to) {
  final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  final out = Archive();
  var done = false;
  for (final f in zip.files) {
    var content = f.content as List<int>;
    if (f.name == part) {
      final s = utf8.decode(content);
      if (!s.contains(from)) throw StateError('$part has no "$from"');
      content = utf8.encode(s.replaceFirst(from, to));
      done = true;
    }
    out.add(ArchiveFile.bytes(f.name, content));
  }
  if (!done) throw StateError('no part $part');
  return Uint8List.fromList(ZipEncoder().encodeBytes(out));
}

/// A copy of the workbook [bytes] with one more part [name] holding [content].
Uint8List addPart(List<int> bytes, String name, String content) {
  final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  final out = Archive();
  for (final f in zip.files) {
    out.add(ArchiveFile.bytes(f.name, f.content as List<int>));
  }
  out.add(ArchiveFile.bytes(name, utf8.encode(content)));
  return Uint8List.fromList(ZipEncoder().encodeBytes(out));
}
