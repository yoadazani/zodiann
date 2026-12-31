import 'package:feature_square/feature_square.dart'
    show squareHighlightFill, squareHighlightInk, squareHighlightMark;
import 'package:gann_core/gann_core.dart' show HighlightCategory;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The About screen's "Gann method" panel (ZOD-ABT-004; kit `about.html`
/// `.formula`; specification "Gann spiral"): a sentence on how the spiral
/// runs, the literal formula block, and the three highlight conditions, each
/// beside the swatch the square paints it with.
///
/// The formula block and the conditions are mathematics, so they stay left to
/// right and left-aligned in every language (specification L-6; the square
/// never mirrors). The head and the sentence are translated and follow the
/// language's direction; the legend row does too (the kit does not force it).
/// The swatches take their colours and marks from the functions the square
/// paints with, so they cannot drift from it (plan D5).
class AboutGannPanel extends StatelessWidget {
  /// The panel.
  const AboutGannPanel({super.key});

  // The specification's four formulas in the mockup's notation (plan D2):
  // U+2308/2309 ceil, U+221A root, U+2212 minus, U+00F7 division, U+00B2
  // square, U+03B8 theta, U+00B7 middle dot. Between the two formulas of a
  // line: three U+00A0 and one space (about.html line 70). Not translated.
  static const String _line1 =
      'k = \u2308(\u221An \u2212 1) \u00F7 2\u2309\u00A0\u00A0\u00A0 '
      'j = n \u2212 (2k \u2212 1)\u00B2 \u2212 1';
  static const String _line2 =
      'i = (j \u2212 (k \u2212 1)) mod 8k\u00A0\u00A0\u00A0 '
      '\u03B8 = 45\u00B0 \u00B7 i \u00F7 k';
  static const String _formula = '$_line1\n$_line2';

  // The specification's three highlight conditions (not translated).
  static const Map<HighlightCategory, String> _conditions = {
    HighlightCategory.axis: 'i mod 2k = 0',
    HighlightCategory.diagonal: 'i mod k = 0',
    HighlightCategory.eighth: '2i mod k = 0',
  };

  // The kit's `.formula code { line-height: 1.7 }`: not a token role (the
  // nearest, `small`, is 1.45), so the rule is applied to the small role.
  static const double _formulaHeight = 1.7;

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final colors = theme.extension<SquareColors>()!;

    final names = {
      HighlightCategory.axis: l.squareLegendAxis,
      HighlightCategory.diagonal: l.squareLegendDiagonal,
      HighlightCategory.eighth: l.squareLegendEighth,
    };

    return ZodiannPanel(
      head: ZodiannPanelHead(title: l.aboutGannTitle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.aboutGannText,
            style: styles.small.copyWith(color: surfaces.text2),
          ),
          const SizedBox(height: ZodiannSpace.s3),
          Semantics(
            container: true,
            excludeSemantics: true,
            label: _formula,
            textDirection: TextDirection.ltr,
            child: DecoratedBox(
              key: const ValueKey('gann-formula'),
              decoration: BoxDecoration(
                color: surfaces.bgRaised,
                border: Border.all(
                  color: surfaces.lineSoft,
                  width: ZodiannSize.hairline,
                ),
                borderRadius: BorderRadius.circular(ZodiannRadius.md),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZodiannSpace.s4,
                  vertical: ZodiannSpace.s3,
                ),
                // Always left to right and left-aligned, as the kit's
                // `code { direction: ltr; text-align: left }`.
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _formula,
                    textAlign: TextAlign.start,
                    style: styles.small.copyWith(
                      color: surfaces.text,
                      height: _formulaHeight,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: ZodiannSpace.s3),
          Wrap(
            key: const ValueKey('gann-legend'),
            spacing: ZodiannSpace.s4,
            runSpacing: ZodiannSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final c in HighlightCategory.values)
                Semantics(
                  key: ValueKey('gann-row-${c.name}'),
                  excludeSemantics: true,
                  label: '${names[c]}: ${_conditions[c]}',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Swatch(category: c, colors: colors, styles: styles),
                      const SizedBox(width: ZodiannSpace.s2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _conditions[c]!,
                          style: styles.small.copyWith(color: surfaces.text2),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A legend swatch: the square's fill, ink and mark for [category]
/// (`SquareLegend`'s own drawing).
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.category,
    required this.colors,
    required this.styles,
  });

  final HighlightCategory category;
  final SquareColors colors;
  final ZodiannTextStyles styles;

  @override
  Widget build(BuildContext context) {
    final mark = squareHighlightMark(category);
    return SizedBox(
      width: ZodiannSize.legendSwatch,
      height: ZodiannSize.legendSwatch,
      child: DecoratedBox(
        key: ValueKey('gann-swatch-${category.name}'),
        decoration: BoxDecoration(
          color: squareHighlightFill(category, colors),
          borderRadius: ZodiannRadius.legendSwatch,
        ),
        child: mark == null
            ? null
            : Center(
                child: Text(
                  mark,
                  // A fixed graphic, like the marks on the square.
                  textScaler: TextScaler.noScaling,
                  style: styles.micro.copyWith(
                    fontWeight: FontWeight.w600,
                    color: squareHighlightInk(category, colors),
                  ),
                ),
              ),
      ),
    );
  }
}
