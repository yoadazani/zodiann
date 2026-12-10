import 'package:astro_core/astro_core.dart' show AspectKind;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The legend that names the three chord colours (ZOD-WHL-008, WH-6, design
/// decision D7): amber for a conjunction, turquoise for a sextile or trine,
/// red for a square or opposition.
///
/// The swatches take the colours from [AspectColors.colorFor], the mapping the
/// chords use, so the two cannot drift apart. The rows are stacked, except on a
/// phone, where they sit side by side when the three labels fit one line and
/// stack when they do not (large text). The layout follows the screen's
/// breakpoint, not this widget's width. The legend is static text: each row is
/// one semantics node, the swatch is decorative.
class AspectLegend extends StatelessWidget {
  /// The aspect legend.
  const AspectLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final colors = theme.extension<AspectColors>()!;
    final strings = ZodiannLocalizations.of(context);
    // The kit's legend inherits weight 400; the label role is 500.
    final style = styles.label.copyWith(
      fontWeight: FontWeight.w400,
      color: surfaces.text2,
    );

    final rows = [
      _RowData(
        id: 'conj',
        color: colors.colorFor(AspectKind.conjunction),
        text: strings.aspectName(AspectKind.conjunction),
      ),
      _RowData(
        id: 'soft',
        color: colors.colorFor(AspectKind.sextile),
        text: strings.aspectLegendPair(
          strings.aspectName(AspectKind.sextile),
          strings.aspectName(AspectKind.trine),
        ),
      ),
      _RowData(
        id: 'hard',
        color: colors.colorFor(AspectKind.square),
        text: strings.aspectLegendPair(
          strings.aspectName(AspectKind.square),
          strings.aspectName(AspectKind.opposition),
        ),
      ),
    ];

    final phone =
        ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width) ==
        ZodiannBreakpoint.phone;
    if (!phone) return _stacked(rows, style);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth) return _stacked(rows, style);
        final fit = _fit(context, rows, style, constraints.maxWidth);
        if (fit == null) return _stacked(rows, style);
        final mins = [
          for (final row in rows)
            _minWidth(context, row.text, style, fit.scaler, fit.labelGap),
        ];
        final widths = _frWidths(
          mins,
          constraints.maxWidth - 2 * fit.columnGap,
        );
        return Row(
          spacing: fit.columnGap,
          children: [
            for (var i = 0; i < rows.length; i++)
              SizedBox(
                width: widths[i],
                child: _LegendRow(
                  rows[i],
                  style,
                  wrap: false,
                  scaler: fit.scaler,
                  labelGap: fit.labelGap,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _stacked(List<_RowData> rows, TextStyle style) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ZodiannSize.aspectLegendGap,
    children: [for (final row in rows) _LegendRow(row, style, wrap: true)],
  );
}

/// The largest font scale the one-line row may shrink back from. A modest
/// preference (the phone's usual 1.1) keeps the design's row; real large text
/// is respected and stacks instead.
const double _maxShrinkableScale = 1.2;

/// The tightest spacing the one-line row may use: the gap between a swatch and
/// its label (the kit's is 8) and between columns (the kit's is 6). Spacing is
/// tightened only as far as the row needs, and never below these.
const double _tightLabelGap = 4;
const double _tightColumnGap = 4;

/// How the one-line phone row is drawn: the text scaler and the two gaps.
class _Fit {
  const _Fit(this.scaler, this.labelGap, this.columnGap);

  final TextScaler scaler;
  final double labelGap;
  final double columnGap;
}

/// The one-line layout for a row of [width], or null when the three labels
/// cannot share a line (the rows then stack). In order:
///
/// 1. the user's text scale and the kit's spacing, when they fit;
/// 2. the labels shrunk toward the design size (never below it), when the
///    user's scale is a modest one (up to 1.2), with the kit's spacing;
/// 3. the labels at that size with the spacing tightened, only as far as it
///    takes, down to the floor above. The text is never reduced further.
_Fit? _fit(
  BuildContext context,
  List<_RowData> rows,
  TextStyle style,
  double width,
) {
  final user = MediaQuery.textScalerOf(context);
  const labelGap = ZodiannSpace.s2;
  const columnGap = ZodiannSize.aspectLegendGap;
  bool fits(TextScaler scaler, double label, double column) =>
      rows.fold<double>(
        0,
        (sum, row) => sum + _minWidth(context, row.text, style, scaler, label),
      ) <=
      width - 2 * column;

  if (fits(user, labelGap, columnGap)) return _Fit(user, labelGap, columnGap);
  final userFactor = user.scale(12) / 12;
  if (userFactor > _maxShrinkableScale) return null;
  // The size the text may not go below: the design size, or the user's own
  // when it is smaller.
  var base = user;
  if (userFactor > 1) {
    base = TextScaler.noScaling;
    if (fits(base, labelGap, columnGap)) {
      var low = 1.0;
      var high = userFactor;
      for (var i = 0; i < 12; i++) {
        final mid = (low + high) / 2;
        if (fits(TextScaler.linear(mid), labelGap, columnGap)) {
          low = mid;
        } else {
          high = mid;
        }
      }
      return _Fit(TextScaler.linear(low), labelGap, columnGap);
    }
  }
  double label(double t) => labelGap + (_tightLabelGap - labelGap) * t;
  double column(double t) => columnGap + (_tightColumnGap - columnGap) * t;
  if (!fits(base, label(1), column(1))) return null;
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 12; i++) {
    final mid = (low + high) / 2;
    if (fits(base, label(mid), column(mid))) {
      high = mid;
    } else {
      low = mid;
    }
  }
  return _Fit(base, label(high), column(high));
}

/// The least width a row needs on one line: swatch, gap and label, measured
/// with the style `Text` will draw it in (the default text style, then bold
/// text when the platform asks for it), the scaler and the direction.
double _minWidth(
  BuildContext context,
  String text,
  TextStyle style,
  TextScaler scaler,
  double labelGap,
) {
  var effective = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final painter = TextPainter(
    text: TextSpan(text: text, style: effective),
    textDirection: Directionality.of(context),
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return ZodiannSize.aspectLegendSwatchWidth + labelGap + width;
}

/// Column widths as the kit's grid gives them (`1fr` columns whose least width
/// is their content): equal shares of [available], except that a column wider
/// than its share keeps its own width and the others share what is left.
List<double> _frWidths(List<double> mins, double available) {
  final widths = List<double>.filled(mins.length, 0);
  final open = {for (var i = 0; i < mins.length; i++) i};
  var remaining = available;
  while (open.isNotEmpty) {
    final share = remaining / open.length;
    final wide = open.where((i) => mins[i] > share).toList();
    if (wide.isEmpty) {
      for (final i in open) {
        widths[i] = share;
      }
      break;
    }
    for (final i in wide) {
      widths[i] = mins[i];
      remaining -= mins[i];
      open.remove(i);
    }
  }
  return widths;
}

class _RowData {
  const _RowData({required this.id, required this.color, required this.text});

  final String id;
  final Color color;
  final String text;
}

class _LegendRow extends StatelessWidget {
  const _LegendRow(
    this.data,
    this.style, {
    required this.wrap,
    this.scaler,
    this.labelGap = ZodiannSpace.s2,
  });

  final _RowData data;
  final TextStyle style;

  /// Whether the label may wrap. A stacked row wraps when its box is narrower
  /// than the label (large text); a column of the phone row never does, since
  /// it was sized to hold the label on one line.
  final bool wrap;

  /// The scaler the label is drawn with; null is the ambient one.
  final TextScaler? scaler;

  /// The gap between the swatch and the label.
  final double labelGap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: ValueKey('aspect-legend-${data.id}'),
      label: data.text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: labelGap,
        children: [
          SizedBox(
            key: ValueKey('aspect-legend-${data.id}-swatch'),
            width: ZodiannSize.aspectLegendSwatchWidth,
            height: ZodiannSize.aspectLegendSwatchStroke,
            child: ColoredBox(color: data.color),
          ),
          Flexible(
            child: Text(
              data.text,
              key: ValueKey('aspect-legend-${data.id}-text'),
              style: style,
              softWrap: wrap,
              textScaler: scaler,
            ),
          ),
        ],
      ),
    );
  }
}
