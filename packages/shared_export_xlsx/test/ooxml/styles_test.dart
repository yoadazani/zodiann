import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:xml/xml.dart';

import '../support/xml_support.dart';

void main() {
  final doc = parseOoxml(stylesXml());
  final root = doc.rootElement;

  XmlElement part(String name) => root.getElement(name)!;

  test('root is styleSheet in the spreadsheetml main namespace', () {
    expect(root.name.local, 'styleSheet');
    expect(
      root.getAttribute('xmlns'),
      'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
    );
  });

  test('children follow the schema order', () {
    expect(childNames(root), [
      'numFmts',
      'fonts',
      'fills',
      'borders',
      'cellStyleXfs',
      'cellXfs',
      'cellStyles',
      'dxfs',
    ]);
  });

  test('the two mandatory default fills come first', () {
    final fills = part('fills').childElements.toList();
    expect(fills[0].firstElementChild!.getAttribute('patternType'), 'none');
    expect(fills[1].firstElementChild!.getAttribute('patternType'), 'gray125');
  });

  test('every count attribute matches its children', () {
    for (final name in [
      'numFmts',
      'fonts',
      'fills',
      'borders',
      'cellStyleXfs',
      'cellXfs',
      'cellStyles',
      'dxfs',
    ]) {
      final e = part(name);
      expect(
        int.parse(e.getAttribute('count')!),
        e.childElements.length,
        reason: name,
      );
    }
  });

  test(
    'cellXfs and dxfs counts match the constants the sheet checks against',
    () {
      expect(part('cellXfs').childElements, hasLength(xlsxCellXfCount));
      expect(part('dxfs').childElements, hasLength(xlsxDxfCount));
      final xfs = part('cellXfs').childElements.toList();
      // normal is the plain default; input and date differ from it.
      expect(xfs[XlsxStyle.normal].getAttribute('applyFont'), isNull);
      expect(xfs[XlsxStyle.normal].getAttribute('numFmtId'), '0');
      expect(xfs[XlsxStyle.input].getAttribute('fontId'), isNot('0'));
      expect(xfs[XlsxStyle.date].getAttribute('numFmtId'), isNot('0'));
    },
  );

  test('headerLabelRtl is the bold header, aligned right (D4)', () {
    // A right-to-left sheet puts the filter arrow at the left edge of a
    // header; a left-aligned Hebrew header would run under it and be cut.
    expect(XlsxStyle.headerLabelRtl, xlsxCellXfCount - 1);
    final xfs = part('cellXfs').childElements.toList();
    final plain = xfs[XlsxStyle.headerLabel];
    final rtl = xfs[XlsxStyle.headerLabelRtl];
    expect(rtl.getAttribute('fontId'), plain.getAttribute('fontId'));
    expect(rtl.getAttribute('fontId'), '1', reason: 'bold');
    expect(plain.getElement('alignment')!.getAttribute('horizontal'), 'left');
    expect(rtl.getElement('alignment')!.getAttribute('horizontal'), 'right');
  });

  test('detailTextRtl is detailText with a right-to-left reading order', () {
    expect(XlsxStyle.detailTextRtl, 23);
    final xfs = part('cellXfs').childElements.toList();
    final plain = xfs[XlsxStyle.detailText].getElement('alignment')!;
    final rtl = xfs[XlsxStyle.detailTextRtl].getElement('alignment')!;
    expect(rtl.getAttribute('readingOrder'), '2');
    expect(plain.getAttribute('readingOrder'), isNull);
    for (final a in ['wrapText', 'vertical', 'horizontal']) {
      expect(rtl.getAttribute(a), plain.getAttribute(a), reason: a);
    }
  });

  test('the note style is plain, left-aligned and not wrapped', () {
    expect(XlsxStyle.note, 22);
    final xf = part('cellXfs').childElements.elementAt(XlsxStyle.note);
    expect(xf.getAttribute('fontId'), '0');
    expect(xf.getAttribute('fillId'), '0');
    expect(xf.getAttribute('borderId'), '0');
    final alignment = xf.getElement('alignment')!;
    expect(alignment.getAttribute('horizontal'), 'left');
    expect(alignment.getAttribute('wrapText'), isNull);
  });

  test('the input style has the amber border and a bold font', () {
    final xf = part('cellXfs').childElements.elementAt(XlsxStyle.input);
    final border = part('borders').childElements
        .elementAt(int.parse(xf.getAttribute('borderId')!));
    expect(border.toXmlString(), contains('FFD97706'));
    for (final side in ['left', 'right', 'top', 'bottom']) {
      expect(border.getElement(side)!.getAttribute('style'), 'medium');
    }
    final font = part('fonts').childElements
        .elementAt(int.parse(xf.getAttribute('fontId')!));
    expect(font.getElement('b'), isNotNull);
    expect(xf.getAttribute('applyBorder'), '1');
    expect(xf.getAttribute('applyFont'), '1');
  });

  test('the date xf points at the custom d.m.yyyy number format', () {
    final xf = part('cellXfs').childElements.elementAt(XlsxStyle.date);
    expect(xf.getAttribute('numFmtId'), '164');
    expect(xf.getAttribute('applyNumberFormat'), '1');
    final fmt = part('numFmts').childElements
        .firstWhere((e) => e.getAttribute('numFmtId') == '164');
    expect(fmt.getAttribute('formatCode'), 'd.m.yyyy');
  });

  test('dxfs: blue and yellow fills use bgColor, not fgColor', () {
    final dxfs = part('dxfs').childElements.toList();
    expect(dxfs, hasLength(xlsxDxfCount));
    expect(XlsxDxf.blue, 0);
    expect(XlsxDxf.yellow, 1);
    for (final (i, rgb) in [
      (XlsxDxf.blue, 'FFDCE8FF'),
      (XlsxDxf.yellow, 'FFFBEFC2'),
    ]) {
      final pattern = dxfs[i].getElement('fill')!.getElement('patternFill')!;
      expect(pattern.getElement('bgColor')!.getAttribute('rgb'), rgb);
      expect(pattern.getElement('fgColor'), isNull);
    }
  });

  group('the conditional-format dxfs (ZOD-XLS-004)', () {
    final dxfs = part('dxfs').childElements.toList();

    String? fill(int i) => dxfs[i]
        .getElement('fill')
        ?.getElement('patternFill')
        ?.getElement('bgColor')
        ?.getAttribute('rgb');

    test('seven dxfs, counted and indexed', () {
      expect(xlsxDxfCount, 7);
      expect(part('dxfs').getAttribute('count'), '7');
      expect(dxfs, hasLength(7));
      expect(
        [
          XlsxDxf.blue,
          XlsxDxf.yellow,
          XlsxDxf.gray,
          XlsxDxf.today,
          XlsxDxf.todayBlue,
          XlsxDxf.todayYellow,
          XlsxDxf.todayGray,
        ],
        [0, 1, 2, 3, 4, 5, 6],
      );
    });

    test('the gray fill is the eighth fill', () {
      expect(fill(XlsxDxf.gray), 'FFECEDF0');
    });

    test('the today dxfs draw a thin turquoise border on all four sides', () {
      for (final i in [
        XlsxDxf.today,
        XlsxDxf.todayBlue,
        XlsxDxf.todayYellow,
        XlsxDxf.todayGray,
      ]) {
        final border = dxfs[i].getElement('border')!;
        for (final side in ['left', 'right', 'top', 'bottom']) {
          final e = border.getElement(side)!;
          expect(e.getAttribute('style'), 'thin', reason: 'dxf $i $side');
          expect(
            e.getElement('color')!.getAttribute('rgb'),
            'FF0E9F8E',
            reason: 'dxf $i $side',
          );
        }
      }
    });

    test('a combined dxf carries the matching fill, fill before border', () {
      expect(fill(XlsxDxf.todayBlue), 'FFDCE8FF');
      expect(fill(XlsxDxf.todayYellow), 'FFFBEFC2');
      expect(fill(XlsxDxf.todayGray), 'FFECEDF0');
      for (final i in [
        XlsxDxf.todayBlue,
        XlsxDxf.todayYellow,
        XlsxDxf.todayGray,
      ]) {
        expect(childNames(dxfs[i]), ['fill', 'border']);
      }
    });

    test('the today dxf has no fill; the fill-only dxfs have no border', () {
      expect(childNames(dxfs[XlsxDxf.today]), ['border']);
      for (final i in [XlsxDxf.blue, XlsxDxf.yellow, XlsxDxf.gray]) {
        expect(childNames(dxfs[i]), ['fill']);
      }
    });
  });

  group('the Square sheet formats (ZOD-XLS-003)', () {
    final xfs = part('cellXfs').childElements.toList();
    final formats = {
      for (final e in part('numFmts').childElements)
        e.getAttribute('numFmtId')!: e.getAttribute('formatCode')!,
    };

    XmlElement xf(int index) => xfs[index];
    String? code(int index) => formats[xf(index).getAttribute('numFmtId')!];

    test('the three earlier indexes keep their meaning', () {
      expect(XlsxStyle.normal, 0);
      expect(XlsxStyle.input, 1);
      expect(XlsxStyle.date, 2);
    });

    test('every style index is unique and below the count', () {
      final all = [
        XlsxStyle.normal,
        XlsxStyle.input,
        XlsxStyle.date,
        XlsxStyle.gridCell,
        XlsxStyle.gridDate,
        XlsxStyle.gridDateTime,
        XlsxStyle.inputNumber,
        XlsxStyle.inputDate,
        XlsxStyle.inputDateTime,
        XlsxStyle.stepInput,
        XlsxStyle.headerLabel,
        XlsxStyle.headerNumber,
        XlsxStyle.headerDate,
        XlsxStyle.headerDateTime,
        XlsxStyle.swatchAxis,
        XlsxStyle.swatchDiagonal,
        XlsxStyle.swatchEighth,
        XlsxStyle.swatchCenter,
        XlsxStyle.swatchToday,
        XlsxStyle.time,
        XlsxStyle.rootNumber,
        XlsxStyle.detailText,
        XlsxStyle.note,
        XlsxStyle.detailTextRtl,
        XlsxStyle.headerLabelRtl,
      ];
      expect(all.toSet(), hasLength(all.length));
      expect(all.every((i) => i >= 0 && i < xlsxCellXfCount), isTrue);
      expect(xlsxCellXfCount, all.length);
      expect(xfs, hasLength(xlsxCellXfCount));
    });

    test('number format ids are unique and every xf format exists', () {
      final ids = [
        for (final e in part('numFmts').childElements)
          e.getAttribute('numFmtId'),
      ];
      expect(ids.toSet(), hasLength(ids.length));
      for (final x in xfs) {
        final id = int.parse(x.getAttribute('numFmtId')!);
        expect(id < 164 || formats.containsKey('$id'), isTrue, reason: '$id');
      }
    });

    test('dates use d.m.yy and date-and-time breaks the line', () {
      expect(code(XlsxStyle.gridDate), 'd.m.yy');
      expect(code(XlsxStyle.inputDate), 'd.m.yy');
      expect(code(XlsxStyle.headerDate), 'd.m.yy');
      for (final i in [
        XlsxStyle.gridDateTime,
        XlsxStyle.inputDateTime,
        XlsxStyle.headerDateTime,
      ]) {
        expect(code(i), 'd.m.yy \nhh:mm');
        expect(xf(i).getElement('alignment')!.getAttribute('wrapText'), '1');
      }
      expect(stylesXml(), contains('formatCode="d.m.yy &#10;hh:mm"'));
    });

    test('grid cells are centred with a thin border', () {
      for (final i in [
        XlsxStyle.gridCell,
        XlsxStyle.gridDate,
        XlsxStyle.gridDateTime,
      ]) {
        final a = xf(i).getElement('alignment')!;
        expect(a.getAttribute('horizontal'), 'center');
        expect(a.getAttribute('vertical'), 'center');
        final border = part('borders').childElements
            .elementAt(int.parse(xf(i).getAttribute('borderId')!));
        expect(border.getElement('left')!.getAttribute('style'), 'thin');
      }
    });

    test('the input styles are bold with the amber border', () {
      for (final i in [
        XlsxStyle.inputNumber,
        XlsxStyle.inputDate,
        XlsxStyle.inputDateTime,
      ]) {
        final border = part('borders').childElements
            .elementAt(int.parse(xf(i).getAttribute('borderId')!));
        expect(border.toXmlString(), contains('FFD97706'));
        final font = part('fonts').childElements
            .elementAt(int.parse(xf(i).getAttribute('fontId')!));
        expect(font.getElement('b'), isNotNull);
      }
    });

    test('the swatches carry the MASTER light-theme colours', () {
      String fill(int i) =>
          part('fills').childElements
              .elementAt(int.parse(xf(i).getAttribute('fillId')!))
              .toXmlString();
      expect(fill(XlsxStyle.swatchAxis), contains('FFDCE8FF'));
      expect(fill(XlsxStyle.swatchDiagonal), contains('FFFBEFC2'));
      expect(fill(XlsxStyle.swatchEighth), contains('FFECEDF0'));
      String border(int i) =>
          part('borders').childElements
              .elementAt(int.parse(xf(i).getAttribute('borderId')!))
              .toXmlString();
      expect(border(XlsxStyle.swatchCenter), contains('FFD97706'));
      expect(border(XlsxStyle.swatchToday), contains('FF0E9F8E'));
    });

    test('the step input is a bold whole number', () {
      expect(code(XlsxStyle.stepInput) ?? '0', '0');
      expect(xf(XlsxStyle.stepInput).getAttribute('numFmtId'), '1');
    });

    test('detailText wraps, aligns left and sits at the top (ZOD-XLS-006)', () {
      expect(XlsxStyle.detailText, 21);
      final alignment = xf(XlsxStyle.detailText).getElement('alignment')!;
      expect(alignment.getAttribute('wrapText'), '1');
      expect(alignment.getAttribute('vertical'), 'top');
      expect(alignment.getAttribute('horizontal'), 'left');
    });
  });
}
