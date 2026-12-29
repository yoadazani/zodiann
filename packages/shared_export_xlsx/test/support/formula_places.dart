import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// One place a written workbook stores a formula, for the EX-16 audit.
class FormulaPlace {
  const FormulaPlace(this.sheet, this.place, this.text);

  /// The sheet name; empty for a defined name (workbook level).
  final String sheet;

  /// `cell`, `conditional`, `validation` or `definedName`.
  final String place;

  /// The formula as written (no leading `=`).
  final String text;

  @override
  String toString() => '$sheet [$place] $text';
}

/// Everything the EX-16 audit reads from a workbook's bytes.
class WorkbookFormulas {
  WorkbookFormulas(
    this.places,
    this.partNames,
    this.contentTypes,
    this.arrayMarkers,
  );

  final List<FormulaPlace> places;
  final List<String> partNames;
  final List<String> contentTypes;

  /// A `<f t="array">`, `<f t="dataTable">` or a `cm` attribute, as
  /// `sheet: description`.
  final List<String> arrayMarkers;

  Iterable<FormulaPlace> inPlace(String place) =>
      places.where((p) => p.place == place);
}

/// Unzips [bytes] and reads every formula-bearing place of every worksheet
/// (`<f>`, `<cfRule><formula>`, `<dataValidation><formula1/2>`) and the
/// workbook's `<definedName>` texts, plus the part names and content types.
WorkbookFormulas readWorkbookFormulas(List<int> bytes) {
  final zip = ZipDecoder().decodeBytes(Uint8List.fromList(bytes), verify: true);
  String text(String name) => utf8.decode(
    zip.files.firstWhere((f) => f.name == name).content as List<int>,
  );
  final book = XmlDocument.parse(text('xl/workbook.xml'));
  final rels = {
    for (final r in XmlDocument.parse(
      text('xl/_rels/workbook.xml.rels'),
    ).findAllElements('Relationship'))
      r.getAttribute('Id')!: 'xl/${r.getAttribute('Target')!}',
  };
  final places = <FormulaPlace>[];
  final markers = <String>[];
  for (final s in book.findAllElements('sheet')) {
    final name = s.getAttribute('name')!;
    final doc = XmlDocument.parse(text(rels[s.getAttribute('r:id')]!));
    for (final c in doc.findAllElements('c')) {
      if (c.getAttribute('cm') != null) {
        markers.add('$name: cm on ${c.getAttribute('r')}');
      }
    }
    for (final f in doc.findAllElements('f')) {
      places.add(FormulaPlace(name, 'cell', f.innerText));
      final t = f.getAttribute('t');
      if (t == 'array' || t == 'dataTable') {
        markers.add('$name: f t="$t"');
      }
      if (f.getAttribute('cm') != null) markers.add('$name: cm on f');
    }
    for (final f in doc.findAllElements('cfRule')) {
      for (final x in f.findElements('formula')) {
        places.add(FormulaPlace(name, 'conditional', x.innerText));
      }
    }
    for (final v in doc.findAllElements('dataValidation')) {
      for (final tag in ['formula1', 'formula2']) {
        for (final x in v.findElements(tag)) {
          places.add(FormulaPlace(name, 'validation', x.innerText));
        }
      }
    }
  }
  for (final d in book.findAllElements('definedName')) {
    places.add(FormulaPlace('', 'definedName', d.innerText));
  }
  final types = <String>[];
  for (final e in XmlDocument.parse(
    text('[Content_Types].xml'),
  ).findAllElements('Override')) {
    types.add(e.getAttribute('ContentType') ?? '');
  }
  for (final e in XmlDocument.parse(
    text('[Content_Types].xml'),
  ).findAllElements('Default')) {
    types.add(e.getAttribute('ContentType') ?? '');
  }
  return WorkbookFormulas(
    places,
    [for (final f in zip.files) f.name],
    types,
    markers,
  );
}
