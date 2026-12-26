import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'sheet.dart';
import 'styles.dart';
import 'xml_text.dart';

const _declaration =
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';
const _mainNs = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const _relNs =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _pkgRelNs =
    'http://schemas.openxmlformats.org/package/2006/relationships';
const _ctNs = 'http://schemas.openxmlformats.org/package/2006/content-types';
const _ct = 'application/vnd.openxmlformats-officedocument.spreadsheetml';

/// A legal defined name: a letter, underscore or backslash, then letters,
/// digits, underscores and dots.
final _nameShape = RegExp(r'^[A-Za-z_\\][A-Za-z0-9_.\\]*$');

/// Names a spreadsheet reads as a cell (`A1`, `XFD1048576`) or as an R1C1
/// reference (`R`, `C`, `R1C1`).
final _cellLike = RegExp(
  r'^([A-Za-z]{1,3}[0-9]+|[RrCc]|[Rr][0-9]*[Cc][0-9]*)$',
);

/// The timestamp of every ZIP entry, so that two builds of one workbook are
/// byte-identical. Built in local time on purpose: the ZIP header stores the
/// local clock fields, so a local constant reads as 12:00 in every zone.
final _fixedTime = DateTime(2026, 1, 1, 12);

/// A workbook: ordered [sheets], [definedNames] and the flag that makes a
/// spreadsheet recalculate when it opens the file.
final class XlsxWorkbook {
  XlsxWorkbook({this.fullCalcOnLoad = true});

  /// Written as `fullCalcOnLoad="1"` (EX-15): the cached values are shown by
  /// a viewer that does not calculate, and every other app recalculates.
  final bool fullCalcOnLoad;

  /// The first sheet is the active tab and must not be hidden.
  final List<XlsxSheet> sheets = [];

  /// Name to reference, for example `Anchor` to `Square!$B$1`.
  final Map<String, String> definedNames = {};

  void _validate() {
    if (sheets.isEmpty) {
      throw StateError('a workbook needs at least one sheet');
    }
    if (sheets.first.hidden) {
      throw StateError(
        'the first sheet is the active tab and cannot be hidden',
      );
    }
    final seen = <String>{};
    for (final s in sheets) {
      if (!seen.add(s.name.toLowerCase())) {
        throw ArgumentError.value(s.name, 'sheet', 'duplicate sheet name');
      }
    }
    for (final name in definedNames.keys) {
      if (!_nameShape.hasMatch(name) || _cellLike.hasMatch(name)) {
        throw ArgumentError.value(name, 'definedName', 'not a legal name');
      }
    }
  }

  String _contentTypes() {
    final b = StringBuffer(_declaration)
      ..write('<Types xmlns="$_ctNs">')
      ..write(
        '<Default Extension="rels" '
        'ContentType="application/vnd.openxmlformats-package.relationships+xml"/>',
      )
      ..write('<Default Extension="xml" ContentType="application/xml"/>')
      ..write(
        '<Override PartName="/xl/workbook.xml" ContentType="$_ct.sheet.main+xml"/>',
      )
      ..write(
        '<Override PartName="/xl/styles.xml" ContentType="$_ct.styles+xml"/>',
      );
    for (var i = 1; i <= sheets.length; i++) {
      b.write(
        '<Override PartName="/xl/worksheets/sheet$i.xml" '
        'ContentType="$_ct.worksheet+xml"/>',
      );
    }
    return (b..write('</Types>')).toString();
  }

  String _packageRels() =>
      '$_declaration<Relationships xmlns="$_pkgRelNs">'
      '<Relationship Id="rId1" Type="$_relNs/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  String _workbookRels() {
    final b = StringBuffer(_declaration)
      ..write('<Relationships xmlns="$_pkgRelNs">');
    for (var i = 1; i <= sheets.length; i++) {
      b.write(
        '<Relationship Id="rId$i" Type="$_relNs/worksheet" '
        'Target="worksheets/sheet$i.xml"/>',
      );
    }
    b.write(
      '<Relationship Id="rId${sheets.length + 1}" Type="$_relNs/styles" '
      'Target="styles.xml"/></Relationships>',
    );
    return b.toString();
  }

  String _workbookXml() {
    final b = StringBuffer(_declaration)
      ..write('<workbook xmlns="$_mainNs" xmlns:r="$_relNs">')
      ..write('<bookViews><workbookView activeTab="0"/></bookViews><sheets>');
    for (final (i, s) in sheets.indexed) {
      b.write(
        '<sheet name="${xmlEscapeAttribute(s.name)}" sheetId="${i + 1}"'
        '${s.hidden ? ' state="hidden"' : ''} r:id="rId${i + 1}"/>',
      );
    }
    b.write('</sheets>');
    if (definedNames.isNotEmpty) {
      b.write('<definedNames>');
      for (final e in definedNames.entries) {
        b.write(
          '<definedName name="${xmlEscapeAttribute(e.key)}">'
          '${xmlEscape(e.value)}</definedName>',
        );
      }
      b.write('</definedNames>');
    }
    b.write(
      '<calcPr calcId="191029"${fullCalcOnLoad ? ' fullCalcOnLoad="1"' : ''}/>',
    );
    return (b..write('</workbook>')).toString();
  }

  /// The `.xlsx` file: a ZIP of the parts, in a fixed order, with a fixed
  /// timestamp.
  Uint8List build() {
    _validate();
    final archive = Archive();
    void add(String name, String content) {
      final bytes = utf8.encode(content);
      final entry = ArchiveFile.bytes(name, bytes);
      final seconds = _fixedTime.millisecondsSinceEpoch ~/ 1000;
      entry.lastModTime = seconds;
      entry.creationTime = seconds;
      archive.add(entry);
    }

    add('[Content_Types].xml', _contentTypes());
    add('_rels/.rels', _packageRels());
    add('xl/workbook.xml', _workbookXml());
    add('xl/_rels/workbook.xml.rels', _workbookRels());
    add('xl/styles.xml', stylesXml());
    for (final (i, s) in sheets.indexed) {
      add('xl/worksheets/sheet${i + 1}.xml', s.toXml(tabSelected: i == 0));
    }
    return ZipEncoder().encodeBytes(archive, modified: _fixedTime);
  }
}
