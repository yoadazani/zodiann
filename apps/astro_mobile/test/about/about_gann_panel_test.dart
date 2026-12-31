// ZOD-ABT-004: the Gann method panel (about.html `.formula`: prose, the
// formula block, the three highlight conditions beside their swatches). The
// formula block and the conditions stay left to right in every language
// (specification L-6, plan D3); the swatches are the Square's own (plan D5).
import 'package:astro_mobile/src/about/about_gann_panel.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show HighlightCategory;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String lang = 'en',
  bool light = false,
  double textScale = 1,
}) => pumpAt(
  tester,
  const Padding(padding: EdgeInsets.all(16), child: AboutGannPanel()),
  width: width,
  height: 1100,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

// The specification's four formulas ("Gann spiral", line 315), in the
// mockup's notation: U+2308/2309 ceil, U+221A root, U+2212 minus, U+00F7
// division, U+00B2 square, U+03B8 theta, U+00B7 middle dot; three U+00A0 and
// one space between the two formulas of a line (about.html line 70).
const _line1 =
    'k = \u2308(\u221An \u2212 1) \u00F7 2\u2309\u00A0\u00A0\u00A0 '
    'j = n \u2212 (2k \u2212 1)\u00B2 \u2212 1';
const _line2 =
    'i = (j \u2212 (k \u2212 1)) mod 8k\u00A0\u00A0\u00A0 '
    '\u03B8 = 45\u00B0 \u00B7 i \u00F7 k';

const _conditions = {
  HighlightCategory.axis: 'i mod 2k = 0',
  HighlightCategory.diagonal: 'i mod k = 0',
  HighlightCategory.eighth: '2i mod k = 0',
};

Finder _row(HighlightCategory c) => find.byKey(ValueKey('gann-row-${c.name}'));
Finder _swatch(HighlightCategory c) =>
    find.byKey(ValueKey('gann-swatch-${c.name}'));
Finder _formula() => find.byKey(const ValueKey('gann-formula'));
Finder _formulaText() =>
    find.descendant(of: _formula(), matching: find.byType(Text));

ZodiannSurfaces _surfaces(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutGannPanel)))
        .extension<ZodiannSurfaces>()!;

SquareColors _colors(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutGannPanel)))
        .extension<SquareColors>()!;

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('shows the title, the prose, the formula and the conditions', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final l = ZodiannLocalizations.of(
      tester.element(find.byType(AboutGannPanel)),
    );
    expect(find.text('Gann method'), findsOneWidget);
    expect(find.text(l.aboutGannText), findsOneWidget);
    expect(tester.widget<Text>(_formulaText()).data, '$_line1\n$_line2');
    for (final c in HighlightCategory.values) {
      expect(find.text(_conditions[c]!), findsOneWidget, reason: c.name);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Hebrew build translates the head and the prose only', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('שיטת גאן'), findsOneWidget);
    expect(find.textContaining('1 במרכז'), findsOneWidget);
    expect(tester.widget<Text>(_formulaText()).data, '$_line1\n$_line2');
    for (final c in HighlightCategory.values) {
      expect(find.text(_conditions[c]!), findsOneWidget, reason: c.name);
    }
  });

  for (final light in [false, true]) {
    testWidgets(
      'each swatch is the square\'s own, row by row (${light ? 'porcelain' : 'graphite'})',
      (tester) async {
        await _pump(tester, 1440, light: light);
        final colors = _colors(tester);
        final fills = <Color>[];
        const marks = {
          HighlightCategory.axis: '+',
          HighlightCategory.diagonal: '\u00D7',
          HighlightCategory.eighth: null,
        };
        for (final c in HighlightCategory.values) {
          // The condition text and the swatch share one row.
          final row = _row(c);
          expect(
            find.descendant(of: row, matching: find.text(_conditions[c]!)),
            findsOneWidget,
            reason: '${c.name} row holds its condition',
          );
          // The swatch sits inside its own row.
          expect(
            find.descendant(of: row, matching: _swatch(c)),
            findsOneWidget,
            reason: '${c.name} swatch is in its row',
          );
          // The colours, pinned apart from the style functions.
          final pinned = {
            HighlightCategory.axis: colors.axisFill,
            HighlightCategory.diagonal: colors.diagFill,
            HighlightCategory.eighth: colors.eighthFill,
          };
          final box = tester.widget<DecoratedBox>(_swatch(c));
          expect(
            (box.decoration as BoxDecoration).color,
            pinned[c],
            reason: '${c.name} fill token',
          );
          final decoration = box.decoration as BoxDecoration;
          expect(
            decoration.color,
            squareHighlightFill(c, colors),
            reason: c.name,
          );
          expect(decoration.borderRadius, ZodiannRadius.legendSwatch);
          fills.add(decoration.color!);
          final size = tester.getSize(_swatch(c));
          expect(size, const Size(22, 22), reason: c.name);
          final mark = find.descendant(
            of: _swatch(c),
            matching: find.byType(Text),
          );
          if (marks[c] == null) {
            expect(mark, findsNothing, reason: c.name);
          } else {
            final text = tester.widget<Text>(mark);
            expect(text.data, marks[c], reason: c.name);
            expect(text.style!.color, squareHighlightInk(c, colors));
            expect(text.style!.fontWeight, FontWeight.w600);
            expect(text.style!.fontSize, 11);
          }
        }
        expect(fills.toSet().length, 3, reason: 'three different fills');
      },
    );
  }

  testWidgets('the formula block is left to right and left-aligned in Hebrew', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(
      Directionality.of(tester.element(_formulaText())),
      TextDirection.ltr,
    );
    final text = tester.widget<Text>(_formulaText());
    // `start`, inside the forced left to right: the physical left (L-5).
    expect(text.textAlign, TextAlign.start);
    // Both lines start at the paragraph's left edge (the second is shorter, so
    // a right-aligned paragraph would start it further in).
    final p = tester.renderObject<RenderParagraph>(_formulaText());
    final secondStart = '$_line1\n'.length;
    for (final from in [0, secondStart]) {
      final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: from, extentOffset: from + 1),
      );
      expect(boxes.first.left, closeTo(0, 0.5), reason: 'line at $from');
    }
    // The prose and the head follow the language's direction.
    expect(
      Directionality.of(tester.element(find.textContaining('1 במרכז'))),
      TextDirection.rtl,
    );
    expect(
      Directionality.of(tester.element(find.text('שיטת גאן'))),
      TextDirection.rtl,
    );
  });

  testWidgets('the conditions are left to right and the legend follows the '
      'language direction', (tester) async {
    for (final lang in ['en', 'he']) {
      await _pump(tester, 1440, lang: lang);
      for (final c in HighlightCategory.values) {
        expect(
          Directionality.of(tester.element(find.text(_conditions[c]!))),
          TextDirection.ltr,
          reason: '$lang ${c.name}',
        );
      }
      final axisX = tester.getTopLeft(_swatch(HighlightCategory.axis)).dx;
      final diagX = tester.getTopLeft(_swatch(HighlightCategory.diagonal)).dx;
      final textX = tester
          .getTopLeft(find.text(_conditions[HighlightCategory.axis]!))
          .dx;
      if (lang == 'en') {
        expect(axisX, lessThan(diagX));
        expect(axisX, lessThan(textX), reason: 'the swatch leads in English');
      } else {
        expect(
          axisX,
          greaterThan(diagX),
          reason: 'the legend starts at the right',
        );
        expect(
          axisX,
          greaterThan(textX),
          reason: 'the swatch leads at the right',
        );
      }
    }
  });

  testWidgets('spacing and the formula box follow the kit', (tester) async {
    await _pump(tester, 1440);
    final surfaces = _surfaces(tester);
    final wrap = tester.widget<Wrap>(find.byKey(const ValueKey('gann-legend')));
    expect(wrap.spacing, ZodiannSpace.s4);
    expect(wrap.runSpacing, ZodiannSpace.s2);

    final box = tester.widget<DecoratedBox>(_formula());
    final d = box.decoration as BoxDecoration;
    expect(d.color, surfaces.bgRaised);
    expect(d.borderRadius, BorderRadius.circular(ZodiannRadius.md));
    expect((d.border! as Border).top.color, surfaces.lineSoft);

    final style = tester.widget<Text>(_formulaText()).style!;
    expect(style.fontSize, 13);
    expect(style.height, 1.7);

    // Gaps: prose, box and legend are s3 apart.
    final prose = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data?.startsWith('1 sits') ?? false),
      ),
    );
    final boxRect = tester.getRect(_formula());
    final wrapRect = tester.getRect(find.byWidget(wrap));
    expect(boxRect.top - prose.bottom, ZodiannSpace.s3);
    expect(wrapRect.top - boxRect.bottom, ZodiannSpace.s3);
    // The swatch to its text is s2.
    final axisSwatch = tester.getRect(_swatch(HighlightCategory.axis));
    final axisText = tester.getRect(
      find.text(_conditions[HighlightCategory.axis]!),
    );
    expect(axisText.left - axisSwatch.right, ZodiannSpace.s2);
  });

  for (final w in [1440.0, 834.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('lays out without overflow at $w wide, text scale $scale', (
        tester,
      ) async {
        await _pump(tester, w, textScale: scale);
        expect(tester.takeException(), isNull);
        final panel = tester.getRect(find.byType(AboutGannPanel));
        final box = tester.getRect(_formula());
        // The box fills the panel's body: the panel's border (1) and padding.
        final layout = ZodiannLayout.of(
          tester.element(find.byType(AboutGannPanel)),
        );
        expect(
          box.width,
          panel.width - 2 * (ZodiannSize.hairline + layout.panelPadding),
        );
        for (final c in HighlightCategory.values) {
          expect(panel.contains(tester.getRect(_row(c)).bottomRight), isTrue);
        }
      });
    }
  }

  testWidgets('screen reader: head, rows and formula', (tester) async {
    final handle = tester.ensureSemantics();
    for (final lang in ['en', 'he']) {
      await _pump(tester, 1440, lang: lang);
      final l = ZodiannLocalizations.of(
        tester.element(find.byType(AboutGannPanel)),
      );
      final names = {
        HighlightCategory.axis: l.squareLegendAxis,
        HighlightCategory.diagonal: l.squareLegendDiagonal,
        HighlightCategory.eighth: l.squareLegendEighth,
      };
      for (final c in HighlightCategory.values) {
        expect(
          tester.getSemantics(_row(c)).label,
          '${names[c]}: ${_conditions[c]}',
          reason: '$lang ${c.name}',
        );
      }
      // The marks are not read apart from their row.
      expect(find.bySemanticsLabel('+'), findsNothing);
      expect(find.bySemanticsLabel('\u00D7'), findsNothing);
      expect(tester.getSemantics(_formula()).label, '$_line1\n$_line2');
      expect(
        tester
            .getSemantics(find.text(l.aboutGannTitle))
            .flagsCollection
            .isHeader,
        isTrue,
        reason: '$lang head is a header',
      );
    }
    handle.dispose();
  });
}
