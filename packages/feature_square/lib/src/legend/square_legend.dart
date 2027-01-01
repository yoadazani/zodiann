import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart' show HighlightCategory;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        BidiIsolate,
        SquareColors,
        ZodiannBreakpoint,
        ZodiannLocalizations,
        ZodiannRadius,
        ZodiannSize,
        ZodiannSpace,
        ZodiannSurfaces,
        ZodiannTextStyles;

import '../canvas/square_border_layer.dart';
import '../canvas/square_highlight_style.dart';

/// The legend below the square (ZOD-SQR-018, SQ-22; MASTER §8.2 "Legend"):
/// what each highlight and border means, and how the angle is measured.
///
/// The swatches take their colours, marks and border bands from the functions
/// the canvas paints with. It follows the screen's direction, unlike the
/// square above it.
class SquareLegend extends StatelessWidget {
  /// The square's legend.
  const SquareLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final colors = theme.extension<SquareColors>()!;
    final l10n = ZodiannLocalizations.of(context);
    final phone =
        ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width) ==
        ZodiannBreakpoint.phone;

    final plain = styles.small.copyWith(color: surfaces.text2);
    final strong = styles.small.copyWith(
      fontWeight: FontWeight.w500,
      color: surfaces.text,
    );

    Widget categorySwatch(HighlightCategory category) {
      final mark = squareHighlightMark(category);
      return DecoratedBox(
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
      );
    }

    Widget borderSwatch({
      bool selected = false,
      bool today = false,
      bool center = false,
    }) => _Bands(
      bands: squareCellBorder(
        selected: selected,
        today: today,
        center: center,
        colors: colors,
      ),
      fill: colors.cellFill,
    );

    final items = [
      _Item(
        id: 'axis',
        swatch: categorySwatch(HighlightCategory.axis),
        name: l10n.squareLegendAxis,
        nameStyle: strong,
        angles: BidiIsolate.ltrAlways(l10n.squareLegendAxisAngles),
        anglesStyle: plain,
      ),
      _Item(
        id: 'diagonal',
        swatch: categorySwatch(HighlightCategory.diagonal),
        name: l10n.squareLegendDiagonal,
        nameStyle: strong,
        angles: BidiIsolate.ltrAlways(l10n.squareLegendDiagonalAngles),
        anglesStyle: plain,
      ),
      _Item(
        id: 'eighth',
        swatch: categorySwatch(HighlightCategory.eighth),
        name: l10n.squareLegendEighth,
        nameStyle: strong,
        angles: l10n.squareLegendEighthAngles,
        anglesStyle: plain,
      ),
      _Item(
        id: 'center',
        swatch: borderSwatch(center: true),
        name: l10n.squareLegendCenter,
        nameStyle: plain,
      ),
      _Item(
        id: 'today',
        swatch: borderSwatch(today: true),
        name: l10n.squareLegendToday,
        nameStyle: plain,
      ),
      _Item(
        id: 'selected',
        swatch: borderSwatch(selected: true),
        name: l10n.squareLegendSelected,
        nameStyle: plain,
      ),
    ];

    // `square.html` `.legend-wrap`: a rule above, and on a phone the sides the
    // panel does not give.
    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: ZodiannSpace.s4,
        start: phone ? ZodiannSpace.s4 : 0,
        end: phone ? ZodiannSpace.s4 : 0,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: surfaces.lineSoft,
              width: ZodiannSize.hairline,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(
            top: ZodiannSize.hairline + ZodiannSpace.s4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: phone ? ZodiannSpace.s4 : ZodiannSpace.s5,
                runSpacing: phone ? ZodiannSpace.s2 : ZodiannSpace.s3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: items,
              ),
              const SizedBox(height: ZodiannSpace.s3),
              Text(
                BidiIsolate.latinRuns(
                  context,
                  BidiIsolate.ltrSpan(
                    context,
                    l10n.squareLegendAngleRule,
                    RegExp(r'(?<== )[^,]+'),
                  ),
                ),
                key: const ValueKey('square-legend-rule'),
                style: styles.label.copyWith(
                  fontWeight: FontWeight.w400,
                  color: surfaces.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A swatch and its name, with its angles if it has any. A screen reader hears
/// it as one, without the swatch.
class _Item extends StatelessWidget {
  _Item({
    required this.id,
    required this.swatch,
    required this.name,
    required this.nameStyle,
    this.angles,
    this.anglesStyle,
  }) : super(key: ValueKey('square-legend-$id'));

  final String id;
  final Widget swatch;
  final String name;
  final TextStyle nameStyle;
  final String? angles;
  final TextStyle? anglesStyle;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            key: ValueKey('square-legend-$id-swatch'),
            dimension: ZodiannSize.legendSwatch,
            child: swatch,
          ),
        ),
        const SizedBox(width: ZodiannSpace.s2),
        Flexible(
          child: Wrap(
            spacing: ZodiannSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name, style: nameStyle),
              if (angles case final text?) Text(text, style: anglesStyle),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A cell's fill inside its border [bands], outermost first, as the kit's
/// inset shadows: each band's corner is tighter than the one around it.
class _Bands extends StatelessWidget {
  const _Bands({required this.bands, required this.fill});

  final List<Color?> bands;
  final Color fill;

  @override
  Widget build(BuildContext context) => _band(0);

  Widget _band(int i) {
    final outer = ZodiannRadius.legendSwatch.topLeft.x;
    final last = i == bands.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: last ? fill : bands[i] ?? fill,
        borderRadius: i == 0
            ? ZodiannRadius.legendSwatch
            : BorderRadius.circular(math.max(outer - i * squareBorderWidth, 0)),
      ),
      child: last
          ? const SizedBox.expand()
          : Padding(
              padding: const EdgeInsets.all(squareBorderWidth),
              child: _band(i + 1),
            ),
    );
  }
}
