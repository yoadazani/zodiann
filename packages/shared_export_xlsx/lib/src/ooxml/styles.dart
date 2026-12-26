/// The fixed, minimal `xl/styles.xml` of the export, and the indexes the
/// sheet writers use to refer to it.
library;

import 'namespaces.dart';

/// Indexes into `cellXfs`.
abstract final class XlsxStyle {
  /// The default cell.
  static const normal = 0;

  /// The anchor input cell: bold, with an amber border.
  static const input = 1;

  /// A date, shown as `d.m.yyyy`.
  static const date = 2;
}

/// The number of `cellXfs` entries in [stylesXml].
const xlsxCellXfCount = 3;

/// The number of `dxfs` entries in [stylesXml].
const xlsxDxfCount = 2;

/// Indexes into `dxfs`, the differential formats conditional formatting uses.
abstract final class XlsxDxf {
  /// The blue highlight (Excel approximation of the on-screen axis colour).
  static const blue = 0;

  /// The yellow highlight (the diagonal colour).
  static const yellow = 1;
}

// Colours are literals, copied from design-reference/zodiann/MASTER.md section
// 2.2, light theme: Excel is a fixed light-theme approximation and this
// package never imports shared_ui.
const _amber = 'FFD97706'; // `center`
const _blueFill = 'FFDCE8FF'; // `axis-fill`
const _yellowFill = 'FFFBEFC2'; // `diag-fill`

/// The `xl/styles.xml` part. Children are in the schema order Excel requires
/// (`numFmts`, `fonts`, `fills`, `borders`, `cellStyleXfs`, `cellXfs`,
/// `cellStyles`, `dxfs`).
String stylesXml() =>
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="$spreadsheetMlNamespace">
<numFmts count="1"><numFmt numFmtId="164" formatCode="d.m.yyyy"/></numFmts>
<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>
<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border><left style="medium"><color rgb="$_amber"/></left><right style="medium"><color rgb="$_amber"/></right><top style="medium"><color rgb="$_amber"/></top><bottom style="medium"><color rgb="$_amber"/></bottom><diagonal/></border></borders>
<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
<cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>
<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
<dxfs count="2"><dxf><fill><patternFill><bgColor rgb="$_blueFill"/></patternFill></fill></dxf><dxf><fill><patternFill><bgColor rgb="$_yellowFill"/></patternFill></fill></dxf></dxfs>
</styleSheet>''';
