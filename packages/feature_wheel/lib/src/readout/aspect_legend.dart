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
        final available =
            constraints.maxWidth - 2 * ZodiannSize.aspectLegendGap;
        final scaler = _fittingScaler(context, rows, style, available);
        if (scaler == null) return _stacked(rows, style);
        final mins = [
          for (final row in rows) _minWidth(context, row.text, style, scaler),
        ];
        final widths = _frWidths(mins, available);
        return Row(
          spacing: ZodiannSize.aspectLegendGap,
          children: [
            for (var i = 0; i < rows.length; i++)
              SizedBox(
                width: widths[i],
                child: _LegendRow(rows[i], style, wrap: false, scaler: scaler),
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

/// The text scaler the one-line phone row is drawn with, or null when the three
/// labels cannot share a line. The user's scale is used when it fits. When it
/// does not, the labels shrink toward the design's own size (scale 1) until
/// they fit, so a font scale of 1.1 keeps the one row the kit and the Hebrew
/// layout show; they never go below the design size, and past that the rows
/// stack.
TextScaler? _fittingScaler(
  BuildContext context,
  List<_RowData> rows,
  TextStyle style,
  double available,
) {
  final user = MediaQuery.textScalerOf(context);
  bool fits(TextScaler scaler) =>
      rows.fold<double>(
        0,
        (sum, row) => sum + _minWidth(context, row.text, style, scaler),
      ) <=
      available;
  if (fits(user)) return user;
  final userFactor = user.scale(12) / 12;
  if (userFactor <= 1 ||
      userFactor > _maxShrinkableScale ||
      !fits(TextScaler.noScaling)) {
    return null;
  }
  var low = 1.0;
  var high = userFactor;
  for (var i = 0; i < 12; i++) {
    final mid = (low + high) / 2;
    if (fits(TextScaler.linear(mid))) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return TextScaler.linear(low);
}

/// The least width a row needs on one line: swatch, gap and label, measured
/// with the style `Text` will draw it in (the default text style, then bold
/// text when the platform asks for it), the scaler and the direction.
double _minWidth(
  BuildContext context,
  String text,
  TextStyle style,
  TextScaler scaler,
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
  return ZodiannSize.aspectLegendSwatchWidth + ZodiannSpace.s2 + width;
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
  const _LegendRow(this.data, this.style, {required this.wrap, this.scaler});

  final _RowData data;
  final TextStyle style;

  /// Whether the label may wrap. A stacked row wraps when its box is narrower
  /// than the label (large text); a column of the phone row never does, since
  /// it was sized to hold the label on one line.
  final bool wrap;

  /// The scaler the label is drawn with; null is the ambient one.
  final TextScaler? scaler;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: ValueKey('aspect-legend-${data.id}'),
      label: data.text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: ZodiannSpace.s2,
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
